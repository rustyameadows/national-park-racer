import Foundation
import simd

/// One indexed, instanced draw from web/gpu/build/world.py. Both offsets
/// are in elements, not bytes. The indices in a mesh are relative to base.
struct RaceBatch: Decodable, Sendable {
    let kind, count, start, base, first, instances: Int
    let center, extent: SIMD3<Float>
    let near, far: Float
    let zone: String

    /// On Lava Flow the baked direct light and occlusion include the
    /// basalt on the far hillside. Hiding the rocks by batch distance
    /// leaves dark silhouettes on empty ground. Keep those placements
    /// through the full view and let the individual frustum test run.
    @inline(__always) func inRange(_ d2: Float, lavaFlow: Bool) -> Bool {
        d2 >= near*near && (far == 0 || d2 <= far*far || (lavaFlow && kind == 5))
    }

    init(from decoder: any Decoder) throws {
        var d = try decoder.unkeyedContainer()
        kind = try d.decode(Int.self)
        count = try d.decode(Int.self)
        start = try d.decode(Int.self)
        base = try d.decode(Int.self)
        first = try d.decode(Int.self)
        instances = try d.decode(Int.self)
        center = try SIMD3(d.decode(Float.self), d.decode(Float.self), d.decode(Float.self))
        extent = try SIMD3(d.decode(Float.self), d.decode(Float.self), d.decode(Float.self))
        near = try d.decode(Float.self)
        far = try d.decode(Float.self)
        zone = d.isAtEnd ? "" : try d.decode(String.self)
        guard d.isAtEnd, (0...14).contains(kind), count > 0, count.isMultiple(of: 3),
              min(start, base, first) >= 0, instances > 0, extent.min() >= 0,
              near >= 0, far >= 0, simd_abs(center).max() < 1e6, extent.max() < 1e6
        else { throw ParkContentError.invalid("Invalid race draw") }
    }
}

struct RaceLandscape: Sendable {
    // In play.js / runtime/main.js order. The Metal ground palettes share this index.
    static let codes = ["JOTR","OLYM","YOSE","BRCA","ROMO","WHSA","GRSM",
                        "YELL","ACAD","REDW","MORA","LAVO","SUCR"]
    static let allCodes = codes + RaceRoute.stages + RaceRoute.ridgeCircuits
    var streamed: Bool { index >= Self.codes.count }
    let code: String
    let index: Int
    let scale: Float
    let sun: SIMD3<Float>
    let probeRect: SIMD4<Float>
    let probeHeight: Float
    let transport, sky, spray, cedar: Data
    let objects, exposure: Data
    let meshes: [Mesh]
    let pin: RaceBatch
    let icons: URL

    struct Mesh: Sendable {
        let vertices, indices: Data
        let draws: [RaceBatch]

        init(_ content: ParkContent, _ files: [String: ParkBlock], draws: [RaceBatch], instances: Int) throws {
            guard let vb = files["vb"], let ib = files["ib"], vb.size > 0, ib.size > 0,
                  vb.size.isMultiple(of: 32), ib.size.isMultiple(of: 4), !draws.isEmpty
            else { throw ParkContentError.invalid("Invalid race vertex or index buffer") }
            vertices = try content.load(vb)
            indices = try content.load(ib)
            self.draws = draws
            // Validate each unique index span once, even if the source uses it
            // across thousands of trees or rocks. Base instances share a table.
            try indices.withUnsafeBytes { raw in
                let ids = raw.bindMemory(to: UInt32.self)
                var maxima = [Range<Int>: UInt32]()
                for draw in draws {
                    guard draw.start <= ids.count - draw.count, draw.base < vb.size / 32,
                          draw.first <= instances - draw.instances
                    else { throw ParkContentError.invalid("Race draw outside its buffer") }
                    let range = draw.start..<(draw.start + draw.count)
                    let maxIndex = maxima[range] ?? ids[range].max() ?? UInt32.max
                    guard Int(maxIndex) < vb.size / 32 - draw.base else {
                        throw ParkContentError.invalid("Race index outside its mesh")
                    }
                    maxima[range] = maxIndex
                }
            }
        }
    }

