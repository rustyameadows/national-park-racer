import CoreGraphics
import Foundation
import simd

/// Preserve both native vertex streams and their instance tables. Each page
/// remains indexed. Detail meshes and coarse replacements share a group ID.
struct ExploreLandscape: Sendable {
    struct Row: Decodable, Sendable {
        let kind, count, start, base, first, instances: Int
        var center, extent: SIMD3<Float>
        var near, far: Float
        var group = -1, zone = "", crown = -1
        init(from decoder: any Decoder) throws {
            var c = try decoder.unkeyedContainer()
            kind = try c.decode(Int.self)
            count = try c.decode(Int.self)
            start = try c.decode(Int.self)
            base = try c.decode(Int.self)
            first = try c.decode(Int.self)
            instances = try c.decode(Int.self)
            center = try SIMD3(c.decode(Float.self),c.decode(Float.self),c.decode(Float.self))
            extent = try SIMD3(c.decode(Float.self),c.decode(Float.self),c.decode(Float.self))
            near = try c.decode(Float.self)
            far = try c.decode(Float.self)
            if !c.isAtEnd {
                if let id = try? c.decode(Int.self) { group = id }
                else { zone = try c.decode(String.self) }
            }
            if !c.isAtEnd { crown = try c.decode(Int.self) }
            guard c.isAtEnd, (0...15).contains(kind), (1...50_000_000).contains(count),
                  count%3 == 0, min(start,base,first) >= 0, (1...500_000).contains(instances),
                  simd_abs(center).max() < 100_000, extent.min() >= 0, extent.max()<100_000
            else { throw ParkContentError.invalid("Visit draw row") }
        }
    }
    struct Mesh: Sendable {
        let vb, ib: Data
        let bits, layer: Int
        let rows: [Row]
    }
    private struct Table: Decodable {
        let base: [Row], pages: [[Row]]
        init(from decoder: any Decoder) throws {
            var c = try decoder.unkeyedContainer()
            base = try c.decode([Row].self)
            pages = try c.decode([[Row]].self)
        }
    }
    private struct Catalogue: Decodable {
        // Rock layer IDs are integers. Survey IDs use signed grid strings.
        struct TileID: Decodable {
            let zone: String?
            init(from decoder: any Decoder) throws {
                let value = try decoder.singleValueContainer()
                if let id = try? value.decode(String.self) { zone = id }
                else { _ = try value.decode(Int.self); zone = nil }
            }
        }
        struct Detail: Decodable {
            let layer, bits: Int?
            let id: TileID?
            let low, high: SIMD3<Float>?
            let files: [String:ParkBlock]
            let draws: [Row]?
        }
        struct Walk: Decodable {
            let extent: SIMD4<Float>
            let trail: ParkBlock
        }
        let version: Int
        let files: [String:ParkBlock]
        let pages: [Detail]
        let draws: [Row]?
        let finder: [[Int]]?
        let crowns: [[[Int]]]?
        let scale: Float, sun: SIMD3<Float>, map: [Float]
        let visit: Walk?
        let bits: Int?
    }
    let isWalk: Bool
    let index: Int
    let sun: SIMD3<Float>, probeRect: SIMD4<Float>, probeHeight: Float
    let spray, sky, field, trail, exposure: Data?
    let transport, objects: Data
    let extent: SIMD4<Float>
    let map: CGImage?
    /// A single decision for both versions of a survey tile prevents holes
    /// where distance tests on differently shaped meshes would disagree.
    struct Zone: Sendable {
        let low, high: V3
        func detailed(at eye: V3) -> Bool {
            let delta = simd_max(simd_max(low-eye, eye-high), .zero)
            return simd_length_squared(delta) <= 785*785
        }
    }
    let zones: [Zone]
    let meshes: [Mesh]
    let finder: [[Int]]
    let crowns: [[[Int]]]
    var triangleCount: Int { meshes.reduce(0) { $0+$1.ib.count/($1.bits/8)/3 } }

