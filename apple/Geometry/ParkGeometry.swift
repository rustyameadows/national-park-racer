import Foundation
import simd

/// Converts authored geometry to right-handed metres: +X east, +Y up, −Z forward.
/// The render prototype stores the source material number in color.w.
enum ParkGeometry {
    static let driverNames = ["Maple", "June", "Gus", "Pip", "Vega", "Dash",
                              "Fern", "Riff", "Mica", "Kip", "Scout", "Rio"]

    struct Actor: Decodable {
        let name: String
        let start, parts, opaque, glass, head, guides, moving: Int
        let tires: [Int]
        let shapes: [[Int]]
        let files: Buffers
    }

    private struct Cast: Decodable { let drivers: [Actor] }

    struct PoseFrame: Decodable {
        let version, driver: Int
        let poses: [[Float]]
        let weights: [Float]
    }

    private struct PoseList: Decodable {
        let version: Int
        let drivers: [PoseFrame]
    }

    struct Buffers: Decodable {
        let vb, ib: ParkBlock
        let morph, roots, nap: ParkBlock?
    }

    /// Vertex tags, hubs and morph addresses in cast.json use the complete
    /// cast's numbering. Shape part indices and recorded poses are rig-local.
    /// Share this conversion between the opaque mesh and the GPU groom.
    struct DriverRig {
        let actor: Actor
        let frame: PoseFrame
        let morph: ParkBlock
        let weightStart: Int
        let shapeRanges: [Int: Range<Int>]

        init(id: Int, content: ParkContent, pose: URL) throws {
            let decoder = JSONDecoder()
            let cast = try decoder.decode(Cast.self, from: content.manifest("cast"))
            guard driverNames.indices.contains(id), cast.drivers.indices.contains(id) else {
                throw ParkContentError.invalid("Unknown driver ID")
            }
            let actor = cast.drivers[id]
            let data = try Data(contentsOf: pose)
            let frame: PoseFrame
            if let list = try? decoder.decode(PoseList.self, from: data) {
                guard list.version == 1, list.drivers.indices.contains(id) else {
                    throw ParkContentError.invalid("Unknown driver pose list")
                }
                frame = list.drivers[id]
            } else {
                // The original single-driver export is still a valid fixture.
                frame = try decoder.decode(PoseFrame.self, from: data)
            }
            guard actor.name == driverNames[id], frame.version == 1, frame.driver == id,
                  (0...65_535).contains(actor.start), (1...4096).contains(actor.parts),
                  (1...actor.parts).contains(actor.head), actor.parts == frame.poses.count,
                  frame.poses.allSatisfy({ $0.count == 12 && $0.allSatisfy(\.isFinite) }),
                  (1...4096).contains(frame.weights.count), frame.weights.allSatisfy(\.isFinite),
                  actor.tires.count == 4, Set(actor.tires).count == 4,
                  actor.tires.allSatisfy({ (actor.start..<(actor.start+actor.parts)).contains($0) }),
                  let morph = actor.files.morph, morph.size > 0, morph.size.isMultiple(of: 32),
                  actor.files.vb.size.isMultiple(of: 32), actor.files.vb.size > 0, actor.files.vb.size/32 < 1 << 23,
                  actor.files.ib.size.isMultiple(of: 4),
                  actor.opaque > 0, actor.opaque.isMultiple(of: 3),
                  actor.opaque <= actor.files.ib.size / 4,
                  actor.glass.isMultiple(of: 3), actor.glass == actor.files.ib.size / 4 - actor.opaque,
                  let first = actor.shapes.first, first.count == 3, (0...65_535).contains(first[1])
            else { throw ParkContentError.invalid("The cast rig and recorded pose do not match") }
            var ranges: [Int: Range<Int>] = [:]
            var next = 0
            for entry in actor.shapes {
                guard entry.count == 3, frame.poses.indices.contains(entry[0]), ranges[entry[0]] == nil,
                      entry[1] == first[1] + next, (1...15).contains(entry[2]),
                      next + entry[2] <= frame.weights.count
                else { throw ParkContentError.invalid("Invalid cast morph catalogue") }
                ranges[entry[0]] = next..<(next + entry[2])
                next += entry[2]
            }
            guard next == frame.weights.count else { throw ParkContentError.invalid("Morph count mismatch") }
            self.actor = actor
            self.frame = frame
            self.morph = morph
            weightStart = first[1]
            shapeRanges = ranges
        }
    }

