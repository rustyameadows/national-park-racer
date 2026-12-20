import Foundation
import simd

extension ParkGeometry {
    /// A bounded, resident first drive. Keep the original low-detail mesh for
    /// every boulder that has no near replacement. Each cluster is drawn once.
    static func skullRock(content: ParkContent) throws -> SceneMesh {
        let decoder = JSONDecoder()
        let site = try decoder.decode(Site.self, from: content.manifest("JOTR-skull"))
        guard site.version == 2, site.origin == [10320, 46, 1800], site.scale == 1.62,
              site.files.objects.size.isMultiple(of: 64), site.pages.count <= 4096
        else { throw ParkContentError.invalid("Unsupported Skull Rock geometry") }

        let draws = try decoder.decode(DrawList.self, from: content.load(site.files.draws))
        guard draws.pages.count == site.pages.count else {
            throw ParkContentError.invalid("Incomplete Skull Rock detail table")
        }
        let objects = try content.load(site.files.objects)
        var mesh = SceneMesh()
        mesh.vertices.reserveCapacity(1_400_000)
        mesh.indices.reserveCapacity(5_500_000)

        // The hero formation faces the east end of the starting lane. Measure
        // LOD in metres in the same translated coordinate system as the camera.
        let focus = SIMD2<Float>(20, -10)
        var resident = Set<Int>()
        for layer in 0...1 {
            for (page, rows) in zip(site.pages, draws.pages) where page.layer == layer {
                let nearby = rows.filter { $0.kind == 2 && !resident.contains($0.cluster)
                    && $0.range(from: focus) < (layer == 0 ? 52 : 100) }
                if nearby.isEmpty { continue }
                for draw in nearby {
                    guard draw.cluster >= 0, draw.cluster < site.sets,
                          resident.insert(draw.cluster).inserted else {
                        throw ParkContentError.invalid("Duplicate boulder detail")
                    }
                }
                try append(nearby, bits: page.bits, files: page.files,
                           content: content, objects: objects, to: &mesh)
            }
        }

        let base = draws.base.filter { draw in
            let distance = draw.range(from: focus)
            switch draw.kind {
            case 1: return distance < 235
            case 2: return distance < 190 && !resident.contains(draw.cluster)
            case 4: return distance < 115 && draw.visible(at: distance * 1.75)
            case 5: return distance < 95 && draw.visible(at: distance)
            case 7: return distance < 34 && draw.visible(at: distance)
            default: return false // glass requires a separate transparent pass
            }
        }
        try append(base, bits: site.bits, files: site.files.geometry,
                   content: content, objects: objects, to: &mesh)
        guard !mesh.indices.isEmpty, !resident.isEmpty, base.contains(where: { $0.kind == 1 }) else {
            throw ParkContentError.invalid("The Skull Rock approach is missing")
        }
        return mesh
    }

    private struct Pages: Decodable {
        let vb, ib: ParkBlock
    }

    private struct Site: Decodable {
        struct Files: Decodable {
            let vb, ib, draws, objects: ParkBlock
            var geometry: Pages { Pages(vb: vb, ib: ib) }
        }
        struct Detail: Decodable {
            let layer, bits: Int
            let files: Pages
        }
        let version, bits, sets: Int
        let scale: Float
        let origin: [Int]
        let files: Files
        let pages: [Detail]
    }

    private struct DrawList: Decodable {
        let base: [Draw]
        let pages: [[Draw]]

        init(from decoder: any Decoder) throws {
            var array = try decoder.unkeyedContainer()
            base = try array.decode([Draw].self)
            pages = try array.decode([[Draw]].self)
            // The third element contains the guided itinerary, not geometry.
        }
    }

    private struct Draw: Decodable {
        let kind, count, start, base, first, instances, cluster: Int
        let center, extent: SIMD3<Float>
        let near, far: Float

        init(from decoder: any Decoder) throws {
            var c = try decoder.unkeyedContainer()
            kind = try c.decode(Int.self)
            count = try c.decode(Int.self)
            start = try c.decode(Int.self)
            base = try c.decode(Int.self)
            first = try c.decode(Int.self)
            instances = try c.decode(Int.self)
            center = try SIMD3(c.decode(Float.self), c.decode(Float.self), c.decode(Float.self)) / 1.62
            extent = try SIMD3(c.decode(Float.self), c.decode(Float.self), c.decode(Float.self)) / 1.62
            near = try c.decode(Float.self) / 1.62
            far = try c.decode(Float.self) / 1.62
            cluster = try c.decode(Int.self)
            guard c.isAtEnd, count > 0, count.isMultiple(of: 3),
                  start >= 0, base >= 0, first >= 0, instances > 0,
                  extent.min() >= 0, extent.max() < 5000, simd_length_squared(center) < 1e8
            else { throw ParkContentError.invalid("Invalid Skull Rock draw command") }
        }

        func range(from focus: SIMD2<Float>) -> Float {
            simd_distance(SIMD2(center.x, center.z), focus)
        }

        func visible(at distance: Float) -> Bool {
            distance >= near && (far == 0 || distance < far)
        }
    }

