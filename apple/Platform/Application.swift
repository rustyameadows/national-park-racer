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
        let state = Dashboard()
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
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func windowDidResignKey(_ note:Notification) { game?.suspend() }
    func applicationWillResignActive(_ notification:Notification) { game?.suspend() }
    func windowDidBecomeKey(_ note: Notification) { game?.window?.makeFirstResponder(game) }
}

private final class TransparentOverlay: NSHostingView<Overlay> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        if rootView.state.mode == .driving { return nil }
        if rootView.state.mode == .studio && (point.y < bounds.height-111 || point.x < bounds.width-226) { return nil }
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
    private var keys = Set<UInt16>()
    private var boost = false
    private var jumpPressed = false
    private var lastTime: CFTimeInterval?
    private var lastSample = SIMD2<Double>.zero
    private var race: RaceSession?
    private var sessionKind: GameAction = .explore
    private var ground: SkullRockGround?
    private var pad = GamePad()
    private var lookBack = false
    private var padJump = false
    private var scored = false
    private var pulseTime = 0.0
    private var pollTime = 0.0
    private var loaded: (id:Int,code:String?,rivals:Bool)?
    private var loadedMap: CGImage?

    init(state: Dashboard) {
        self.state = state
        super.init(frame:NSRect(x:0,y:0,width:1180,height:736),device:MTLCreateSystemDefaultDevice())
        isPaused = true
        preferredFramesPerSecond = 60
        colorPixelFormat = Renderer.format
        depthStencilPixelFormat = .invalid
        autoResizeDrawable = false
        framebufferOnly = true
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
        let scale = min(window?.backingScaleFactor ?? 1,width/bounds.width,width*0.67/bounds.height)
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
        let rivals = isRace && trip.format != 2
        sessionKind = kind
        state.loading = isRace ? state.course.title : (kind == .studio ? state.name:"Skull Rock")
        state.screen(.loading)
        state.stack.removeAll()
        state.race = nil
        state.circuit.removeAll()
        race = nil
        driver = nil
        Task {
            do {
                if loaded?.id != trip.driver || loaded?.code != code || loaded?.rivals != rivals {
                    renderer = nil
                    loaded = nil
                    ground = nil
                    loadedMap = nil
                    let assets = try await Task.detached(priority:.userInitiated) {
                        try DriveAssets.load(driver:trip.driver,course:code,rivals:rivals)
                    }.value
                    renderer = try Renderer(device:device,assets:assets)
                    ground = assets.ground
                    loadedMap = assets.map
                    loaded = (trip.driver,code,rivals)
                }
                if let code {
                    let mode: RaceMode = [.race,.watch,.timeTrial][trip.format]
                    let session = try RaceSession(code:code,driver:trip.driver,mode:mode,difficulty:trip.level,backRow:trip.lastRow,
                                                  rules:trip.format == 2 ? .boosts : RaceRules(rawValue:trip.rules) ?? .full)
                    race = session
                    state.circuit = stride(from:0,to:session.route.points.count,by:4).map {
                        let p = session.route.points[$0]
                        return SIMD2(p.x,p.z)
                    }
                } else if let ground {
                    driver = try Drive(ground:ground)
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
        pad.edges.release()
        lastTime = nil
        driver?.release()
        race?.release()
        audio?.pause()
    }
    func suspend() {
        if state.mode == .driving { state.screen(.paused) }
        neutral()
    }
    private func resume() {
        neutral()
        state.disconnected = false
        state.stack.removeAll()
        state.screen(.driving)
        resize()
    }
    private func reset() {
        neutral()
        state.disconnected = false
        state.stack.removeAll()
        state.speed = 0
        state.charge = 0
        state.best = false
        state.boosted = false
        state.nearEdge = false
        state.hideHUD = false
        state.cameraIndex = 0
        state.screen(.driving)
        if let race {
            race.reset()
            scored = !race.hud.watching
            state.race = race.hud
            publishPositions(race)
            camera = Chase.racing(race.karts[0])
            audio?.event("tick")
        } else if let driver, driver.reset() {
            camera = Chase()
            camera.keepOrbit = true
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
        case .launchRace,.explore,.studio: load(action)
        case .desk:
            let fromStudio = state.mode == .studio
            let wasExplore = race == nil && driver != nil
            neutral()
            race = nil; driver = nil
            state.race = nil
            state.stack.removeAll()
            state.screen(.desk,fromStudio ? 2 : (wasExplore ? 1:0))
            if fromStudio { state.open(.drivers,state.trip.driver) }
        case .replay:
            if state.trip.format == 1 && race?.mode != .watch && race != nil { load(.launchRace) }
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
        case .pulse: pad.pulse(0.6)
        case .quit: NSApp.terminate(nil)
        }
    }
    override func keyDown(with event:NSEvent) {
        guard !event.modifierFlags.contains(.command), state.mode != .loading else { return }
        state.wantsPad = false
        let k = event.keyCode
        if state.mode != .driving {
            if event.isARepeat && ![123,124,125,126].contains(k) { return }
            switch k {
            case 53,51: state.input(state.mode == .tester ? .menu:.back)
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
            case 11: if state.mode == .paused || state.mode == .finish { handle(.desk) }
            case 6:
                if state.mode == .drivers { state.input(.north) }
                else if state.mode == .desk { load(.studio) }
                else if state.mode == .studio { handle(.desk) }
            case 4: if state.mode == .studio { state.hideHUD.toggle() }
            case 15: if state.mode == .studio { handle(.center) }
            case 14: if state.mode == .desk { load(.explore) }
            case 8:
                if state.mode == .desk { state.open(.setup,1) }
                if state.mode == .setup { state.open(.courses,state.trip.course) }
            case 122: if state.mode == .desk { state.open(.controls) }
            case 120: if state.mode == .paused || state.mode == .finish { handle(.replay) }
            default: break
            }
            return
        }
        guard !event.isARepeat else { return }
        switch k {
        case 53,35: suspend()
        case 36,76: if race?.hud.watching == true { handle(.takeover) } else { suspend() }
        case 14: race?.useItem()
        case 46: handle(.toggleMap)
        case 15: handle(.center)
        case 6: handle(.changeView)
        case 120: reset()
        case 4: state.hideHUD.toggle()
        case 3,40: state.trip.muted.toggle(); state.trip.save()
        case 17: if race != nil { state.trip.autoGas.toggle(); state.trip.save() }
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
    private func controls(_ dt: Double, now:Double) -> PBInput {
        var input = PBInput()
        if now >= pollTime || pad.controller != nil {
            pollTime = now + 0.33
            let old = state.padName
            if pad.discover() && state.mode == .driving {
                state.disconnected = true
                suspend()
            }
            if old != pad.name {
                state.padKind = pad.kind
                state.padName = pad.name
                state.vibrating = pad.canVibrate
                state.wantsPad = pad.name != nil
            }
        }
        let reading = pad.read(swap:state.trip.swap,zone:[0.08,0.14,0.23][state.trip.deadzone])
        let driving = state.mode == .driving
        let events = pad.edges.sample(reading,at:now,menu:!state.mode.live)
        if reading.active && !state.wantsPad { state.wantsPad = true }
        if state.mode == .tester && state.reading != reading { state.reading = reading }
        if !driving {
            for key:PadKey in [.menu,.back,.accept,.north,.map,.left,.right,.up,.down,.lb,.rb] where events.contains(key) {
                let swap = state.trip.swap
                state.input(key)
                if state.trip.swap != swap { pad.edges.release() }
                break
            }
            if state.mode != .studio { return input }
        } else {
            if events.contains(.menu) { suspend(); return input }
            if events.contains(.map) { handle(.toggleMap); return input }
            if events.contains(.lb) { race?.useItem() }
            if !events.isDisjoint(with:[.rt,.lt,.north]) && !reading.keys.contains(.back) && !keys.contains(1) {
                race?.requestBoost()
            }
            if events.contains(.r3) { handle(.center) }
            if events.contains(.up) { handle(.changeView) }
            if events.contains(.accept) && race?.hud.watching == true { handle(.takeover) }
        }
        let r = pad.edges.waiting ? PadReading() : reading
        let face = r.keys
        let scale = Float(dt)*[1.8,2.8,4.05][state.trip.cameraSpeed]
        if r.right != .zero {
            camera.drag(dx:r.right.x*scale,dy:r.right.y*scale*(state.trip.invert ? 0.64 : -0.64))
        }
        guard driving else { return input }
        lookBack = keys.contains(7) || face.contains(.west)
        let gas = keys.contains(13) || keys.contains(126) || face.contains(.accept)
        let brake = keys.contains(1) || keys.contains(125) || face.contains(.back)
        let fast = boost || !face.isDisjoint(with:[.lt,.rt,.north])
        input.throttle = !brake && (gas || (state.trip.autoGas && race != nil) || (fast && race == nil)) ? 1:0
        input.brake = brake ? 1:0
        let right = keys.contains(2) || keys.contains(124) || face.contains(.right)
        let left = keys.contains(0) || keys.contains(123) || face.contains(.left)
        input.steer = right || left ? Double((right ? 1:0)-(left ? 1:0)) : Double(r.left.x)
        let jump = face.contains(.rb) || (race == nil && face.contains(.lb))
        input.jump = (keys.contains(49) || jump) ? 1:0
        input.jumpPressed = jumpPressed || (jump && !padJump) ? 1:0
        padJump = jump
        jumpPressed = false
        input.boost = fast && !brake ? 1:0
        return input
    }

    private func publishPositions(_ session:RaceSession) {
        state.racers = session.karts.map { SIMD2($0.position.x,$0.position.z) }
        state.order = session.standings
    }
    private func updateRace(_ session:RaceSession,_ dt:Double,_ input:PBInput) -> PBPose {
        let prior = session.hud
        let current = session.step(dt,input)
        state.race = current
        state.speed = Int(current.kph.rounded())
        publishPositions(session)
        if prior.countdown != current.countdown {
            audio?.event(current.countdown == 0 ? "go":"tick")
            if state.trip.rumble && current.countdown == 0 { pad.pulse(0.4) }
        }
        if current.pickups > prior.pickups { audio?.event("pickup") }
        if current.uses > prior.uses, let item = prior.item ?? current.effect { audio?.event(item.sound) }
        if current.hits > prior.hits {
            audio?.event("bump")
            if state.trip.rumble { pad.pulse(0.8,duration:0.19) }
        }
        if current.lap != prior.lap { audio?.event("lap") }
        if current.place < prior.place && current.elapsed > 2 { audio?.event("clean_pass") }
        if current.driftLevel > prior.driftLevel { audio?.event("drift") }
        if current.finished {
            neutral()
            audio?.event("finish")
            if scored,let t = current.bestLap,t < (state.trip.best[state.course.code] ?? .infinity) {
                state.trip.best[state.course.code] = t
                state.trip.save()
                state.best = true
            }
            state.screen(.finish)
        }
        return session.karts[0].pose
    }
    private func updateDrive(_ driver:Drive,_ dt:Double,_ inputs:PBInput) -> PBPose {
        let p = driver.step(dt,inputs)
        let current = SIMD2(p.x-10320,p.z-1800)
        let near = simd_length(current)>LocalWorld.radius-7
        if state.nearEdge != near { state.nearEdge = near }
        if simd_distance(current,lastSample) > 0.85 {
            lastSample = current
            state.trail.append(current)
            if state.trail.count > 4096 { state.trail.removeFirst(1024) }
        }
        let speed = Int((abs(p.speed)*3.6).rounded())
        if state.speed != speed { state.speed = speed }
        return p
    }
    func draw(in view:MTKView) {
        let now = CACurrentMediaTime()
        let dt = min(0.10,max(0,now-(lastTime ?? now)))
        lastTime = now
        if audio?.muted != state.trip.muted { audio?.muted = state.trip.muted }
        guard window?.isKeyWindow == true else { return }
        let actions = controls(dt,now:now)
        guard state.mode.live, let renderer, let ground else { return }
        let pose: PBPose
        if let race { pose = updateRace(race,dt,actions) }
        else if let driver { pose = updateDrive(driver,dt,actions) }
        else { return }
        camera.update(dt,pose:pose)
        if state.mode == .driving { audio?.update(pose:pose,throttle:actions.throttle,dt:dt) }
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
            try renderer.render(pose:pose,camera:view,ground:ground,descriptor:descriptor,drawable:drawable,race:race)
        } catch {
            suspend()
            state.mode = .failed(error.localizedDescription)
        }
    }
}
