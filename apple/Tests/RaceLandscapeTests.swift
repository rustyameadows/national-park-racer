import Foundation
import simd

/// swiftc -O World/{ParkContent,RaceRoute}.swift Renderer/RaceLandscape.swift Tests/RaceLandscapeTests.swift
/// Pass the staged bundles and routes directories, or the source bundles and repository root.
@main struct RaceLandscapeTests {
    static func checkFacets(_ scene: RaceLandscape) {
        guard let shared = LavaFacets(scene) else { preconditionFailure("No lava facets") }
        let tile = scene.meshes[0]
        var before = 0, after = 0, placed = 0
        let index = tile.indices.withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
        let samples = scene.exposure.withUnsafeBytes { Array($0.bindMemory(to: UInt32.self).prefix(scene.objects.count/64)) }
        let header = samples.count * 4
        tile.vertices.withUnsafeBytes { vertices in
            let words = vertices.bindMemory(to: UInt32.self)
            for row in tile.draws where row.kind == 5 && row.instances > 1 {
                let key = SIMD3(row.start,row.count,row.base)
                guard let start = shared.starts[key] else { continue }
                let a = index[row.start..<(row.start+row.count)]
                let b = shared.indices[start..<(start+row.count)]
                before += Set(a).count * row.instances
                after += Set(b).count * row.instances
                placed += row.instances
                for (j,(u,v)) in zip(a,b).enumerated() {
                    if j.isMultiple(of:3) { precondition(u == v) }
                    let i = (Int(u)+row.base)*8, k = (Int(v)+row.base)*8
                    precondition(words[i+4] >> 24 == 0)
                    if u == v { continue }
                    for axis in 0..<3 { precondition(words[i+axis] == words[k+axis]) }
                    for id in row.first..<(row.first+row.instances) where samples[id] != 0 {
                        let address = samples[id] &+ UInt32(row.base) &- 1
                        let original = header + Int(address &+ u), replacement = header + Int(address &+ v)
                        precondition(scene.exposure[original] == scene.exposure[replacement])
                    }
                }
            }
        }
        precondition(placed == 4109 && shared.starts.count == 16 && after * 2 < before)
        print("SUCR • \(placed) basalt placements • \(before) to \(after) distinct vertex references")
    }

    static func main() throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else { throw ParkContentError.invalid("Expected bundles and routes paths") }
        let content = ParkContent(root: URL(fileURLWithPath: args[1]))
        let routes = URL(fileURLWithPath: args[2])
        let codes = args.count > 3 ? Array(args.dropFirst(3)) : RaceLandscape.codes
        for code in codes {
            let route = try RaceRoute(code: code, routes: routes)
            let race = try RaceLandscape(content: content, code: code)
            precondition(race.index == RaceLandscape.codes.firstIndex(of: code))
            precondition(abs(route.scale - Double(race.scale)) < 0.001)
            precondition(race.meshes.count > 1 && race.sky.starts(with: [137, 80, 78, 71]))
            precondition(race.transport.count == 16_777_216 && race.spray.count == 4_194_304)
            let mesh = race.meshes[0]
            if code == "SUCR" {
                checkFacets(race)
                // The ridge behind the grid has light baked from the full
                // scene. Its rocks and plants still cast at this distance.
                let eye = SIMD3<Float>(-216.8964, 10.4911, 127.3522)
                guard let field = LavaHorizon(race) else { preconditionFailure("No Lava Flow terrain") }
                let box = SIMD3<Float>(repeating: 2)
                // A rock right of the arch, one below the crest and one
                // above the same place. Height must change visibility.
                let valley = SIMD3<Float>(219.5265, -11.7434, 200.973)
                precondition(!field.hidden(SIMD3(315.9,33.5,32.6),box,eye:eye))
                precondition(field.hidden(valley,box,eye:eye))
                precondition(!field.hidden(valley+SIMD3(0,150,0),box,eye:eye))
                precondition(!field.hidden(valley,SIMD3(2,152,2),eye:eye))
                var beyond = 0
                for draw in mesh.draws where draw.kind == 5 && draw.far > 0 {
                    let d2 = simd_distance_squared(draw.center, eye)
                    guard d2 > draw.far*draw.far else { continue }
                    precondition(!draw.inRange(d2, lavaFlow: false))
                    precondition(draw.inRange(d2, lavaFlow: true))
                    beyond += draw.instances
                }
                precondition(beyond > 0)
                print("SUCR grid •", beyond, "placements retained for view culling beyond the batch limits")
            }
            var samples = 0, distance: Float = 0, maxStation: Float = 0
            var trackMin: Float = .infinity
            var maximumError: Float = 0
            var branch = 0, branchError: Float = 0
            mesh.vertices.withUnsafeBytes { vertices in
                mesh.indices.withUnsafeBytes { indices in
                    race.objects.withUnsafeBytes { objects in
                        for draw in mesh.draws where draw.kind == 3 {
                            // Hidden Valley follows its complete main loop with two
                            // separate shortcut surfaces at the same stations.
                            if maxStation >= Float(route.length) - 0.01 { branch += 1 }
                            let row = objects.bindMemory(to: SIMD4<Float>.self)
                            let basis = 4 * draw.first
                            for j in stride(from: draw.start, to: draw.start + draw.count, by: 1) {
                                let id = draw.base + Int(indices.loadUnaligned(fromByteOffset: j * 4, as: UInt32.self))
                                func read(_ offset: Int) -> Float {
                                    vertices.loadUnaligned(fromByteOffset: id * 32 + offset, as: Float.self)
                                }
                                let lateral = read(20), along = read(24)
                                trackMin = min(trackMin, abs(lateral))
                                maxStation = max(maxStation, along)
                                if abs(lateral) > 0.6 { continue }
                                let p = SIMD4(read(0), read(4), read(8), 1)
                                let world = SIMD3(dot(p, row[basis]), dot(p, row[basis+1]), dot(p, row[basis+2]))
                                let center = route.axis(Double(along), path: branch)
                                let error = simd_distance(world, center)
                                if branch > 0 { branchError = max(branchError, error); continue }
                                distance += error
                                maximumError = max(maximumError, error)
                                samples += 1
                            }
                        }
                    }
                }
            }
            precondition(branch == route.branches.count && branchError < 0.13)
            precondition(samples > 1000 && trackMin < 0.001)
            precondition(abs(maxStation - Float(route.length)) < 0.01 && maximumError < 0.06)
            let draws = race.meshes.flatMap(\.draws)
            let triangles = draws.reduce(0) { $0 + $1.count / 3 * $1.instances }
            print(code, "triangles", triangles, "fine pages", race.meshes.count - 1, "station", maxStation,
                  "length", route.length, "min lateral", trackMin, "samples", samples,
                  "mean error", distance / Float(max(1, samples)), "max", maximumError)
        }
    }
}