    private struct Catalogue: Decodable {
        let version, instances: Int
        let stage, regionOnly, openJournal: Bool?
        let name: String
        let scale: Float
        let sun: SIMD3<Float>
        let map: [Float]
        let files: [String: ParkBlock]
        let draws: [RaceBatch]
        let pages: [Detail]
    }

    private struct Detail: Decodable {
        let id: String
        let low, high: SIMD3<Float>
        let draws: [RaceBatch]
        let files: [String: ParkBlock]

        func overlaps(_ road: RaceBatch) -> Bool {
            let a = road.center - road.extent - 15, b = road.center + road.extent + 15
            return b.x >= low.x && a.x <= high.x && b.z >= low.z && a.z <= high.z
        }
    }

    init(content: ParkContent, code: String) throws {
        let code = code.uppercased()
        guard let index = Self.allCodes.firstIndex(of: code) else {
            throw ParkContentError.invalid("Unknown course \(code)")
        }
        let decoder = JSONDecoder()
        let c = try decoder.decode(Catalogue.self, from: content.manifest(code))
        if index >= Self.codes.count {
            // The only resident race geometry is the collectible. All road,
            // pennant and bridge meshes come from the stage terrain worker.
            guard c.version==3, c.stage==true, c.regionOnly==true, c.openJournal==true,
                  c.name==code, c.map.count==5, c.scale==1.62, c.pages.isEmpty,
                  c.draws.count==1, let pin=c.draws.first, pin.kind==12, pin.first==0,
                  pin.instances==40, c.instances>=40, c.instances<=1024, simd_length(c.sun)>0.5 else {
                throw ParkContentError.invalid("Invalid open stage "+code)
            }
            self.code=code; self.index=index; scale=c.scale; sun=simd_normalize(c.sun)
            probeRect=SIMD4(c.map[0],c.map[1],c.map[2],c.map[3]); probeHeight=c.map[4]
            self.pin=pin; icons=content.root.appendingPathComponent("icons.png")
            meshes=[try Mesh(content,c.files,draws:c.draws,instances:c.instances)]
            objects=Data(); exposure=Data()
            // DriveAssets loads these from the same graded district as Explore.
            transport=Data(); sky=Data(); spray=Data(); cedar=Data()
            return
        }
        guard c.version == 3, c.name == code, (89...500_000).contains(c.instances),
              c.map.count == 5, c.map[2] > 0, c.map[4] > 0, (1...3).contains(c.scale),
              (0.9...1.1).contains(simd_length(c.sun)), c.draws.count <= 65_536,
              let objectBlock = c.files["objects"], objectBlock.size == 64 * c.instances,
              let ao = c.files["exposure"], ao.size >= 4 * c.instances, ao.size.isMultiple(of: 4),
              let light = c.files["light"], light.size == 2048 * 2048 * 4
        else { throw ParkContentError.invalid("Invalid \(code) race catalogue") }
        self.code = code
        self.index = index
        scale = c.scale
        sun = simd_normalize(c.sun)
        probeRect = SIMD4(c.map[0], c.map[1], c.map[2], c.map[3])
        probeHeight = c.map[4]
        guard let pin = c.draws.first(where: { $0.kind == 12 }),
              pin.first == 0, pin.instances == 40 else {
            throw ParkContentError.invalid("Missing race pickup mesh")
        }
        self.pin = pin
        icons = content.root.appendingPathComponent("icons.png")
        let roads = c.draws.filter { $0.kind == 3 }
        let pages = c.pages.filter { roads.contains(where: $0.overlaps) }
        let replacing = Set(pages.map(\.id))
        // Dynamic pins share the validated mesh but have a separate pass. The resident
        // draw for each detail tile must disappear when fine geometry loads.
        let resident = c.draws.filter { !replacing.contains($0.zone) }
        let blocks = [c.files] + pages.map(\.files)
        let size = blocks.reduce(0) { $0 + $1.values.reduce(0) { $0 + $1.size } }
        guard !roads.isEmpty, pages.count == replacing.count, !replacing.contains(""),
              pages.count <= 64, size <= 240 * 1_048_576
        else { throw ParkContentError.invalid("Unexpected race detail set for \(code)") }
        var data = [try Mesh(content, c.files, draws: resident, instances: c.instances)]
        for page in pages {
            guard page.draws.allSatisfy({ $0.kind == 1 }) else {
                throw ParkContentError.invalid("Invalid terrain page \(page.id)")
            }
            data.append(try Mesh(content, page.files, draws: page.draws, instances: c.instances))
        }
        meshes = data
        objects = try content.load(objectBlock)
        exposure = try content.load(ao)
        transport = try content.load(light)
        let maps = try decoder.decode([String: ParkBlock].self, from: content.manifest("textures"))
        guard let needles = maps["spray"], let wood = maps["cedar"],
              needles.size == 4_194_304, wood.size == 4_194_304
        else { throw ParkContentError.invalid("Invalid race vegetation or wood texture") }
        spray = try content.load(needles)
        cedar = try content.load(wood)
        let panorama = content.root.appendingPathComponent("sunrise.png")
        guard let size = try panorama.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              (1...16_777_216).contains(size) else { throw ParkContentError.corrupt("sunrise.png") }
        sky = try Data(contentsOf: panorama, options: .mappedIfSafe)
    }
}

