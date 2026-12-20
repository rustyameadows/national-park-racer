import CryptoKit
import Darwin
import Foundation

// Offline compatibility check for the regional elevation catalogues. This
// exercises the native page reader without loading a game, renderer or GPU.
private func require(_ pass: Bool, _ message: @autoclosure () -> String) throws {
    if !pass { throw ParkContentError.invalid(message()) }
}

/// ParkBlock checks offsets, masks, compressed sizes and digests. Also check
/// the semantic channel count, since a different record shape can fit the
/// exact same byte count and still represent the wrong type of surface.
private struct Plane: Decodable {
    let block: ParkBlock
    let stride: Int
    enum Keys: CodingKey { case chunks }
    init(from decoder: any Decoder) throws {
        block = try ParkBlock(from:decoder)
        let fields = try decoder.container(keyedBy:Keys.self)
        var chunks = try fields.nestedUnkeyedContainer(forKey:.chunks)
        var lanes = 0
        while !chunks.isAtEnd {
            var c = try chunks.nestedUnkeyedContainer()
            _ = try c.decode(String.self)
            _ = try c.decode(Int.self)
            _ = try c.decode(Int.self)
            let width = try c.decode(Int.self)
            try require(lanes == 0 || lanes == width, "Mixed record strides")
            lanes = width
        }
        stride = lanes
    }
    func load(_ store: ParkContent, _ key: String, lanes: Int, size: Int) throws -> Data {
        try require(stride == lanes && block.size == size && (1...8_388_608).contains(size),
                    "\(key) expected \(size) bytes of \(lanes)-channel data, got \(block.size) bytes with stride \(stride)")
        return try store.load(block)
    }
}

private struct Region: Decodable {
    struct Files: Decodable { let ridges, rim: Plane }
    let code: String
    let version, tile, step, coarse, epsg: Int
    let bounds: [Int]
    let utm: [Double]
    let files: Files
    let cells, horizon: [String:Plane]
}
private struct Visit: Decodable {
    struct Area: Decodable { let extent: [Double] }
    let visit: Area
}
private struct Kit: Decodable {
    struct Inset: Decodable {
        let name: String
        let x, z, step: Double
        let width, height, precision: Int
        let valley: Bool
        let files: Plane
    }
    let code: String
    let version: Int
    let heights: [Inset]
}
private struct Probe: Decodable {
    let digest: String
    let samples: [[Double]]
}

/// The regional elevation grid stores unsigned row deltas wrapped at 16 bits,
/// followed by land class and (except on the broad ridge map) cover. The
/// inset surveys instead integrate *signed* deltas at their own precision.
private struct Grid {
    let width, height: Int
    let q: [Float], mask, cover: [UInt8]

    init(_ store: ParkContent, _ key: String, _ plane: Plane, width: Int, height: Int,
         lanes: Int, precision: Int = 12, valley: Bool = false) throws {
        try require((2...2048).contains(width) && (2...2048).contains(height) && (1...128).contains(precision),
                    "\(key) invalid grid dimensions or precision")
        let n = width*height
        let bytes = try plane.load(store,key,lanes:lanes,size:n*lanes+(valley ? 524_288 : 0))
        var values = [Float](repeating:0,count:n)
        var classes = [UInt8](repeating:0,count:lanes >= 3 ? n : 0)
        var habitat = [UInt8](repeating:0,count:lanes == 4 ? n : 0)
        try bytes.withUnsafeBytes { (data: UnsafeRawBufferPointer) in
            let raw = data.bindMemory(to:UInt8.self)
            for row in 0..<height {
                var level = 0
                for i in (row*width)..<((row+1)*width) {
                    let k = i*lanes
                    let d = UInt16(raw[k]) | UInt16(raw[k+1]) << 8
                    if lanes == 2 {
                        level += Int(Int16(bitPattern:d))
                        values[i] = Float(Double(level)/Double(precision))
                    } else {
                        level = (level + Int(d)) & 65535
                        values[i] = Float(Double(level)/12-128)
                        classes[i] = raw[k+2]
                        if lanes == 4 { habitat[i] = raw[k+3] }
                    }
                    try require(values[i].isFinite && abs(values[i]) < 6000, "\(key) invalid altitude at \(i)")
                }
            }
        }
        if valley { habitat = Array(bytes.suffix(524_288)) }
        self.width = width
        self.height = height
        q = values
        mask = classes
        cover = habitat
    }

