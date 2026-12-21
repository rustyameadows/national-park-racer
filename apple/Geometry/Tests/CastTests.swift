import Foundation
import simd

@main
struct CastTests {
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 3 else { throw ParkContentError.invalid("Expected a bundle and cast-poses.json") }
        let content = ParkContent(root: URL(fileURLWithPath: args[1]))
        let pose = URL(fileURLWithPath: args[2])
        var parts = 0, weights = 0, fine = 0, reduced = 0
        for (id, name) in ParkGeometry.driverNames.enumerated() {
            let rig = try ParkGeometry.DriverRig(id: id, content: content, pose: pose)
            let actor = rig.actor
            let hero = try ParkGeometry.driver(id: id, content: content, pose: pose)
            let rival = try ParkGeometry.driver(id: id, content: content, pose: pose, opponent: true)
            guard actor.start == parts, rig.weightStart == weights, hero.vertices.count * 32 == actor.files.vb.size,
                  hero.indices.count == actor.opaque, hero.glass.count == actor.glass, hero.hubs.count == 4,
                  hero.hubs == rival.hubs, rival.indices.count < hero.indices.count / 2,
                  rival.vertices.count < hero.vertices.count / 2, hero.glass.count >= rival.glass.count
            else { throw ParkContentError.invalid("Incorrect counts for " + name) }
            for mesh in [hero, rival] {
                guard mesh.indices.count.isMultiple(of: 3), !mesh.glass.isEmpty, mesh.glass.count.isMultiple(of: 3),
                      mesh.indices.allSatisfy({ $0 < mesh.vertices.count }), mesh.glass.allSatisfy({ $0 < mesh.vertices.count })
                else { throw ParkContentError.invalid("Invalid draw range for " + name) }
                var low = [Float](repeating: 10, count: 4)
                var feathers = 0
                for v in mesh.vertices {
                    guard simd_length_squared(v.position) < 25, abs(simd_length_squared(v.normal)-1) < 0.001,
                          (-1...3).contains(v.part)
                    else { throw ParkContentError.invalid("Bad vertex for " + name) }
                    if v.part >= 0 { low[Int(v.part)] = min(low[Int(v.part)],v.position.y) }
                    if v.color.w == 64 {
                        feathers += 1
                        let coord = v.rootHeight.bitPattern
                        guard Float16(bitPattern: UInt16(coord & 65535)).isFinite,
                              Float16(bitPattern: UInt16(coord >> 16)).isFinite else {
                            throw ParkContentError.invalid("Non-finite vane coordinates")
                        }
                    }
                }
                for (wheel, hub) in mesh.hubs.enumerated() {
                    guard (hub.x < 0) == wheel.isMultiple(of: 2), (hub.z > 0) == (wheel < 2),
                          abs(low[wheel]) < 0.006
                    else { throw ParkContentError.invalid("Incorrect wheel order or clearance on " + name) }
                }
                guard (feathers > 0) == (id == 4 || id == 11) else {
                    throw ParkContentError.invalid("Incorrect flight feathers on " + name)
                }
            }
            parts += actor.parts
            weights += rig.frame.weights.count
            fine += hero.indices.count / 3
            reduced += rival.indices.count / 3
            print(name, "• hero", hero.indices.count / 3, "opponent", rival.indices.count / 3)
        }
        print(parts, "parts,", weights, "weights,", fine, "hero triangles,", reduced, "opponent triangles")
    }
}