/// Only the raceway triangles are needed to fit the locator rings. The
/// original road crown and bank can differ from the simulation datum.
struct RacePickupSurface: Sendable {
    private struct Strip: Sendable {
        var center, extent: SIMD3<Float>
        var points: [SIMD3<Float>]
        var indices: [UInt32]
    }
    private let strips: [Strip]

    init(_ landscape: RaceLandscape) {
        let base = landscape.meshes[0]
        strips = base.vertices.withUnsafeBytes { vb in
            base.indices.withUnsafeBytes { ib in
                landscape.objects.withUnsafeBytes { transforms in
                    let ids = ib.bindMemory(to: UInt32.self)
                    let t = transforms.bindMemory(to: SIMD4<Float>.self)
                    return base.draws.filter { $0.kind == 3 }.map { row in
                        let indices = Array(ids[row.start..<(row.start + row.count)])
                        let count = Int(indices.max() ?? 0) + 1
                        let a = t[4 * row.first], b = t[4 * row.first + 1], c = t[4 * row.first + 2]
                        let points = (0..<count).map { i in
                            let offset = (row.base + i) * 32
                            let p = SIMD4<Float>(vb.loadUnaligned(fromByteOffset: offset, as: Float.self),
                                vb.loadUnaligned(fromByteOffset: offset + 4, as: Float.self),
                                vb.loadUnaligned(fromByteOffset: offset + 8, as: Float.self), 1)
                            return SIMD3(dot(a,p), dot(b,p), dot(c,p))
                        }
                        return Strip(center: row.center, extent: row.extent, points: points, indices: indices)
                    }
                }
            }
        }
    }

    /// Project onto the closest crossing at this XZ. At a jump or overpass
    /// keep the triangle nearest the lane's supplied height.
    func frame(at p: SIMD3<Float>, facing: simd_float4x4) -> simd_float4x4 {
        var best: Float = 1.2
        var result = facing
        for strip in strips {
            let gap = simd_abs(strip.center - p) - strip.extent
            if gap.x > 0.01 || gap.z > 0.01 || gap.y > best { continue }
            for j in stride(from: 0, to: strip.indices.count, by: 3) {
                let a = strip.points[Int(strip.indices[j])]
                let b = strip.points[Int(strip.indices[j+1])] - a
                let c = strip.points[Int(strip.indices[j+2])] - a
                let v = p - a
                let det = b.x*c.z - b.z*c.x
                if abs(det) < 0.000001 { continue }
                let u = (v.x*c.z - v.z*c.x) / det, w = (b.x*v.z - b.z*v.x) / det
                if u < -0.0001 || w < -0.0001 || u+w > 1.0001 { continue }
                let y = a.y + u*b.y + w*c.y
                if abs(y - p.y) >= best { continue }
                let up = simd_normalize(simd_cross(c,b)) * (det < 0 ? -1 : 1)
                let forward = SIMD3(facing.columns.2.x, facing.columns.2.y, facing.columns.2.z)
                let across = simd_normalize(simd_cross(up, forward))
                let back = simd_cross(across, up)
                result = simd_float4x4(SIMD4(across,0), SIMD4(up,0), SIMD4(back,0), SIMD4(p.x,y,p.z,1))
                best = abs(y - p.y)
            }
        }
        return result
    }
}