    // Compare every recovered Float32 bit and every material/vegetation byte.
    // Probe metric coordinates independently to catch scale and origin errors.
    func verify(_ key: String, _ probes: inout [String:Probe], x: Double, z: Double, step: Double) throws {
        guard let expected = probes.removeValue(forKey:key), expected.samples.count == 5 else {
            throw ParkContentError.invalid("Missing reference for \(key)")
        }
        var hash = SHA256()
        q.withUnsafeBytes { hash.update(bufferPointer:$0) }
        mask.withUnsafeBytes { hash.update(bufferPointer:$0) }
        cover.withUnsafeBytes { hash.update(bufferPointer:$0) }
        let actual = hash.finalize().map { String(format:"%02x",$0) }.joined()
        try require(actual == expected.digest, "\(key) differs from the production terrain decoder")
        for p in expected.samples {
            try require(p.count == 3, "\(key) malformed reference sample")
            let u = (p[0]-x)/step, v = (p[1]-z)/step
            try require(u >= 0 && u < Double(width-1) && v >= 0 && v < Double(height-1),
                        "\(key) sample outside grid at \(p)")
            let i = Int(u), j = Int(v), k = j*width+i, a = u-Double(i), b = v-Double(j)
            let north = Double(q[k])*(1-a)+Double(q[k+1])*a
            let south = Double(q[k+width])*(1-a)+Double(q[k+width+1])*a
            let y = north*(1-b)+south*b
            try require(y.isFinite && abs(y-p[2]) < 1e-6, "\(key) expected \(p), sampled \(y)")
        }
    }

    func edge(_ start: Int, _ stride: Int) -> [UInt64] {
        (0...256).map {
            let i = start+$0*stride
            return UInt64(q[i].bitPattern) << 16 | UInt64(mask[i]) << 8 | UInt64(cover[i])
        }
    }
}

private func tiles(_ store: ParkContent, _ meta: Region, _ name: String, _ table: [String:Plane],
                   step: Int, probes: inout [String:Probe]) throws -> Int {
    let span = 256*step, nx = meta.bounds[2]/span, nz = meta.bounds[3]/span
    let prefix = meta.code+"."+name
    let keys = try table.keys.map { key -> Int in
        guard let id = Int(key), String(id) == key, (0..<(nx*nz)).contains(id) else {
            throw ParkContentError.invalid("\(prefix) invalid page index \(key)")
        }
        return id
    }.sorted()
    // At most one preceding row of south edges, plus the last east edge.
    // A tile can be absent outside the playable park boundary.
    var south = [Int:[UInt64]](), east: [UInt64]?
    var seams = 0
    for id in keys {
        try autoreleasepool {
            let key = prefix+"."+String(id)
            let grid = try Grid(store,key,table[String(id)]!,width:257,height:257,lanes:4)
            let x = meta.bounds[0]+(id%nx)*span, z = meta.bounds[1]+(id/nx)*span
            try grid.verify(key,&probes,x:Double(x),z:Double(z),step:Double(step))
            if let west = east {
                try require(west == grid.edge(0,257), "\(key) west edge mismatch")
                seams += 1
            }
            if let north = south.removeValue(forKey:id) {
                try require(north == grid.edge(0,1), "\(key) north edge mismatch")
                seams += 1
            }
            let hasEast = id%nx < nx-1 && table[String(id+1)] != nil
            east = hasEast ? grid.edge(256,257) : nil
            if table[String(id+nx)] != nil { south[id+nx] = grid.edge(256*257,1) }
        }
    }
    try require(seams > 0 && south.isEmpty && east == nil, "\(prefix) incomplete seam checks")
    return seams
}