    init(content: ParkContent, ground: SkullRockGround) throws {
        let walk = ground.walk != nil
        isWalk = walk
        index = ["JOTR","OLYM","YOSE"].firstIndex(of:ground.code) ?? 0
        let decoder = JSONDecoder()
        let c = try decoder.decode(Catalogue.self,from:content.manifest(walk ? ground.code+"-walk" : "JOTR-skull"))
        func invalid(_ line: Int = #line) -> ParkContentError { .invalid("Invalid geometry for "+ground.code+" at line "+String(line)) }
        guard c.version == (walk ? 3:2), (1...3).contains(c.scale), c.map.count == 5,
              c.pages.count < 4096, let transforms = c.files["objects"], transforms.size%64 == 0,
              let light = c.files["light"], light.size == 2048*2048*4 else { throw invalid() }
        let scale = c.scale
        sun = c.sun
        probeRect = SIMD4(c.map[0],c.map[1],c.map[2],c.map[3])/scale
        probeHeight = c.map[4]/scale
        transport = try content.load(light)
        var placements = try content.load(transforms)
        placements.withUnsafeMutableBytes { p in
            let rows = p.bindMemory(to:SIMD4<Float>.self)
            for i in stride(from:0,to:rows.count,by:4) {
                rows[i] /= scale; rows[i+1] /= scale; rows[i+2] /= scale
            }
        }
        objects = placements
        let base: [Row], detail: [[Row]]
        if let w = ground.walk {
            guard let rows = c.draws, let visit = c.visit, visit.trail.size == 2048*2048,
                  let ao = c.files["exposure"], ao.size >= transforms.size/16, ao.size%4 == 0,
                  let items = c.finder, items.count == 15,
                  let sprayBlock = try decoder.decode([String:ParkBlock].self,from:content.manifest("textures"))["spray"],
                  sprayBlock.size == 4_194_304 else { throw invalid() }
            trail = try content.load(visit.trail)
            field = w.field
            extent = visit.extent
            exposure = try content.load(ao)
            spray = try content.load(sprayBlock)
            sky = try Data(contentsOf:content.root.appendingPathComponent("sunrise.png"),options:.mappedIfSafe)
            let n = w.size/2
            guard let provider = CGDataProvider(data:w.chart as CFData), let space = CGColorSpace(name:CGColorSpace.sRGB)
            else { throw invalid() }
            map = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:24,bytesPerRow:n*3,space:space,
                          bitmapInfo:CGBitmapInfo(rawValue:0),provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
            finder = items
            crowns = c.crowns ?? []
            var slots = [String:Int](), bounds = [Zone]()
            detail = try c.pages.enumerated().map { slot, page in
                guard let id = page.id?.zone, !id.isEmpty, let low = page.low, let high = page.high,
                      (high-low).min() >= 0, simd_length_squared(high-low).isFinite,
                      let draws = page.draws, !draws.isEmpty, slots.updateValue(slot,forKey:id) == nil
                else { throw invalid() }
                bounds.append(Zone(low:low/scale,high:high/scale))
                return draws.map { var r = $0; r.group = slot; return r }
            }
            zones = bounds
            base = rows.map { var r = $0; r.group = slots[r.zone] ?? -1; return r }
        } else {
            spray = nil; sky = nil; field = nil; trail = nil; map = nil; exposure = nil; extent = .zero
            finder = []; crowns = []
            guard let draws = c.files["draws"] else { throw invalid() }
            let table = try decoder.decode(Table.self,from:content.load(draws))
            zones = []
            base = table.base
            detail = table.pages
        }
        guard detail.count == c.pages.count, !base.isEmpty else { throw invalid() }
        var totalSize = 0
        func mesh(_ files: [String:ParkBlock], _ rows: [Row], bits: Int, layer: Int) throws -> Mesh {
            try Task.checkCancellation()
            let width = walk ? 32:28
            guard let vb = files["vb"], let ib = files["ib"], min(vb.size,ib.size)>0,
                  bits == 16 || bits == 32, vb.size%width == 0, ib.size%(bits/8) == 0 else { throw invalid() }
            totalSize += vb.size + ib.size
            guard totalSize <= 512*1_048_576 else { throw invalid() }
            let data = try content.load(ib)
            let result = try data.withUnsafeBytes { (ids: UnsafeRawBufferPointer) -> [Row] in
                var checked = [Range<Int>:Int]()
                func validate(_ count: Int, _ start: Int, _ base: Int) throws {
                    guard start >= 0, count > 0, start <= ib.size/(bits/8)-count, base>=0, base < vb.size/width else { throw invalid() }
                    let range = start..<(start+count)
                    let m: Int
                    if let prev = checked[range] { m = prev }
                    else if bits == 16 { m = Int(ids.bindMemory(to:UInt16.self)[range].max() ?? .max) }
                    else { m = Int(ids.bindMemory(to:UInt32.self)[range].max() ?? .max) }
                    guard m < vb.size/width-base else { throw invalid() }
                    checked[range] = m
                }
                if layer == 2 && walk {
                    for row in c.finder ?? [] {
                        guard row.count == 4 else { throw invalid() }
                        try validate(row[1],row[2],row[3])
                    }
                    for row in (c.crowns ?? []).joined() {
                        guard row.count == 3 else { throw invalid() }
                        try validate(row[0],row[1],row[2])
                    }
                }
                return try rows.map { source in
                    guard source.first <= transforms.size/64-source.instances else { throw invalid() }
                    try validate(source.count,source.start,source.base)
                    var r = source
                    r.center /= scale; r.extent /= scale; r.near /= scale; r.far /= scale
                    return r
                }
            }
            return try Mesh(vb:content.load(vb),ib:data,bits:bits,layer:layer,rows:result)
        }
        var meshes = [try mesh(c.files,base,bits:c.bits ?? 32,layer:2)]
        for i in c.pages.indices {
            let page = c.pages[i]
            meshes.append(try mesh(page.files,detail[i],bits:page.bits ?? 32,layer:page.layer ?? 3))
        }
        self.meshes = meshes
    }
}