/// A basalt face is painted as a unit. Its first corner carries the normal
/// and colour for the triangle. Share the other two corners only where
/// their geometric position and the baked light at every placement agree.
struct LavaFacets: Sendable {
    private(set) var starts = [SIMD3<Int>:Int]()
    private(set) var indices = [UInt32]()

    init?(_ scene: RaceLandscape) {
        guard scene.code == "SUCR", let tile = scene.meshes.first else { return nil }
        let draws = tile.draws.filter { $0.kind == 5 && $0.instances > 1 }
        let groups = Dictionary(grouping: draws) { SIMD3($0.start,$0.count,$0.base) }
        tile.vertices.withUnsafeBytes { vertices in
            tile.indices.withUnsafeBytes { raw in
                scene.objects.withUnsafeBytes { matrices in
                    scene.exposure.withUnsafeBytes { samples in
                        for rows in groups.values.sorted(by: { $0[0].start < $1[0].start }) {
                            add(rows, vertices.bindMemory(to: UInt32.self), raw.bindMemory(to: UInt32.self),
                                matrices.bindMemory(to: SIMD4<Float>.self), samples)
                        }
                    }
                }
            }
        }
        guard !indices.isEmpty else { return nil }
    }

    private mutating func add(_ rows: [RaceBatch], _ v: UnsafeBufferPointer<UInt32>,
                             _ ids: UnsafeBufferPointer<UInt32>, _ transforms: UnsafeBufferPointer<SIMD4<Float>>,
                             _ light: UnsafeRawBufferPointer) {
        let row = rows[0]
        let source = ids[row.start..<(row.start+row.count)]
        var result = Array(source)
        var first = [SIMD3<UInt32>:UInt32]()
        for j in stride(from: 0, to: row.count, by: 3) {
            let a = 8*(row.base + Int(result[j]))
            for offset in 0..<3 {
                let b = 8*(row.base + Int(result[j+offset]))
                // A stem has a wind weight in the high byte. The station
                // and moving plants retain the original indexed shader.
                guard v[b+7] & 0xffff == 5, v[b+4] >> 24 == 0, v[b+3] == v[a+3], v[b+4] == v[a+4],
                      v[b+5] == 0, v[b+6] == 0 else { return }
            }
            first[SIMD3(v[a],v[a+1],v[a+2])] = result[j]
        }
        var pairs = [SIMD2<UInt32>]()
        for j in result.indices where !j.isMultiple(of: 3) {
            let b = 8*(row.base + Int(result[j]))
            let key = SIMD3(v[b],v[b+1],v[b+2])
            if let other = first[key] {
                if other != result[j] {
                    pairs.append(SIMD2(result[j],other))
                    result[j] = other
                }
            } else { first[key] = result[j] }
        }
        guard !pairs.isEmpty else { return }
        let offsets = light.bindMemory(to:UInt32.self)
        let header = (transforms.count / 4) * MemoryLayout<UInt32>.stride
        for draw in rows {
            for obj in draw.first..<(draw.first+draw.instances) {
                guard transforms[4*obj+3] != SIMD4<Float>(repeating:1) else { return }
                if offsets[obj] == 0 { continue }
                // Same unsigned byte address as makeRaceVertex.
                let base = offsets[obj] &+ UInt32(row.base) &- 1
                for pair in pairs {
                    let i = header + Int(base &+ pair.x)
                    let j = header + Int(base &+ pair.y)
                    guard max(i,j) < light.count, light[i] == light[j] else { return }
                }
            }
        }
        starts[SIMD3(row.start,row.count,row.base)] = indices.count
        indices.append(contentsOf: result)
    }
}

/// On Lava Flow Trail the far slope is visible through the starting arch.
/// Use only solid ground to hide scenery behind the nearer ridges. The
/// surface comes from the same resident and detailed meshes as the race.
struct LavaHorizon: Sendable {
    private static let side = 512
    private let pitch: Float
    private let cells: [Float]