@main enum RegionTests {
    static func main() {
        do { try run() }
        catch {
            FileHandle.standardError.write(Data("Region test failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
    private static func run() throws {
        let args = CommandLine.arguments
        try require(args.count == 3, "Run Tests/test-regions.sh [GPU_BUNDLES]")
        let store = ParkContent(root:URL(fileURLWithPath:args[1]))
        let decoder = JSONDecoder()
        var probes = try decoder.decode([String:Probe].self,from:Data(contentsOf:URL(fileURLWithPath:args[2])))
        let total = probes.count
        // Pin coordinate systems, extents and coverage for the three released
        // catalogues. Two decoders must not both pass on a truncated manifest.
        let parks: [(String,Int,[Int],[Double],Int,Int,Int)] = [
            ("JOTR",26911,[-32500,-19900,122880,65536],[576500,3764100,1270],1111,114,4),
            ("OLYM",32610,[-70240,-66480,139264,122880],[430240,5301520,189],1461,190,8),
            ("YOSE",32611,[-31680,-55280,73728,90112],[271680,4180720,1208],943,96,3)
        ]
        for (code,epsg,bounds,datum,cells,horizon,insets) in parks {
            let meta = try decoder.decode(Region.self,from:store.manifest(code+"-region"))
            let kit = try decoder.decode(Kit.self,from:store.manifest(code+"-kit"))
            try require(meta.version == 2 && meta.code == code && meta.bounds == bounds &&
                        meta.epsg == epsg && meta.utm == datum && meta.tile == 2048 &&
                        meta.step == 8 && meta.coarse == 128, "\(code) unknown regional format or projection")
            try require(kit.version == 1 && kit.code == code && kit.heights.count == insets &&
                        meta.cells.count == cells && meta.horizon.count == horizon, "\(code) unexpected page count")

            let ridge = code+".ridges"
            let w = bounds[2]/meta.coarse+1, h = bounds[3]/meta.coarse+1
            try Grid(store,ridge,meta.files.ridges,width:w,height:h,lanes:3)
                .verify(ridge,&probes,x:Double(bounds[0]),z:Double(bounds[1]),step:Double(meta.coarse))
            let extent = try decoder.decode(Visit.self,from:store.manifest(code+"-walk")).visit.extent
            guard extent.count == 4, let size = Int(exactly:extent[2]), (1...8192).contains(size) else {
                throw ParkContentError.invalid("\(code) malformed walk extent")
            }
            let rim = try meta.files.rim.load(store,code+".rim",lanes:4,size:4*(size+1)*4)
            try rim.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                for i in stride(from:0,to:rim.count,by:4) {
                    let y = Float(bitPattern:UInt32(littleEndian:raw.loadUnaligned(fromByteOffset:i,as:UInt32.self)))
                    try require(y.isFinite && abs(y) < 6000, "\(code) invalid walk boundary height")
                }
            }
            let near = try tiles(store,meta,"cells",meta.cells,step:meta.step,probes:&probes)
            let mid = try tiles(store,meta,"horizon",meta.horizon,step:meta.step*4,probes:&probes)
            for spec in kit.heights {
                let key = code+"."+spec.name
                try require(spec.step == 1 || spec.step == 128, "\(key) unknown survey spacing")
                try Grid(store,key,spec.files,width:spec.width,height:spec.height,lanes:2,
                         precision:spec.precision,valley:spec.valley)
                    .verify(key,&probes,x:spec.x,z:spec.z,step:spec.step)
            }
            print("\(code)  \(cells) local, \(horizon) intermediate, \(w)×\(h) ridge, \(insets) surveys, \(near+mid) seams and walk rim OK")
        }
        try require(probes.isEmpty,"Unused production reference grids")
        var usage = rusage()
        let memory = getrusage(RUSAGE_SELF,&usage) == 0 ? ", peak native RSS \(usage.ru_maxrss/1_048_576) MiB" : ""
        print("PASS  \(total) grids matched production data and \(total*5) height samples\(memory)")
    }
}
