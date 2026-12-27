import Foundation
import Metal
import simd

/// Standalone GPU exercise. Geometry/Tests/acting.sh can compile the
/// kernels directly without building the app or launching a window.
@main @MainActor struct ActingTests {
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 5, let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw ParkContentError.invalid("Supply bundles, cast-poses.json, metallib and routes on a Metal Mac")
        }
        let content = ParkContent(root: URL(fileURLWithPath: args[1]))
        let pose = URL(fileURLWithPath: args[2])
        let source = URL(fileURLWithPath: args[3])
        let library: MTLLibrary
        if source.pathExtension == "metallib" { library = try device.makeLibrary(URL: source) }
        else {
            // Source libraries have no include search path. Supply the same
            // shared frame layout that Xcode resolves for the coat kernel.
            let frame = try String(contentsOf: source.appendingPathComponent("Frame.h"), encoding: .utf8)
            let code = try ["DriverActing.metal", "Coat.metal"].map {
                try String(contentsOf: source.appendingPathComponent($0), encoding: .utf8)
            }.joined(separator: "\n").replacingOccurrences(of: "#include \"Frame.h\"", with: frame)
            library = try device.makeLibrary(source: code, options: nil)
        }
        let routes = URL(fileURLWithPath: args[4])
        let names = ParkGeometry.driverNames
        let clips = try ActingTracks.read(pose.deletingLastPathComponent().appendingPathComponent("cast-acting.bin"),
                                          drivers: Set(names.indices))
        var all = [Int: MTLBuffer]()
        func upload(_ mesh: SceneMesh) -> MTLBuffer {
            mesh.vertices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)! }
        }
        func commit(_ command: MTLCommandBuffer) throws {
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error { throw error }
            precondition(command.status == .completed)
        }
        for id in names.indices {
            try autoreleasepool {
                let tracks = clips[id]!
                for cue in ActingCue.allCases {
                    let key = tracks.key(cue, side: -1)
                    let track = tracks.curve(key)
                    let first = tracks.sample(key, 0), mid = tracks.sample(key, 0.43)
                    precondition(track.duration > 0 && track.priority > 0 && first != mid)
                    let values = tracks.ride(time: 1.4, pace: 1, steer: 0.71, air: 0.36, load: 0, brake: 0, reaction: mid)
                    precondition(values.allSatisfy { $0.isFinite && abs($0) < 20 })
                }
                let mesh = try ParkGeometry.driver(id: id, content: content, pose: pose)
                let target = upload(mesh)
                let coat = try Coat(device: device, library: library, queue: queue, content: content, pose: pose, driver: id)
                let animator = try DriverActing(device: device, library: library, content: content, pose: pose,
                                                driver: id, vertices: [id:target])
                let computed = target.contents().assumingMemoryBound(to: MeshVertex.self)
                var p = PBPose()
                @MainActor func draw(_ studio: Bool = false) throws {
                    let cmd = queue.makeCommandBuffer()!
                    try animator.encode(command: cmd, pose: p, race: nil, coat: coat, studio: studio)
                    try commit(cmd)
                }
                try draw()
                let reference = (0..<mesh.vertices.count).map { computed[$0].position }
                var greatest: Float = 0
                for i in 1...75 {
                    p.ticks = UInt64(i*8)
                    p.steer = sin(Double(i)*0.14)
                    p.speed = 10
                    p.boosting = i == 6 ? 1 : 0
                    p.airborne = (16...24).contains(i) ? 1 : 0
                    p.lift = p.airborne != 0 ? 0.3 : 0
                    p.landing = i == 25 ? 1 : 0
                    if i > 33 { p.speed = 0; p.steer = 0 }
                    try draw(i > 33)
                    for j in stride(from: 0, to: mesh.vertices.count, by: 73) {
                        let v = computed[j]
                        precondition(simd_length_squared(v.position) < 9 && abs(simd_length_squared(v.normal)-1) < 0.002)
                        if v.part >= 0 { precondition(v.position == reference[j]) }
                        greatest = max(greatest, simd_distance(v.position, reference[j]))
                    }
                }
                let before = Data(bytes: target.contents(), count: target.length)
                try draw(true)
                precondition(before == Data(bytes: target.contents(), count: target.length))
                precondition(greatest > 0.04 && greatest < 1.5)
                precondition(DriverActing.cueNames.count == ActingCue.allCases.count)
                for action in ActingCue.allCases {
                    animator.studioCue = action.rawValue
                    for _ in 0..<5 {
                        p.ticks += 10
                        try draw(true)
                    }
                    for j in stride(from: 0, to: mesh.vertices.count, by: 83) {
                        let v = computed[j]
                        precondition(simd_length_squared(v.position) < 9 && abs(simd_length_squared(v.normal)-1) < 0.002)
                    }
                }
                func positions() -> [V3] {
                    stride(from:0,to:mesh.vertices.count,by:101).map { computed[$0].position }
                }
                animator.replay(nil)
                try draw(true)
                let portrait = positions()
                p.ticks += 60
                try draw(true)
                precondition(portrait == positions())
                animator.emptyCockpit = true
                try draw(true)
                let cockpit = positions()
                precondition(cockpit.filter { $0 == .zero }.count > 50)
                precondition(cockpit.filter { $0 != .zero }.count > 50)
                animator.emptyCockpit = false
                try draw(true)
                precondition(portrait == positions())
                for side in [-1.0,1] {
                    animator.replay(ActingCue.grid.rawValue, side:side)
                    try draw(true)
                    let start = positions()
                    for _ in 0..<9 { p.ticks += 8; try draw(true) }
                    let gesture = positions()
                    precondition(start != gesture)
                    animator.replay(ActingCue.grid.rawValue, side:side)
                    try draw(true)
                    precondition(start == positions())
                    for _ in 0..<45 { p.ticks += 10; try draw(true) }
                    let end = positions()
                    p.ticks += 60
                    try draw(true)
                    precondition(end == positions())
                }
                print(names[id], "• 24 reactions, portrait, cockpit and replay • peak displacement", greatest)
                all[id] = id == 0 || id == 6 ? target : upload(try ParkGeometry.driver(id: id, content: content, pose: pose, opponent: true))
            }
        }
        let animator = try DriverActing(device: device, library: library, content: content, pose: pose, driver: 0, vertices: all)
        let first = try Coat(device: device, library: library, queue: queue, content: content, pose: pose, driver: 0)
        let second = try Coat(device: device, library: library, queue: queue, content: content, pose: pose, driver: 6)
        let race = try RaceSession(code: "JOTR", routes: routes, itemSeed: 42, rules: .full, secondDriver: 6)
        var times = [Double]()
        var input = PBInput()
        input.throttle = 1
        for _ in 0..<96 {
            race.step(1/15, input, second: input)
            let cmd = queue.makeCommandBuffer()!
            try animator.encode(command: cmd, pose: race.karts[0].pose, race: race, coat: first, secondCoat: second)
            try commit(cmd)
            times.append(1000*(cmd.gpuEndTime-cmd.gpuStartTime))
        }
        print("12-driver split grid • median compute time", times.sorted()[times.count/2], "ms")
    }
}
