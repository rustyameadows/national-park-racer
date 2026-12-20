import AppKit
import MetalKit
import GameController
import SwiftUI

@MainActor
final class Application: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var game: GameView?

    func applicationDidFinishLaunching(_ note: Notification) {
        let menu = NSMenu()
        let item = menu.addItem(withTitle:"Parkbound",action:nil,keyEquivalent:"")
        let file = NSMenu(title:"Parkbound")
        file.addItem(withTitle:"About PARKBOUND",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        file.addItem(.separator())
        file.addItem(withTitle:"Hide PARKBOUND",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        file.addItem(withTitle:"Quit PARKBOUND",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.submenu = file
        NSApp.mainMenu = menu
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1180,height:736),
                              styleMask:[.titled,.closable,.miniaturizable,.resizable],
                              backing:.buffered,defer:false)
        self.window = window
        window.title = "PARKBOUND"
        window.contentMinSize = NSSize(width:720,height:460)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.backgroundColor = NSColor(red:0.067,green:0.16,blue:0.137,alpha:1)
        window.appearance = NSAppearance(named:.darkAqua)
        DeskArt.register()
        let smoke = CommandLine.arguments.contains("--window-smoke")
        let state = smoke ? Dashboard(trip:Trip()) : Dashboard()
        if smoke { state.saveTrip = { _ in } }
        let view = GameView(state:state)
        game = view
        window.contentView = view
        let hud = TransparentOverlay(rootView:Overlay(state:state))
        hud.sizingOptions = []
        hud.frame = view.bounds
        hud.autoresizingMask = [.width,.height]
        view.addSubview(hud)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps:true)
        view.start()
        if smoke {
            Task {
                do { try await view.verifyWindow(); NSApp.terminate(nil) }
                catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func windowDidResignKey(_ note:Notification) { game?.suspend() }
    func applicationWillResignActive(_ notification:Notification) { game?.suspend() }
    func windowDidBecomeKey(_ note: Notification) { game?.window?.makeFirstResponder(game) }
}

private final class TransparentOverlay: NSHostingView<Overlay> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        if rootView.state.mode == .driving { return nil }
        if rootView.state.mode == .studio && (point.y < bounds.height-147 || point.x < bounds.width-468) { return nil }
        return super.hitTest(point)
    }
    override var acceptsFirstResponder: Bool { false }
}

@MainActor
final class GameView: MTKView, MTKViewDelegate {
    private let state: Dashboard
    private var driver: Drive?
    private var renderer: Renderer?
    private var camera = Chase()
    private var audio: DriveAudio?
    private var passengerAudio: DriveAudio?
    private var keys = Set<UInt16>()
    private var boost = false
    private var jumpPressed = false
    private var lastTime: CFTimeInterval?
    private var lastSample = SIMD2<Double>.zero
    private var race: RaceSession?
    private var sessionKind: GameAction = .explore
    private var ground: SkullRockGround?
    private let controllers = ControllerPair()
    private var pad: GamePad { gamepad(0) }
    private var secondCamera = Chase()
    private var secondLook = false
    private var secondJump = false
    private var secondPressed = false
    private var secondPulse = 0.0
    private var finishClock = 0.0
    private var lastRelocation = 0
    private func gamepad(_ seat:Int) -> GamePad {
        controllers.pads[(race?.isSplit == true || state.mode == .lobby) ? state.padIndex(seat) : seat]
    }
    private var lookBack = false
    private var padJump = false
    private var scored = false
    private var pulseTime = 0.0
    private var pollTime = 0.0
    private var loaded: (id:Int,code:String?,rivals:Bool,partner:Int?,site:String)?
    private var loadedMap: CGImage?

    init(state: Dashboard) {
        self.state = state
        super.init(frame:NSRect(x:0,y:0,width:1180,height:736),device:MTLCreateSystemDefaultDevice())
        isPaused = true
        preferredFramesPerSecond = 60
        colorPixelFormat = Renderer.format
        depthStencilPixelFormat = .invalid
        autoResizeDrawable = false
        framebufferOnly = false
        delegate = self
    }
    required init(coder: NSCoder) { fatalError("GameView is created programmatically") }

