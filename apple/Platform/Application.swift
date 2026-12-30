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
        window.acceptsMouseMovedEvents = false
        window.title = "PARKBOUND"
        window.contentMinSize = NSSize(width:720,height:460)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.backgroundColor = NSColor(Sunset.plum)
        window.appearance = NSAppearance(named:.darkAqua)
        DeskArt.register()
        let pacing = CommandLine.arguments.contains("--pacing-smoke")
        let smoke = pacing || CommandLine.arguments.contains("--window-smoke")
        let forceUHD = smoke && CommandLine.arguments.contains("--4k")
        if forceUHD {
            window.setContentSize(NSSize(width:1184,height:666))
        }
        let state = smoke ? Dashboard(trip:Trip()) : Dashboard()
        if smoke {
            state.saveTrip = { _ in }
            state.trip.muted = true
            state.trip.rumble = false
            if forceUHD { state.trip.rendering = .native4K }
        }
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
                do {
                    if pacing { try await view.verifyPacing() }
                    else { try await view.verifyWindow() }
                    NSApp.terminate(nil)
                }
                catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
            }
        }
    }

    func applicationWillTerminate(_ notification:Notification) { game?.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func windowDidResignKey(_ note:Notification) { game?.suspend() }
    func applicationWillResignActive(_ notification:Notification) { game?.suspend() }
    func windowDidBecomeKey(_ note: Notification) { game?.window?.makeFirstResponder(game) }
    func windowDidChangeScreen(_ note: Notification) { game?.resize() }
    func windowDidEnterFullScreen(_ note: Notification) { game?.resize() }
    func windowDidExitFullScreen(_ note: Notification) { game?.resize() }
}

private final class TransparentOverlay: NSHostingView<Overlay> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        if rootView.state.mode == .driving { return nil }
        // Keep SwiftUI's primary clicks. The desk's wheel and secondary
        // button shortcuts belong to the same responder as the key bindings.
        if let type = NSApp.currentEvent?.type {
            switch rootView.state.mode {
            case .desk, .destinations, .courses:
                if type == .rightMouseDown || type == .scrollWheel { return nil }
            case .guide, .controls:
                if type == .rightMouseDown { return nil }
            default: break
            }
        }
        if rootView.state.mode == .studio && (point.y < bounds.height-147 || point.x < bounds.width-468) { return nil }
        return super.hitTest(point)
    }
    override var acceptsFirstResponder: Bool { false }
}