    static func maple(content: ParkContent, pose: URL) throws -> SceneMesh {
        try driver(id: 0, content: content, pose: pose)
    }

    static func driver(id: Int, content: ParkContent, pose: URL, opponent: Bool = false) throws -> SceneMesh {
        let rig = try DriverRig(id: id, content: content, pose: pose)
        let actor = rig.actor, frame = rig.frame
        let poses = try frame.poses.map { try Placement(rows: $0) }
        let scale: Float = 0.62 / 1.62
        var mesh = SceneMesh()
        var part = [Float](repeating: -1, count: poses.count)
        for (wheel, global) in actor.tires.enumerated() {
            let slot = global - actor.start
            part[slot] = Float(wheel)
            mesh.hubs.append(poses[slot].offset * scale)
        }

        let vb = try content.load(actor.files.vb)
        let ib = try content.load(actor.files.ib)
        let morphs = try content.load(rig.morph)
        let count = vb.count / 32
        mesh.vertices.reserveCapacity(count)
        mesh.indices.reserveCapacity(actor.opaque)
        try vb.withUnsafeBytes { (vertices: UnsafeRawBufferPointer) in
            try morphs.withUnsafeBytes { (deltas: UnsafeRawBufferPointer) in
                for id in 0..<count {
                    let offset = id * 32
                    let slot = vertices.uint16(offset + 30) - actor.start
                    let material = vertices.uint16(offset + 28)
                    guard poses.indices.contains(slot), (16...32).contains(material) || material == 64 else {
                        throw ParkContentError.invalid("Invalid cast part or material")
                    }
                    var p = vertices.vector(offset)
                    var n = vertices.normal(offset + 12)
                    if let range = rig.shapeRanges[slot] {
                        let address = vertices.float(offset + 20)
                        guard let base = Int(exactly: address), base >= 0,
                              base <= deltas.count / 32 - range.count,
                              vertices.float(offset + 24) == Float((range.lowerBound + rig.weightStart) * 16 + range.count)
                        else { throw ParkContentError.invalid("Invalid morph address") }
                        for (ordinal, key) in range.enumerated() where frame.weights[key] > 0.00001 {
                            let delta = (base + ordinal) * 32
                            p += deltas.vector(delta) * frame.weights[key]
                            n += deltas.vector(delta + 16) * frame.weights[key]
                        }
                    }
                    let transform = poses[slot]
                    let position = transform.point(p) * scale
                    guard simd_length_squared(position) < 25 else {
                        throw ParkContentError.invalid("Invalid driver vertex position")
                    }
                    let ink = vertices.ink(offset + 16)
                    // Preserve the unscaled, part-local rest coordinates so
                    // the material turns with each wheel. UVs are free once
                    // the morph lookup above is resolved. Pack four halves
                    // and unpack them at the vertex stage before interpolation.
                    let xy = UInt32(Float16(p.x).bitPattern) | (UInt32(Float16(p.y).bitPattern) << 16)
                    let occlusion = ink.w + (slot < actor.head ? 2 : 0)
                    let za = UInt32(Float16(p.z).bitPattern) | (UInt32(Float16(occlusion).bitPattern) << 16)
                    var vertex = MeshVertex(position: position, normal: transform.normal(n),
                                            color: SIMD4(ink.xyz, Float(material)))
                    if material == 64 {
                        let u = Float16(vertices.float(offset + 20)), v = Float16(vertices.float(offset + 24))
                        guard u.isFinite, v.isFinite else { throw ParkContentError.invalid("Invalid vane coordinates") }
                        vertex.rootHeight = Float(bitPattern: UInt32(u.bitPattern) | UInt32(v.bitPattern) << 16)
                    }
                    // Wheels retain hubs 0...3. The mantissa of a negative
                    // part holds the original vertex ID, even after clustering
                    // a rival. This leaves feather UVs and the stride intact.
                    vertex.part = part[slot] >= 0 ? part[slot] : Float(bitPattern: 0xbf00_0000 | UInt32(id))
                    vertex.uv = SIMD2(Float(bitPattern: xy), Float(bitPattern: za))
                    mesh.vertices.append(vertex)
                }
            }
        }
        // The second draw uses the exact same vertex buffer with depth writes disabled.
        mesh.glass.reserveCapacity(actor.glass)
        try ib.withUnsafeBytes { (indices: UnsafeRawBufferPointer) in
            for i in 0..<(actor.opaque + actor.glass) {
                let index = indices.uint32(i * 4)
                guard index < count else { throw ParkContentError.invalid("Driver index outside vertex buffer") }
                if i < actor.opaque { mesh.indices.append(UInt32(index)) }
                else { mesh.glass.append(UInt32(index)) }
            }
        }
        return opponent ? reduced(mesh, source: vb, actor: actor) : mesh
    }