    func start() {
        state.command = { [weak self] in self?.handle($0) }
        state.mouse = { [weak self] in self?.window?.makeFirstResponder(self) }
        state.cue = { [weak self] in self?.audio?.event($0) }
        audio = DriveAudio()
        audio?.muted = state.trip.muted
        resize()
        isPaused = false
        guard device != nil else { state.mode = .failed("This Mac needs a Metal-capable GPU."); return }
    }
    private func resize() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let width: CGFloat = (race == nil ? [1440,2048,2880] : [1280,1600,2304])[state.trip.quality]
        let limit = race?.isSplit == true ? CGFloat([1120,1440,1920][state.trip.quality]) : width
        let scale = min(window?.backingScaleFactor ?? 1,limit/bounds.width,limit*0.67/bounds.height)
        let size = CGSize(width:(bounds.width*scale).rounded(),height:(bounds.height*scale).rounded())
        if drawableSize != size { drawableSize = size }
    }
    override func layout() { super.layout(); resize() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); resize() }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }

    private func load(_ kind: GameAction) {
        guard let device else { state.mode = .failed("Metal is unavailable."); return }
        neutral()
        let trip = state.trip
        let isRace = kind == .launchRace
        let code = isRace ? state.course.code : nil
        let partner = state.splitSetup && isRace ? trip.secondDriver : nil
        let rivals = isRace && (partner != nil || trip.format != 2)
        let site = kind == .explore ? state.exploreCode : "SKUL"
        sessionKind = kind
        state.loading = isRace ? state.course.title : (kind == .studio ? state.name:state.exploringStop.title)
        state.screen(.loading)
        state.stack.removeAll()
        state.race = nil
        state.secondary = nil
        state.explore = nil
        state.missing = []
        state.circuit.removeAll()
        race = nil
        driver = nil
        Task {
            do {
                if loaded?.id != trip.driver || loaded?.code != code || loaded?.rivals != rivals || loaded?.partner != partner || loaded?.site != site {
                    renderer = nil
                    loaded = nil
                    ground = nil
                    loadedMap = nil
                    let assets = try await Task.detached(priority:.userInitiated) {
                        try DriveAssets.load(driver:trip.driver,course:code,rivals:rivals,exploreCode:site,secondDriver:partner)
                    }.value
                    renderer = try Renderer(device:device,assets:assets,secondDriver:partner)
                    ground = assets.ground
                    loadedMap = assets.map
                    loaded = (trip.driver,code,rivals,partner,site)
                }
                renderer?.studio = kind == .studio
                if let code {
                    let mode: RaceMode = partner == nil ? [.race,.watch,.timeTrial][trip.format] : .race
                    let session = try RaceSession(code:code,driver:trip.driver,mode:mode,difficulty:trip.level,backRow:trip.lastRow,
                                                  rules: !rivals ? .boosts : RaceRules(rawValue:trip.rules) ?? .full,secondDriver:partner)
                    race = session
                    if let partner {
                        if passengerAudio == nil { passengerAudio = DriveAudio() }
                        audio?.pan = -0.46
                        passengerAudio?.pan = 0.46
                        passengerAudio?.muted = state.trip.muted
                        var second = trip
                        second.driver = partner
                        let guest = Dashboard(trip:second)
                        guest.seat = 1
                        guest.mode = .driving
                        state.secondary = guest
                        controllers.assign(reversed:state.reversed)
                    }
                    state.circuit = stride(from:0,to:session.route.points.count,by:4).map {
                        let p = session.route.points[$0]
                        return SIMD2(p.x,p.z)
                    }
                } else if let ground {
                    driver = try Drive(ground:ground)
                    state.explore = kind == .explore ? driver?.explore : nil
                    state.image = loadedMap
                }
                reset()
                resize()
                window?.makeFirstResponder(self)
                if window?.isKeyWindow != true { suspend() }
            } catch {
                state.mode = .failed(error.localizedDescription)
            }
        }
    }
    private func neutral() {
        keys.removeAll()
        boost = false
        jumpPressed = false
        padJump = false
        lookBack = false
        controllers.release()
        secondLook = false
        secondJump = false
        secondPressed = false
        lastTime = nil
        driver?.release()
        race?.release()
        audio?.pause()
        passengerAudio?.pause()
    }
    func suspend() {
        if state.mode == .driving { state.screen(.paused) }
        neutral()
    }
    private func resume() {
        neutral()
        state.missing = []
        state.disconnected = false
        state.stack.removeAll()
        state.screen(.driving)
        resize()
    }
    private func reset() {
        neutral()
        state.missing = []
        state.disconnected = false
        state.stack.removeAll()
        state.speed = 0
        state.charge = 0
        finishClock = 0
        renderer?.finishTime = 0
        state.best = false
        state.victory = false
        state.boosted = false
        state.nearEdge = false
        state.hideHUD = false
        state.cameraIndex = 0
        state.screen(.driving)
        if let race {
            race.reset()
            scored = !race.hud.watching
            state.race = race.hud
            if let second = state.secondary {
                second.race = race.secondHUD
                second.speed = 0
                second.charge = 0
                second.cameraIndex = 0
                second.boosted = false
                secondCamera = Chase.racing(race.karts[1])
                second.circuit = state.circuit
                updatePadNames()
            }
            publishPositions(race)
            camera = Chase.racing(race.karts[0])
            audio?.event("tick")
        } else if let driver, driver.reset() {
            camera = Chase()
            camera.keepOrbit = true
            lastRelocation = driver.explore.relocation
            camera.yaw = Float(driver.pose.heading)
            if state.exploreCode != "SKUL" { camera.orbit = 0 }
            lastSample = SIMD2(driver.pose.x-10320,driver.pose.z-1800)
            state.trail = [lastSample]
            if sessionKind == .studio {
                state.studioIndex = 0
                state.mode = .studio
                studioCamera()
            }
        }
    }
    private func studioCamera() {
        let i = state.studioIndex
        camera.orbit = [2.53,Float.pi,Float.pi/2,0,-0.72,-Float.pi/2,0,0][i]
        camera.elevation = [0.15,0.06,0.08,0.04,0.08,0.08,1.43,0.22][i]
        camera.distance = [2.68,2.27,2.56,2.29,2.55,2.56,2.70,3.5][i]
    }
    private func handle(_ action: GameAction) {
        window?.makeFirstResponder(self)
        switch action {
        case .switchInputs:
            controllers.assign(reversed:state.reversed)
            controllers.release()
            updatePadNames()
        case .launchRace,.explore,.studio: load(action)
        case .desk:
            let fromStudio = state.mode == .studio
            let wasExplore = race == nil && driver != nil
            neutral()
            race = nil; driver = nil
            audio?.pan = 0
            passengerAudio = nil
            state.race = nil
            state.stack.removeAll()
            state.secondary = nil
            state.explore = nil
            state.missing = []
            controllers.assign(reversed:false)
            state.screen(.desk,fromStudio ? 3 : (wasExplore ? 2:(state.splitSetup ? 1:0)))
            updatePadNames()
            if fromStudio { state.open(.drivers,state.trip.driver) }
        case .replay:
            if !state.splitSetup && state.trip.format == 1 && race?.mode != .watch && race != nil { load(.launchRace) }
            else { reset() }
        case .resume: resume()
        case .toggleMap:
            if state.mode == .map { resume(); return }
            if let p = driver?.pose {
                state.position = SIMD2(p.x-10320,p.z-1800)
                state.heading = p.heading
            }
            neutral()
            state.screen(.map)
        case .center:
            camera.orbit = 0
            camera.elevation = race == nil ? 0.174:0.286
            if state.mode == .studio { state.studioIndex = 0; studioCamera() }
        case .changeView:
            if state.mode == .studio { studioCamera(); return }
            state.cameraIndex = (state.cameraIndex+1)%3
            camera.distance = (race == nil ? [3.05,4.6,2.10]:[7.1,9.25,5.5])[state.cameraIndex]
            camera.elevation = (race == nil ? [0.174,0.43,0.04]:[0.286,0.53,0.16])[state.cameraIndex]
            camera.orbit = 0
        case .takeover:
            race?.takeOver()
            if let race { state.race = race.hud }
        case .pulse: gamepad(state.mode == .tester ? state.testingSeat:0).pulse(0.6)
        case .quit: NSApp.terminate(nil)
        }
    }
    override func keyDown(with event:NSEvent) {
        guard !event.modifierFlags.contains(.command), state.mode != .loading else { return }
        state.wantsPad = false
        let k = event.keyCode
        if state.mode == .lobby {
            if event.isARepeat { return }
            switch k {
            case 0,2: state.join(0,k == 0 ? .left:.right)
            case 123,124: state.join(1,k == 123 ? .left:.right)
            case 49: state.join(0,.accept)
            case 36,76: state.join(1,.accept)
            case 17,34: state.join(k == 17 ? 0:1,.west)
            case 48: state.swapSeats()
            case 53: state.goBack()
            default: break
            }
            return
        }
        if state.mode != .driving {
            if event.isARepeat && ![123,124,125,126].contains(k) { return }
            switch k {
            case 53,51: state.input(state.mode == .tester ? .menu:.back)
            case 49 where state.mode == .studio: state.cycleCue(1)
            case 36,76,49: state.input(.accept)
            case 123,0: state.input(.left)
            case 124,2: state.input(.right)
            case 125,1: state.input(.down)
            case 126,13: state.input(.up)
            case 35:
                if state.mode == .paused { resume() }
                else if state.mode == .desk || state.mode == .setup { state.open(.guide) }
                else if state.mode == .guide { state.goBack() }
            case 46: if state.mode == .map { resume() }
            case 12,33: if state.mode == .map { state.input(.lb) }
            case 30: if state.mode == .map { state.input(.rb) }
            case 7: if state.mode == .map { state.input(.west) }
            case 11: if state.mode == .paused || state.mode == .finish { handle(.desk) }
            case 6:
                if state.mode == .drivers { state.input(.north) }
                else if state.mode == .desk { load(.studio) }
                else if state.mode == .studio { handle(.desk) }
            case 4: if state.mode == .studio { state.hideHUD.toggle() }
            case 15: if state.mode == .studio { handle(.center) }
            case 14: if state.mode == .desk { state.click(2) } else if state.mode == .map { state.input(.rb) }
            case 8:
                if state.mode == .desk { state.splitSetup = false; state.open(.setup,1) }
                if state.mode == .setup { state.open(.courses,state.trip.course) }
            case 122: if state.mode == .desk { state.open(.controls) }
            case 120: if state.mode == .paused || state.mode == .finish { handle(.replay) }
            default: break
            }
            return
        }
        guard !event.isARepeat else { return }
        if race?.isSplit == true {
            switch k {
            case 43: keys.insert(k); secondPressed = true; return
            case 47: keys.insert(k); race?.requestBoost(seat:1); return
            case 44: race?.useItem(seat:1); return
            case 34: state.trip.secondGas.toggle(); state.saveTrip(state.trip); return
            case 38: cycleSecondView(); return
            default: break
            }
        }
        switch k {
        case 53,35: suspend()
        case 36,76: if race?.hud.watching == true { handle(.takeover) } else { suspend() }
        case 14: race?.useItem()
        case 46: handle(.toggleMap)
        case 15: handle(.center)
        case 6: handle(.changeView)
        case 120: reset()
        case 4: state.hideHUD.toggle()
        case 40: state.trip.muted.toggle(); state.saveTrip(state.trip)
        case 3: state.trip.weather = (state.trip.weather+1)%4; state.saveTrip(state.trip)
        case 45: state.trip.time = (state.trip.time+1)%3; state.saveTrip(state.trip)
        case 17: if race != nil { state.trip.autoGas.toggle(); state.saveTrip(state.trip) }
        default:
            keys.insert(k)
            if k == 49 { jumpPressed = true }
        }
    }
    override func keyUp(with event:NSEvent) { keys.remove(event.keyCode) }
    override func flagsChanged(with event:NSEvent) {
        if state.mode == .driving {
            let active = event.modifierFlags.contains(.shift)
            if active && !boost && !keys.contains(1) { race?.requestBoost() }
            boost = active
        }
    }
    override func mouseDown(with event:NSEvent) {
        window?.makeFirstResponder(self)
        state.wantsPad = false
    }
    override func otherMouseDown(with event:NSEvent) {
        if state.mode.live && event.buttonNumber == 2 { handle(.center) }
    }
    override func mouseDragged(with event:NSEvent) {
        if state.mode.live { camera.drag(dx:Float(event.deltaX)*0.007,dy:Float(event.deltaY)*0.006) }
    }
    override func scrollWheel(with event:NSEvent) {
        guard state.mode.live else { return }
        let delta = Float(event.scrollingDeltaY)*(event.hasPreciseScrollingDeltas ? 0.006:0.13)
        camera.distance = race == nil ? min(6,max(1.33,camera.distance-delta)) : min(10.8,max(4.5,camera.distance-2*delta))
    }
    private func cycleSecondView() {
        guard let guest = state.secondary else { return }
        guest.cameraIndex = (guest.cameraIndex+1)%3
        secondCamera.distance = [7.1,9.25,5.5][guest.cameraIndex]
        secondCamera.elevation = [0.286,0.53,0.16][guest.cameraIndex]
        secondCamera.orbit = 0
    }

    private func updatePadNames() {
        state.devices = controllers.names
        state.layouts = controllers.pads.map(\.kind)
        for i in 0..<2 {
            let pad = gamepad(i)
            guard let display = i == 0 ? state : state.secondary else { continue }
            display.padName = pad.name
            display.padKind = pad.kind
            display.vibrating = pad.canVibrate
            display.wantsPad = pad.name != nil
        }
    }
    private func poll(_ now: Double) {
        guard now >= pollTime else { return }
        pollTime = now+0.16
        discover(GCController.controllers())
    }
    private func discover(_ devices: [GCController]) {
        let paired = race?.isSplit == true || state.mode == .lobby || (state.mode == .loading && state.splitSetup)
        let lost = controllers.refresh(devices,reversed:paired && state.reversed,paired:paired)
        if controllers.names != state.devices || !lost.isEmpty {
            updatePadNames()
            if state.mode == .lobby { state.ready = [false,false] }
        }
        if !lost.isEmpty && (paired || lost.contains(0)) && (state.mode == .driving || state.mode == .paused) {
            state.disconnected = true
            if paired { state.missing.formUnion(lost) }
            suspend()
        }
        if !state.missing.isEmpty {
            state.missing = state.missing.filter { gamepad($0).controller == nil }
            if state.missing.isEmpty { state.disconnected = false }
        }
    }

    private func controls(_ dt:Double, now:Double, seat:Int) -> PBInput {
        var input = PBInput()
        let pad = gamepad(seat)
        let reading = pad.read(swap:state.trip.swap,zone:[0.08,0.14,0.23][state.trip.deadzone])
        let driving = state.mode == .driving
        let events = pad.edges.sample(reading,at:now,menu:!state.mode.live)
        let split = race?.isSplit == true
        let guest = seat == 1
        let display = guest ? state.secondary : state
        if reading.active && display?.wantsPad == false { display?.wantsPad = true }
        if state.mode == .tester && (seat == state.testingSeat || reading.active) &&
            (state.reading != reading || seat != state.testingSeat) {
            state.testingSeat = seat
            state.vibrating = pad.canVibrate
            state.reading = reading
            state.padName = pad.name
            state.padKind = pad.kind
        }
        if !driving {
            for key:PadKey in [.menu,.back,.accept,.north,.west,.map,.left,.right,.up,.down,.lb,.rb] where events.contains(key) {
                let swap = state.trip.swap
                if state.mode == .lobby { state.join(seat,key) }
                else {
                    if !split && !guest && state.mode != .tester { state.padKind = pad.kind; state.padName = pad.name }
                    state.input(key)
                }
                if state.trip.swap != swap { controllers.release() }
                break
            }
            if state.mode != .studio || guest { return input }
        } else {
            if guest && !split { return input }
            if events.contains(.menu) { suspend(); return input }
            if events.contains(.map) { handle(.toggleMap); return input }
            if events.contains(.lb) { race?.useItem(seat:seat) }
            if events.contains(.l3) && split {
                if guest { state.trip.secondGas.toggle() } else { state.trip.autoGas.toggle() }
                state.saveTrip(state.trip)
            }
            if !events.isDisjoint(with:[.rt,.lt,.north]) && !reading.keys.contains(.back) && !keys.contains(guest ? 125:1) {
                race?.requestBoost(seat:seat)
            }
            if events.contains(.r3) {
                if guest { secondCamera.orbit = 0; secondCamera.elevation = 0.286 }
                else { handle(.center) }
            }
            if events.contains(.up) {
                if guest { cycleSecondView() } else { handle(.changeView) }
            }
            if events.contains(.accept) && race?.hud.watching == true { handle(.takeover) }
        }
        let r = pad.edges.waiting ? PadReading() : reading
        let face = r.keys
        if r.right != .zero {
            let scale = Float(dt)*[1.8,2.8,4.05][state.trip.cameraSpeed]
            let dx = r.right.x*scale, dy = r.right.y*scale*(state.trip.invert ? 0.64 : -0.64)
            if guest { secondCamera.drag(dx:dx,dy:dy) } else { camera.drag(dx:dx,dy:dy) }
        }
        guard driving else { return input }
        if guest { secondLook = keys.contains(37) || face.contains(.west) }
        else { lookBack = keys.contains(7) || face.contains(.west) }
        func held(_ primary:UInt16,_ arrows:UInt16) -> Bool {
            (guest || !split) && keys.contains(arrows) || (!guest && keys.contains(primary))
        }
        let gas = held(13,126) || face.contains(.accept)
        let brake = held(1,125) || face.contains(.back)
        let fast = (guest ? keys.contains(47) : boost) || !face.isDisjoint(with:[.lt,.rt,.north])
        input.throttle = !brake && (gas || ((guest ? state.trip.secondGas : state.trip.autoGas) && race != nil) || (fast && race == nil)) ? 1:0
        input.brake = brake ? 1:0
        let right = held(2,124) || face.contains(.right)
        let left = held(0,123) || face.contains(.left)
        input.steer = right || left ? Double((right ? 1:0)-(left ? 1:0)) : Double(r.left.x)
        let jump = face.contains(.rb) || (race == nil && face.contains(.lb))
        input.jump = (keys.contains(guest ? 43:49) || jump) ? 1:0
        input.jumpPressed = (guest ? secondPressed : jumpPressed) || (jump && !(guest ? secondJump : padJump)) ? 1:0
        if guest { secondJump = jump; secondPressed = false }
        else { padJump = jump; jumpPressed = false }
        input.boost = fast && !brake ? 1:0
        return input
    }

    private func publishPositions(_ session:RaceSession) {
        state.racers = session.karts.map { SIMD2($0.position.x,$0.position.z) }
        state.order = session.standings
        state.secondary?.racers = state.racers
        state.secondary?.order = state.order
    }
    private func feedback(_ current: RaceHUD, prior: RaceHUD, seat:Int) {
        let speaker = seat == 0 ? audio : passengerAudio
        if current.pickups > prior.pickups { speaker?.event("pickup") }
        if current.uses > prior.uses, let item = prior.item ?? current.effect { speaker?.event(item.sound) }
        if current.blocks > prior.blocks { speaker?.event("block") }
        if current.hits > prior.hits {
            speaker?.event("bump")
            if state.trip.rumble { gamepad(seat).pulse(0.8,duration:0.19) }
        }
        if current.lap != prior.lap { speaker?.event("lap") }
        if current.place < prior.place && current.elapsed > 2 { speaker?.event("clean_pass") }
        if current.driftLevel > prior.driftLevel { speaker?.event("drift") }
        if current.finished && !prior.finished { speaker?.pause(); speaker?.event("finish") }
    }
    private func updateRace(_ session:RaceSession,_ dt:Double,_ input:PBInput,_ other:PBInput) -> PBPose {
        let prior = session.hud
        let before = session.secondHUD
        let climate = state.conditions.uniforms
        session.setWeather(damp:Double(climate.x),frost:Double(climate.y),grit:Double(climate.z))
        let current = session.step(dt,input,second:other)
        state.race = current
        state.speed = current.finished ? 0 : mph(current.kph)
        publishPositions(session)
        if prior.countdown != current.countdown {
            audio?.event(current.countdown == 0 ? "go":"tick")
            if state.trip.rumble && current.countdown == 0 {
                pad.pulse(0.4)
                if session.isSplit { gamepad(1).pulse(0.4) }
            }
        }
        feedback(current,prior:prior,seat:0)
        if let before, let guest = state.secondary, let next = session.secondHUD {
            guest.race = next
            guest.speed = next.finished ? 0 : mph(next.kph)
            feedback(next,prior:before,seat:1)
            let pose = session.karts[1].pose
            let fast = pose.boosting != 0
            secondPulse -= dt
            if state.trip.rumble && secondPulse <= 0 && ((fast && !guest.boosted) || pose.landing > 0.22) {
                gamepad(1).pulse(fast ? 0.52:0.34)
                secondPulse = 0.42
            }
            guest.charge = pose.charge
            guest.boosted = fast
        }
        if session.complete {
            neutral()
            audio?.event("finish")
            if scored,let t = [current.bestLap,session.secondHUD?.bestLap].compactMap({$0}).min(),t < (state.trip.best[state.course.code] ?? .infinity) {
                state.trip.best[state.course.code] = t
                state.saveTrip(state.trip)
                state.best = true
            }
            finishClock = 0.001
            state.victory = true
            state.screen(.finish)
        }
        return session.karts[0].pose
    }
    private func updateDrive(_ driver:Drive,_ dt:Double,_ inputs:PBInput) -> PBPose {
        driver.setWeather(state.conditions.uniforms)
        let prior = driver.explore.book
        let p = driver.step(dt,inputs)
        if prior.stamps != driver.explore.book.stamps {
            audio?.event("return")
            if state.trip.rumble { pad.pulse(0.57,duration:0.18) }
        } else if prior.bag < driver.explore.book.bag {
            audio?.event("pickup")
            if state.trip.rumble { pad.pulse(0.37) }
        }
        let current = SIMD2(p.x-10320,p.z-1800)
        let near = driver.explore.edgeDistance < 7
        if state.nearEdge != near { state.nearEdge = near }
        if driver.explore.relocation != lastRelocation {
            lastRelocation = driver.explore.relocation
            camera.yaw = Float(p.heading)
            camera.orbit = 0
            state.trail = [current]
            lastSample = current
        } else if simd_distance(current,lastSample) > 0.85 {
            lastSample = current
            state.trail.append(current)
            if state.trail.count > 4096 { state.trail.removeFirst(1024) }
        }
        let speed = mph(abs(p.speed)*3.6)
        if state.speed != speed { state.speed = speed }
        return p
    }
    func draw(in view:MTKView) {
        let now = CACurrentMediaTime()
        let dt = min(0.10,max(0,now-(lastTime ?? now)))
        lastTime = now
        if audio?.muted != state.trip.muted {
            audio?.muted = state.trip.muted
            passengerAudio?.muted = state.trip.muted
        }
        guard window?.isKeyWindow == true else { return }
        poll(now)
        let initial = state.mode
        let actions = controls(dt,now:now,seat:0)
        var second = PBInput()
        if initial == state.mode && (state.mode == .lobby || race?.isSplit == true || state.mode == .tester) {
            second = controls(dt,now:now,seat:1)
        }
        if initial == .tester && state.mode != .tester { updatePadNames() }
        let ending = state.mode == .finish && finishClock > 0 && finishClock < 3.25
        guard state.mode.live || ending, let renderer, let ground else { return }
        let pose: PBPose
        if let race {
            if ending {
                finishClock += dt
                if finishClock > 2.35 && state.victory { state.victory = false }
                pose = race.karts[0].pose
            }
            else { pose = updateRace(race,dt,actions,second) }
            if race.isSplit { secondCamera.update(dt,pose:race.karts[1].pose) }
        } else if let driver { pose = updateDrive(driver,dt,actions) }
        else { return }
        renderer.conditions = state.conditions
        renderer.studioCue = state.mode == .studio ? state.studioCue : nil
        renderer.finishTime = finishClock
        camera.update(dt,pose:pose)
        if state.mode == .driving {
            if state.race?.finished != true { audio?.update(pose:pose,throttle:actions.throttle,dt:dt) }
            if let race, race.isSplit, race.secondHUD?.finished != true {
                passengerAudio?.update(pose:race.karts[1].pose,throttle:second.throttle,dt:dt)
            }
        }
        let fast = pose.boosting != 0
        if state.trip.rumble && now > pulseTime && ((fast && !state.boosted) || pose.landing > 0.22) {
            pad.pulse(fast ? 0.52:0.34)
            pulseTime = now + 0.42
        }
        if state.boosted != fast { state.boosted = fast }
        if state.charge != pose.charge { state.charge = pose.charge }
        guard let descriptor = currentRenderPassDescriptor, let drawable = currentDrawable else { return }
        do {
            var view = camera
            if lookBack { view.orbit = .pi }
            if let race, race.hud.finished { view = .finishing(race,seat:0,extra:finishClock) }
            if let race, race.isSplit {
                var view2 = secondCamera
                if secondLook { view2.orbit = .pi }
                if race.secondHUD?.finished == true { view2 = .finishing(race,seat:1,extra:finishClock) }
                try renderer.split(race:race,cameras:[view,view2],ground:ground,target:drawable.texture,drawable:drawable)
            } else {
                try renderer.render(pose:pose,camera:view,ground:ground,descriptor:descriptor,drawable:drawable,race:race,explore:state.explore)
            }
        } catch {
            suspend()
            state.mode = .failed(error.localizedDescription)
        }
    }
}

