import AppKit
import Metal
import SwiftUI
import simd

/// Additional Game Guide plates. Run only in Studio. The app's regular
/// --menu-smoke suite covers the other menus and controller layouts.
@MainActor struct InterfaceCapture {
    let output: URL
    let target: MTLTexture
    let pass: MTLRenderPassDescriptor
    private let size = ReplayCapture()

    func run() async throws {
        guard size.width == 3840, size.height == 2160 else { throw ParkContentError.invalid("Use --4k") }
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        #if TYPE_STUDY
        TypeStudy.register()
        let state = dashboard()
        try captureMenu("desk", state)
        state.screen(.setup)
        try captureMenu("race-setup", state)
        state.screen(.desk)
        let trips = state.outings.trips
        guard let route = trips.catalog?.trips.firstIndex(where: { $0.name == "Blue Ridge Run" }) else {
            throw ParkContentError.invalid("Missing Blue Ridge Run")
        }
        trips.openTrip(route)
        state.outings.panel = .roads
        try captureMenu("trip-06", state)
        try autoreleasepool { try race(hudOnly: true) }
        try await explore(letterOnly: true)
        #else
        try autoreleasepool { try studio() }
        try autoreleasepool { try race() }
        try autoreleasepool { try race(trial: true) }
        try autoreleasepool { try split() }
        try autoreleasepool { try freestyle() }
        try await explore()
        #endif
    }