    /// Cluster only the distant opponents. Keep moving parts and finishes
    /// separate, using a finer grid for eyes, lips, wheels and glass. Use the
    /// real vertex nearest each cell centre to retain its painted attributes.
    private static func reduced(_ original: SceneMesh, source: Data, actor: Actor) -> SceneMesh {
        var mesh = SceneMesh()
        mesh.hubs = original.hubs
        var remap: [UInt32] = []
        var grid: [SIMD4<Int32>: Int] = [:]
        var errors: [Float] = []
        remap.reserveCapacity(original.vertices.count)
        source.withUnsafeBytes { (vertices: UnsafeRawBufferPointer) in
            for (i, vertex) in original.vertices.enumerated() {
                let material = Int(vertex.color.w)
                let part = vertices.uint16(i * 32 + 30) - actor.start
                let detailed = [22, 25, 28, 29, 30].contains(material)
                let cell: Float = detailed ? 0.0045 : part < actor.head ? 0.009 : vertex.part >= 0 ? 0.011 : 0.014
                let p = vertex.position / cell
                let center = p.rounded(.toNearestOrEven)
                let key = SIMD4<Int32>(Int32(center.x), Int32(center.y), Int32(center.z), Int32(part * 256 + material))
                let error = simd_length_squared(p - center)
                if let index = grid[key] {
                    if error < errors[index] {
                        errors[index] = error
                        mesh.vertices[index] = vertex
                    }
                    remap.append(UInt32(index))
                } else {
                    let index = mesh.vertices.count
                    grid[key] = index
                    remap.append(UInt32(index))
                    errors.append(error)
                    mesh.vertices.append(vertex)
                }
            }
        }
        func triangles(_ original: [UInt32]) -> [UInt32] {
            var output: [UInt32] = []
            output.reserveCapacity(original.count / 4)
            for i in stride(from: 0, to: original.count, by: 3) {
                let a = remap[Int(original[i])], b = remap[Int(original[i+1])], c = remap[Int(original[i+2])]
                if a == b || b == c || c == a { continue }
                output.append(a)
                output.append(b)
                output.append(c)
            }
            return output
        }
        mesh.indices = triangles(original.indices)
        mesh.glass = triangles(original.glass)
        return mesh
    }

    struct Kit {
        private struct Catalogue: Decodable {
            let version: Int
            let code: String
            let meshes: [String: [[Int]]]
            let files: Buffers
        }
        private let catalogue: Catalogue
        private let vb, ib: Data

        init(content: ParkContent) throws {
            let entries = try JSONDecoder().decode(Catalogue.self, from: content.manifest("JOTR-kit"))
            guard entries.version == 1, entries.code == "JOTR",
                  entries.files.vb.size.isMultiple(of: 32), entries.files.ib.size.isMultiple(of: 4)
            else { throw ParkContentError.invalid("Unknown Joshua Tree kit layout") }
            catalogue = entries
            vb = try content.load(entries.files.vb)
            ib = try content.load(entries.files.ib)
        }

        /// Indices in this catalogue are local to a single level of detail.
        func mesh(name: String, level: Int = 0) throws -> SceneMesh {
            guard let rows = catalogue.meshes[name], rows.indices.contains(level), rows[level].count == 3
            else { throw ParkContentError.invalid("Missing Joshua Tree model \(name) at level \(level)") }
            let count = rows[level][0], start = rows[level][1], base = rows[level][2]
            guard count > 0, count.isMultiple(of: 3), start >= 0, start <= ib.count / 4 - count,
                  base >= 0, base < vb.count / 32
            else { throw ParkContentError.invalid("Invalid index span for \(name)") }
            var mesh = SceneMesh()
            mesh.indices.reserveCapacity(count)
            var maximum = 0
            try ib.withUnsafeBytes { (indices: UnsafeRawBufferPointer) in
                for i in start..<(start + count) {
                    let index = indices.uint32(i * 4)
                    guard index < vb.count / 32 - base else { throw ParkContentError.invalid("Invalid \(name) index") }
                    maximum = max(maximum, index)
                    mesh.indices.append(UInt32(index))
                }
            }
            mesh.vertices.reserveCapacity(maximum + 1)
            try vb.withUnsafeBytes { (vertices: UnsafeRawBufferPointer) in
                for id in base...(base + maximum) {
                    let o = id * 32
                    let p = vertices.vector(o), n = vertices.normal(o + 12)
                    let ink = vertices.ink(o + 16), kind = vertices.uint16(o + 28)
                    guard simd_length_squared(p) < 1e8 else { throw ParkContentError.invalid("Invalid kit position") }
                    let material: Float = kind == 34 ? 2 : [35, 36, 37, 41].contains(kind) ? 4 : 5
                    let color = kind == 34 ? granite(ink: ink, n: n, vein: vertices.float(o + 24)) : pigment(ink.xyz)
                    mesh.vertices.append(MeshVertex(position: p, normal: unit(n), color: SIMD4(color, material)))
                }
            }
            return mesh
        }
    }