// Feed native mutable controller snapshots through the same neutral gate,
// seat assignment, input translation, and disconnection logic as the window.
extension GameView {
    static func verifyPair() throws {
        let a = GCController.withExtendedGamepad(), b = GCController.withExtendedGamepad()
        guard let left = a.extendedGamepad, let right = b.extendedGamepad else {
            throw ParkContentError.invalid("Two extended gamepad profiles required")
        }
        let model = Dashboard(trip:Trip())
        model.saveTrip = { _ in }
        model.splitSetup = true
        model.screen(.lobby)
        let view = GameView(state:model)
        view.discover([a,b])
        var time = 0.0
        @discardableResult func read() -> (PBInput,PBInput) {
            time += 1.0/60
            return (view.controls(1/60,now:time,seat:0),view.controls(1/60,now:time,seat:1))
        }
        read()
        left.dpad.setValueForXAxis(1,yAxis:0)
        right.dpad.setValueForXAxis(-1,yAxis:0)
        read()
        guard model.pair == [1,5] else { throw ParkContentError.invalid("Driver selection crossed seats") }
        left.dpad.setValueForXAxis(0,yAxis:0)
        right.dpad.setValueForXAxis(0,yAxis:0)
        left.buttonA.setValue(1)
        right.buttonA.setValue(1)
        read()
        guard model.ready == [true,true] else { throw ParkContentError.invalid("Could not ready both controllers") }
        view.race = try RaceSession(code:"JOTR",driver:1,secondDriver:5)
        model.secondary = Dashboard(trip:Trip())
        model.screen(.driving)
        view.neutral()
        let gated = read()
        guard gated.0.throttle == 0, gated.1.throttle == 0 else { throw ParkContentError.invalid("Leaked held confirm") }
        left.buttonA.setValue(0); right.buttonA.setValue(0)
        read()
        left.leftThumbstick.setValueForXAxis(-0.92,yAxis:0)
        right.leftThumbstick.setValueForXAxis(0.75,yAxis:0)
        left.buttonA.setValue(1); right.buttonB.setValue(1)
        right.rightShoulder.setValue(1)
        view.discover([b,a])
        let live = read()
        guard live.0.throttle == 1,live.0.brake == 0,live.0.steer < -0.8,live.0.jump == 0,
              live.1.throttle == 0,live.1.brake == 1,live.1.steer > 0.6,live.1.jumpPressed == 1 else {
            throw ParkContentError.invalid("Two-pad steering, braking or drift failed")
        }
        view.discover([b])
        guard model.mode == .paused, model.missing == [0], view.gamepad(1).controller === b else {
            throw ParkContentError.invalid("P1 disconnect changed P2")
        }
        view.discover([b,a])
        guard model.missing.isEmpty, view.gamepad(0).controller === a else {
            throw ParkContentError.invalid("Reconnection did not restore the vacant seat")
        }
        view.resume()
        view.keys = [13,0,125,124,43]
        let shared = read()
        guard shared.0.throttle == 1, shared.0.steer == -1, shared.0.jump == 0,
              shared.1.brake == 1, shared.1.steer == 1, shared.1.jump == 1 else {
            throw ParkContentError.invalid("Shared keyboard crossed seats")
        }
        print("PASS • Two native profiles, simultaneous opposing inputs, disconnect, pause, rejoin and keyboard fallback.")
    }
}