    init?(_ scene: RaceLandscape) {
        guard scene.code == "SUCR", scene.scale > 0 else { return nil }
        let step = scene.scale  // one survey metre in race coordinates
        var cells = [Float](repeating: -.infinity, count: Self.side*Self.side)
        scene.objects.withUnsafeBytes { transforms in
            let matrices = transforms.bindMemory(to: SIMD4<Float>.self)
            for mesh in scene.meshes {
                mesh.vertices.withUnsafeBytes { data in
                    let vertices = data.bindMemory(to: Float.self)
                    for draw in mesh.draws where draw.kind == 1 && draw.instances == 1 {
                        // A moved tile or a tile with a draw limit cannot
                        // provide permanent cover. Leave it unknown.
                        let base = draw.first*4
                        guard draw.near == 0, draw.far == 0,
                              matrices[base] == SIMD4(1,0,0,0),
                              matrices[base+1] == SIMD4(0,1,0,0),
                              matrices[base+2] == SIMD4(0,0,1,0) else { continue }
                        Self.add(draw, vertices, step, to: &cells)
                    }
                }
            }
        }
        pitch = step
        self.cells = cells
    }

    private static func add(_ draw: RaceBatch, _ v: UnsafeBufferPointer<Float>,
                            _ pitch: Float, to cells: inout [Float]) {
        // The regular grids have a skirt around all four edges. Ignore
        // that ring and keep the minimum of the four corners of each cell.
        let n = draw.count == 18*18*6 ? 16 : 32
        let width = n+3
        guard draw.count == 6*(n+2)*(n+2), draw.base+width*width <= v.count/8 else { return }
        let start = (draw.base+width+1)*8
        let origin = SIMD2(v[start],v[start+2])/pitch
        let spacing = (v[start+n*8]-v[start])/(Float(n)*pitch)
        guard origin.min() >= -257, origin.max() <= 257, spacing > 0, spacing <= 32 else { return }
        let x = Int(round(origin.x)), z = Int(round(origin.y)), span = Int(round(spacing))
        guard span > 0, min(x,z) >= -side/2, max(x,z)+n*span <= side/2 else { return }
        for j in 0...n {
            for i in 0...n {
                let b = start + 8*(width*j+i)
                guard abs(v[b]-Float(x+i*span)*pitch) <= 0.02,
                      abs(v[b+2]-Float(z+j*span)*pitch) <= 0.02, v[b+1].isFinite else { return }
            }
        }
        for j in 0..<n {
            for i in 0..<n {
                let b = start + 8*(width*j+i) + 1
                let low = min(v[b],v[b+8],v[b+8*width],v[b+8*width+8])
                for r in 0..<span {
                    let dest = (z+side/2+j*span+r)*side + x+side/2+i*span
                    for s in 0..<span { cells[dest+s] = low }
                }
            }
        }
    }

    /// Reject only when *every* ray from the eye to the box crosses
    /// ground. At one depth the entire section of the box must be under
    /// the lowest surface in every cell it touches. Pad both axes for
    /// vertex quantization. Missing a blocker only draws extra geometry.
    @inline(__always) func hidden(_ center: SIMD3<Float>, _ extent: SIMD3<Float>, eye: SIMD3<Float>) -> Bool {
        let delta = center-eye
        if simd_length_squared(delta) < 40*40 { return false }
        let origin = SIMD2(eye.x,eye.z)/pitch+Float(Self.side/2)
        let ray = SIMD2(delta.x,delta.z)/pitch
        let box = SIMD2(extent.x,extent.z)/pitch
        let slope = delta.y+extent.y
        samples: for i in 1...23 {
            let t = Float(i)*(1.0/24.0)
            let start = origin+(ray-box)*t-0.04, end = origin+(ray+box)*t+0.04
            guard start.min() >= 0, end.max() < Float(Self.side) else { continue }
            let top = eye.y + t*slope + 0.08
            for z in Int(start.y)...Int(end.y) {
                let row = z*Self.side
                for x in Int(start.x)...Int(end.x) where cells[row+x] <= top {
                    continue samples
                }
            }
            return true
        }
        return false
    }
}