    static func kit(content: ParkContent, name: String = "rock12", level: Int = 0) throws -> SceneMesh {
        try Kit(content: content).mesh(name: name, level: level)
    }

    /// Same three row-major affine rows used in the frame writer and the
    /// formation's object buffer. Include the determinant sign for mirrored parts.
    struct Placement {
        let basis: simd_float3x3
        let offset: SIMD3<Float>
        let normalMatrix: simd_float3x3
        let tint: SIMD3<Float>

        init(rows r: [Float]) throws {
            guard (r.count == 12 || r.count == 16), r.allSatisfy({ $0.isFinite }) else {
                throw ParkContentError.invalid("Expected a finite 3×4 pose")
            }
            let x = SIMD3(r[0], r[1], r[2])
            let y = SIMD3(r[4], r[5], r[6])
            let z = SIMD3(r[8], r[9], r[10])
            basis = simd_float3x3(rows: [x, y, z])
            offset = SIMD3(r[3], r[7], r[11])
            guard abs(basis.determinant) > 1e-12 else { throw ParkContentError.invalid("Singular pose") }
            normalMatrix = basis.inverse.transpose
            tint = r.count == 16 ? SIMD3(r[12], r[13], r[14]) : SIMD3(repeating: 1)
        }

        func point(_ p: SIMD3<Float>) -> SIMD3<Float> { basis * p + offset }
        func normal(_ n: SIMD3<Float>) -> SIMD3<Float> { unit(normalMatrix * n) }
    }

    static func unit(_ n: SIMD3<Float>) -> SIMD3<Float> {
        simd_length_squared(n) > 1e-12 ? simd_normalize(n) : SIMD3(0, 1, 0)
    }

    static func pigment(_ color: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(powf(max(0, color.x), 2.18), powf(max(0, color.y), 2.18), powf(max(0, color.z), 2.18))
    }

    /// Stone appearance channels in boulders.wgsl are controls, not RGB.
    static func granite(ink: SIMD4<Float>, n: SIMD3<Float>, vein: Float) -> SIMD3<Float> {
        let low = SIMD3<Float>(0.407, 0.285, 0.232)
        let high = SIMD3<Float>(0.884, 0.754, 0.659)
        var color = low + (high - low) * ink.x
        color += (SIMD3(0.859, 0.73, 0.607) - color) * (0.19 * max(0, n.y))
        color += (SIMD3(0.973, 0.897, 0.812) - color) * (0.74 * min(1, max(0, vein)))
        return pigment(color) * (1 - 0.438 * ink.y)
    }
}

private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3(x, y, z) }
}

// The callers validate the stride and element range once before each loop.
// Unaligned loads avoid assuming that an asset Data buffer has SIMD alignment.
extension UnsafeRawBufferPointer {
    func float(_ offset: Int) -> Float {
        loadUnaligned(fromByteOffset: offset, as: Float.self)
    }
    func vector(_ offset: Int) -> SIMD3<Float> {
        SIMD3(float(offset), float(offset + 4), float(offset + 8))
    }
    func uint16(_ offset: Int) -> Int {
        Int(loadUnaligned(fromByteOffset: offset, as: UInt16.self))
    }
    func uint32(_ offset: Int) -> Int {
        Int(loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }
    func normal(_ offset: Int) -> SIMD3<Float> {
        SIMD3(Float(Int8(bitPattern: self[offset])), Float(Int8(bitPattern: self[offset+1])),
              Float(Int8(bitPattern: self[offset+2]))) / 127
    }
    func ink(_ offset: Int) -> SIMD4<Float> {
        SIMD4(Float(self[offset]), Float(self[offset+1]), Float(self[offset+2]), Float(self[offset+3])) / 255
    }
}