extension GameView {
    /// Opt-in system test. Exercise the window, responder, live drawable,
    /// keyboard shortcuts and shared simulation without modifying a real trip.
    fileprivate func verifyWindow() async throws {
        func check(_ condition:Bool,_ message:String) throws {
            if !condition { throw ParkContentError.invalid("Window test • "+message+" • "+String(describing:state.mode)) }
        }
        func key(_ code:UInt16, hold:Bool = false) throws {
            guard let event = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:CACurrentMediaTime(),
                windowNumber:window?.windowNumber ?? 0,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:code)
            else { throw ParkContentError.invalid("Window test input") }
            keyDown(with:event)
            if !hold { keyUp(with:event) }
        }
        func waitFor(_ mode:Screen) async throws {
            for _ in 0..<160 {
                if state.mode == mode { return }
                if case .failed(let message) = state.mode { throw ParkContentError.invalid(message) }
                try await Task.sleep(for:.milliseconds(100))
            }
            try check(false,"Expected "+String(describing:mode))
        }
        try await Task.sleep(for:.milliseconds(390))
        try check(window?.isKeyWindow == true && window?.firstResponder === self,"Game input focus")
        try key(124); try key(36); try key(36)
        try check(state.mode == .lobby && state.splitSetup,"Split screen setup")
        try key(49); try key(36); try key(36)
        try await waitFor(.driving)
        try check(race?.isSplit == true && state.secondary?.race != nil,"Two live seats")
        try key(13,hold:true); try key(126,hold:true)
        try await Task.sleep(for:.seconds(4.3))
        try check(state.speed > 0 && (state.secondary?.speed ?? 0) > 0,"Both players accelerating")
        try key(53)
        try check(state.mode == .paused,"Pause")
        let when = race?.raceTime
        window?.setContentSize(.init(width:925,height:600))
        try await Task.sleep(for:.milliseconds(350))
        try check(when == race?.raceTime,"Pause stopped both clocks")
        try key(36); try key(45); try key(3)
        try await Task.sleep(for:.milliseconds(530))
        try key(46); try check(state.mode == .map,"Race map")
        try key(46); try key(53); try key(11)
        try check(state.mode == .desk,"Leave race")
        try key(14); try key(125); try key(125); try key(36)
        try await waitFor(.driving)
        try check(state.explore?.isWalk == true,"Ranger trail")
        try key(46); try key(14)
        try await Task.sleep(for:.milliseconds(270))
        try check(state.explore?.menuTab == 1 && state.mode == .map,"Journal")
        try key(53); try key(53); try key(11); try key(6)
        try await waitFor(.studio)
        try key(49)
        try await Task.sleep(for:.milliseconds(620))
        try check(state.studioCue == 0 && (driver?.pose.ticks ?? 0) > 5,"Studio gesture")
        print("PASS • live Metal window, two keyboard players, pause, resize, weather, map, journal and studio.")
    }
}
