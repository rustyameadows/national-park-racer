import Foundation
import simd

/// Standalone checks against an actual release. Run from apple/ with
/// Geometry/Tests/run.sh; no window, GPU device or browser is required.
@main
struct GeometryTests {
    private static func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw ParkContentError.invalid(message) }
    }

    private static func validate(_ mesh: SceneMesh) throws {
        try check(!mesh.vertices.isEmpty && mesh.indices.count.isMultiple(of: 3), "Incomplete mesh")
        try check(mesh.indices.allSatisfy { Int($0) < mesh.vertices.count }, "Index outside vertex array")
        for v in mesh.vertices {
            try check(simd_length_squared(v.position).isFinite, "Non-finite position")
            try check(abs(simd_length_squared(v.normal) - 1) < 0.001, "Unnormalized normal")
            try check(simd_length_squared(v.color).isFinite, "Non-finite color")
        }
    }

    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 3 else { throw ParkContentError.invalid("Expected GPU folder and Maple pose") }
        let content = ParkContent(root: URL(fileURLWithPath: args[1]))
        let pose = URL(fileURLWithPath: args[2])

        try check(MemoryLayout<MeshVertex>.stride == 64
                  && MemoryLayout<MeshVertex>.offset(of: \.normal) == 16
                  && MemoryLayout<MeshVertex>.offset(of: \.color) == 32
                  && MemoryLayout<MeshVertex>.offset(of: \.part) == 48
                  && MemoryLayout<MeshVertex>.offset(of: \.uv) == 56, "Metal layout mismatch")

        let maple = try ParkGeometry.maple(content: content, pose: pose)
        try validate(maple)
        try check(maple.hubs.count == 4, "Missing hubs")
        for (index, hub) in maple.hubs.enumerated() {
            let side: Float = index.isMultiple(of: 2) ? -1 : 1
            let rear = index < 2
            let reference = SIMD3<Float>((rear ? 0.7 : 0.59) * side, rear ? 0.334 * 0.82 : 0.297 * 0.62,
                                         rear ? 0.748 : -0.78) * (0.62 / 1.62)
            try check(simd_distance(hub, reference) < 0.0001, "Wrong wheel order or scale")
            let tire = maple.vertices.lazy.filter { $0.part == Float(index) }
            try check(abs(tire.map(\.position.y).min() ?? 9) < 0.0005, "Wheel does not contact the floor")
        }
        try check(maple.vertices.contains { $0.color.w == 21 }, "Maple's coat is missing")
        print("Maple • \(maple.indices.count / 3) opaque triangles, four hubs on the contact plane")

        let site = try ParkGeometry.skullRock(content: content)
        try validate(site)
        let field = try SkullRockGround(content: content)
        var cursor = 0
        for patch in site.patches {
            try check(patch.start == cursor && patch.count > 0 && patch.count.isMultiple(of: 3),
                      "Gap in a Skull Rock draw range")
            cursor += patch.count
        }
        try check(cursor == site.indices.count, "Missing draw range")
        var samples = 0
        var rockHeight: Float = -.infinity
        var leaf = false
        for vertex in site.vertices {
            let p = vertex.position
            if vertex.color.w == 2, abs(p.x - 44.7) < 5, abs(p.z + 10.4) < 5 { rockHeight = max(rockHeight, p.y) }
            if vertex.color.w == 8 { leaf = true }
            guard vertex.color.w == 1, abs(p.x) < 50, abs(p.z) < 50 else { continue }
            let meterY = field.altitude(x: Double(p.x) + 10_320, z: Double(p.z) + 1_800) - 46
            try check(abs(Double(p.y) - meterY) < 0.0041, "Visible floor disagrees with quantized ground")
            samples += 1
        }
        try check(samples > 1000 && rockHeight > 8 && leaf, "Missing terrain, landmark or foliage")
        print("Skull Rock • \(site.indices.count / 3) triangles, \(site.patches.count) patches, \(samples) ground samples within 4.1 mm")
    }
}