@MainActor
final class GameView: MTKView, MTKViewDelegate, @preconcurrency CAMetalDisplayLinkDelegate {
    private let state: Dashboard
    private var driver: Drive?
    private var renderer: Renderer?
    private var camera = Chase()
    private var audio: DriveAudio?
    private var grandview: GrandviewMusic?
    private var passengerAudio: DriveAudio?
    private var keys = Set<UInt16>()
    private var boost = false
    private var wheelTravel = 0.0
    private var wheelCourse = false
    private var mixes = [KartControls(),KartControls()]
    private var menuTriggers = [Set<PadKey>(),Set<PadKey>()]
    private var visit: VisitCamera?
    private var orbits = [Lookout(),Lookout()]
    private var orbitWeight = [0.0,0.0]
    private var upHeld = 0.0, downHeld = 0.0
    private var messageUntil = 0.0
    private var pauseMap = false, restoreMouse = false
    private var roadParent: Outings.Panel?
    private var replayYaw = 0.0, replayPitch = 0.22, replayDistance = 6.5
    private var fixedShot: Overlook?
    private var wantPostcard = false
    private var studio = StudioRig()
    private var photoDirectory = Postcard.folder
    private var lastPhoto: URL?
    private var lastTime: CFTimeInterval?
    private var lastSample = SIMD2<Double>.zero
    private var race: RaceSession?
    private var sessionKind: GameAction = .explore
    private var ground: SkullRockGround?
    private let controllers = ControllerPair()
    private var pad: GamePad { gamepad(0) }
    private var secondCamera = Chase()
    private var secondLook = false
    private var secondPulse = 0.0
    private var finishClock = 0.0
    private var lastRelocation = 0
    private var radioSerial = 0
    private func gamepad(_ seat:Int) -> GamePad {
        controllers.pads[(race?.isSplit == true || state.mode == .lobby) ? state.padIndex(seat) : seat]
    }
    private var keyboardSeat: Int? {
        race?.isSplit == true || state.mode == .lobby ? state.keyboardSeat : 0
    }
    private var sharingKeyboard: Bool {
        (race?.isSplit == true || state.mode == .lobby) && state.usesArrows(1)
    }
    private var lookBack = false
    private var scored = false
    private var pulseTime = 0.0
    private var pollTime = 0.0
    private var loaded: (id:Int,code:String?,rivals:Bool,partner:Int?,site:String,highDetail:Bool)?
    private var loadedMap: CGImage?
    private var presentationRun: Int?
    private var measuredTextures=Set<String>()
    private var gpuTimes=[Double]()
    private var missedCommands=0
    private var presentationTimes = [(time:CFTimeInterval,simulation:Double,requested:Double,acquired:Double,terrain:Int)]()
    private var started=false
    private var displayLink:CAMetalDisplayLink?
    private var cadence=DisplayCadence(pixels:0,maximumRefresh:60)
    private var cadenceSize=CGSize.zero
    private var cadenceRefresh=0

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
        outings.act = { [weak self] in self?.showActivity($0) }
        outings.trips.onAction = { [weak self] in self?.roadChoice($0) }
        state.command = { [weak self] in self?.handle($0) }
        state.mouse = { [weak self] in self?.window?.makeFirstResponder(self) }
        state.cue = { [weak self] in self?.audio?.event($0) }
        audio = DriveAudio()
        audio?.muted = state.trip.muted
        guard device != nil else { state.mode = .failed("This Mac needs a Metal-capable GPU."); return }
        started=true
        resize()
    }
    func stop() {
        started=false
        displayLink?.invalidate()
        displayLink=nil
        isPaused=true
        suspend()
    }
    private func setCadence(_ hz:Int) {
        let rate=Float(hz)
        displayLink?.preferredFrameRateRange=CAFrameRateRange(minimum:rate,maximum:rate,preferred:rate)
        if benchmark4K { print("Metal display • \(hz) Hz • \(Int(cadenceSize.width)) × \(Int(cadenceSize.height))") }
    }
    private func configureDisplay(_ size:CGSize) {
        guard started else { return }
        // Leave the lower resolution modes on the MTKView clock. A native
        // surface has a much larger range of costs depending on the display.
        guard state.trip.rendering == .native4K, let surface=layer as? CAMetalLayer,
              !(testing && CommandLine.arguments.contains("--view-clock")) else {
            displayLink?.invalidate()
            displayLink=nil
            if isPaused { isPaused=false }
            return
        }
        let refresh=window?.screen?.maximumFramesPerSecond ?? 60
        let reset=displayLink==nil || cadenceSize != size || cadenceRefresh != refresh
        if !isPaused { isPaused=true }
        // MTKView can defer its backing-layer resize until currentDrawable
        // is requested. CAMetalDisplayLink obtains its own drawable instead.
        if surface.drawableSize != size { surface.drawableSize=size }
        if reset {
            cadenceSize=size
            cadenceRefresh=refresh
            cadence=DisplayCadence(pixels:Int(size.width*size.height),maximumRefresh:refresh)
        }
        if displayLink==nil {
            let link=CAMetalDisplayLink(metalLayer:surface)
            link.delegate=self
            link.preferredFrameLatency=1
            displayLink=link
            setCadence(cadence.rate)
            link.add(to:.main,forMode:.common)
        } else if reset { setCadence(cadence.rate) }
    }
    // A presentation benchmark can exercise a UHD drawable even on a smaller
    // panel. Normal gameplay always uses the actual backing pixel dimensions.
    private let testing = CommandLine.arguments.contains("--pacing-smoke") || CommandLine.arguments.contains("--window-smoke")
    private var benchmark4K: Bool { testing && CommandLine.arguments.contains("--4k") }
    fileprivate func resize() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let pixels = benchmark4K ? CGSize(width:3840,height:2160) : convertToBacking(bounds).size
        if state.backingPixels != pixels { state.backingPixels = pixels }
        // Avoid allocating a full set of history buffers on each drag event.
        if inLiveResize && state.trip.rendering == .native4K { return }
        let size = state.trip.rendering.drawable(backing:pixels,racing:race != nil,split:race?.isSplit == true)
        if drawableSize != size { drawableSize = size }
        configureDisplay(size)
    }
    override func viewDidEndLiveResize() { super.viewDidEndLiveResize(); resize() }
    override func layout() { super.layout(); resize() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); resize() }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }

    private func load(_ kind: GameAction) {
        resetPanels()
        guard let device else { state.mode = .failed("Metal is unavailable."); return }
        neutral()
        let trip = state.trip
        let isRace = kind == .launchRace
        let code = isRace ? state.course.code : nil
        grandview = code == "GRCA" ? GrandviewMusic() : nil
        let partner = state.splitSetup && isRace ? trip.secondDriver : nil
        let rivals = isRace && (partner != nil || trip.format != 2)
        let highDetail = isRace && trip.rendering == .high
        let site = kind == .explore ? state.exploreCode : "SKUL"
        sessionKind = kind
        state.passage=nil
        state.beginOpening(kind)
        state.stack.removeAll()
        state.race = nil
        state.secondary = nil
        state.explore = nil
        visit = nil
        state.missing = []
        state.circuit.removeAll()
        race = nil
        driver = nil
        Task {
            do {
                if loaded?.id != trip.driver || loaded?.code != code || loaded?.rivals != rivals || loaded?.partner != partner || loaded?.site != site || loaded?.highDetail != highDetail {
                    renderer = nil
                    loaded = nil
                    ground = nil
                    loadedMap = nil
                    let assets = try await Task.detached(priority:.userInitiated) {
                        try DriveAssets.load(driver:trip.driver,course:code,rivals:rivals,exploreCode:site,secondDriver:partner)
                    }.value
                    renderer = try Renderer(device:device,assets:assets,secondDriver:partner,highDetail:highDetail)
                    ground = assets.ground
                    loadedMap = assets.map
                    loaded = (trip.driver,code,rivals,partner,site,highDetail)
                }
                renderer?.studio = kind == .studio
                if let code {
                    let mode: RaceMode = partner == nil ? [.race,.watch,.timeTrial][trip.format] : .race
                    let session = try RaceSession(code:code,driver:trip.driver,mode:mode,difficulty:trip.level,backRow:trip.lastRow,
                                                  rules: !rivals ? .boosts : RaceRules(rawValue:trip.rules) ?? .full,secondDriver:partner)
                    race = session
                    state.passage=renderer?.ridge?.sailing
                    try await renderer?.startStage(session)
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
                    state.circuit = session.route.mapTrace
                } else if let ground {
                    let arrival = ground.district != nil ? state.selectedRegionStop:nil
                    if ground.district != nil && ground.ridge == nil {
                        guard let arrival, let territory=renderer?.territory else {
                            throw ParkContentError.invalid("Missing start or terrain for "+site)
                        }
                        try await territory.start(at:arrival.point)
                    }
                    driver = try Drive(ground:ground,defaults:testing ? nil:.standard,arrival:arrival)
                    state.explore = kind == .explore ? driver?.explore : nil
                    state.image = loadedMap
                    if let s=state.explore,ground.ridge != nil {
                        guard let atlas=state.parkAtlas else { throw ParkContentError.invalid("Missing regional atlas") }
                        s.installAtlas(atlas)
                    } else if let s=state.explore,let territory=renderer?.territory {
                        guard let atlas=state.parkAtlas else { throw ParkContentError.invalid("Missing destination atlas") }
                        territory.attach(s,atlas:atlas)
                        let point=state.selectedRegionStop?.point ?? ground.toRegion(s.start)
                        if arrival == nil { try await territory.start(at:point) }
                    }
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
    private func neutral(atRim: Bool = false) {
        captureMouse(false)
        keys.removeAll()
        boost = false
        rearm()
        lookBack = false
        secondLook = false
        lastTime = nil
        race?.release()
        if !atRim { grandview?.pause() }
        audio?.pause(keepAir:atRim)
        passengerAudio?.pause()
    }
    func suspend() {
        if outings.replay.active { driver?.cancelReplay(); outings.replay = .init(); fixedShot = nil }
        if state.mode == .driving {
            state.race = race?.hud
            state.pauseSeat = 0
            state.screen(.paused)
        }
        neutral()
    }
    private func resume() {
        neutral()
        state.missing = []
        state.disconnected = false
        state.stack.removeAll()
        if pauseMap && state.mode == .paused { pauseMap = false; state.screen(.map); return }
        if state.mode == .map { state.explore?.endPreview() }
        state.screen(.driving)
        if restoreMouse { restoreMouse = false; captureMouse(true) }
        if let session=state.explore, visit?.flight == nil {
            renderer?.territory?.follow(session.position,flight:false)
        }
        visit?.sync()
        resize()
    }
    private func reset(watching: Bool? = nil) {
        neutral()
        grandview?.reset()
        state.missing = []
        state.disconnected = false
        state.stack.removeAll()
        state.cameraInfo = nil
        state.message = ""
        pauseMap = false
        restoreMouse = false
        wantPostcard = false
        visit = nil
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
            race.reset(watching:watching)
            for seat in 0..<2 {
                orbits[seat].reset(heading:0,kart:true)
                orbitWeight[seat] = 0
                mixes[seat].armGrid()
            }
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
        } else if let driver {
            let s = driver.explore
            s.walking = sessionKind == .explore && (state.visitMode == 1 || (state.visitMode == 2 && state.selectedRegionStop == nil))
            guard driver.reset() else { state.mode = .failed("Could not place this driver."); return }
            if sessionKind == .explore {
                s.dismissMap = { [weak self] in self?.resume() }
                if let stop=state.selectedRegionStop {
                    if !s.visitStop(stop.i,guided:state.visitMode == 2) {
                        state.mode = .failed("Could not reach "+stop.name+". "+s.mapError)
                        return
                    }
                } else if state.visitMode == 2 { s.beginTour() }
                else if !s.startAt(state.arrivalIndex) { s.signal("Starting at the loop entrance") }
                renderer?.territory?.follow(s.position,flight:false)
                visit = VisitCamera(driver,state:state)
            }
            camera = Chase()
            camera.keepOrbit = true
            lastRelocation = driver.explore.relocation
            radioSerial = s.radioSerial
            camera.yaw = Float(driver.pose.heading)
            if state.exploreCode != "SKUL" { camera.orbit = 0 }
            lastSample = SIMD2(driver.pose.x-10320,driver.pose.z-1800)
            state.trail = [lastSample]
            if sessionKind == .studio {
                state.mode = .studio
                studio.frame(studio.detail,driver:state.trip.driver)
            } else if state.startOnMap {
                state.startOnMap = false
                openMap()
            }
        }
    }
    private func handle(_ action: GameAction) {
        window?.makeFirstResponder(self)
        switch action {
        case .layout(let layout):
            guard state.mode == .tester else { return }
            let pad = gamepad(state.testingSeat)
            pad.choose(layout.layout,match:layout.match)
            pad.edges.release()
            updatePadNames()
            state.reading = pad.read(swap:false,zone:0.14)
        case .switchInputs:
            controllers.assign(reversed:state.reversed)
            controllers.release()
            updatePadNames()
        case .launchRace,.explore,.studio: load(action)
        case .desk:
            resetPanels()
            let fromStudio = state.mode == .studio
            state.cameraInfo = nil
            visit = nil
            state.message = ""
            pauseMap = false
            let wasExplore = race == nil && driver != nil
            neutral()
            race = nil; driver = nil
            grandview = nil
            audio?.pan = 0
            passengerAudio = nil
            state.race = nil
            state.stack.removeAll()
            state.secondary = nil
            state.explore = nil
            state.missing = []
            controllers.assign(reversed:false)
            state.screen(.desk,wasExplore ? 1:0)
            updatePadNames()
            if fromStudio { state.studioCue = nil; studio = StudioRig() }
        case .replay:
            if state.mode == .finish { replay(watching:false) } else { reset() }
        case .resume: resume()
        case .toggleMap: openMap()
        case .center: center()
        case .changeView:
            if let visit { visit.changeView(); return }
            if state.mode == .studio { studio.nextAngle(driver:state.trip.driver); return }
            state.cameraIndex = 1-state.cameraIndex
            camera.distance = state.cameraIndex == 1 ? 5.5:7.1
            camera.elevation = state.cameraIndex == 1 ? 0.16:0.286
        case .takeover:
            race?.takeOver()
            if let race { state.race = race.hud }
        case .pulse: gamepad(state.mode == .tester ? state.testingSeat:0).pulse(0.6)
        case .quit: NSApp.terminate(nil)
        }
    }
    private func replay(watching: Bool) {
        guard let race else { return }
        if race.isSplit { reset(); return }
        if race.mode == .timeTrial {
            if watching { state.trip.format = 1; load(.launchRace) } else { reset() }
            return
        }
        state.trip.format = watching ? 1:0
        // Reuse the field and rules, including an I/X change on the results.
        reset(watching:watching)
    }
    private func tell(_ line:String) {
        state.message = line
        messageUntil = CACurrentMediaTime()+2.75
    }
    private func captureMouse(_ enable:Bool) {
        guard enable != state.mouseLook else { return }
        if enable {
            guard window?.isKeyWindow == true, CGAssociateMouseAndMouseCursorPosition(0) == .success else {
                tell("Mouse look unavailable   ·   Drag to look around"); return
            }
            NSCursor.hide()
            window?.acceptsMouseMovedEvents = true
        } else {
            CGAssociateMouseAndMouseCursorPosition(1)
            NSCursor.unhide()
            window?.acceptsMouseMovedEvents = false
        }
        state.mouseLook = enable
    }
    private func night() {
        state.trip.time = state.trip.time == 2 ? 0:2
        state.saveTrip(state.trip)
    }
    private func weather() {
        state.trip.weather = (state.trip.weather+1)%4
        state.saveTrip(state.trip)
        if state.mode.live { tell(state.conditions.title) }
    }
    private func openMap(journal:Bool = false) {
        // Reopening the map from its pause menu returns to the same view
        // and consumes the pending return before the next driving pause.
        if state.mode == .map || (state.mode == .paused && pauseMap) { resume(); return }
        if journal, state.explore?.ground.ridge != nil { state.outings.act(.cases); return }
        if let s = state.explore {
            visit?.returnFromFlight()
            if !journal && s.atlas != nil { s.openAtlas() }
            else {
                s.openMap(journal:journal && s.isWalk)
                if journal && !s.isWalk { if s.atlasOpen { s.browseSites() } else { s.mapKey(.right) } }
            }
            state.position = s.position
            state.heading = driver?.pose.heading ?? 0
        }
        restoreMouse = state.mouseLook
        neutral()
        state.screen(.map)
    }
    private func changeFlight() {
        guard let visit else { return }
        rearm()
        visit.launch()
        audio?.pause()
    }
    private func rearm() {
        for i in 0...1 {
            mixes[i].release(snapshot(i))
            let pad = gamepad(i)
            let buttons = pad.read(swap:false,zone:0).keys
            pad.compact.cancel(holding:buttons)
            _ = pad.takeTaps(buttons)
            if state.mode == .driving {
                pad.edges.blockCurrent(buttons)
            } else if state.mode == .paused {
                // Block a held pedal or steering input, without requiring
                // both players to let go of every control to use pause.
                pad.edges.blockCurrent(pad.read(swap:false,zone:0.15).menuKeys)
            } else { pad.edges.release() }
        }
        upHeld = 0
        downHeld = 0
        driver?.release()
    }
    private func sight(_ dx:Double, _ dy:Double, _ zoom:Double = 0, seat:Int = 0) {
        if let visit { visit.look(dx,dy,zoom) }
        else if race != nil && (abs(dx)+abs(dy)>0.000001) {
            orbits[seat].input(dx,dy)
            race?.touring = false
        }
    }
    private func center(_ seat:Int = 0) {
        mixes[seat].resetLook()
        if let visit { visit.recenter() }
        else { orbits[seat].reset(heading:0,kart:true,snap:false) }
    }
    private func numbered(_ k:UInt16) -> Int? {
        [UInt16(18),19,20,21,23,22,26,28,25].firstIndex(of:k)
    }
    private func mapAction(_ k:UInt16) {
        if state.mapParkIndex != nil {
            switch k {
            case 13,126: state.browseParks(.up)
            case 1,125: state.browseParks(.down)
            case 0,12,123: state.browseParks(.left)
            case 2,14,124: state.browseParks(.right)
            case 36,49,76: state.browseParks(.accept)
            case 4,11,46,51,53: state.browseParks(.back)
            default: break
            }
            return
        }
        if k == 4, state.explore != nil { state.showParks(); return }
        if let s = state.explore, s.atlasOpen {
            switch k {
            case 46,53,11: resume()
            case 51: handle(.desk)
            case 0: s.atlasPan([-1,0])
            case 2: s.atlasPan([1,0])
            case 13: s.atlasPan([0,-1])
            case 1: s.atlasPan([0,1])
            case 126,12: s.mapKey(.up)
            case 125,14: s.mapKey(.down)
            case 123: s.mapKey(.left)
            case 124: s.mapKey(.right)
            case 8,17: s.showTrailGuide()
            case 37: s.browseSites()
            case 35,7: s.mapKey(.west)
            case 15: s.findMe()
            case 115: s.resetMap()
            case 24,69: s.mapZoom(log(1.7)/log(1.55))
            case 27,78: s.mapZoom(log(0.6)/log(1.55))
            case 32: if s.undo() { resume() }
            case 5,48: s.mapKey(.north)
            case 36,76,49: s.mapKey(.accept)
            default: break
            }
            return
        }
        if k == 35 {
            pauseMap = true
            state.screen(.paused)
            neutral()
            return
        }
        guard let s = state.explore else {
            if [46,53,11].contains(k) { resume() }
            return
        }
        if let n = numbered(k) {
            if n<5 && !s.journalOpen && s.lookout(n) { resume() }
            if n>=5 && s.journalOpen { _ = s.selectHint(n-5) }
            return
        }
        switch k {
        case 46,53,11: if !s.closeJournal() { resume() }
        case 51: handle(.desk)
        case 8: s.mapKey(.lt)
        case 37: s.mapKey(.right)
        case 0,13,123,126,12: s.mapKey(.lb)
        case 2,1,124,125,14: s.mapKey(.rb)
        case 36,76,49: s.mapKey(.accept)
        case 15: s.mapKey(.r3)
        case 24,69: s.mapKey(.up)
        case 27,78: s.mapKey(.down)
        case 17: s.mapKey(.left)
        case 32: s.mapKey(.l3)
        case 5,48: s.mapKey(.north)
        case 40: if s.journalOpen { s.mapKey(.north) }
        case 7: s.mapKey(.west)
        case 34: if s.journalOpen { s.mapKey(.west) }
        default: break
        }
    }
    private func visitAction(_ k:UInt16) {
        guard let s = state.explore, let visit else { return }
        switch k {
        case 35: suspend()
        case 46: openMap()
        case 4: state.hideHUD.toggle()
        case 15: center()
        case 8: captureMouse(!state.mouseLook)
        case 31: wantPostcard = true
        case 45: night()
        case 3: weather()
        case 24,69: sight(0,0,0.15)
        case 27,78: sight(0,0,-0.15)
        default:
            if visit.flight != nil {
                switch k {
                case 48,11,53,51:
                    if k == 53 { captureMouse(false) }
                    changeFlight()
                case 49,5: tell(visit.pin())
                case 36,76:
                    if visit.land() { rearm() }
                    else { tell("Choose a clear, level landing spot") }
                default: keys.insert(k)
                }
                return
            }
            if let index = numbered(k), index<5 {
                if s.lookout(index) { rearm() }
                return
            }
            switch k {
            case 53: if state.mouseLook { captureMouse(false) } else { suspend() }
            case 11,51: handle(.desk)
            case 37: if !s.touring || s.isRegionalDrive { openMap(journal:true) }
            case 12,14:
                if s.touring && !s.isRegionalDrive { s.nextLookout(k == 12 ? -1:1); rearm() }
                else if k == 14 { openMap(journal:true) }
            case 17: if s.returnToTrail() { rearm() }
            case 32: if s.undo() { rearm() } else { tell(s.mapError) }
            case 9: rearm(); visit.vehicle(); audio?.pause()
            case 6: visit.changeView()
            case 48,5,49:
                let roaming = !s.touring || s.isRegionalDrive
                if k == 48 && roaming { changeFlight() }
                else if k == 49 && roaming { keys.insert(k); mixes[0].queue(s.walking ? .slide:.jump) }
                else if s.toggleTour() { rearm() }
                else { openMap() }
            case 36,76: if s.nearbyLookout() { rearm() }
            default: keys.insert(k)
            }
        }
    }
    private func visitPad(_ reading:PadReading, events:Set<PadKey>, dt:Double) {
        guard let s = state.explore else { return }
        if events.contains(.r3) { center(); return }
        if events.contains(.map) { openMap(); return }
        if visit?.flight != nil {
            for (button,k):(PadKey,UInt16) in [(.accept,36),(.back,53),(.west,31),(.north,5),(.up,24),(.down,27)]
                where events.contains(button) { visitAction(k); break }
            return
        }
        if s.touring && !s.isRegionalDrive {
            if !events.isDisjoint(with:[.accept,.back]) { _ = s.takeOver(); rearm(); return }
            for (button,k):(PadKey,UInt16) in [(.lb,12),(.rb,14),(.down,5),(.l3,9),(.west,31)]
                where events.contains(button) { visitAction(k); break }
            return
        }
        if events.contains(.l3) { visitAction(9); return }
        if events.contains(.up) { upHeld = 0.001 }
        if events.contains(.down) { downHeld = 0.001 }
        if upHeld>0 {
            if !reading.keys.contains(.up) { upHeld = 0; visitAction(s.walking ? 36:6) }
            else {
                upHeld += dt
                if upHeld>=0.46 { upHeld = 0; changeFlight(); return }
            }
        }
        if downHeld>0 {
            if !reading.keys.contains(.down) { downHeld = 0; visitAction(5) }
            else {
                downHeld += dt
                if downHeld>=0.46 { downHeld = 0; visitAction(37); return }
            }
        }
    }
    private func raceAction(_ k:UInt16) {
        guard let race else { return }
        if sharingKeyboard {
            switch k {
            case 43: keys.insert(k); mixes[1].queue(.slide); return
            case 47: keys.insert(k); mixes[1].queue(.fast); return
            case 44: keys.insert(k); mixes[1].queue(.action); return
            case 34 where state.mode == .driving: state.trip.secondGas.toggle(); state.saveTrip(state.trip); return
            case 38: cycleSecondView(); return
            default: break
            }
        }
        let seat = keyboardSeat ?? 0
        switch k {
        case 53,35: suspend()
        case 36,76:
            if seat == 1 {
                if race.secondHUD?.watching == true { race.toggleAutomatic(seat:1) }
            } else if race.hud.watching { handle(.takeover) }
        case 14,49:
            guard keyboardSeat != nil else { return }
            keys.insert(k)
            mixes[seat].queue(k == 14 ? .action:.slide)
        case 46: openMap()
        case 15: center(seat)
        case 6: if seat == 1 { cycleSecondView() } else { handle(.changeView) }
        case 120: reset()
        case 4: state.hideHUD.toggle()
        case 40: state.trip.muted.toggle(); state.saveTrip(state.trip)
        case 3: weather()
        case 45: night()
        case 17: toggleGas(seat)
        case 32: state.trip.rumble.toggle(); state.saveTrip(state.trip)
        case 5: race.toggleAutomatic(seat:seat)
        case 8: race.touring.toggle()
        default: keys.insert(k)
        }
    }
    private func toggleGas(_ seat:Int) {
        if seat == 1 { state.trip.secondGas.toggle() } else { state.trip.autoGas.toggle() }
        state.saveTrip(state.trip)
        let on = seat == 1 ? state.trip.secondGas : state.trip.autoGas
        tell(on ? "Auto gas on":"Auto gas off")
    }
    private func deskKey(_ k:UInt16) {
        let previous = state.trip
        defer { if previous != state.trip { state.saveTrip(state.trip) } }
        switch k {
        case 123: state.input(.left)
        case 124: state.input(.right)
        case 125: state.input(.down)
        case 126: state.input(.up)
        case 0,2:
            state.focus = 0
            state.trip.course = (state.trip.course+Course.all.count+(k==0 ? -1:1))%Course.all.count
        case 13,1:
            state.focus = 0
            state.trip.driver = (state.trip.driver+(k == 13 ? 11:1))%12
        case 45: night()
        case 3: weather()
        case 34: state.trip.rules = (state.trip.rules+1)%3
        case 12: state.trip.level = (state.trip.level+1)%3
        case 99: state.trip.lastRow.toggle()
        case 48:
            state.splitSetup = false
            state.trip.format = 1
            load(.launchRace)
        case 14: state.focus=1; state.input(.accept)
        case 6: load(.studio)
        case 8: state.open(.courses,state.trip.course)
        case 35: state.open(.guide)
        case 122,44: state.open(.controls)
        case 53: handle(.quit)
        case 36,76,49: state.input(.accept)
        case 19: state.focus=0; state.chooseRace(split:true)
        default: break
        }
    }
    private func deskPad(_ key:PadKey) {
        let shortcuts:[PadKey:UInt16] = [.left:123,.right:124,.up:126,.down:125,.lb:45,.rb:3,.west:34,
            .north:48,.menu:122,.l3:35,.r3:6,.map:8,.back:12,.lt:99,.rt:14]
        if key == .accept { state.input(key) }
        else if let k = shortcuts[key] { deskKey(k) }
        state.wantsPad = true
    }
    private func pausedPad(_ key:PadKey,seat:Int,dpad:Bool) {
        state.pauseSeat = seat
        switch key {
        case .menu,.back,.accept,.north,.up,.down:
            state.input(key)
        case .left,.right:
            if state.conditionIndex != nil {
                state.input(key)
            } else if state.pauseRow == .resume && dpad && !gamepad(seat).kind.isCompact {
                // The existing shortcuts belong to the D-pad, never a
                // sideways lean of the stick while choosing a row.
                if race == nil {
                    if key == .left { night() } else { weather() }
                } else if key == .right { toggleGas(seat) }
            }
        case .lb,.rb:
            if race == nil { sight(0,0,key == .rb ? 0.15:-0.15) }
        case .west:
            if let race { race.toggleItems(); state.race = race.hud }
            else if !pauseMap { resume(); wantPostcard = true }
        case .l3:
            if race != nil { raceAction(32) }
        default: break
        }
    }
    private func studioPad(_ key:PadKey) {
        let table:[PadKey:UInt16] = [.lb:123,.rb:124,.back:53,.west:15,.north:9,.accept:14,.l3:49,.up:126,.down:125]
        if key == .left || key == .right {
            studio.frame((studio.detail+(key == .left ? 7:1))%8,driver:state.trip.driver)
        } else if let k = table[key] { studioKey(k) }
    }
    private func studioKey(_ k:UInt16) {
        if let n = numbered(k), n<8 { studio.frame(n,driver:state.trip.driver); return }
        switch k {
        case 123,124,0,2:
            state.trip.driver = (state.trip.driver+([123,0].contains(k) ? 11:1))%12
            state.saveTrip(state.trip)
            load(.studio)
        case 53,6: handle(.desk)
        case 14,12:
            if studio.emptyCockpit { studio.frame(0,driver:state.trip.driver) }
            state.cycleCue(k == 14 ? 1:-1)
        case 49:
            if studio.emptyCockpit { studio.frame(0,driver:state.trip.driver) }
            if state.studioCue == nil { state.studioCue = 0 } else { renderer?.replayGesture() }
        case 9: studio.nextAngle(driver:state.trip.driver)
        case 15,29: state.studioCue = nil; studio.angle = 0; studio.frame(studio.detail,driver:state.trip.driver)
        case 4: state.hideHUD.toggle()
        case 126,24,69: studio.zoomBy(1.14)
        case 125,27,78: studio.zoomBy(1/1.14)
        default: break
        }
    }
    override func keyDown(with event:NSEvent) {
        guard !event.modifierFlags.contains(.command), state.mode != .loading else { return }
        state.wantsPad = false
        state.pauseSeat = 0
        let k = event.keyCode
        if event.isARepeat && (state.mode.live || ![123,124,125,126,0,1,2,13].contains(k)) { return }
        if state.mode == .crossing && (k==53 || k==51) { state.input(.back); finishClock=0.001; neutral(); return }
        if outingKey(k) { return }
        switch state.mode {
        case .driving: if race != nil { raceAction(k) } else { visitAction(k) }
        case .map: mapAction(k)
        case .studio: studioKey(k)
        case .desk: deskKey(k)
        case .destinations:
            switch k {
            case 14,53,51: state.goBack()
            case 123,0: state.selectPark(-1)
            case 124,2: state.selectPark(1)
            case 126,13: state.selectVisit(-1)
            case 125,1,48: state.selectVisit(1)
            case 33,43,45: state.selectArrival(-1)
            case 30,47,3: state.selectArrival(1)
            case 46,34: state.depart(map:true)
            case 36,76: state.depart()
            default: break
            }
        case .lobby:
            switch k {
            case 0,2: if let keyboardSeat { state.join(keyboardSeat,k == 0 ? .left:.right) }
            case 123,124: if sharingKeyboard { state.join(1,k == 123 ? .left:.right) }
            case 49: if let keyboardSeat { state.join(keyboardSeat,.accept) }
            case 36,76:
                if sharingKeyboard || state.ready.allSatisfy({ $0 }) { state.join(1,.accept) }
                else if let keyboardSeat { state.join(keyboardSeat,.accept) }
            case 17: if let keyboardSeat { state.join(keyboardSeat,.west) }
            case 34: if sharingKeyboard { state.join(1,.west) }
            case 48: state.swapSeats()
            case 53: state.goBack()
            default: break
            }
        case .paused:
            switch k {
            case 53,35: resume()
            case 36,76,49: state.input(.accept)
            case 125,126: state.input(k == 125 ? .down:.up)
            case 123,124: if state.conditionIndex != nil { state.input(k == 123 ? .left:.right) }
            case 11,51: handle(.desk)
            case 45: night()
            case 3: weather()
            case 24,27,69,78: if race == nil { visitAction(k) }
            case 31: if race == nil && !pauseMap { resume(); wantPostcard = true }
            case 34: race?.toggleItems(); state.race = race?.hud
            case 32,17,120,40,4,8,6,5,15: if race != nil { raceAction(k) }
            default: break
            }
        case .finish:
            switch k {
            case 53,11: handle(.desk)
            case 5: replay(watching:true)
            case 120: reset()
            case 13: replay(watching:false)
            case 36,76,49: if state.victory { replay(watching:false) } else { state.input(.accept) }
            case 123,126: state.input(.left)
            case 124,125: state.input(.right)
            case 34: race?.toggleItems(); state.race = race?.hud
            case 17,32,3,45,40: raceAction(k)
            default: break
            }
        default:
            switch k {
            case 53,51: state.input(state.mode == .tester && state.padSetup == .test ? .menu:.back)
            case 46 where state.mode == .tester: state.input(.map)
            case 15 where state.mode == .tester: state.resetButtons()
            case 36,76,49: state.input(.accept)
            case 123,0: state.input(.left)
            case 124,2: state.input(.right)
            case 125,1: state.input(.down)
            case 126,13: state.input(.up)
            case 35: if state.mode == .setup { state.open(.guide) } else if state.mode == .guide { state.goBack() }
            case 6: if state.mode == .drivers { state.input(.north) }
            case 8: if state.mode == .setup { state.open(.courses,state.trip.course) } else if state.mode == .courses { state.goBack() }
            case 122,44: if state.mode == .controls { state.goBack() }
            case 48,33,30:
                if state.mode == .tester { state.chooseController() }
                else if state.mode == .controls { state.stepControls(k == 33 ? -1:1) }
            default: break
            }
        }
    }
    override func keyUp(with event:NSEvent) { keys.remove(event.keyCode) }
    override func flagsChanged(with event:NSEvent) {
        guard state.mode == .driving else { return }
        let active = event.modifierFlags.contains(.shift)
        if active && !boost && !outings.replay.active, let keyboardSeat { mixes[keyboardSeat].queue(.fast) }
        boost = active
    }
    override func mouseDown(with event:NSEvent) {
        window?.makeFirstResponder(self)
        state.wantsPad = false
        if outings.replay.active { return }
        let p = convert(event.locationInWindow,from:nil)
        let scale = min(bounds.width/1180,bounds.height/736)
        if state.mode == .studio && event.clickCount == 2 { studioKey(15) }
        if state.mode == .driving && !state.hideHUD && !state.mouseLook && visit?.flight == nil {
            if state.explore?.isWalk == true && state.explore?.touring == false && p.x>bounds.width-290*scale && p.y>bounds.height-110*scale {
                openMap(journal:true)
            } else if race != nil && race?.isSplit != true && p.x<235*scale && p.y<190*scale { openMap() }
        }
    }
    override func rightMouseDown(with event:NSEvent) {
        if outings.panel != nil { panelInput(.back); return }
        state.wantsPad = false
        switch state.mode {
        case .desk: deskKey(12)
        case .destinations, .controls, .guide, .courses: state.goBack()
        default: break
        }
    }
    override func otherMouseDown(with event:NSEvent) {
        if state.mode == .driving && event.buttonNumber == 2 { center(keyboardSeat ?? 0) }
    }
    private func motion(_ event:NSEvent, pan:Bool = false) {
        if outings.replay.active { orbitReplay(Double(event.deltaX)*0.006,Double(event.deltaY)*0.006,0); return }
        if state.mode == .studio {
            studio.drag(dx:Double(event.deltaX),dy:Double(event.deltaY),pan:pan,height:Double(bounds.height))
        } else if state.mode == .driving {
            let gain = 0.0033*1280/max(1,Double(bounds.width))
            sight(Double(event.deltaX)*gain,-Double(event.deltaY)*gain,seat:keyboardSeat ?? 0)
        }
    }
    override func mouseMoved(with event:NSEvent) { if state.mouseLook { motion(event) } }
    override func mouseDragged(with event:NSEvent) { motion(event) }
    override func rightMouseDragged(with event:NSEvent) { motion(event,pan:true) }
    override func scrollWheel(with event:NSEvent) {
        let dy = Double(event.scrollingDeltaY)
        guard dy != 0 else { return }
        if outings.panel == .roads { outings.trips.scroll(dy); return }
        if outings.panel != nil { return }
        if outings.replay.active { orbitReplay(0,0,dy*0.028); return }
        if [.desk,.destinations,.courses].contains(state.mode) {
            // Match the 766 point directory in the 1920 point Explore canvas.
            let x = convert(event.locationInWindow,from:nil).x
            let course = x < bounds.midX - 194*min(bounds.width/1920,bounds.height/1080)
            if event.hasPreciseScrollingDeltas {
                guard event.momentumPhase.isEmpty else { return }
                if event.phase == .began || wheelCourse != course || (wheelTravel < 0) != (dy < 0) {
                    wheelTravel = 0
                }
                wheelCourse = course
                wheelTravel += dy
                guard abs(wheelTravel) >= 32 else { return }
                wheelTravel.formTruncatingRemainder(dividingBy:32)
            }
            state.wantsPad = false
            if state.mode == .desk { deskKey(course ? (dy>0 ? 123:124) : (dy>0 ? 126:125)) }
            else if state.mode == .courses { state.input(dy>0 ? .up:.down) }
            else if course { state.selectPark(dy>0 ? -1:1) }
            else { state.selectVisit(dy>0 ? -1:1) }
            return
        }
        let amount = event.hasPreciseScrollingDeltas ? dy*0.006:(dy>0 ? 0.13:-0.13)
        if state.mode == .studio { studio.zoomBy(exp(amount)) }
        else if state.mode == .driving && race == nil { sight(0,0,amount) }
    }
    private func cycleSecondView() {
        guard let guest = state.secondary else { return }
        guest.cameraIndex = 1-guest.cameraIndex
        secondCamera.distance = guest.cameraIndex == 1 ? 5.5:7.1
        secondCamera.elevation = guest.cameraIndex == 1 ? 0.16:0.286
    }
    private func updatePadNames() {
        state.devices = controllers.names
        state.layouts = controllers.pads.map(\.kind)
        if state.mode == .tester && gamepad(state.testingSeat).controller == nil { state.testingSeat = 0 }
        for i in 0..<2 {
            let pad = gamepad(i == 0 && state.mode == .tester ? state.testingSeat:i)
            guard let display = i == 0 ? state : state.secondary else { continue }
            display.showPad(pad)
        }
    }
    private func poll(_ now: Double) {
        guard now >= pollTime else { return }
        pollTime = now+0.16
        discover(GCController.controllers())
    }
    private func discover(_ devices: [GCController]) {
        let paired = race?.isSplit == true || state.mode == .lobby || (state.mode == .loading && state.splitSetup)
        let testing = state.mode == .tester ? gamepad(state.testingSeat).controller : nil
        let lost = controllers.refresh(devices,reversed:paired && state.reversed,paired:paired)
        if let testing, gamepad(state.testingSeat).controller !== testing {
            state.padSetup = .test
            state.reading = PadReading()
        }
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

    private var padContext: CompactInput.Context {
        if outings.panel != nil { return .panel }
        if outings.replay.active { return fixedShot == nil ? .replay:.freeReplay }
        switch state.mode {
        case .map: return .map
        case .studio: return .studio
        case .driving:
            if visit?.flight != nil { return .flight }
            if let s = state.explore {
                if s.touring && !s.isRegionalDrive { return .tour }
                if s.walking { return .walk }
            }
            return .drive
        default: return .buttons
        }
    }
    private func snapshot(_ seat:Int, _ raw:PadReading? = nil) -> KartSample {
        let r = raw ?? gamepad(seat).read(swap:false,zone:0)
        let arrows = sharingKeyboard && seat == 1
        let standard = seat == keyboardSeat
        let buttons = r.keys
        func held(_ primary:UInt16,_ alternate:UInt16) -> Bool {
            (standard && keys.contains(primary)) || (arrows && keys.contains(alternate))
        }
        var s = KartSample()
        s.left = r.left
        s.right = r.right
        s.triggers = r.triggers
        let pedals = gamepad(seat).kind.isCompact && padContext == .drive
        s.gas = held(13,126) || buttons.contains(.accept) || (pedals && r.left.y > 0)
        s.brake = held(1,125) || buttons.contains(.back) || (pedals && r.left.y < 0)
        s.fast = (standard && boost) || (arrows && keys.contains(47)) || buttons.contains(.north)
        s.slide = held(49,43)
        s.action = held(14,44)
        s.rear = held(7,37) || buttons.contains(.west)
        s.dpadLeft = buttons.contains(.left)
        s.dpadRight = buttons.contains(.right)
        s.lb = buttons.contains(.lb)
        s.rb = buttons.contains(.rb)
        s.rise = standard && keys.contains(14)
        s.descend = standard && keys.contains(12)
        func delta(_ a:Bool,_ b:Bool) -> Float { (a ? 1:0)-(b ? 1:0) }
        s.movement = [delta(held(2,124),held(0,123)),delta(held(13,126),held(1,125))]
        if standard && !sharingKeyboard {
            s.arrows = [delta(keys.contains(124),keys.contains(123)),delta(keys.contains(126),keys.contains(125))]
        }
        return s
    }
    private func controls(_ dt:Double, now:Double, seat:Int) -> PBInput {
        let pad = gamepad(seat)
        let physical = pad.read(swap:false,zone:0)
        var taps = pad.takeTaps(physical.keys)
        let compact = pad.kind.isCompact
        if compact && pad.edges.waiting && physical.active && state.mode != .tester {
            pad.compact.cancel(holding:physical.keys)
            return PBInput()
        }
        if compact && physical.keys.contains(.map) { taps.removeAll() }
        let raw = compact ? pad.compact.route(physical,in:padContext) : physical
        var reading = raw
        reading.left = SIMD2(KartControls.channel(raw.left.x,dead:0.15),KartControls.channel(raw.left.y,dead:0.15))
        reading.right = KartControls.cameraStick(raw.right)
        let mode = state.mode
        let split = race?.isSplit == true, guest = seat == 1
        let display = guest ? state.secondary : state
        if (reading.active || (compact && physical.active)) && display?.wantsPad == false { display?.wantsPad = true }
        // Menu triggers have a longer pull than the digital driving edges.
        for (i,key) in [PadKey.lt,.rt].enumerated() {
            let previous = menuTriggers[seat].contains(key)
            let active = mode == .map
                ? KartControls.channel(raw.triggers[i],dead:0.055) > 0.55
                : raw.triggers[i] >= (previous ? 0.2:0.67)
            if active { menuTriggers[seat].insert(key) }
            else { menuTriggers[seat].remove(key) }
            if !menuTriggers[seat].contains(key) { reading.keys.remove(key) }
            else { reading.keys.insert(key) }
        }
        if mode == .crossing { reading.combineDirections() }
        let onPause = mode == .paused && outings.panel == nil && !outings.replay.active
        let repeatMenu = outings.panel != nil || state.mapParkIndex != nil || (!mode.live && mode != .map)
        let events = pad.edges.sample(reading,at:now,menu:repeatMenu,verticalRepeatOnly:onPause)
        if outings.panel != nil {
            if !guest, let key = [PadKey.back,.menu,.accept,.north,.west,.map,.l3,.r3,.left,.right,.up,.down,.lb,.rb,.lt,.rt].first(where:events.contains) {
                panelInput(key)
            }
            return PBInput()
        }
        if outings.replay.active {
            if !guest { replayInput(reading,events,dt) }
            return PBInput()
        }
        if mode == .tester {
            // A press chooses the pad to test. While picking or matching, lock
            // to that seat so the other player cannot change its preferences.
            if seat != state.testingSeat {
                guard state.padSetup == .test, !events.isEmpty else { return PBInput() }
                state.testingSeat = seat
                state.showPad(pad)
            }
            if state.reading != reading { state.reading = reading }
            if !events.isEmpty { state.wantsPad = true }
            if case .match = state.padSetup {
                state.matchButtons(events,using:pad.faces)
            } else if reading.keys.isSuperset(of:[.lb,.rb]) && !events.isDisjoint(with:[.lb,.rb]) {
                state.chooseController()
            } else if let key = [PadKey.menu,.back,.accept,.map,.left,.right,.up,.down].first(where:events.contains) {
                state.input(key)
            }
            return PBInput()
        }
        if onPause {
            if let key = [PadKey.menu,.back,.accept,.north,.west,.l3,.up,.down,.left,.right,.lb,.rb].first(where:events.contains) {
                pausedPad(key,seat:seat,dpad:raw.keys.contains(key))
            }
            return PBInput()
        }
        if mode != .driving {
            if mode == .map && state.mapParkIndex != nil {
                if !guest, let key = [PadKey.back,.menu,.map,.accept,.up,.down,.left,.right,.lb,.rb].first(where:events.contains) {
                    state.browseParks(key)
                }
                return PBInput()
            }
            if mode == .map, let s = state.explore, s.atlasOpen {
                if !guest && !pad.edges.waiting { s.atlasPad(raw,events:events,now:now,dt:dt) }
                return PBInput()
            }
            if mode == .map && !guest && !pad.edges.waiting { state.explore?.mapStick(reading.left,dt:dt) }
            for key:PadKey in [.menu,.back,.accept,.north,.west,.map,.l3,.r3,.left,.right,.up,.down,.lb,.rb,.lt,.rt] where events.contains(key) {
                if mode == .lobby { state.join(seat,key) }
                else if mode == .crossing { state.input(key); break }
                else if mode == .studio { studioPad(key) }
                else if mode == .map && key == .menu { state.pauseSeat = seat; mapAction(35) }
                else if mode == .finish {
                    switch key {
                    case .back: handle(.desk)
                    case .accept,.menu:
                        if state.victory { replay(watching:false) } else { state.input(.accept) }
                    case .up,.down,.lb,.rb: state.input(key)
                    case .north where !split: replay(watching:true)
                    case .west where !split: race?.toggleItems(); state.race = race?.hud
                    case .l3 where !split: raceAction(32)
                    case .right where !split: toggleGas(seat)
                    default: break
                    }
                }
                else if mode == .desk && compact {
                    switch key {
                    case .map: showActivity(.roads)
                    case .west: state.focus = 1; state.input(.accept)
                    case .menu: state.open(.controls)
                    case .north: deskPad(key)
                    default: state.input(key)
                    }
                }
                else if mode == .desk && (raw.keys.contains(key) || ![.left,.right,.up,.down].contains(key)) {
                    deskPad(key)
                } else { state.input(key) }
                break
            }
            if mode == .studio && state.mode == mode { studio.stick(SIMD2(raw.right.x,-raw.right.y),dt:dt) }
            return PBInput()
        }
        if guest && !split { return PBInput() }
        if events.contains(.menu) { suspend(); state.pauseSeat = seat; return PBInput() }
        if race != nil || (visit?.flight == nil && (state.explore?.touring == false || state.explore?.isRegionalDrive == true)) {
            if taps.contains(.north) { mixes[seat].queue(.fast) }
            if race != nil {
                if taps.contains(.lb) { mixes[seat].queue(.action) }
                if taps.contains(.rb) { mixes[seat].queue(.slide) }
            } else if state.explore?.walking == false && !taps.isDisjoint(with:[.lb,.rb]) {
                mixes[seat].queue(.jump)
            }
        }
        if race == nil { visitPad(reading,events:events,dt:dt) }
        else {
            if events.contains(.map) { openMap(); return PBInput() }
            if events.contains(.r3) { center(seat) }
            if events.contains(.up) {
                if guest { cycleSecondView() } else { handle(.changeView) }
            }
            if events.contains(.down) { race?.toggleAutomatic(seat:seat) }
        }
        guard state.mode == .driving else { return PBInput() }
        let sample = snapshot(seat,raw)
        let result = mixes[seat].poll(sample,dt:dt,exploring:race == nil,autoGas:guest ? state.trip.secondGas:state.trip.autoGas)
        let controls = mixes[seat]
        let rate = SIMD2<Double>(controls.look)*dt
        if rate != .zero { sight(rate.x,rate.y*0.82,seat:seat) }
        if race != nil {
            if controls.rear { race?.touring = false }
            if guest { secondLook = controls.rear } else { lookBack = controls.rear }
            orbits[seat].follow(dt,heading:0,pace:abs(race?.karts[seat].speed ?? 0))
            let active = orbits[seat].manual || (orbits[seat].recentering && abs(orbits[seat].yaw)>1.25)
            orbitWeight[seat] = max(0,min(1,orbitWeight[seat]+dt*(active ? 3.25 : -3.25)))
        }
        return result
    }
    private func raceCamera(_ camera:Chase, seat:Int, rear:Bool) -> Chase {
        var v = camera
        let a = orbits[seat], low = (seat == 0 ? state.cameraIndex:state.secondary?.cameraIndex) == 1
        let t = rear ? 1:orbitWeight[seat]
        let w = Float(t*t*(3-2*t))
        v.orbit = rear ? .pi:Float(a.yaw)
        let base:Float = low ? 0.185:0.365
        v.elevation += (max(-0.085,min(1.28,base-(rear ? 0:Float(a.pitch+0.235))))-v.elevation)*w
        v.distance += ((low ? 4.58:5.54)-v.distance)*w
        v.raceBlend = w
        return v
    }
    private func publishPositions(_ session:RaceSession) {
        state.racers = session.karts.map { SIMD2($0.position.x,$0.position.z) }
        if let first=session.karts.first { state.heading=Double(first.heading) }
        if session.karts.count>1 { state.secondary?.heading=Double(session.karts[1].heading) }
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
        if current.finished && !prior.finished {
            // Keep the shared wind audible if the left seat finishes first.
            // The complete-session signal below plays the last finish cue.
            let rim = race?.route.code == "GRCA"
            if !rim || race?.complete != true {
                speaker?.pause(keepAir:rim && seat == 0)
                speaker?.event("finish")
            }
        }
    }
    private func updateRace(_ session:RaceSession,_ dt:Double,_ input:PBInput,_ other:PBInput) -> PBPose {
        let prior = session.hud
        let before = session.secondHUD
        let climate = state.conditions.uniforms
        session.setWeather(damp:Double(climate.x),frost:Double(climate.y),grit:Double(climate.z))
        let current = session.step(dt,input,second:other)
        session.beginPresentation()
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
        grandview?.advance(first:current.remainingMetres,second:session.secondHUD?.remainingMetres,
                           muted:state.trip.muted)
        if session.complete {
            let atRim = session.route.code == "GRCA"
            neutral(atRim:atRim)
            if atRim { audio?.fadeAir() }
            audio?.event("finish")
            state.recordFinish(scored:scored)
            finishClock = 0.001
            state.victory = true
            state.screen(.finish)
        }
        return session.karts[0].pose
    }
    private func updateDrive(_ driver:Drive,_ dt:Double,_ inputs:PBInput) -> PBPose {
        if outings.replay.active {
            let p = driver.replayStep(dt)
            outings.replay = driver.replay
            renderer?.territory?.follow(SIMD2(p.x-10320,p.z-1800),flight:false)
            return p
        }
        driver.setWeather(state.conditions.uniforms)
        if let territory=renderer?.territory,let visit {
            territory.follow(visit.flight?.point ?? driver.explore.position,flight:visit.flight != nil)
        }
        let prior = driver.explore.book
        let p = visit?.step(dt,input:inputs,controls:mixes[0]) ?? driver.step(dt,inputs)
        if let territory=renderer?.territory,let visit {
            territory.follow(visit.flight?.point ?? driver.explore.position,flight:visit.flight != nil)
        }
        if state.mode == .driving {
            let score = driver.freestyle.hud, old = outings.score
            if score != old {
                outings.score = score
                if score.discovered > old.discovered && old.active {
                    audio?.event("patch")
                    if state.trip.rumble { pad.pulse(0.58,duration:0.18) }
                } else if score.banked > old.banked && old.active { audio?.event("clean_pass") }
            }
        }
        if driver.explore.radioSerial != radioSerial {
            radioSerial = driver.explore.radioSerial
            if !driver.explore.book.quiet { audio?.event("dispatch") }
        }
        if prior.stamps != driver.explore.book.stamps {
            audio?.event(prior.awards == driver.explore.book.awards ? "return":"patch")
            if state.trip.rumble { pad.pulse(0.57,duration:0.18) }
        } else if prior.bag < driver.explore.book.bag {
            audio?.event("stow")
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
        guard displayLink == nil else { return }
        drawFrame(nil)
    }
    func metalDisplayLink(_ link:CAMetalDisplayLink,needsUpdate update:CAMetalDisplayLink.Update) {
        guard link === displayLink else { return }
        drawFrame(update)
    }
    private func drawFrame(_ update:CAMetalDisplayLink.Update?) {
        // At native 4K the surface pool can be full. Acquire a surface before
        // reading the controls so an older turn is never queued behind that wait.
        if update==nil && state.trip.rendering == .native4K && window?.isKeyWindow==true && state.mode.live {
            guard currentDrawable != nil else { return }
        }
        let now = CACurrentMediaTime()
        let dt = min(0.10,max(0,now-(lastTime ?? now)))
        lastTime = now
        if audio?.muted != state.trip.muted {
            audio?.muted = state.trip.muted
            passengerAudio?.muted = state.trip.muted
            if state.trip.muted { grandview?.pause() }
        }
        guard window?.isKeyWindow == true else { return }
        if !state.message.isEmpty && now > messageUntil { state.message = "" }
        poll(now)
        let initial = state.mode
        let actions = controls(dt,now:now,seat:0)
        var second = PBInput()
        if initial == state.mode && (state.mode == .lobby || race?.isSplit == true || state.mode == .tester) {
            second = controls(dt,now:now,seat:1)
        }
        if state.mode != .tester && state.testingSeat != 0 {
            state.testingSeat = 0
            updatePadNames()
        }
        if initial == .crossing && state.mode == .finish { finishClock=0.001; neutral() }
        let ending = state.mode == .finish && finishClock > 0 && finishClock < 3.25
        guard state.mode.live || ending, let renderer, let ground else { return }
        defer { race?.endPresentation() }
        let pose: PBPose
        var sailing:FerryView?
        if let race {
            if state.mode == .crossing {
                guard let view=state.advanceFerry(dt,scale:Float(race.route.scale),two:race.isSplit) else { return }
                sailing=view
                let way=Double(view.speed)/7.1
                let air=RidgeGround.Ambience(wind:1.1+way*0.51,leaves:0,flow:0,shore:0.73-way*0.52,surf:0.32+way*0.58)
                audio?.atmosphere(conditions:state.conditions,dt:dt,ridge:air)
                pose=PBPose()
            } else if ending {
                finishClock += dt
                if race.route.code == "GRCA" && finishClock >= 3.25 { audio?.pause() }
                if finishClock > (race.route.code == "GRCA" || race.route.code == "BURR" || RaceScenic.hasArrival(race.route.code) ? 3.12 : 2.35) && state.victory { state.victory = false }
                pose = race.karts[0].pose
            }
            else { pose = updateRace(race,dt,actions,second) }
            if race.isSplit { secondCamera.update(dt,pose:race.karts[1].pose) }
        } else if let driver { pose = updateDrive(driver,dt,actions) }
        else { return }
        renderer.conditions = state.conditions
        renderer.conditions.daybreak = visit?.daybreak ?? 1
        renderer.studioCue = state.mode == .studio ? state.studioCue : nil
        renderer.finishTime = sailing.map { Double($0.seconds) } ?? finishClock
        camera.update(dt,pose:pose)
        camera.sight = outings.replay.active ? replaySight(pose):visit?.sight
        renderer.freestyle = outings.replay.active ? driver?.freestyle.hud ?? .init():outings.score
        if state.mode == .studio {
            studio.clean = state.hideHUD
            studio.performing = state.studioCue != nil
            studio.apply(to:&camera,pose:pose,aspect:Float(drawableSize.width/max(1,drawableSize.height)))
            renderer.setupStudio(side:studio.side,empty:studio.emptyCockpit)
            state.studioIndex = studio.angle
            state.studioDetail = studio.detail
        }
        if state.mode == .driving && !outings.replay.active {
            let weather = state.conditions.phenomenon
            if let s = state.explore {
                let flight = visit?.flight
                let point = flight.map { ground.toRegion($0.point) } ?? s.absolute
                let air = ground.ridge?.ambience(at:point,floor:flight?.level ?? (pose.floorY-46),
                                                 altitude:flight?.altitude ?? 0)
                audio?.echo.set(air?.echo ?? 0,dt:dt)
                audio?.atmosphere(conditions:state.conditions,dt:dt,pose:pose,ridge:air)
                if s.walking && flight == nil {
                    audio?.walk(pose:pose,surface:driver?.walker.surface ?? 0,code:s.stop.code,snow:weather == 2,dt:dt)
                } else if flight == nil {
                    let surface = ground.ridge.map { $0.rollingSurface(ground.surface(x:pose.x,z:pose.z,floorY:pose.floorY)) }
                    audio?.update(pose:pose,throttle:actions.throttle,dt:dt,surface:surface,phenomenon:weather)
                }
            } else if let race {
                let player=RaceListener(pose,ground:ground,route:race.route)
                let secondActive=race.isSplit && race.secondHUD?.finished != true
                let guest=secondActive ? RaceListener(race.karts[1].pose,ground:ground,route:race.route):nil
                let finished=state.race?.finished == true
                let left=player.ambience(), right=guest?.ambience()
                audio?.echo.set(left?.echo ?? 0,dt:dt)
                passengerAudio?.echo.set(right?.echo ?? 0,dt:dt)
                let mix=finished && guest != nil ? right:left?.shared(with:right)
                if let mix { audio?.atmosphere(conditions:state.conditions,dt:dt,ridge:mix) }
                if !finished {
                    audio?.update(pose:pose,throttle:actions.throttle,dt:dt,surface:player.surface,phenomenon:weather)
                }
                if let guest {
                    passengerAudio?.update(pose:race.karts[1].pose,throttle:second.throttle,dt:dt,
                                            surface:guest.surface,phenomenon:weather)
                }
            }
        }
        let fast = pose.boosting != 0
        if !outings.replay.active && state.trip.rumble && now > pulseTime && ((fast && !state.boosted) || pose.landing > 0.22) {
            pad.pulse(fast ? 0.52:0.34)
            pulseTime = now + 0.42
        }
        if state.boosted != fast { state.boosted = fast }
        if state.charge != pose.charge { state.charge = pose.charge }
        guard let drawable = update?.drawable ?? currentDrawable else { return }
        let descriptor=MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture=drawable.texture
        renderer.linked=update != nil
        if update != nil || presentationRun != nil {
            let run=presentationRun,size=cadenceSize
            renderer.recordGPU={ [weak self,weak renderer] ms in
                Task { @MainActor in
                    guard let self, let renderer, renderer === self.renderer else { return }
                    if let run, self.presentationRun==run { self.gpuTimes.append(ms) }
                    if self.displayLink != nil && size==self.cadenceSize, let hz=self.cadence.observe(ms) {
                        self.setCadence(hz)
                    }
                }
            }
        } else { renderer.recordGPU=nil }
        if let run = presentationRun {
            let actual=drawable.texture
            measuredTextures.insert("\(actual.width)x\(actual.height)")
            let simulation = race?.raceTime ?? state.explore?.clock ?? 0
            let ready=CACurrentMediaTime()
            let terrain=(renderer.territory?.generation ?? 0)+(renderer.secondTerritory?.generation ?? 0)
            drawable.addPresentedHandler { [weak self] frame in
                let timestamp = frame.presentedTime
                Task { @MainActor in
                    if self?.presentationRun == run && timestamp > 0 {
                        self?.presentationTimes.append((timestamp,simulation,now,ready,terrain))
                    }
                }
            }
        }
        do {
            var view = race == nil ? camera:raceCamera(camera,seat:0,rear:lookBack)
            if let race, race.hud.finished { view = .finishing(race,seat:0,extra:finishClock) }
            if let race, sailing != nil { view = .racing(race.karts[0]) }
            if let race, race.isSplit, sailing == nil {
                var view2 = raceCamera(secondCamera,seat:1,rear:secondLook)
                if race.secondHUD?.finished == true { view2 = .finishing(race,seat:1,extra:finishClock) }
                let command=try renderer.split(race:race,cameras:[view,view2],ground:ground,target:drawable.texture,drawable:drawable)
                if presentationRun != nil && command==nil { missedCommands+=1 }
            } else {
                let photo = wantPostcard ? Postcard.texture(drawable.texture) : nil
                if wantPostcard && photo == nil { tell("Postcard unavailable"); wantPostcard = false }
                let submitted=try renderer.render(pose:pose,camera:view,ground:ground,descriptor:descriptor,
                                                  drawable:drawable,race:race,explore:state.explore,postcard:photo,ferry:sailing)
                if presentationRun != nil && submitted==nil { missedCommands+=1 }
                if let command=submitted, let photo {
                    wantPostcard = false
                    command.waitUntilCompleted()
                    if command.status == .completed, let image = try? Postcard.image(photo) {
                        let folder = photoDirectory, code = state.exploreCode
                        let stamp = visit?.postmark(sight:view.sight)
                        Task {
                            do {
                                lastPhoto = try await Task.detached(priority:.utility) {
                                    let url = try Postcard.save(image,code:code,to:folder)
                                    try stamp?.save(beside:url)
                                    return url
                                }.value
                                tell(state.pad ? "Postcard saved   ·   Explore activities → Photographs":"Postcard saved   ·   J   View photos")
                            } catch { tell("Couldn’t save postcard   ·   "+error.localizedDescription) }
                        }
                    } else { tell("Couldn’t capture postcard") }
                }
            }
        } catch is Renderer.TargetAllocationError where state.trip.rendering == .native4K {
            renderer.discardTargets()
            state.trip.rendering = .balanced
            resize()
            tell("Low graphics memory  ·  Switched to Balanced")
        } catch {
            suspend()
            state.mode = .failed(error.localizedDescription)
        }
    }
}

// Feed native mutable controller snapshots through the same neutral gate,
// seat assignment, input translation, and disconnection logic as the window.
extension GameView {
    static func verifyPause() throws {
        let a = GCController.withExtendedGamepad()
        guard let pad = a.extendedGamepad, let resources = Bundle.main.resourceURL else {
            throw ParkContentError.invalid("Missing pause fixture")
        }
        let model = Dashboard(trip:Trip())
        model.saveTrip = { _ in }
        let view = GameView(state:model)
        model.command = { [weak view] in view?.handle($0) }
        model.outings.act = { [weak view] in view?.showActivity($0) }
        view.discover([a])
        view.gamepad(0).choose(.pro3)
        view.updatePadNames()
        var time = 0.0
        @discardableResult func read(_ dt:Double = 1/60) -> PBInput {
            time += dt
            return view.controls(dt,now:time,seat:0)
        }
        func tap(_ button:GCControllerButtonInput) {
            button.setValue(1); read()
            button.setValue(0); read()
        }
        func move(_ stick:GCControllerDirectionPad,_ x:Float,_ y:Float) {
            stick.setValueForXAxis(x,yAxis:y); read()
            stick.setValueForXAxis(0,yAxis:0); read()
        }
        func check(_ ok:Bool,_ what:String) throws {
            if !ok { throw ParkContentError.invalid("Pause • "+what) }
        }
        view.race = try RaceSession(code:"JOTR",driver:1)
        model.screen(.driving)
        view.neutral(); read()
        pad.buttonA.setValue(1)
        pad.leftThumbstick.setValueForXAxis(1,yAxis:0); read()
        tap(pad.buttonMenu); read(0.5)
        try check(model.pauseRow == .resume && !model.trip.autoGas,"held steering and gas on entry")
        move(pad.dpad,0,-1)
        try check(model.pauseRow == .restart,"D-pad while accelerating")
        pad.buttonA.setValue(0)
        pad.leftThumbstick.setValueForXAxis(0,yAxis:0); read()
        pad.leftThumbstick.setValueForXAxis(0,yAxis:-1); read(); read(0.3)
        try check(model.pauseRow == .map,"one step before repeat")
        read(0.08)
        pad.leftThumbstick.setValueForXAxis(0,yAxis:0); read()
        try check(model.pauseRow == .settings,"left stick repeat")
        tap(pad.buttonA)
        try check(model.mode == .settings,"A selects Settings")
        tap(pad.buttonB)
        try check(model.pauseRow == .settings,"B restores focus")
        move(pad.dpad,0,-1); move(pad.dpad,0,-1)
        move(pad.dpad,1,0)
        try check(model.pauseRow == .light && model.trip.time == 1 && !model.trip.autoGas,"adjust Light")
        move(pad.leftThumbstick,0,-1); tap(pad.buttonA)
        try check(model.pauseRow == .weather && model.trip.weather == 1,"adjust Weather")
        pad.buttonB.setValue(1); read()
        try check(model.mode == .driving && read().brake == 0,"B resumes without braking")
        pad.buttonB.setValue(0); read()
        tap(pad.buttonMenu)
        move(pad.leftThumbstick,1,0)
        try check(!model.trip.autoGas,"stick changed Auto gas")
        move(pad.dpad,0,-1); move(pad.dpad,0,-1); tap(pad.buttonA)
        try check(model.mode == .map,"A opens the course map")
        pad.leftThumbstick.setValueForXAxis(1,yAxis:0); read()
        tap(pad.buttonMenu); move(pad.dpad,0,-1); move(pad.dpad,0,-1)
        try check(model.pauseRow == .map,"navigate pause from the map while holding the stick")
        pad.leftThumbstick.setValueForXAxis(0,yAxis:0); read()
        tap(pad.buttonA)
        try check(model.mode == .map && !view.pauseMap,"return to the same map")
        tap(pad.buttonB); tap(pad.buttonMenu)
        pad.buttonA.setValue(1); read()
        try check(model.mode == .driving && read().throttle == 0,"Resume after map without leaking gas")
        pad.buttonA.setValue(0); read()
        tap(pad.buttonMenu)
        pad.dpad.setValueForXAxis(1,yAxis:0); read(); read(0.5)
        try check(model.trip.autoGas,"held D-pad shortcut repeated")
        pad.dpad.setValueForXAxis(0,yAxis:0); read()
        move(pad.dpad,0,1)
        try check(model.pauseRow == .desk,"wrap to Return to desk")
        tap(pad.buttonA)
        try check(model.mode == .desk && view.race == nil,"explicit return to desk")

        let content = ParkContent(root:resources.appendingPathComponent("bundles"))
        let ground = try SkullRockGround(content:content,code:"MEND")
        let drive = try Drive(ground:ground,defaults:nil)
        let camera = VisitCamera(drive,state:model)
        view.ground = ground; view.driver = drive; view.visit = camera
        model.explore = drive.explore; model.exploreCode = ground.code
        guard let atlas=model.parkAtlas else { throw ParkContentError.invalid("Missing Mendocino atlas") }
        model.explore?.installAtlas(atlas)
        view.gamepad(0).choose(.pro3,match:.swapped)
        view.updatePadNames()
        model.screen(.driving)
        view.neutral(); read()
        tap(pad.buttonMenu)
        try check(model.pauseRow == .resume,"Explore default")
        let scale = camera.rig.scale
        move(pad.dpad,0,1)
        try check(model.pauseRow == .activities && camera.rig.scale == scale,"Up reaches activities without zoom")
        tap(pad.rightShoulder)
        try check(model.pauseRow == .activities && camera.rig.scale > scale,"right shoulder zooms in")
        tap(pad.buttonA)
        try check(model.mode == .driving && camera.rig.scale > scale,"matched B resumes and keeps zoom")
        tap(pad.buttonMenu); tap(pad.leftShoulder)
        try check(abs(camera.rig.scale-scale) < 0.0001,"left shoulder zooms out")
        move(pad.leftThumbstick,0,1); tap(pad.buttonB)
        try check(model.outings.panel == .activities,"matched A opens Explore activities")
        tap(pad.buttonA)
        try check(model.mode == .driving && model.outings.panel == nil,"close activities")
        tap(pad.buttonMenu)
        for _ in 0..<3 { move(pad.dpad,0,1) }
        try check(model.pauseRow == .parks,"Change park from Explore pause")
        tap(pad.buttonB)
        let mend=model.mapParkIndex
        try check(mend != nil && model.mode == .map,"open park picker")
        move(pad.dpad,0,-1)
        try check(model.mapParkIndex != mend && model.exploreCode == ground.code,"D-pad browses without departing")
        tap(pad.buttonA)
        try check(model.mode == .map && model.mapParkIndex == nil && model.exploreCode == ground.code,"cancel change park")
        print("PASS • Pro 3 race and Mendocino pause, repeat, shortcuts, settings, map return, mapped faces, activities and zoom")
    }

    static func verifyCompact() throws {
        let a = GCController.withExtendedGamepad(), b = GCController.withExtendedGamepad()
        guard let zero = a.extendedGamepad, let full = b.extendedGamepad, let select = zero.buttonOptions else {
            throw ParkContentError.invalid("Missing compact controller fixture")
        }
        let model = Dashboard(trip:Trip())
        model.saveTrip = { _ in }
        let view = GameView(state:model)
        model.command = { [weak view] in view?.handle($0) }
        view.discover([a,b])
        var time = 0.0
        @discardableResult func read() -> (PBInput,PBInput) {
            time += 1/60
            return (view.controls(1/60,now:time,seat:0),view.controls(1/60,now:time,seat:1))
        }
        func tap(_ button:GCControllerButtonInput) {
            button.setValue(1); read()
            button.setValue(0); read()
        }
        func check(_ ok:Bool,_ what:String) throws {
            if !ok { throw ParkContentError.invalid("Compact pad • "+what) }
        }
        model.open(.tester)
        read()
        zero.leftShoulder.setValue(1); zero.rightShoulder.setValue(1)
        read(); read()
        try check(model.padSetup == .choose(.automatic) && model.padLayout == .automatic,"chooser committed on open")
        zero.leftShoulder.setValue(0); zero.rightShoulder.setValue(0)
        read()
        func move(_ x:Float,_ y:Float) {
            zero.dpad.setValueForXAxis(x,yAxis:y); read()
            zero.dpad.setValueForXAxis(0,yAxis:0); read()
        }
        move(0,-1); move(0,-1)
        tap(full.buttonA)
        try check(model.padSetup == .choose(.pro3) && model.testingSeat == 0,"other pad stole model picker")
        tap(zero.buttonMenu)
        try check(view.gamepad(0).kind == .pro3 && model.buttonLabel(.rt) == "R2","Pro 3 selection")
        zero.buttonA.setValue(1)
        zero.rightThumbstick.setValueForXAxis(-0.82,yAxis:0.44)
        zero.rightTrigger.setValue(0.81)
        read()
        try check(model.reading.keys == [.accept,.rt] && model.reading.right.x < -0.6,"Pro 3 full input")
        zero.buttonA.setValue(0)
        zero.rightThumbstick.setValueForXAxis(0,yAxis:0)
        zero.rightTrigger.setValue(0)
        read()
        tap(select); tap(zero.buttonB); tap(full.buttonX)
        try check(model.testingSeat == 0 && model.padMatch == nil,"partial match committed")
        tap(zero.buttonMenu)
        try check(model.padSetup == .test && view.gamepad(0).faces == .direct,"match cancellation")
        tap(select); tap(zero.buttonB); tap(zero.buttonA); tap(zero.buttonY); tap(zero.buttonX)
        try check(model.padMatch == .swapped && view.gamepad(0).faces == .swapped,"four buttons applied")
        try check(view.gamepad(1).faces == .direct,"button match crossed seats")
        model.chooseController()
        tap(zero.buttonA)
        try check(model.padSetup == .test && model.padLayout == .pro3,"rematched B cancels chooser")
        tap(select); tap(select)
        try check(view.gamepad(0).faces == .direct && model.padMatch == nil && model.padLayout == .pro3,"reset kept model")
        view.gamepad(1).choose(.ps5,match:.swapped)
        tap(select); tap(zero.buttonB)
        view.discover([b])
        try check(view.gamepad(0).kind == .ps5 && view.gamepad(0).faces == .swapped,"lost remaining controller’s session match")
        try check(model.padSetup == .test && model.padMatch == .swapped && model.padKind == .ps5,"discard incomplete match on disconnect")
        view.discover([]); view.discover([a,b]); read()
        model.chooseController()
        move(0,1); move(1,0); move(1,0)
        tap(zero.buttonA)
        try check(model.padLayout == .zero2 && view.gamepad(0).kind == .zero2 && !view.gamepad(1).kind.isCompact,"tester layout crossed seats")
        print("PASS • Choose controller, Pro 3 full inputs, face rematch, reset, second-pad isolation and disconnect")
        tap(zero.buttonMenu)
        try check(model.mode == .desk,"Start exits tester")
        zero.leftThumbstick.setValueForXAxis(1,yAxis:0.004); read()
        zero.leftThumbstick.setValueForXAxis(0,yAxis:0); read()
        try check(model.focus == 1 && model.trip.course == 0,"desk navigation")
        tap(zero.buttonB)
        try check(model.mode == .destinations,"printed A opens Explore")
        tap(zero.buttonA)
        try check(model.mode == .desk,"printed B goes back")
        tap(select)
        try check(model.outings.panel == .roads,"Select opens road trips")
        tap(zero.buttonA)
        model.outings.panel = nil
        model.splitSetup = true
        model.screen(.lobby)
        tap(zero.buttonB); tap(full.buttonA)
        try check(model.ready == [true,true],"mixed lobby ready")
        view.race = try RaceSession(code:"JOTR",driver:1,secondDriver:5)
        model.secondary = Dashboard(trip:Trip())
        model.screen(.driving)
        view.neutral(); read()
        zero.leftThumbstick.setValueForXAxis(-1,yAxis:1)
        full.buttonB.setValue(1)
        full.leftThumbstick.setValueForXAxis(0.59,yAxis:0)
        view.discover([b,a])
        for _ in 0..<50 {
            let (first,second) = read()
            try check(first.throttle == 1 && first.steer == -1 && first.brake == 0 && first.boost == 0 &&
                      second.throttle == 0 && second.brake == 1 && second.steer > 0.5 && second.steer < 0.55,
                      "diagonal drive or independent analog steering")
        }
        try check(model.cameraIndex == 0 && view.race?.hud.watching == false,"D-pad triggered a shortcut")
        zero.leftThumbstick.setValueForXAxis(0,yAxis:-1)
        let reverse = read().0
        try check(reverse.throttle == 0 && reverse.brake == 1 && view.race?.hud.watching == false,"reverse")
        zero.leftThumbstick.setValueForXAxis(0,yAxis:0)
        zero.buttonB.setValue(1); zero.buttonX.setValue(1)
        zero.leftShoulder.setValue(1); zero.rightShoulder.setValue(1)
        let race = read().0
        try check(race.throttle == 1 && race.boostPressed == 1 && race.itemPressed == 1 && race.jumpPressed == 1,"gas, boost, item and drift")
        zero.buttonB.setValue(0); zero.buttonX.setValue(0)
        zero.leftShoulder.setValue(0); zero.rightShoulder.setValue(0)
        read()
        select.setValue(1); read()
        tap(zero.buttonY)
        select.setValue(0); read()
        try check(model.cameraIndex == 1 && model.mode == .driving,"view without map")
        tap(zero.buttonMenu)
        try check(model.mode == .paused,"pause")
        zero.leftThumbstick.setValueForXAxis(0,yAxis:-1); read()
        zero.leftThumbstick.setValueForXAxis(0,yAxis:0); read()
        try check(model.pauseRow == .restart,"navigate pause with the D-pad")
        tap(zero.buttonA)
        try check(model.mode == .driving,"printed B resumes")
        tap(zero.buttonMenu)
        tap(zero.buttonMenu)
        try check(model.mode == .driving,"resume")
        print("PASS • Zero 2 in Test Controller, desk, Explore, mixed lobby and race, shortcuts and pause")
    }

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
        view.gamepad(1).choose(.pro3)
        view.updatePadNames()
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
        let carried = read()
        guard carried.0.throttle == 0,carried.1.brake == 0,carried.1.jump == 0 else {
            throw ParkContentError.invalid("A pedal or drift crossed the reconnect boundary")
        }
        left.leftThumbstick.setValueForXAxis(0,yAxis:0)
        right.leftThumbstick.setValueForXAxis(0,yAxis:0)
        left.buttonA.setValue(0); right.buttonB.setValue(0)
        right.rightShoulder.setValue(0)
        read()
        right.buttonA.setValue(1); right.buttonX.setValue(1); right.buttonY.setValue(1)
        let pro = read()
        guard pro.0.throttle == 0, pro.1.throttle == 1, pro.1.brake == 0, pro.1.boostPressed == 1,
              view.secondLook, !view.lookBack, view.gamepad(1).layout == .pro3 else {
            throw ParkContentError.invalid("Pro 3 pedals, look back and boost after other player rejoined")
        }
        right.buttonA.setValue(0); right.buttonX.setValue(0); right.buttonY.setValue(0)
        read()
        right.leftShoulder.pressedChangedHandler?(right.leftShoulder,1,true)
        right.leftShoulder.pressedChangedHandler?(right.leftShoulder,0,false)
        let tap = read()
        guard tap.0.itemPressed == 0, tap.1.itemPressed == 1, read().1.itemPressed == 0 else {
            throw ParkContentError.invalid("A sub-frame shoulder tap was lost, repeated or crossed seats")
        }
        model.command = { [weak view] in view?.handle($0) }
        right.buttonMenu.setValue(1); read()
        right.buttonMenu.setValue(0); read()
        right.dpad.setValueForXAxis(0,yAxis:-1); read()
        right.dpad.setValueForXAxis(0,yAxis:0); read()
        guard model.pauseRow == .restart, model.pauseSeat == 1 else {
            throw ParkContentError.invalid("P2 could not navigate pause")
        }
        left.buttonB.setValue(1); read()
        left.buttonB.setValue(0); read()
        guard model.mode == .driving else { throw ParkContentError.invalid("P1 could not resume P2 pause") }
        view.discover([a])
        view.resume()
        read()
        view.keys = [13,0,126]
        view.boost = true
        view.raceAction(14); view.raceAction(49)
        let mixed = read()
        view.raceAction(5)
        guard mixed.0.throttle == 0, mixed.0.jump == 0, mixed.0.steer == 0, mixed.0.boost == 0,
              mixed.1.throttle == 1, mixed.1.jumpPressed == 1, mixed.1.steer == -1, mixed.1.boost == 1,
              mixed.1.itemPressed == 1, view.mixes[1].look.y > 0, view.mixes[0].look == .zero,
              view.race?.hud.watching == false, view.race?.secondHUD?.watching == true else {
            throw ParkContentError.invalid("Keyboard and mouse controls did not follow the unoccupied seat")
        }
        view.raceAction(5)
        view.discover([])
        view.resume()
        read()
        view.keys = [13,0,125,124,43]
        let shared = read()
        guard shared.0.throttle == 1, shared.0.steer == -1, shared.0.jump == 0,
              shared.1.brake == 1, shared.1.steer == 1, shared.1.jump == 1 else {
            throw ParkContentError.invalid("Shared keyboard crossed seats")
        }
        print("PASS • Two pads, sub-frame taps, pause, rejoin, mixed devices and shared keyboard.")
    }
}

extension GameView {
    /// The drawable callback records actual screen presentation. A movie
    /// with evenly spaced timestamps cannot tell us about missed refreshes.
    fileprivate func verifyPacing() async throws {
        state.trip.muted = true
        state.trip.rumble = false
        state.trip.lastRow = true
        state.trip.format = 1
        state.trip.rendering = benchmark4K ? .native4K : CommandLine.arguments.contains("--performance") ? .performance :
            (CommandLine.arguments.contains("--retina") ? .high : .balanced)
        try await Task.sleep(for:.milliseconds(390))
        let args=CommandLine.arguments
        if args.contains("--utah") {
            try await verifyDistrictPacing(.cedar)
            return
        }
        if let i=args.firstIndex(of:"--district") {
            guard args.indices.contains(i+1), let district=DesertDistrict.find(args[i+1]), benchmark4K else {
                throw ParkContentError.invalid("Choose --district CODE and --4k")
            }
            try await verifyDistrictPacing(district)
            return
        }
        let trip=DesertDistrict.reviewTrip(args)
        let stages=args.contains("--stages") || trip != nil
        var codes=trip?.races ?? (stages ? RaceRoute.stages : ["JOTR","YOSE","OLYM"])
        if let i=args.firstIndex(of:"--course") {
            guard args.indices.contains(i+1),codes.contains(args[i+1]) else { throw ParkContentError.invalid("Unrecognized pacing course") }
            codes=[args[i+1]]
        }
        if stages && !benchmark4K { throw ParkContentError.invalid("Stage review needs --4k") }
        state.splitSetup=args.contains("--split")
        for (run,code) in codes.enumerated() {
            guard let index = Course.all.firstIndex(where:{ $0.code == code }) else { throw ParkContentError.invalid(code) }
            state.trip.course = index
            load(.launchRace)
            for _ in 0..<300 {
                if state.mode == .driving && (race?.raceTime ?? 0) >= 1 { break }
                if case .failed(let message) = state.mode { throw ParkContentError.invalid(message) }
                try await Task.sleep(for:.milliseconds(100))
            }
            guard state.mode == .driving, (race?.raceTime ?? 0) >= 1 else {
                throw ParkContentError.invalid(code+" • race did not start or lost focus")
            }
            if state.splitSetup {
                guard race?.isSplit==true && state.secondary?.race != nil else { throw ParkContentError.invalid("Missing second driver") }
                race?.toggleAutomatic(seat:0)
                try await Task.sleep(for:.seconds(3))
                race?.toggleAutomatic(seat:1)
            }
            try await measurePacing(code+(state.splitSetup ? " × 2":""),run:run,seconds:stages ? 16:6)
            if DesertDistrict.find(code)?.isRidge == true {
                guard renderer?.ridge != nil,ground?.ridge != nil else {
                    throw ParkContentError.invalid("Missing regional scenery on "+code)
                }
            } else if stages && race?.route.isStage==true {
                let streams=[renderer?.territory,renderer?.secondTerritory].compactMap { $0 }
                guard streams.count==(state.splitSetup ? 2:1),
                      streams.allSatisfy({ $0.lastError==nil && $0.draws.towerCount>0 && $0.builds>1 }) else {
                    throw ParkContentError.invalid("Stage streaming stalled on "+code)
                }
            }
        }
    }

    /// Keep the actual view, HUD, driver, camera, asset worker and drawable
    /// in the loop. A short offscreen shot never crosses a terrain boundary.
    private func verifyDistrictPacing(_ district:DesertDistrict) async throws {
        state.exploreCode = district.code
        guard let atlas = state.parkAtlas, atlas.stops.count == district.stops else {
            throw ParkContentError.invalid("Incomplete atlas "+district.code)
        }
        let starts = CommandLine.arguments.contains("--all-starts") ? Array(atlas.stops.indices) :
            district.isRidge ? atlas.guides.map(\.stop) :
            (district.hasStage ? [0,1,atlas.stops.count-1]:[0,3,7])
        for index in starts {
            let stop = atlas.stops[index]
            let guided=atlas.canGuide(index)
            state.visitMode=guided ? 2:0
            guard let row=state.regionalEntries.firstIndex(where:{ $0.i==index }) else {
                throw ParkContentError.invalid("Missing arrival "+stop.name)
            }
            state.selectArrival(row-state.arrivalIndex)
            load(.explore)
            for _ in 0..<300 {
                if state.mode == .driving, let s = state.explore, !guided || s.tourMetres >= 4 { break }
                if case .failed(let message) = state.mode { throw ParkContentError.invalid(message) }
                try await Task.sleep(for:.milliseconds(100))
            }
            guard state.mode == .driving, let s = state.explore,
                  guided ? s.regionalGuide?.stop==index : simd_distance(s.absolute,stop.point)<6 else {
                throw ParkContentError.invalid("Failed to start at "+stop.name)
            }
            let start = s.tourMetres, origin=s.absolute
            if district.isRidge {
                guard ground?.ridge != nil,renderer?.ridge != nil else {
                    throw ParkContentError.invalid("Missing regional terrain at "+stop.name)
                }
                if !guided { keys.insert(13) }
                try await measurePacing(stop.name,run:index,seconds:16)
                keys.remove(13)
                let metres = guided ? s.tourMetres-start:simd_distance(origin,s.absolute)
                // Some free starts look straight at an overlook wall.
                guard s.touring==guided, !guided || s.running, metres>(guided ? 48:0.5),
                      ground?.ready(s.position)==true, (renderer?.ridge?.instanceCount ?? 0)>0 else {
                    throw ParkContentError.invalid("Stopped at "+stop.name+" • "+s.notice)
                }
                print("PASS • \(stop.name) • \(Int(metres)) m • regional terrain")
                continue
            }
            guard let stream=renderer?.territory,stream.draws.towerCount == (district.hasStage ? 1:15) else {
                throw ParkContentError.invalid("Missing streamed terrain at "+stop.name)
            }
            let builds=stream.builds
            if !guided { keys.insert(13) }
            try await measurePacing(stop.name,run:index,seconds:16)
            keys.remove(13)
            let metres = guided ? s.tourMetres-start:simd_distance(origin,s.absolute)
            guard (!guided || s.running), s.touring==guided, metres>70, stream.builds>builds,
                  stream.lastError==nil, stream.draws.towerCount>0,
                  ground?.ready(s.position)==true else {
                throw ParkContentError.invalid("Terrain handoff at "+stop.name+" • "+(stream.lastError ?? s.notice))
            }
            print("PASS • \(stop.name) • \(Int(metres)) m driven • \(stream.builds-builds) terrain builds")
        }
    }

    private func measurePacing(_ code:String,run:Int,seconds:Double) async throws {
        if benchmark4K && drawableSize != CGSize(width:3840,height:2160) {
            throw ParkContentError.invalid("Expected a full UHD drawable")
        }
        presentationTimes.removeAll(keepingCapacity:true)
        measuredTextures.removeAll(keepingCapacity:true)
        gpuTimes.removeAll(keepingCapacity:true)
        missedCommands=0
        presentationRun = run
        try await Task.sleep(for:.seconds(seconds))
        presentationRun = nil
        let trace = presentationTimes.sorted { $0.time < $1.time }
        let times = trace.map(\.time)
        gpuTimes.sort()
        guard !gpuTimes.isEmpty else { throw ParkContentError.invalid("No GPU timings for "+code) }
        print(String(format:"%@ • textures %@ • %d commands, %d skipped • GPU median %.2f ms, p95 %.2f ms",
                     code,measuredTextures.sorted().joined(separator:", "),gpuTimes.count,missedCommands,
                     gpuTimes[gpuTimes.count/2],gpuTimes[gpuTimes.count*95/100]))
        guard (!benchmark4K || measuredTextures==["3840x2160"]), abs(times.count-gpuTimes.count)<=5,
              gpuTimes.allSatisfy({ $0.isFinite && $0>0 }) else {
            throw ParkContentError.invalid(code+" • drawable size or GPU timing mismatch")
        }
        guard state.mode == .driving, times.count >= 60, let first = times.first, let last = times.last, last-first > seconds-0.5 else {
            throw ParkContentError.invalid(code+" • incomplete live presentation trace")
        }
        let intervals = zip(times.dropFirst(),times).map { ($0-$1)*1000 }.sorted()
        func pct(_ f:Double) -> Double { intervals[Int(Double(intervals.count-1)*f)] }
        var error = [Double]()
        for (a,b) in zip(trace,trace.dropFirst()) {
            error.append(1000 * abs((b.time-a.time) - (b.simulation-a.simulation)))
        }
        error.sort()
        let late = intervals.filter { $0 > 25 }.count
        if CommandLine.arguments.contains("--frame-times") {
            print("requested,acquired,presented,simulation,terrain")
            for frame in trace {
                print(String(format:"%.6f,%.6f,%.6f,%.6f,%d",frame.requested,frame.acquired,frame.time,frame.simulation,frame.terrain))
            }
        }
        print(String(format:"%@ • %d × %d • %d presents • %.1f fps • p50 %.2f, p95 %.2f, p99 %.2f, max %.2f ms • %d over 25 ms • motion error p95 %.2f ms",
                     code,Int(drawableSize.width),Int(drawableSize.height),times.count,Double(intervals.count)/(last-first),
                     pct(0.5),pct(0.95),pct(0.99),pct(1),late,error[error.count*95/100]))
    }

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
        func preview(_ name:String) async throws {
            let args = CommandLine.arguments
            guard let at=args.firstIndex(of:"--activity-previews"),args.indices.contains(at+1),
                  let layer=subviews.first(where:{ $0 is TransparentOverlay }) else { return }
            let folder=URL(fileURLWithPath:args[at+1],isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try await Task.sleep(for:.milliseconds(380))
            guard let pixels=layer.bitmapImageRepForCachingDisplay(in:layer.bounds) else { throw ParkContentError.invalid("Preview bitmap") }
            layer.cacheDisplay(in:layer.bounds,to:pixels)
            try pixels.representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent(name+".png"))
        }
        try await Task.sleep(for:.milliseconds(390))
        try check(window?.isKeyWindow == true && window?.firstResponder === self,"Game input focus")
        if let trip=DesertDistrict.reviewTrip(CommandLine.arguments) {
            try check(benchmark4K && drawableSize==CGSize(width:3840,height:2160),"Series review needs --4k")
            func stop(_ row:Int) throws {
                try check(state.mode == .desk,"Return to desk")
                try key(46)
                guard let index=outings.trips.catalog?.trips.firstIndex(where:{ $0.id==trip.id })
                    else { throw ParkContentError.invalid("No trip on the map") }
                for _ in 0..<index { try key(125) }
                try key(36)
                for _ in 0..<row { try key(125) }
                try check(outings.trips.stop==row && outings.panel == .roads,"Trip itinerary")
            }
            for (i,d) in trip.visits.enumerated() {
                let code=d.code
                try stop(i)
                try check(outings.trips.selected.explore==code,"Choose "+code)
                try key(36)
                try check(outings.trips.survey?.place.code==code,"Terrain "+code)
                try key(124)
                try check(outings.trips.survey?.stop==1,"Read profile "+code)
                try key(53)
                try key(16)
                try await waitFor(.driving)
                guard let s=state.explore,let atlas=s.atlas,let guide=atlas.guides.first else {
                    throw ParkContentError.invalid("Missing ridge atlas "+code)
                }
                try check(atlas.code==code && renderer?.ridge != nil && s.hasRangerCases,"Explore "+code)
                let origin=s.position
                try key(13,hold:true)
                try await Task.sleep(for:.seconds(1.2))
                try key(13)
                try check(simd_distance(s.position,origin)>1,"Free drive "+code)
                try key(46)
                try check(state.mode == .map && s.atlasOpen,"Atlas "+code)
                s.focusStop(guide.stop,zoom:true)
                try key(5)
                try await waitFor(.driving)
                try await Task.sleep(for:.seconds(1.2))
                try check(s.touring && s.regionalGuide?.stop==guide.stop && s.tourMetres>2,"Take a guide "+code)
                try key(13,hold:true)
                try await Task.sleep(for:.milliseconds(350))
                try key(13)
                try check(!s.touring,"Take over "+code)
                try key(37)
                try check(outings.panel == .book && state.fieldbook?.page == .cases && state.fieldbook?.cases.count==5,"Ranger letters "+code)
                try key(53)
                try await waitFor(.driving)
                try key(16); try key(36)
                try check(outings.panel == .passport && outings.cards.count==d.stops+1,"Passport "+code)
                try key(53); try key(53)
                try key(48)
                let parked=s.position
                try key(13,hold:true)
                try await Task.sleep(for:.milliseconds(550))
                try key(13)
                try check(visit?.flight != nil && visit?.postmark().park==code && s.position==parked,"Camera "+code)
                try key(48); try key(11)
                try stop(i)
                let track=d.courseCode
                try key(7)
                try await waitFor(.driving)
                try check(state.course.code==track && race?.hud.isStage==d.hasStage,"Race "+track)
                try key(13,hold:true)
                try await Task.sleep(for:.seconds(4.5))
                try key(13)
                try check(state.speed>0,"Take the grid "+track)
                try key(53); try key(11)
                print("PASS • "+code+" • 4K map, relief, Explore, guide, manual, ranger, passport, camera and "+track+" race")
            }
            return
        }
        if CommandLine.arguments.contains("--mojave") {
            try check(benchmark4K && drawableSize==CGSize(width:3840,height:2160),"Mojave needs --4k")
            func itinerary(_ row:Int) throws {
                try check(state.mode == .desk,"Return to desk")
                try key(46); try key(36)
                for _ in 0..<row { try key(125) }
                try check(outings.trips.stop==row && outings.panel == .roads,"Mojave itinerary")
            }
            for (i,code) in DesertDistrict.all.filter(\.hasStage).map(\.code).enumerated() {
                try itinerary(i+1)
                try check(outings.trips.selected.explore==code,"Explore shortcut "+code)
                try key(16)
                try await waitFor(.driving)
                guard let s=state.explore,let atlas=s.atlas,let guide=atlas.guides.first,
                      let stream=renderer?.territory else { throw ParkContentError.invalid("Missing terrain "+code) }
                try check(atlas.code==code && s.inDesert && stream.draws.towerCount==1,"Explore "+code)
                let origin=s.position
                try key(13,hold:true)
                try await Task.sleep(for:.seconds(1.4))
                try key(13)
                try check(simd_distance(s.position,origin)>1,"Free drive "+code)
                try key(46)
                try check(state.mode == .map && s.atlasOpen,"Atlas "+code)
                s.focusStop(guide.stop,zoom:true)
                try key(5)
                try await waitFor(.driving)
                try await Task.sleep(for:.seconds(1.6))
                try check(s.touring && s.regionalGuide?.stop==guide.stop && s.tourMetres>2,"Take a guide "+code)
                try key(13,hold:true)
                try await Task.sleep(for:.milliseconds(350))
                try key(13)
                try check(!s.touring,"Take over "+code)
                try key(16); try key(36)
                try check(outings.panel == .passport && outings.cards.count==atlas.stops.count+1,"Passport "+code)
                try key(53); try key(53)
                try key(48)
                let parked=s.position
                try key(13,hold:true)
                try await Task.sleep(for:.milliseconds(550))
                try key(13)
                try check(visit?.flight != nil && visit?.postmark().park==code && s.position==parked,"Camera "+code)
                try key(48)
                try check(visit?.flight==nil && s.position==parked && stream.lastError==nil,"Parked return "+code)
                try key(11)
                try itinerary(i+1)
                try key(7)
                try await waitFor(.driving)
                try check(state.course.code==code && race?.hud.isStage==true && renderer?.territory != nil,"Race shortcut "+code)
                try key(13,hold:true)
                try await Task.sleep(for:.seconds(4.5))
                try key(13)
                try check(state.speed>0,"Stage launch "+code)
                try key(53); try key(11)
                print("PASS • "+code+" • 4K itinerary, free drive, atlas, guide, takeover, passport, camera and race")
            }
            try key(19); try key(36)
            try check(state.mode == .lobby && state.splitSetup && state.course.code=="ARTD","Artists Drive two-player lobby")
            try key(49); try key(36); try key(36)
            try await waitFor(.driving)
            try key(13,hold:true); try key(126,hold:true)
            try await Task.sleep(for:.seconds(5.2))
            try check(race?.isSplit==true && state.speed>0 && (state.secondary?.speed ?? 0)>0 &&
                      renderer?.territory != nil && renderer?.secondTerritory != nil &&
                      drawableSize==CGSize(width:3840,height:2160),"Two live stage seats")
            try key(53)
            try check(state.mode == .paused,"Both clocks paused")
            print("PASS • 4K two-player stage from lobby to acceleration and pause")
            return
        }
        if CommandLine.arguments.contains("--utah") {
            try key(14)
            try check(state.mode == .destinations,"Explore desk")
            for _ in ExploreStop.all.indices where state.exploreCode != "VOGS" { try key(124) }
            try check(state.exploreCode == "VOGS" && state.arrivals.count == 10,"Cedar Mesa menu")
            try key(33); try key(33); try key(33)
            try check(state.selectedRegionStop?.mode == "dugway","Dugway Summit selection")
            try key(36)
            try await waitFor(.driving)
            guard let s=state.explore,let stream=renderer?.territory else { throw ParkContentError.invalid("Utah visit") }
            if benchmark4K {
                try check(drawableSize == CGSize(width:3840,height:2160),"Expected a full UHD drawable")
                print("Utah window • 3840 × 2160")
            }
            try check(s.inUtah && s.atlas?.code == "VOGS" && stream.draws.towerCount==15,"Live Utah skyline")
            let start=s.position
            try key(13,hold:true)
            try await Task.sleep(for:.seconds(1.65))
            try key(13)
            try check(simd_distance(s.position,start)>1,"UT 261 manual throttle")
            try key(46)
            try check(state.mode == .map && s.atlasOpen,"Cedar Mesa map")
            s.focusStop(3,zoom:true)
            try await preview("Castle-Butte")
            try key(5)
            try await waitFor(.driving)
            try check(s.touring && s.regionalGuide?.stop==3,"Guided Castle Butte")
            try await Task.sleep(for:.seconds(1.75))
            try key(13,hold:true)
            try await Task.sleep(for:.milliseconds(250))
            try key(13)
            try check(!s.touring,"Manual takeover")
            try key(16); try key(36)
            try check(outings.panel == .passport && outings.cards.count == 11,"Utah Freestyle passport")
            try key(53); try key(53)
            try check(state.mode == .driving,"Resume after passport")
            try key(48)
            try await Task.sleep(for:.milliseconds(200))
            try check(visit?.flight != nil && visit?.postmark().park == "VOGS","Utah camera")
            try key(48)
            try check(visit?.flight == nil,"Return to the kart")
            try key(11)
            try key(46)
            outings.trips.openTrip(2)
            outings.trips.select(1)
            try await preview("Canyon-Country")
            try key(36)
            try await waitFor(.driving)
            try check(state.explore?.inUtah == true && state.selectedRegionStop?.mode == "gods","Valley of the Gods road trip")
            print("PASS • Cedar Mesa desk, summit drive, live atlas, Castle Butte guide and takeover, camera, Valley of the Gods from US map")
            return
        }
        try key(19); try key(36)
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
        try key(46)
        try check(outings.panel == .roads && outings.trips.pins.count == 10,"Country map")
        try key(36); try key(125)
        try check(outings.trips.stop == 1 && outings.trips.selected.race=="AMBO" &&
                  outings.trips.selected.explore=="AMBO" && state.mode == .desk,"Amboy in itinerary")
        if let study=outings.trips.study(at:1) {
            try key(36)
            guard let survey=outings.trips.survey, survey.place == study else {
                throw ParkContentError.invalid("Missing terrain preview")
            }
            func waitForTerrain() async throws {
                for _ in 0..<120 where survey.displayed != survey.lens && !survey.failed {
                    try await Task.sleep(for:.milliseconds(60))
                }
                try check(survey.displayed==survey.lens && !survey.failed &&
                          survey.frame?.image.width==3840 && survey.frame?.image.height==2160,"Terrain preview did not update")
            }
            try await waitForTerrain()
            try key(124)
            try check(survey.stop==1,"Next landmark")
            try key(7); try key(16)
            try check(survey.lens.wide && survey.lens.turn==1,"Region and orientation")
            try await waitForTerrain()
            try key(53)
            try check(outings.trips.survey==nil && outings.trips.stop==1 && outings.panel == .roads,"Return to route")
            print("PASS • Live 4K terrain preview, landmark, region, rotation and itinerary return")
        }
        try key(126); try key(16)
        try await waitFor(.driving)
        try check(state.explore?.isWalk == true,"Ranger trail")
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("PARKBOUND-Window-"+UUID().uuidString)
        photoDirectory = temporary
        defer { try? FileManager.default.removeItem(at:temporary) }
        let parked = state.explore?.position
        state.trip.weather = 0; state.trip.time = 1
        try key(48)
        try key(13,hold:true)
        try await Task.sleep(for:.milliseconds(1150))
        try check(state.cameraInfo != nil && visit?.flight?.altitude ?? 0 > 5 && state.explore?.position == parked,"Free camera")
        try key(31)
        for _ in 0..<30 where lastPhoto == nil { try await Task.sleep(for:.milliseconds(100)) }
        try check(lastPhoto.flatMap { NSImage(contentsOf:$0) } != nil,"Postcard")
        try key(13)
        try key(48)
        try check(state.cameraInfo == nil && state.explore?.position == parked,"Return from flight")
        try key(46); try key(38)
        for _ in 0..<50 where state.fieldbook?.loading == true { try await Task.sleep(for:.milliseconds(80)) }
        try check(state.fieldbook?.selected?.stamp != nil,"Geotagged album")
        try await preview("Postcards")
        try key(124); try key(16)
        try await preview("Photo map")
        try check(state.fieldbook?.page == .map && state.fieldbook?.selected?.stamp.favorite == true,"Photo map and favorite")
        try key(36)
        try check(state.mode == .driving && visit?.flight != nil && state.explore?.position == parked,"Restored free camera")
        try key(48)
        try key(16); try await preview("Activities"); try key(36)
        try check(outings.panel == .passport && outings.cards.count == 20,"Freestyle passport")
        try key(36); try check(outings.revealed,"Requested hint")
        try key(53); try key(125); try key(36)
        try check(state.fieldbook?.page == .cases && state.fieldbook?.cases.count == 5,"Case files")
        try await preview("Case files")
        for _ in 0..<40 where state.fieldbook?.loading == true { try await Task.sleep(for:.milliseconds(80)) }
        try key(124)
        guard let book=state.fieldbook else { throw ParkContentError.invalid("Fieldbook closed during reload") }
        try check(book.page == .assignments && !book.loading && book.jobs.count == 6 &&
                  book.job?.matches.first == 0 && book.selected?.stamp.favorite == true,
                  "Field assignments • \(book.jobs.count) jobs • \(book.photos.count) photos • loading \(book.loading)")
        try await preview("Assignments")
        try key(36)
        try check(state.fieldbook?.page == .album,"Open assigned photograph")
        try key(53)
        try await Task.sleep(for:.milliseconds(550))
        try key(33); try key(123)
        try check(outings.replay.active && outings.replay.cursor < outings.replay.duration,"Scrub recording")
        try key(8); try key(46)
        try check(outings.fixed && outings.replay.hasMark,"Locked shot and custom restart")
        let eye = fixedShot?.eye
        try key(14,hold:true); try await Task.sleep(for:.milliseconds(240)); try key(14)
        try check(eye != fixedShot?.eye && outings.replay.active,"Free replay camera")
        try key(53); try key(30)
        try check(!outings.replay.active && state.mode == .driving && driver?.replay.hasMark == true,"Return and retry")
        print("PASS • country to itinerary, playable stop, Explore launch, album, favorites, camera restore, passport, case files, rewind and retry.")
        try key(9)
        try check(state.explore?.walking == true,"Exit kart")
        try key(9)
        try check(state.explore?.walking == false,"Reenter kart")
        try key(37)
        try await Task.sleep(for:.milliseconds(270))
        try check(state.explore?.menuTab == 1 && state.mode == .map,"Journal")
        try key(53); try key(53)
        if let s=state.explore,let atlas=s.atlas,let stream=renderer?.territory {
            try key(46)
            try check(state.mode == .map && s.atlasOpen,"Regional atlas on M")
            try key(17)
            try check(state.mode == .map && !s.atlasOpen,"Trail guide on T")
            try key(8)
            try check(s.atlasOpen,"Return to park atlas")
            s.focusStop(14)
            try key(36)
            try await waitFor(.driving)
            try await Task.sleep(for:.milliseconds(350))
            try check(simd_distance(s.absolute,atlas.stops[14].point)<6 && !s.isWalk,"West entrance")
            let before=stream.generation,home=s.position
            try key(48)
            boost=true
            try key(13,hold:true)
            for _ in 0..<95 {
                try await Task.sleep(for:.milliseconds(100))
                if let at=visit?.flight?.point,simd_distance(home,at)>160 { break }
            }
            boost=false
            try key(13)
            try check(stream.generation>before && simd_distance(visit?.flight?.point ?? home,home)>124 && s.position==home,
                      "Asynchronous flight and rolling contacts")
            try key(48)
            try await Task.sleep(for:.milliseconds(260))
            try check(simd_distance(s.position,home)<0.08 && s.ground.ready(home),"Return to the parked kart")
            try key(46)
            try check(s.atlasOpen,"Travel from a distant start")
            s.focusStop(20)
            try key(37)
            try check(s.atlasCamp != nil,"Camp browser")
            try key(36)
            try await waitFor(.driving)
            try await Task.sleep(for:.milliseconds(300))
            try check(s.ground.ready(s.position) && s.pin != nil && s.camps.count==124,"Jumbo Rocks landing")
            try key(46)
            s.focusStop(11)
            try key(5)
            try await waitFor(.driving)
            try await Task.sleep(for:.milliseconds(900))
            try check(s.isRegionalDrive && s.running,"Guide from the park atlas")
            let cruise = driver?.pose.speed ?? 0
            try key(5)
            try check(!s.touring && s.ground.ready(s.position),"Take the wheel with G")
            try check(cruise>0.1 && abs((driver?.pose.speed ?? 0)-cruise)<0.05,"Keep momentum on guide handoff")
            try key(5)
            try check(s.isRegionalDrive && abs((driver?.pose.speed ?? 0)-cruise)<0.05,"Rejoin a guide without losing speed")
            try key(49,hold:true)
            try await Task.sleep(for:.milliseconds(230))
            try check(!s.touring,"Jump takes over a regional guide")
            try key(49)
            try key(18)
            try check(s.atLookout && s.isWalk,"Numbered lookout from the other district")
            print("PASS • live atlas, West Entrance, streamed flight, restored kart, campsite, drive handoff, rejoin and lookout.")
        }
        try key(11); try key(6)
        try await waitFor(.studio)
        try key(49)
        try await Task.sleep(for:.milliseconds(620))
        try check(state.studioCue == 0 && (driver?.pose.ticks ?? 0) > 5,"Studio gesture")
        print("PASS • live Metal window, two keyboard players, pause, resize, weather, map, flight, PNG postcard, walking, journal and studio.")
    }
}

extension GameView {
    /// Same event routing and draw submission as a local game. Controller
    /// snapshots allow deterministic digital edges without physical hardware.
    static func verifyFlight(output:URL, movie:Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let dimensions = ReplayCapture()
        let width = dimensions.width, height = dimensions.height
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.storageMode = .shared
        spec.usage = .renderTarget
        guard let metal = MTLCreateSystemDefaultDevice(), let target = metal.makeTexture(descriptor:spec),
              let photo = Postcard.texture(target) else { throw ParkContentError.invalid("Flight textures") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        let film = movie ? try ReplayMovie(url:output.appendingPathComponent("Explore.mp4"),width:width,height:height,fps:60):nil
        let codes = ExploreStop.all.map(\.code)
        for code in codes {
            try autoreleasepool {
                func check(_ condition:Bool,_ test:String) throws {
                    if !condition { throw ParkContentError.invalid("\(code) flight • "+test) }
                }
                let asset = try DriveAssets.load(driver:0,rivals:false,exploreCode:code)
                let r = try Renderer(device:metal,assets:asset)
                let state = Dashboard(trip:Trip())
                state.saveTrip = { _ in }
                state.exploreCode = code
                state.screen(.driving)
                let v = GameView(state:state)
                let drive = try Drive(ground:asset.ground,defaults:nil)
                let s = drive.explore
                if code=="VOGS" {
                    guard let stream=r.territory, let atlas=state.parkAtlas else { throw ParkContentError.invalid("Missing Cedar Mesa survey") }
                    stream.attach(s,atlas:atlas)
                    try stream.travel(s.start)
                    try stream.prepareCapture()
                    try check(drive.reset(),"Flight placement")
                    v.renderer=r
                    try check(VisitCamera(drive,state:state).postmark().valid,"Utah postcard location")
                }
                v.driver = drive
                state.explore = s
                state.image = asset.map
                v.ground = asset.ground
                v.visit = VisitCamera(drive,state:state)
                v.lastRelocation = s.relocation
                let controller = GCController.withExtendedGamepad()
                guard let pad = controller.extendedGamepad else { throw ParkContentError.invalid("Flight pad") }
                v.discover([controller])
                v.neutral()
                var time = 0.0
                var pose = drive.pose
                @MainActor func tick(_ count:Int = 1) {
                    for _ in 0..<count {
                        time += 1/60
                        let input = v.controls(1/60,now:time,seat:0)
                        if state.mode == .driving { pose = v.updateDrive(drive,1/60,input) }
                    }
                }
                @MainActor func draw(_ name:String? = nil, frame:Bool = false) throws {
                    guard name != nil || (frame && film != nil) else { return }
                    try autoreleasepool {
                        var camera = Chase()
                        camera.sight = v.visit?.sight
                        r.conditions = state.conditions
                        guard let command = try r.render(pose:pose,camera:camera,ground:asset.ground,descriptor:pass,
                                                         explore:s,postcard:name == nil ? nil:photo)
                        else { throw ParkContentError.invalid("Flight render skipped") }
                        command.waitUntilCompleted()
                        if let error = command.error { throw error }
                        guard let hud = dimensions.overlay(Overlay(state:state)) else { throw ParkContentError.invalid("Flight HUD") }
                        let rect = CGRect(x:0,y:0,width:width,height:height)
                        if frame { try film?.append(target) { $0.draw(hud,in:rect) } }
                        if let name {
                            let image = try Postcard.image(photo)
                            if name == "Air" {
                                let saved = try Postcard.save(image,code:code,to:output.appendingPathComponent("Postcards"))
                                try check(NSImage(contentsOf:saved) != nil,"PNG saved and read")
                            }
                            let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                            guard let ctx = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                                                    space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:flags) else {
                                throw ParkContentError.invalid("Flight capture")
                            }
                            ctx.draw(image,in:rect)
                            ctx.draw(hud,in:rect)
                            guard let cg = ctx.makeImage(),let bytes = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
                            else { throw ParkContentError.invalid("Flight composite") }
                            try bytes.write(to:output.appendingPathComponent(code+"-"+name+".png"))
                        }
                    }
                }
                tick(3)
                let start = s.position, book = s.book, original = v.visit!.rig.yaw
                v.keys.insert(124)
                tick(12)
                try check(abs(v.visit!.rig.yaw-original)>0.15 && s.position == start,"Arrow looks without steering")
                v.keys.removeAll()
                v.center()
                tick(80)
                pad.dpad.setValueForXAxis(0,yAxis:1)
                tick(10)
                pad.dpad.setValueForXAxis(0,yAxis:0)
                tick()
                try check(v.visit!.rig.driverView && v.visit?.flight == nil,"Tap D-pad up for driver view")
                try draw("Cockpit")
                v.visitAction(6)
                s.signal("")
                tick(18)
                v.keys.insert(13)
                tick(20)
                v.keys.removeAll()
                let parked = s.position
                try check(simd_distance(parked,start)>0.1,"Drive before launching")
                for i in 0..<180 {
                    if i == 0 { pad.dpad.setValueForXAxis(0,yAxis:1) }
                    if i == 33 { pad.dpad.setValueForXAxis(0,yAxis:0) }
                    if i == 44 { pad.leftThumbstick.setValueForXAxis(0.16,yAxis:0.71) }
                    if i == 62 { pad.rightThumbstick.setValueForXAxis(0.39,yAxis:0.18) }
                    if i == 115 { pad.rightThumbstick.setValueForXAxis(0,yAxis:0) }
                    if i == 138 { pad.leftThumbstick.setValueForXAxis(0,yAxis:0) }
                    tick()
                    if i==33 { try check(v.visit?.flight != nil,"Hold D-pad up for flight") }
                    if i==26 { try draw("Ground") }
                    try draw(i == 166 ? "Air":nil,frame:true)
                }
                guard let flight = v.visit?.flight else { throw ParkContentError.invalid("No aerial camera") }
                try check(flight.altitude>2 && flight.altitude<=126.01 && simd_distance(flight.point,s.position)>2,"Lift and strafe")
                let parkedAfterHold = flight.parked
                try check(s.position == parkedAfterHold && s.book == book && drive.pose.speed == 0,"Flight moved the player or journal")
                pad.rightShoulder.setValue(1)
                tick(24)
                pad.rightShoulder.setValue(0)
                try check(v.visit!.flight!.level>flight.level+1,"RB rises")
                let raised = v.visit!.flight!.level
                pad.leftShoulder.setValue(1)
                tick(43)
                pad.leftShoulder.setValue(0)
                try check(v.visit!.flight!.level<raised-1,"LB descends")
                v.visitAction(24)
                tick(24)
                try check(v.visit!.flight!.zoom>1.1,"Zoom")
                v.sight(0,1.55)
                tick(45)
                try check(v.visit!.flight!.target == nil,"Sky rejected")
                v.visitAction(36)
                try check(v.visit?.flight != nil && s.position == parkedAfterHold,"Invalid landing held")
                v.visitAction(15)
                tick(50)
                v.sight(0,-0.92)
                tick(40)
                if v.visit!.flight!.target != nil {
                    pad.buttonY.setValue(1); tick(); pad.buttonY.setValue(0); tick()
                    try check(s.pin != nil && s.position == parkedAfterHold,"Y sets a pin")
                }
                pad.buttonB.setValue(1); tick(); pad.buttonB.setValue(0); tick()
                try check(v.visit?.flight == nil && s.position == parkedAfterHold && s.book == book,"Return without travel")
                v.visitAction(48)
                v.sight(0,-0.9)
                tick(115)
                for _ in 0..<140 where v.visit!.flight!.landing == nil {
                    v.keys = [2]; tick(2)
                }
                guard let q = v.visit?.flight?.landing else { throw ParkContentError.invalid(code+" no safe target") }
                v.keys = [13]
                pad.buttonA.setValue(1); tick(16)
                try check(v.visit?.flight == nil && simd_distance(s.position,q)<0.05 && abs(drive.pose.speed)<0.01,"A lands, held motion rearmed")
                v.keys = []; pad.buttonA.setValue(0); tick()
                v.visitAction(32)
                tick()
                try check(simd_distance(s.position,parkedAfterHold)<0.01,"Undo flight travel")
                let compact = code == "JOTR" || code == "VOGS"
                if compact {
                    guard let select = pad.buttonOptions else { throw ParkContentError.invalid("Missing Select") }
                    v.gamepad(0).choose(.zero2); v.updatePadNames(); tick()
                    state.command = { [weak v] in v?.handle($0) }
                    s.dismissMap = { [weak v] in v?.resume() }
                    try draw("Compact-drive")
                    select.setValue(1); tick()
                    pad.buttonB.setValue(1); tick()
                    select.setValue(0); tick()
                    pad.buttonB.setValue(0); tick()
                    try check(s.walking && state.mode == .driving,"Select + printed A steps out without opening map")
                } else { v.visitAction(9) }
                let foot = s.position
                if compact { pad.leftThumbstick.setValueForXAxis(0.004,yAxis:1) }
                else { v.keys = [13] }
                tick(40)
                pad.leftThumbstick.setValueForXAxis(0,yAxis:0)
                v.keys = []
                try check(s.walking && simd_distance(foot,s.position)>0.05 && v.visit?.flight == nil,"Move on foot")
                try draw("Foot")
                if compact, let select = pad.buttonOptions {
                    tick(3)
                    select.setValue(1); tick()
                    pad.buttonY.setValue(1); tick(34)
                    pad.buttonY.setValue(0); tick()
                    select.setValue(0); tick(12)
                    guard let drone = v.visit?.flight else { throw ParkContentError.invalid("Select + hold X did not launch") }
                    let parked = s.position
                    pad.leftThumbstick.setValueForXAxis(0,yAxis:1)
                    pad.rightShoulder.setValue(1); tick(35)
                    pad.leftThumbstick.setValueForXAxis(0,yAxis:0)
                    pad.rightShoulder.setValue(0); tick(20)
                    try check(v.visit!.flight!.level > drone.level && simd_distance(drone.point,v.visit!.flight!.point)>1,"D-pad flight and R lift")
                    let yaw = v.visit!.flight!.yaw
                    pad.buttonY.setValue(1); tick()
                    pad.leftThumbstick.setValueForXAxis(1,yAxis:0); tick(17)
                    try check(v.mixes[0].travel == .zero && abs(v.visit!.flight!.yaw-yaw)>0.1,"Look independent of motion")
                    pad.leftThumbstick.setValueForXAxis(0,yAxis:0); tick()
                    pad.buttonY.setValue(0); tick()
                    try check(!v.wantPostcard && state.mode == .driving && s.position == parked,"Look triggered a photo, map or move")
                    try draw("Compact-flight")
                    pad.buttonY.setValue(1); tick()
                    pad.buttonY.setValue(0); tick()
                    try check(v.wantPostcard,"Tap printed X for postcard")
                    v.wantPostcard = false
                    pad.buttonA.setValue(1); tick()
                    pad.buttonA.setValue(0); tick()
                    try check(v.visit?.flight == nil && s.walking && s.position == parked,"Printed B exits flight")
                    if s.isWalk {
                        select.setValue(1); tick()
                        pad.buttonX.setValue(1); tick(33)
                        pad.buttonX.setValue(0); select.setValue(0); tick()
                        try check(state.mode == .map && s.journalOpen,"Select + hold Y opens journal")
                        try draw("Compact-journal")
                        v.mapAction(53); v.mapAction(53); tick()
                    } else if s.atlas != nil {
                        select.setValue(1); tick()
                        select.setValue(0); tick(3)
                        try check(state.mode == .map && s.atlasOpen,"Select opens atlas")
                        let index = s.atlasStop
                        pad.leftThumbstick.setValueForXAxis(0,yAxis:-1); tick()
                        pad.leftThumbstick.setValueForXAxis(0,yAxis:0); tick()
                        try check(index != s.atlasStop,"D-pad selects atlas row")
                        try draw("Compact-atlas")
                        pad.buttonA.setValue(1); tick()
                        pad.buttonA.setValue(0); tick()
                        try check(state.mode == .driving,"Printed B closes atlas")
                    }
                    v.gamepad(0).choose(.automatic); v.updatePadNames(); tick()
                    print("PASS • \(code) compact walk, free camera, postcard, return and map")
                }
                if code == "JUMB" {
                    v.openMap()
                    s.focusCamp(13)
                    try check(s.camps.count == 124 && s.campsite?.number == 14,"Campground site 14")
                    try draw("Camp")
                    try check(s.visitCamp(13) && s.pin != nil,"Roadside arrival")
                    v.resume()
                }
                if s.isWalk {
                    pad.dpad.setValueForXAxis(0,yAxis:-1)
                    tick(30)
                    try check(state.mode == .map && s.journalOpen,"Hold D-pad down for journal")
                    pad.dpad.setValueForXAxis(0,yAxis:0)
                    v.mapAction(53); v.mapAction(53); tick()
                    v.visitAction(18)
                    tick(12)
                    try check(s.atLookout,"First guided view")
                    try draw("Lookout")
                    v.visitAction(36); tick()
                    try check(!s.touring,"Take over at a view")
                }
                print("\(code) • Flight, pin, return, safe landing, undo, foot travel and postcard passed.")
            }
        }
        try film?.finish()
        print("PASS • real controller reader, keyboard bindings, \(codes.count) destinations, Metal and PNG.")
    }
}

// MARK: Explore activities and time-shifted driving
extension GameView {
    private var outings: Outings { state.outings }
    private func resetPanels() {
        outings.panel = nil; state.fieldbook = nil; outings.tip = ""
        outings.replay = .init(); outings.score = .init()
        outings.camp = nil
        outings.stamp = 0; outings.index = 0; outings.cards = []
        roadParent = nil; fixedShot = nil
    }
    private func roadChoice(_ choice:RoadAction) {
        if choice == .close { outings.panel = roadParent; roadParent = nil; return }
        switch choice {
        case .explore(let code):
            guard ExploreStop.all.contains(where:{ $0.code == code }) else { return }
            state.exploreCode = code
            state.visitMode = 0
            state.arrivalByPark[code] = code == "VOGS" ? outings.trips.utahStart:0
            state.startOnMap = false
            state.splitSetup = false; load(.explore)
        case .race(let code):
            guard let i = Course.all.firstIndex(where:{ $0.code == code }) else { return }
            state.trip.course = i; state.trip.format = 0; state.splitSetup = false
            state.saveTrip(state.trip); load(.launchRace)
        case .close: break
        }
    }
    private func refreshOuting() {
        guard let driver else { return }
        outings.replay = driver.replay; outings.score = driver.freestyle.hud
        outings.cards = driver.freestyle.cards
        outings.camp = visit?.camp
    }
    private func showActivity(_ action:OutingAction) {
        window?.makeFirstResponder(self)
        outings.tip = ""
        if action == .roads {
            roadParent = outings.panel
            outings.trips.reset(); outings.panel = .roads
            return
        }
        guard let driver, let visit, race == nil else { return }
        let s = driver.explore
        func feedback(_ message:String) {
            if outings.panel == nil && !outings.replay.active { tell(message) } else { outings.tip = message }
        }
        func stopForMenu() {
            if state.mode == .driving { restoreMouse = state.mouseLook; suspend() }
            refreshOuting()
        }
        switch action {
        case .activities:
            stopForMenu()
            if outings.atCamp {outings.index=outings.list.count}
            outings.panel = .activities
        case .sunrise:
            guard !outings.replay.active,visit.wakeAtCamp() else {return}
            outings.camp=nil
            outings.panel=nil
            pauseMap=false
            resume()
        case .close:
            if outings.panel == .passport { outings.panel = .activities }
            else { outings.panel = nil; state.fieldbook = nil; resume() }
        case .roam:
            outings.panel = nil; pauseMap = false; resume()
        case .rejoin,.undo:
            guard visit.flight==nil, !s.touring, !outings.replay.active else {
                feedback("Return to Free Roam first."); return
            }
            let moved=action == .rejoin ? s.returnToTrail():s.undo()
            guard moved else { feedback(s.mapError); return }
            outings.panel=nil; pauseMap=false
            resume()
        case .guide,.locate:
            let stamp = outings.cards.indices.contains(outings.stamp) ? outings.cards[outings.stamp]:nil
            if action == .locate && stamp?.point == nil { outings.tip = "This challenge works anywhere in the park."; return }
            outings.panel = nil; pauseMap = false
            if state.mode != .map { openMap() }
            if action == .guide { if s.atlas != nil { s.openAtlas(); s.cycleGuides(1) } }
            else if let point = stamp?.point { s.pinChallenge(point, title:stamp?.title ?? "",heading:stamp?.heading) }
        case .passport:
            outings.revealed = false; outings.panel = .passport
        case .toggle:
            driver.freestyle.enabled.toggle(); refreshOuting()
            outings.tip = driver.freestyle.enabled ? "Drive to start a new line.":"Scoring and replay off. Your stamps and records are safe."
        case .album,.cases:
            stopForMenu()
            let b = Fieldbook(visit:visit,folder:photoDirectory)
            b.onClose = { [weak self] in
                guard let self else { return }
                self.state.fieldbook = nil
                self.outings.panel = nil
                self.pauseMap = false
                self.resume()
            }
            b.onConditions = { [weak self] time, weather in
                self?.state.trip.time = time
                self?.state.trip.weather = weather
            }
            b.onPin = { [weak self] point, name in
                guard let self, let session = self.state.explore else { return }
                self.state.fieldbook = nil; self.outings.panel = nil; self.pauseMap = false
                if self.state.mode != .map { self.openMap() }
                session.pinChallenge(point,title:name)
            }
            if action == .cases { b.showCases() }
            state.fieldbook = b; outings.panel = .book
        case .bank:
            let ok = driver.bank(); refreshOuting()
            if !ok { feedback("Land a trick before banking.") }
            else if outings.panel != nil { outings.tip = driver.freestyle.hud.bankNotice }
        case .clear:
            driver.clearRetry(); refreshOuting()
        case .replay,.retry,.mark:
            guard driver.freestyle.enabled else { feedback("Turn on scoring in the Freestyle passport first."); return }
            guard !s.walking && !s.touring && visit.flight == nil else {
                feedback("Return to the kart in Free Roam first."); return
            }
            if action == .mark {
                feedback(driver.markRetry() ? "Retry point saved":"Drive a little farther before marking a start.")
                refreshOuting(); return
            }
            if action == .retry {
                guard driver.retry() else { feedback("Make a jump or mark a starting point first."); return }
                finishRewind(); return
            }
            guard driver.beginReplay() else { feedback("Drive a little farther to record a replay."); return }
            if state.mode == .driving { restoreMouse = state.mouseLook }
            neutral(); outings.panel = nil; pauseMap = false
            state.screen(.driving)
            replayYaw = driver.pose.heading; replayPitch = 0.22; replayDistance = 6.5
            fixedShot = nil; outings.fixed = false
            refreshOuting()
        case .roads: break
        }
    }
    private func finishRewind() {
        outings.panel = nil; pauseMap = false
        fixedShot = nil; outings.fixed = false; outings.tip = ""
        refreshOuting()
        resume()
    }
    private func replayCommand(_ key:PadKey) {
        guard let driver else { return }
        outings.tip = ""
        switch key {
        case .back,.menu:
            driver.cancelReplay(); finishRewind(); return
        case .accept:
            if driver.resumeReplay() { finishRewind() }
            else { outings.tip = "Couldn’t return to this point. Try another frame." }
            return
        case .rb: showActivity(.mark)
        case .lb: showActivity(.retry); return
        case .north: driver.playReplay(!driver.replay.playing)
        case .west: wantPostcard = true
        case .r3:
            if fixedShot != nil { fixedShot = nil }
            else {
                let pose = driver.pose, frame = replaySight(driver.pose)
                var flight = Overlook(ground:driver.explore.ground,parked:SIMD2(pose.x-10320,pose.z-1800),
                                      walking:false,eye:frame.eye,direction:frame.direction)
                flight.restore(frame)
                fixedShot = flight
            }
            outings.fixed = fixedShot != nil
        case .left,.right: driver.scrub(to:driver.replay.cursor+(key == .left ? -1:1)/30)
        default: break
        }
        outings.replay = driver.replay
    }
    private func replaySight(_ pose:PBPose) -> Sight {
        if let fixedShot { return fixedShot.sight }
        let center = pose.position + V3(0,0.53,0)
        let f = V3(Float(sin(replayYaw)*cos(replayPitch)),Float(-sin(replayPitch)),Float(-cos(replayYaw)*cos(replayPitch)))
        var eye = center-f*Float(replayDistance)
        if let ground {
            let floor = ground.floor(x:10320+Double(eye.x),z:1800+Double(eye.z))-46
            if floor.isFinite { eye.y = max(eye.y,Float(floor)+0.16) }
        }
        return Sight(eye:eye,direction:simd_normalize(center-eye),fov:0.9,showKart:true)
    }
    private func orbitReplay(_ dx:Double,_ dy:Double,_ zoom:Double) {
        if fixedShot != nil { fixedShot?.input(dx,-dy,zoom); return }
        replayYaw += dx
        replayPitch = max(-1.25,min(1.52,replayPitch+dy))
        replayDistance = max(1.5,min(70,replayDistance*exp(-zoom)))
    }
    private func replayInput(_ raw:PadReading,_ events:Set<PadKey>,_ dt:Double) {
        guard let driver else { return }
        if let key = [PadKey.back,.menu,.accept,.north,.west,.lb,.rb,.r3,.left,.right].first(where:events.contains) { replayCommand(key) }
        guard outings.replay.active else { return }
        let left = keys.contains(123) || keys.contains(33) || raw.keys.contains(.left)
        let right = keys.contains(124) || raw.keys.contains(.right)
        let analog = fixedShot == nil ? Double(raw.triggers.y-raw.triggers.x)+Double(raw.left.x):0
        let direction = (right ? 1.0:0)-(left ? 1.0:0)+analog
        if abs(direction)>0.07 {
            driver.scrub(to:driver.replay.cursor+dt*direction*3.5)
        }
        let zoom = (raw.keys.contains(.up) || keys.contains(126) ? 1.0:0)-(raw.keys.contains(.down) || keys.contains(125) ? 1.0:0)
        if fixedShot != nil {
            let lateral = Double(raw.left.x)+(keys.contains(2) ? 1:0)-(keys.contains(0) ? 1:0)
            let ahead = Double(raw.left.y)+(keys.contains(13) ? 1:0)-(keys.contains(1) ? 1:0)
            let climb = Double(raw.triggers.y-raw.triggers.x)+(keys.contains(14) ? 1:0)-(keys.contains(12) ? 1:0)
            fixedShot?.input(Double(raw.right.x)*dt*2.6,Double(raw.right.y)*dt*1.9,zoom*dt*1.3)
            fixedShot?.step(dt,stick:SIMD2(lateral,ahead),vertical:climb,fast:boost)
        } else { orbitReplay(Double(raw.right.x)*dt*2.6,-Double(raw.right.y)*dt*1.9,zoom*dt*1.3) }
    }
    private func panelInput(_ key:PadKey) {
        switch outings.panel {
        case .roads: outings.trips.input(key)
        case .book: state.fieldbook?.input(key)
        case .activities,.passport: outings.input(key)
        case nil: break
        }
    }
    private func outingKey(_ k:UInt16) -> Bool {
        if outings.panel != nil {
            if outings.panel == .activities {
                if k == 49 { showActivity(.roam); return true }
                if k == 17 || k == 32 { showActivity(k == 17 ? .rejoin:.undo); return true }
            }
            if k == 15 && (outings.panel == .roads || outings.panel == .book) {
                panelInput(.r3)
                return true
            }
            if outings.panel == .passport && k == 40 { showActivity(.bank); return true }
            let lookup:[UInt16:PadKey] = [53:.back,51:.back,123:.left,0:.left,124:.right,2:.right,125:.down,1:.down,126:.up,13:.up,36:.accept,76:.accept,49:.accept,7:.west,16:.north,12:.lb,14:.rb,33:.lb,30:.rb,46:.map,24:.rt,69:.rt,27:.lt,78:.lt]
            if let key = lookup[k] { panelInput(key) }
            return true
        }
        if outings.replay.active {
            if [123,124,125,126,33,0,2,13,1,12,14].contains(k) { keys.insert(k) }
            let lookup:[UInt16:PadKey] = [53:.back,51:.back,36:.accept,76:.accept,49:.north,31:.west,8:.r3,46:.rb,30:.lb,123:.left,124:.right,33:.left]
            if let key = lookup[k] { replayCommand(key) }
            return true
        }
        if (k == 46 && state.mode == .desk) || (k == 16 && state.mode == .destinations) { showActivity(.roads); return true }
        guard race == nil && visit != nil && [.driving,.paused,.map].contains(state.mode) else { return false }
        if k == 38 { showActivity(.album); return true }
        if k == 16 && state.mode != .map { showActivity(.activities); return true }
        guard state.mode == .driving && visit?.flight == nil else { return false }
        switch k {
        case 33:
            showActivity(.replay)
            if outings.replay.active { keys.insert(k); replayCommand(.left) }
        case 30: showActivity(.retry)
        case 40: showActivity(.bank)
        default: return false
        }
        return true
    }
}