    #if TYPE_STUDY
    private func captureMenu(_ name: String, _ state: Dashboard) throws {
        guard let image = size.overlay(Overlay(state: state)),
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ParkContentError.invalid("Type study capture: " + name)
        }
        try data.write(to: output.appendingPathComponent(name + ".png"))
    }
    #endif

    private func dashboard(_ trip: Trip = Trip()) -> Dashboard {
        let state = Dashboard(trip: trip)
        state.saveTrip = { _ in }
        return state
    }

    private func capture(_ name: String, _ state: Dashboard, pixels: CGImage? = nil) throws {
        try autoreleasepool {
            guard let layer = pixels ?? size.overlay(Overlay(state: state)),
                  layer.width == size.width, layer.height == size.height else {
                throw ParkContentError.invalid("Missing full size overlay for " + name)
            }
            try VisitVerification.save(target, overlay: layer, file: output.appendingPathComponent(name + ".png"))
        }
    }

    private func draw(_ renderer: Renderer, _ ground: SkullRockGround, _ pose: PBPose, _ camera: Chase,
                      race: RaceSession? = nil, explore: ExploreSession? = nil, photo: MTLTexture? = nil,
                      repeats: Int = 8) throws {
        for _ in 0..<repeats {
            try autoreleasepool {
                guard let command = try renderer.render(pose: pose, camera: camera, ground: ground, descriptor: pass,
                                                         race: race, explore: explore, postcard: photo) else {
                    throw ParkContentError.invalid("Missing Metal frame")
                }
                command.waitUntilCompleted()
                if let error = command.error { throw error }
            }
        }
    }

    private func studio() throws {
        let assets = try DriveAssets.load(driver: 0, rivals: false)
        let renderer = try Renderer(device: target.device, assets: assets)
        let drive = try Drive(ground: assets.ground, defaults: nil)
        let state = dashboard()
        state.screen(.studio)
        renderer.studio = true
        var camera = Chase(), rig = StudioRig()
        rig.frame(0, driver: 0)
        rig.apply(to: &camera, pose: drive.pose, aspect: Float(size.width) / Float(size.height))
        renderer.setupStudio(side: rig.side, empty: rig.emptyCockpit)
        try draw(renderer, assets.ground, drive.pose, camera)
        try capture("studio", state)
        state.studioCue = ActingCue.win.rawValue
        renderer.studioCue = state.studioCue
        rig.performing = true
        rig.frame(0, driver: 0)
        rig.apply(to: &camera, pose: drive.pose, aspect: Float(size.width) / Float(size.height))
        var pose = drive.pose
        try draw(renderer, assets.ground, pose, camera)
        for _ in 0..<18 {
            pose.ticks += 4
            try draw(renderer, assets.ground, pose, camera, repeats: 1)
        }
        try capture("gesture", state)
        state.screen(.controls)
        state.controlsPage = 1
        try capture("controls-explore", state)
        state.padName = "Xbox Wireless Controller"
        state.devices = ["Xbox Wireless Controller", ""]
        state.padKind = .xbox
        state.wantsPad = true
        state.screen(.desk)
        try capture("desk-pad", state)
        state.screen(.tester)
        state.reading.keys = [.accept, .rb]
        try capture("tester-pad", state)
    }

    private func race(trial: Bool = false, hudOnly: Bool = false) throws {
        var trip = Trip()
        trip.format = trial ? 2 : 0
        let state = dashboard(trip)
        let code = state.course.code
        let assets = try DriveAssets.load(driver: trip.driver, course: code, rivals: !trial)
        let renderer = try Renderer(device: target.device, assets: assets)
        renderer.conditions = state.conditions
        let session = try RaceSession(code: code, driver: trip.driver, mode: trial ? .timeTrial : .race,
                                      itemSeed: 1, rules: trial ? .boosts : .full)
        var camera = Chase.racing(session.karts[0])
        state.circuit = session.route.mapTrace
        func frame(_ name: String) throws {
            let hud = session.hud, pose = session.karts[0].pose
            state.screen(.driving)
            state.race = hud
            state.speed = hud.finished ? 0 : mph(hud.kph)
            state.racers = session.karts.map { SIMD2($0.position.x, $0.position.z) }
            state.order = session.standings
            state.boosted = pose.boosting != 0
            state.charge = pose.charge
            state.heading = pose.heading
            if hud.finished { camera = .finishing(session, seat: 0, extra: 0) }
            try draw(renderer, assets.ground, pose, camera, race: session)
            if hud.finished {
                state.screen(.finish)
                state.victory = true
            }
            if !hudOnly || name == "race" { try capture(name, state) }
        }
        var gas = PBInput()
        gas.throttle = 1
        func advance(_ frames: Int) {
            for _ in 0..<frames {
                session.step(1.0 / 60, gas)
                camera.update(1.0 / 60, pose: session.karts[0].pose)
                if session.complete { break }
            }
        }
        if trial {
            advance(330)
            try frame("time-trial")
            state.screen(.setup, 3)
            try capture("trial-setup", state)
            return
        }
        advance(85)
        try frame("countdown")
        advance(110)
        try frame("go")
        advance(215)
        try frame("race")
        if hudOnly { return }
        state.screen(.paused)
        try capture("race-pause", state)
        state.disconnected = true
        try capture("disconnect", state)
        state.disconnected = false
        state.screen(.map)
        try capture("race-map", state)
        session.toggleAutomatic()
        advance(60 * 400)
        guard session.complete else { throw ParkContentError.invalid("Incomplete race") }
        try frame("finish")
        state.victory = false
        try capture("results", state)
    }

    private func split() throws {
        var trip = Trip()
        trip.secondDriver = 6
        let state = dashboard(trip)
        state.splitSetup = true
        let code = state.course.code
        var second = trip
        second.driver = trip.secondDriver
        let guest = dashboard(second)
        guest.seat = 1
        state.secondary = guest
        let assets = try DriveAssets.load(driver: 0, course: code, rivals: true, secondDriver: trip.secondDriver)
        let renderer = try Renderer(device: target.device, assets: assets, secondDriver: trip.secondDriver)
        renderer.conditions = state.conditions
        let race = try RaceSession(code: code, itemSeed: 45, rules: .full, secondDriver: trip.secondDriver)
        var cameras = [Chase.racing(race.karts[0]), Chase.racing(race.karts[1])]
        var gas = PBInput()
        gas.throttle = 1
        for _ in 0..<330 {
            race.step(1.0 / 60, gas, second: gas)
            for i in 0...1 { cameras[i].update(1.0 / 60, pose: race.karts[i].pose) }
        }
        for _ in 0..<8 {
            guard let command = try renderer.split(race: race, cameras: cameras, ground: assets.ground, target: target) else {
                throw ParkContentError.invalid("Missing split frame")
            }
            command.waitUntilCompleted()
            if let error = command.error { throw error }
        }
        state.race = race.hud
        guest.race = race.secondHUD
        state.disconnected = true
        state.missing = [1]
        state.screen(.paused)
        try capture("reconnect", state)
        state.disconnected = false
        state.missing = []
        state.screen(.settings, state.settings.count - 1)
        try capture("split-settings", state)
    }

    // Use the same jump as FreestyleVerification, with the ordinary chase
    // camera and the entire game overlay active throughout.
    private func freestyle() throws {
        let state = dashboard()
        state.exploreCode = "SKUL"
        let assets = try DriveAssets.load(driver: 0, rivals: false, exploreCode: state.exploreCode)
        let drive = try Drive(ground: assets.ground, defaults: nil)
        let renderer = try Renderer(device: target.device, assets: assets)
        renderer.conditions = state.conditions
        let session = drive.explore
        state.explore = session
        state.image = assets.map
        guard let stream = renderer.territory, let atlas = state.parkAtlas else {
            throw ParkContentError.invalid("Skull Rock atlas")
        }
        stream.attach(session, atlas: atlas)
        try stream.travel(session.absolute)
        try stream.prepareCapture()
        let visit = VisitCamera(drive, state: state)
        state.screen(.driving)
        func frame(_ name: String) throws {
            let pose = drive.pose
            state.position = session.position
            state.heading = pose.heading
            state.speed = mph(abs(pose.speed) * 3.6)
            state.charge = pose.charge
            state.outings.score = drive.freestyle.hud
            state.outings.replay = drive.replay
            renderer.freestyle = state.outings.score
            var sight = visit.sight
            if drive.replay.active {
                // Orbit the frozen kart as in GameView.replaySight. The live
                // chase camera is still looking at the end of the recording.
                let center = pose.position + V3(0, 0.53, 0)
                let yaw = Float(pose.heading) - 1.85, pitch: Float = 0.08
                let forward = V3(sin(yaw) * cos(pitch), -sin(pitch), -cos(yaw) * cos(pitch))
                var eye = center - 3.8 * forward
                let floor = assets.ground.floor(x: 10320 + Double(eye.x), z: 1800 + Double(eye.z)) - 46
                if floor.isFinite { eye.y = max(eye.y, Float(floor) + 0.16) }
                sight = Sight(eye: eye, direction: normalize(center - eye), fov: 0.9, showKart: true)
            }
            try draw(renderer, assets.ground, pose, Chase(sight: sight), explore: session)
            try capture(name, state)
        }
        var landed = false
        for i in 0..<223 {
            var input = PBInput()
            input.throttle = 1
            input.jump = (72..<126).contains(i) ? 1 : 0
            _ = visit.step(1.0 / 60, input: input, controls: KartControls())
            if i == 59 { _ = drive.markRetry() }
            if i == 118 { try frame("jump") }
            if i == 161 { try frame("air") }
            if !landed, drive.freestyle.hud.notice == "Skull Rock Gap" {
                landed = true
                try frame("landing")
            }
        }
        guard landed, drive.bank(), let stamp = drive.freestyle.cards.firstIndex(where: { $0.id == "gap" && $0.unlocked }) else {
            throw ParkContentError.invalid("Skull Rock Gap did not register")
        }
        try frame("bank")
        state.outings.panel = .passport
        state.outings.stamp = stamp
        state.outings.cards = drive.freestyle.cards
        try capture("stamped", state)
        state.outings.panel = nil
        guard drive.beginReplay() else { throw ParkContentError.invalid("Missing recording") }
        drive.scrub(to: 2.7)
        visit.sync()
        try frame("replay")
        drive.playReplay(true)
        _ = drive.replayStep(0.1)
        try frame("playing")
    }

    private func explore(letterOnly: Bool = false) async throws {
        let state = dashboard()
        let code = state.exploreCode
        let assets = try DriveAssets.load(driver: 0, rivals: false, exploreCode: code)
        let drive = try Drive(ground: assets.ground, defaults: nil)
        let renderer = try Renderer(device: target.device, assets: assets)
        renderer.conditions = state.conditions
        let session = drive.explore
        state.image = assets.map
        state.explore = session
        if let stream = renderer.territory, let atlas = state.parkAtlas {
            stream.attach(session, atlas: atlas)
            try stream.travel(session.absolute)
            try stream.prepareCapture()
        }
        let visit = VisitCamera(drive, state: state)
        state.screen(.driving)
        var controls = KartControls()
        var pose = drive.pose
        func advance(_ count: Int, _ sample: KartSample = KartSample()) {
            let dt = 1.0 / 60
            for _ in 0..<count {
                let input = controls.poll(sample, dt: dt, exploring: true)
                pose = visit.step(dt, input: input, controls: controls)
            }
            state.position = session.position
            state.heading = pose.heading
            state.speed = mph(abs(pose.speed) * 3.6)
            state.charge = pose.charge
            state.outings.score = drive.freestyle.hud
            state.outings.replay = drive.replay
            state.outings.cards = drive.freestyle.cards
        }
        func paint(_ photo: MTLTexture? = nil) throws {
            try draw(renderer, assets.ground, pose, Chase(sight: visit.sight), explore: session, photo: photo)
        }
        advance(45)
        try paint()
        if letterOnly {
            let book = Fieldbook(visit: visit, folder: output)
            state.screen(.paused)
            state.fieldbook = book
            state.outings.panel = .book
            await book.load()
            guard !book.cases.isEmpty else { throw ParkContentError.invalid("Missing ranger letter") }
            try await fieldbook(state, book, letterOnly: true)
            return
        }
        try capture("explore", state)
        state.screen(.paused)
        try capture("visit-pause", state)
        state.outings.panel = .activities
        try capture("activities", state)
        state.outings.panel = nil
        state.screen(.driving)

        // Write only this sample visit's own pictures, in a disposable album.
        let album = output.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: album, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: album) }
        let book = Fieldbook(visit: visit, folder: album)
        state.fieldbook = book
        state.outings.panel = .book
        await book.load()
        try await fieldbook(state, book, empty: true)
        state.outings.panel = nil
        guard let postcard = Postcard.texture(target) else { throw ParkContentError.invalid("No postcard texture") }
        visit.launch()
        guard visit.flight != nil else { throw ParkContentError.invalid("Flight unavailable") }
        var climb = KartSample()
        climb.rise = true
        climb.movement = [0, 1]
        for shot in 0..<3 {
            advance(55, climb)
            if shot > 0 {
                state.trip.time = 1
                renderer.conditions = state.conditions
                visit.look(shot == 1 ? -0.92 : 1.5, shot == 1 ? 0.55 : -0.12)
                advance(32)
            }
            try paint(postcard)
            let saved = try Postcard.save(Postcard.image(postcard), code: code, to: album)
            try visit.postmark().save(beside: saved)
        }
        try capture("flight", state)
        visit.returnFromFlight()
        advance(1)
        try paint()
        state.screen(.paused)
        state.outings.panel = .book
        await book.load()
        guard book.photos.count == 3, !book.jobs.isEmpty, !book.cases.isEmpty else {
            throw ParkContentError.invalid("Fieldbook sample data")
        }
        book.input(.north)
        try await fieldbook(state, book)
        state.outings.panel = nil
        state.screen(.driving)
        guard session.toggleTour() else { throw ParkContentError.invalid("Guide did not start") }
        advance(180)
        try paint()
        try capture("guided", state)
    }

    // Fieldbook loads its thumbnails asynchronously. Give the actual hosted
    // view a chance to load them without putting a window on the user's screen.
    private func fieldbook(_ state: Dashboard, _ book: Fieldbook, empty: Bool = false, letterOnly: Bool = false) async throws {
        let rect = NSRect(x: 0, y: 0, width: size.width / 2, height: size.height / 2)
        let host = NSHostingView(rootView: Overlay(state: state).environment(\.colorScheme, .dark))
        host.frame = rect
        let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.isOpaque = false
        window.backgroundColor = .clear
        defer { window.contentView = nil }
        let pages: [(Fieldbook.Page, String)] = empty ? [(.album, "first-photo")] : [
            (.album, "postcards"), (.album, "postmark"), (.map, "photo-map"),
            (.cases, "letters"), (.cases, "clue"), (.assignments, "assignments")
        ]
        for (page, name) in pages where !letterOnly || name == "letters" {
            book.show(page)
            if name == "postmark" || name == "clue" { book.input(.west) }
            window.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(600))
            host.layoutSubtreeIfNeeded()
            guard !book.loading, let bitmap = host.bitmapImageRepForCachingDisplay(in: rect) else {
                throw ParkContentError.invalid("Cannot read the loaded " + name)
            }
            host.cacheDisplay(in: rect, to: bitmap)
            guard let image = bitmap.cgImage else { throw ParkContentError.invalid("Empty " + name) }
            try capture(name, state, pixels: image)
        }
    }
}
