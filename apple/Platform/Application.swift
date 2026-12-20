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
        let state = Dashboard()
        let view = GameView(state:state)
        game = view
        window.contentView = view
        let hud = TransparentOverlay(rootView:Overlay(state:state))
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
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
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
    private var lastPad: GCController?
    private var menuHeld = false, mapHeld = false, needNeutral = false
    private var lastSample = SIMD2<Double>.zero
    private var ready = false

    init(state: Dashboard) {
        self.state = state
        super.init(frame:NSRect(x:0,y:0,width:1180,height:736),device:MTLCreateSystemDefaultDevice())
        isPaused = true
        preferredFramesPerSecond = 60
        colorPixelFormat = Renderer.format
        // The renderer owns its shader-readable depth attachment.
        depthStencilPixelFormat = .invalid
        autoResizeDrawable = false
        framebufferOnly = true
        delegate = self
    }

    required init(coder: NSCoder) { fatalError("GameView is created programmatically") }

    func start() {
        guard let device else { state.mode = .failed("This Mac needs a Metal-capable GPU."); return }
        Task {
            do {
                let assets = try await Task.detached(priority:.userInitiated) { try DriveAssets.load() }.value
                renderer = try Renderer(device:device,assets:assets)
                driver = try Drive(ground:assets.ground)
                audio = DriveAudio()
                state.image = assets.map
                ready = true
                reset()
                resize()
                isPaused = false
                if window?.isKeyWindow != true { suspend() }
            } catch {
                state.mode = .failed(error.localizedDescription)
                if CommandLine.arguments.contains("--window-test") {
                    FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8))
                    exit(1)
                }
            }
        }
    }

    private func resize() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let scale = min(window?.backingScaleFactor ?? 1, 2048 / bounds.width, 1350 / bounds.height)
        let size = CGSize(width:(bounds.width*scale).rounded(),height:(bounds.height*scale).rounded())
        if drawableSize != size { drawableSize = size }
    }
    override func layout() { super.layout(); resize() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); resize() }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }

    private func neutral() {
        keys.removeAll()
        boost = false
        jumpPressed = false
        needNeutral = true
        lastTime = nil
        driver?.release()
        audio?.pause()
    }
    func suspend() {
        guard ready else { return }
        if case .driving = state.mode { state.mode = .paused }
        neutral()
    }
    private func resume() {
        neutral()
        state.mode = .driving
    }
    private func toggleMap() {
        switch state.mode {
        case .map: resume()
        case .driving:
            neutral()
            if let p = driver?.pose {
                state.position = SIMD2(p.x-10320,p.z-1800)
                state.heading = p.heading
            }
            state.mode = .map
        default: break
        }
    }
    private func reset() {
        guard ready, let driver, driver.reset() else { return }
        neutral()
        camera = Chase()
        lastSample = SIMD2(driver.pose.x-10320,driver.pose.z-1800)
        state.trail = [lastSample]
        state.speed = 0
        state.charge = 0
        state.nearEdge = false
        state.showHints = true
        state.mode = .driving
        audio?.reset()
    }
    private func pauseAction() {
        switch state.mode {
        case .driving: suspend()
        case .map, .paused: resume()
        default: break
        }
    }

    override func keyDown(with event: NSEvent) {
        guard !event.isARepeat,ready else { return }
        switch event.keyCode {
        case 53,36: pauseAction()
        case 46: toggleMap()
        case 15: reset()
        case 4: state.showHints.toggle()
        case 3: state.muted.toggle(); audio?.muted = state.muted
        default:
            guard case .driving = state.mode else { return }
            keys.insert(event.keyCode)
            if event.keyCode == 49 { jumpPressed = true }
        }
    }
    override func keyUp(with event:NSEvent) { keys.remove(event.keyCode) }
    override func flagsChanged(with event:NSEvent) {
        if case .driving = state.mode { boost = event.modifierFlags.contains(.shift) }
    }
    override func mouseDown(with event:NSEvent) {
        window?.makeFirstResponder(self)
        switch state.mode {
        case .map, .paused: resume()
        default: break
        }
    }
    override func mouseDragged(with event:NSEvent) {
        if case .driving = state.mode { camera.drag(dx:Float(event.deltaX)*0.007,dy:Float(event.deltaY)*0.006) }
    }
    override func scrollWheel(with event:NSEvent) {
        guard case .driving = state.mode else { return }
        let delta = Float(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.006 : 0.13)
        camera.distance = min(6,max(1.33,camera.distance - delta))
    }
    private func controls(_ dt: Double) -> PBInput {
        let connected = GCController.controllers()
        let controller = connected.first { $0.extendedGamepad != nil }
        if lastPad != nil && controller !== lastPad { suspend() }
        lastPad = controller
        let pad = controller?.extendedGamepad
        let menu = pad?.buttonMenu.isPressed == true
        let map = pad?.buttonOptions?.isPressed == true || pad?.dpad.up.isPressed == true
        defer { menuHeld = menu; mapHeld = map }
        if menu && !menuHeld { pauseAction() }
        if map && !mapHeld { toggleMap() }
        var input = PBInput()
        guard case .driving = state.mode else { return input }
        input.throttle = keys.contains(13) || keys.contains(126) ? 1 : 0
        input.brake = keys.contains(1) || keys.contains(125) ? 1 : 0
        input.steer = (keys.contains(2) || keys.contains(124) ? 1 : 0) - (keys.contains(0) || keys.contains(123) ? 1 : 0)
        input.jump = keys.contains(49) ? 1 : 0
        input.jumpPressed = jumpPressed ? 1 : 0
        jumpPressed = false
        input.boost = boost ? 1 : 0
        guard let pad else { return input }
        func axis(_ value: Float) -> Float { abs(value)<0.14 ? 0 : (value < 0 ? -1 : 1)*(abs(value)-0.14)/0.86 }
        let steering = axis(pad.leftThumbstick.xAxis.value)
        let rx = axis(pad.rightThumbstick.xAxis.value), ry = axis(pad.rightThumbstick.yAxis.value)
        let shoulder = pad.leftShoulder.isPressed || pad.rightShoulder.isPressed
        let fast = pad.leftTrigger.isPressed && pad.rightTrigger.isPressed || pad.buttonY.isPressed
        let nintendo = controller?.productCategory.localizedCaseInsensitiveContains("Switch") ?? false
        let gas = nintendo ? pad.buttonB : pad.buttonA
        let brake = nintendo ? pad.buttonA : pad.buttonB
        if needNeutral {
            needNeutral = gas.isPressed || brake.isPressed || shoulder || fast || steering != 0 || rx != 0 || ry != 0
            if needNeutral { return input }
        }
        if steering != 0 { input.steer = Double(steering) }
        if gas.isPressed { input.throttle = 1 }
        if brake.isPressed { input.brake = 1 }
        if fast { input.boost = 1 }
        if shoulder { input.jump = 1 }
        if rx != 0 || ry != 0 { camera.drag(dx:rx*Float(dt)*2.8,dy:-ry*Float(dt)*1.7) }
        return input
    }

    func draw(in view:MTKView) {
        guard ready, let driver,let renderer else { return }
        let now = CACurrentMediaTime()
        let dt = min(0.10,max(0,now-(lastTime ?? now)))
        lastTime = now
        let actions = controls(dt)
        guard case .driving = state.mode else { return }
        let pose = driver.step(dt,actions)
        camera.update(dt,pose:pose)
        audio?.update(pose:pose,throttle:actions.throttle,dt:dt)
        let speed = Int((abs(pose.speed)*3.6).rounded())
        if state.speed != speed { state.speed = speed }
        if state.charge != pose.charge { state.charge = pose.charge }
        let current = SIMD2(pose.x-10320,pose.z-1800)
        let nearEdge = simd_length(current) > LocalWorld.radius-7
        if state.nearEdge != nearEdge { state.nearEdge = nearEdge }
        if simd_distance(current,lastSample) > 0.85 {
            lastSample = current
            state.trail.append(current)
            if state.trail.count > 4096 { state.trail.removeFirst(1024) }
        }
        guard let descriptor = currentRenderPassDescriptor, let drawable = currentDrawable else { return }
        do {
            try renderer.render(pose:pose,camera:camera,ground:driver.world.ground,descriptor:descriptor,drawable:drawable)
        } catch {
            suspend()
            state.mode = .failed(error.localizedDescription)
            isPaused = true
        }
    }
}
