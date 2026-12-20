import Foundation
import simd

/// swiftc -O World/{ParkContent,RaceRoute}.swift Renderer/RaceLandscape.swift Tests/RaceLandscapeTests.swift
/// Pass the staged bundles and routes directories, or the source bundles and repository root.
@main struct RaceLandscapeTests {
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