    private static func append(_ draws: [Draw], bits: Int, files: Pages, content: ParkContent,
                               objects: Data, to mesh: inout SceneMesh) throws {
        guard (bits == 16 || bits == 32), files.vb.size.isMultiple(of: 28),
              files.ib.size.isMultiple(of: bits / 8)
        else { throw ParkContentError.invalid("Invalid Skull Rock buffer stride") }
        let vb = try content.load(files.vb)
        let ib = try content.load(files.ib)
        try vb.withUnsafeBytes { (vertices: UnsafeRawBufferPointer) in
            try ib.withUnsafeBytes { (indices: UnsafeRawBufferPointer) in
                try objects.withUnsafeBytes { (poses: UnsafeRawBufferPointer) in
                    for draw in draws {
                        try Task.checkCancellation()
                        try expand(draw, bits: bits, vertices: vertices, indices: indices, poses: poses, to: &mesh)
                    }
                }
            }
        }
    }

    private static func expand(_ draw: Draw, bits: Int, vertices: UnsafeRawBufferPointer,
                               indices: UnsafeRawBufferPointer, poses: UnsafeRawBufferPointer,
                               to mesh: inout SceneMesh) throws {
        // formation.py concatenates independent mesh ranges. Their indices are
        // local, with baseVertex and firstInstance supplied by each draw row.
        let indexWidth = bits / 8
        guard draw.start <= indices.count / indexWidth - draw.count,
              draw.base < vertices.count / 28, draw.first <= poses.count / 64 - draw.instances,
              draw.count <= (18_000_000 - mesh.indices.count) / draw.instances
        else { throw ParkContentError.invalid("Skull Rock draw outside its buffers") }

        var local = [UInt32]()
        local.reserveCapacity(draw.count)
        var highest = 0
        for i in draw.start..<(draw.start + draw.count) {
            let index = bits == 16 ? indices.uint16(i * 2) : indices.uint32(i * 4)
            highest = max(highest, index)
            local.append(UInt32(index))
        }
        let rows = highest + 1
        guard rows <= vertices.count / 28 - draw.base,
              rows <= (4_000_000 - mesh.vertices.count) / draw.instances else {
            throw ParkContentError.invalid("Skull Rock vertex range exceeds resident budget")
        }

        let start = mesh.indices.count
        for instance in draw.first..<(draw.first + draw.instances) {
            let firstVertex = UInt32(mesh.vertices.count)
            let placement = try Placement(rows: (0..<16).map { poses.float(instance * 64 + $0 * 4) })
            for id in draw.base..<(draw.base + rows) {
                let o = id * 28
                guard vertices.uint16(o + 24) == draw.kind, vertices.uint16(o + 26) == 0 else {
                    throw ParkContentError.invalid("Unexpected Skull Rock vertex tag")
                }
                let position = placement.point(vertices.vector(o)) / 1.62
                let normal = placement.normal(vertices.normal(o + 12))
                let ink = vertices.ink(o + 16)
                let u = Float(vertices.loadUnaligned(fromByteOffset: o + 20, as: Float16.self))
                let v = Float(vertices.loadUnaligned(fromByteOffset: o + 22, as: Float16.self))
                guard simd_length_squared(position) < 1e8, u.isFinite, v.isFinite else {
                    throw ParkContentError.invalid("Non-finite Skull Rock geometry")
                }
                let tint = SIMD3(ink.x, ink.y, ink.z)
                let material: Float
                let color: SIMD3<Float>
                switch draw.kind {
                case 1:
                    let path = min(1, max(0, (0.56 - ink.x) * 7))
                    let soil = SIMD3<Float>(0.384, 0.229, 0.147)
                    let sand = SIMD3<Float>(0.539, 0.342, 0.207)
                    let baseColor = soil + (sand - soil) * path
                    let gravel = min(1, max(0, 0.35 * (1 - path) + 0.65 * ink.y))
                    let dry = baseColor + (SIMD3(0.615, 0.468, 0.343) - baseColor) * (0.52 * gravel)
                    color = dry * (0.224 + 0.776 * ink.w)
                    material = 1
                case 2:
                    color = granite(ink: ink, n: normal, vein: v) * (0.30 + 0.70 * ink.w)
                    material = 2
                case 4, 7:
                    color = pigment(tint * placement.tint)
                    material = draw.kind == 4 && ink.w > 0.89 ? 8 : Float(draw.kind)
                case 5 where abs(ink.w - 0.466) < 0.012:
                    // fittings.py marks only the inset badge quads. Their UV
                    // rectangles already include the sign atlas edge padding.
                    color = SIMD3(repeating: 1)
                    material = 9
                default:
                    color = pigment(tint)
                    material = Float(draw.kind)
                }
                var vertex = MeshVertex(position: position, normal: normal, color: SIMD4(color, material))
                vertex.uv = SIMD2(u, v)
                if draw.kind == 1 { vertex.part = -1 - ink.z }
                mesh.vertices.append(vertex)
            }
            for i in local { mesh.indices.append(i + firstVertex) }
        }
        mesh.patches.append(MeshPatch(center: draw.center, extent: draw.extent,
                                      start: start, count: mesh.indices.count - start))
    }
}
