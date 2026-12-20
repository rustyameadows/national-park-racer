import Foundation

/// Immutable park-space contact atlas from web/gpu/parks/formation.py.
/// The ground is sampled every 50 cm, rock crowns every 25 cm. Visible
/// boulders can change detail independently without changing wheel support.
struct SkullRockGround: Sendable {
    private struct Catalogue: Decodable {
        let version: Int
        let origin, bounds: [Double]
        let files: [String: ParkBlock]
    }

    // The route polylines are the third item of the original draw table.
    // Discard geometry here, as the renderer owns vertex and draw decoding.
    struct Routes: Decodable, Sendable {
        let road, loop, approach, walk: [[Double]]
        let camp, spurs: [[[Double]]]
    }

    private struct RouteTable: Decodable {
        let routes: Routes

        init(from decoder: any Decoder) throws {
            var table = try decoder.unkeyedContainer()
            _ = try table.nestedUnkeyedContainer()
            _ = try table.nestedUnkeyedContainer()
            routes = try table.decode(Routes.self)
            for line in [routes.road, routes.loop, routes.approach, routes.walk] + routes.camp + routes.spurs {
                guard line.allSatisfy({ $0.count == 2 && $0.allSatisfy { abs($0) < 10_000 } }) else {
                    throw ParkContentError.invalid("Invalid Skull Rock map coordinates")
                }
            }
        }
    }

    let routes: Routes?
    static let west = 9_264.0
    static let north = 1_480.0
    static let width = 1_344.0
    static let depth = 1_216.0
    private static let datum = 46.0
    private static let columns = 2_689, rows = 2_433
    private static let tilesAcross = 84, tilesDeep = 76
    private let bed, lookup, caps: [Int16]
    private let surfaces: Data

    let code: String
    let walk: VisitSurvey?
    var bounds: SIMD4<Double> { walk?.bounds ?? SIMD4(-1056,-320,Self.width,Self.depth) }
    init(content: ParkContent, code: String = "SKUL") throws {
        self.code = code
        if ["JOTR","OLYM","YOSE"].contains(code) {
            walk = try VisitSurvey(content:content,code:code)
            routes = nil
            lookup = []; caps = []; bed = []; surfaces = Data()
            return
        }
        walk = nil
        let meta = try JSONDecoder().decode(Catalogue.self, from: content.manifest("JOTR-skull"))
        guard meta.version == 2, meta.origin == [10_320, Self.datum, 1_800],
              meta.bounds == [-1_056, -320, Self.width, Self.depth] else {
            throw ParkContentError.invalid("Unknown Skull Rock version, origin or bounds")
        }

        func read(_ key: String, count: Int) throws -> Data {
            guard let block = meta.files[key], block.size == count else {
                throw ParkContentError.invalid("Missing or incorrectly sized Skull Rock \(key) atlas")
            }
            return try content.load(block)
        }
        func shorts(_ name: String, count: Int) throws -> [Int16] {
            let bytes = try read(name, count: count * 2)
            var values = [Int16](repeating: 0, count: count)
            _ = values.withUnsafeMutableBytes { bytes.copyBytes(to: $0) }
            #if _endian(big)
            for i in values.indices { values[i] = Int16(littleEndian: values[i]) }
            #endif
            return values
        }

        // ride.py writes one 64×64 tile per nonempty lookup cell, in order.
        let nodes = try shorts("lookup", count: Self.tilesAcross * Self.tilesDeep)
        var count = 0
        for node in nodes where node != -1 {
            guard node == count else { throw ParkContentError.invalid("Invalid Skull Rock tile index") }
            count += 1
        }
        lookup = nodes
        caps = try shorts("cap", count: count * 64 * 64)
        let size = Self.columns * Self.rows
        surfaces = try read("type", count: size)
        var heights = try shorts("bed", count: size)
        // In addition to block prediction, the baker differences each 16-bit
        // scanline in place. Its first sample is absolute, including after
        // a block boundary in the middle of the previous scanline.
        for start in stride(from: 0, to: size, by: Self.columns) {
            var height: Int16 = 0
            for i in start..<(start + Self.columns) {
                height &+= heights[i]
                heights[i] = height
            }
        }
        bed = heights
        if let draws = meta.files["draws"] {
            routes = try JSONDecoder().decode(RouteTable.self, from: content.load(draws)).routes
        } else {
            routes = nil
        }
    }

    func contains(x: Double, z: Double) -> Bool {
        if let walk {
            let b = walk.bounds
            return x >= b.x+10320 && x < b.x+10320+b.z && z >= b.y+1800 && z < b.y+1800+b.w
        }
        return x >= Self.west && x <= Self.west + Self.width &&
            z >= Self.north && z <= Self.north + Self.depth
    }

    private func pitch(x: Double, z: Double) -> (Double, Double) {
        (min((x - Self.west) * 2, Double(Self.columns) - 1.0001),
         min((z - Self.north) * 2, Double(Self.rows) - 1.0001))
    }

    func altitude(x: Double, z: Double) -> Double {
        guard contains(x: x, z: z) else { return .nan }
        if let walk { return walk.height(x-10320,z-1800)+46 }
        let (u, v) = pitch(x: x, z: z)
        let column = Int(u), row = Int(v)
        let fx = u - Double(column), fz = v - Double(row)
        let a = row * Self.columns + column, b = a + Self.columns
        let near = Double(bed[a]) * (1 - fx) + Double(bed[a + 1]) * fx
        let far = Double(bed[b]) * (1 - fx) + Double(bed[b + 1]) * fx
        return (near * (1 - fz) + far * fz) / 128 + Self.datum
    }

    func surface(x: Double, z: Double) -> UInt8 {
        guard contains(x: x, z: z) else { return 0 }
        if let walk { return walk.surface(x-10320,z-1800) }
        let (u, v) = pitch(x: x, z: z)
        return surfaces[Int(v.rounded()) * Self.columns + Int(u.rounded())]
    }

    private func high(_ i: Int, _ j: Int) -> Double? {
        guard walk == nil, i >= 0, j >= 0, i < Self.tilesAcross * 64, j < Self.tilesDeep * 64 else { return nil }
        let tile = Int(lookup[(j >> 6) * Self.tilesAcross + (i >> 6)])
        guard tile >= 0 else { return nil }
        let index = tile * 4096 + (j & 63) * 64 + (i & 63)
        return Double(caps[index]) / 128 + Self.datum
    }

    func top(x: Double, z: Double) -> Double? {
        guard contains(x: x, z: z) else { return nil }
        return high(Int(((x - Self.west) * 4).rounded()), Int(((z - Self.north) * 4).rounded()))
    }

    /// Same four-corner eligibility test as floorOn in stone-contacts.js.
    /// A crown outside reach contributes zero, preserving the underlying bed.
    func support(x: Double, z: Double, altitude: Double, cap: Double) -> Double {
        guard contains(x: x, z: z) else { return .nan }
        if walk != nil { return altitude }
        let u = (x - Self.west) * 4, v = (z - Self.north) * 4
        let i = Int(u), j = Int(v)
        var result = altitude
        for a in i...(i + 1) {
            for b in j...(j + 1) {
                guard let h = high(a, b), h >= altitude, h <= cap else { continue }
                result += (1 - abs(u - Double(a))) * (1 - abs(v - Double(b))) * (h - altitude)
            }
        }
        return result
    }

    /// The C++ sample hook checks the returned height against its climb
    /// limit. Give it the full obstacle so it can block an unreachable side.
    func floor(x: Double, z: Double) -> Double {
        if let walk {
            guard contains(x:x,z:z) else { return .nan }
            return walk.support(x-10320,z-1800)+46
        }
        return support(x: x, z: z, altitude: altitude(x: x, z: z), cap: .infinity)
    }

    /// Resolve the horizontal overlap separately from the reachable floor.
    /// No depenetration occurs when the footprint clears a rock's crown.
    func contact(x: Double, z: Double, radius: Double, limit: Double, chip: Double) -> (x: Double, z: Double) {
        guard contains(x: x, z: z), radius >= 0, radius.isFinite else { return (x, z) }
        let u = (x - Self.west) * 4, v = (z - Self.north) * 4
        let s = (radius + 0.112) * 4
        let left = Int(max(0, (u - s).rounded(.up)))
        let right = Int(min(Double(Self.tilesAcross * 64 - 1), (u + s).rounded(.down)))
        let near = Int(max(0, (v - s).rounded(.up)))
        let far = Int(min(Double(Self.tilesDeep * 64 - 1), (v + s).rounded(.down)))
        guard left <= right, near <= far else { return (x, z) }
        var sx = 0.0, sz = 0.0, depth = 0.0, hx = 0.0, hz = 0.0
        for j in near...far {
            for i in left...right {
                guard let h = high(i, j), h > limit + chip else { continue }
                var dx = u - Double(i), dz = v - Double(j)
                let reach = h < limit + 0.28 ? s * 0.88 : s
                var distance = (dx * dx + dz * dz).squareRoot()
                guard distance < reach else { continue }
                let overlap = reach - distance
                if distance < 0.000001 { dx = 0.0995; dz = 0.995; distance = 1 }
                dx /= distance
                dz /= distance
                if overlap > depth { depth = overlap; hx = dx; hz = dz }
                sx += dx * overlap
                sz += dz * overlap
            }
        }
        guard depth >= 0.00003 else { return (x, z) }
        let length = max(1e-8, (sx * sx + sz * sz).squareRoot())
        sx /= length
        sz /= length
        if sx * hx + sz * hz < 0.33 { sx = hx; sz = hz }
        return (x + sx * depth * 0.2503, z + sz * depth * 0.2503)
    }
}

/// The landing and floor archives use the lossless PBG2 grid. Their axes
/// deliberately include the skirt. Interpolate only the visible interior,
/// using the same diagonal and quantized axes as the original triangles.
struct VisitSurvey: Sendable {
    struct Site: Decodable, Sendable {
        let title: String
        let points: [SIMD2<Double>]
        init(from decoder: any Decoder) throws {
            var d = try decoder.unkeyedContainer()
            title = try d.decode(String.self)
            _ = try d.decode(String.self)
            points = try (0..<4).map { _ in
                let p = try SIMD2(d.decode(Double.self), d.decode(Double.self)) * 0.01
                guard abs(p.x) < 3000, abs(p.y) < 3000 else { throw ParkContentError.invalid("Find position") }
                return p
            }
        }
    }
    struct Tile: Sendable {
        let x, z, y: [Float]
        let west, north, inverse: Double
        func sample(_ px: Double, _ pz: Double) -> Double {
            let n = x.count
            let i = 1 + min(n-4, max(0, Int((px-west)*inverse)))
            let j = 1 + min(n-4, max(0, Int((pz-north)*inverse)))
            let a = i+j*n
            let u = min(1, max(0, (Float(px)-x[i])/(x[i+1]-x[i])))
            let v = min(1, max(0, (Float(pz)-z[j])/(z[j+1]-z[j])))
            if u+v <= 1 { return Double(y[a]+u*(y[a+1]-y[a])+v*(y[a+n]-y[a])) }
            let h = y[a+n+1]
            return Double(h+(1-u)*(y[a+n]-h)+(1-v)*(y[a+1]-h))
        }
    }
    private struct SiteMetadata: Decodable {
        struct Visit: Decodable { let size: Int; let field: ParkBlock }
        let scale: Float
        let visit: Visit
        let bounds: [Double]
    }
    let bounds: SIMD4<Double>
    let field, chart: Data
    let size, grid: Int
    let line: [SIMD2<Double>]
    let length: Double
    let sites: [Site]
    private let tiles: [SIMD2<Int>:Tile]
    private struct Obstacle: Sendable {
        let p: SIMD4<Float>
        let kind: UInt8
    }
    private let contacts: [SIMD2<Int>:[Obstacle]]
    let post, outward: SIMD2<Double>
    private let stationHeight: Double
    private static func station(_ code: String) -> (SIMD2<Double>,SIMD2<Double>) {
        switch code {
        case "YOSE": (SIMD2(-191.3741,3.6449),SIMD2(-0.987818,-0.155611))
        case "OLYM": (SIMD2(-76.421,34.016),SIMD2(-0.575629,0.817711))
        default: (SIMD2(248.185,169.709),SIMD2(-0.982313,0.18725))
        }
    }

    init(content: ParkContent, code: String) throws {
        let meta = try JSONDecoder().decode(SiteMetadata.self, from: content.manifest(code+"-walk"))
        guard meta.bounds.count == 4, (1...3).contains(meta.scale),
              meta.visit.size >= 1024, meta.visit.size <= 4096,
              meta.bounds[2] == Double(meta.visit.size)/2, meta.bounds[3] == meta.bounds[2],
              meta.visit.field.size == 4*meta.visit.size*meta.visit.size else {
            throw ParkContentError.invalid("Visit extent")
        }
        let scale = meta.scale, side = meta.visit.size/2
        bounds = SIMD4(meta.bounds)
        size = meta.visit.size
        field = try content.load(meta.visit.field)
        sites = try JSONDecoder().decode([Site].self, from: content.manifest(code+"-finds"))
        guard (3...2048).contains(sites.count) else { throw ParkContentError.invalid("Ranger sites") }
        let cell = code=="JOTR" ? 96 : 32
        grid = cell
        let invalid = ParkContentError.invalid("Invalid visit support for " + code)
        func read(_ suffix: String, limit: Int) throws -> Data {
            let url = content.root.appendingPathComponent(code+"-"+suffix+".bin")
            guard let n = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, (20...limit).contains(n) else { throw invalid }
            return try Data(contentsOf:url,options:.mappedIfSafe)
        }
        let station = Self.station(code)
        post = station.0
        let axis = station.1
        outward = axis/(axis.x*axis.x+axis.y*axis.y).squareRoot()
        stationHeight = code=="JOTR" ? 2.71:4.28
        let solids = try read("solids",limit:8_388_608)
        contacts = try solids.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            var cells = [SIMD2<Int>:[Obstacle]]()
            var p = 0
            while p < b.count {
                guard p+12 <= b.count else { throw invalid }
                let x = Int(b.loadUnaligned(fromByteOffset:p,as:Int32.self))
                let z = Int(b.loadUnaligned(fromByteOffset:p+4,as:Int32.self))
                let count = Int(b.loadUnaligned(fromByteOffset:p+8,as:UInt32.self))
                p += 12
                guard abs(x)<500, abs(z)<500, count<=8192, p+count*17 <= b.count else { throw invalid }
                var entries = [Obstacle]()
                entries.reserveCapacity(count)
                for _ in 0..<count {
                    let obstacle = b.loadUnaligned(fromByteOffset:p,as:SIMD4<Float>.self)
                    let kind = b[p+16]
                    guard abs(obstacle.x)<3000, abs(obstacle.y)<3000, abs(obstacle.w)<5000,
                          obstacle.z>0, obstacle.z<100, kind<=2 else { throw invalid }
                    entries.append(Obstacle(p:obstacle,kind:kind))
                    p += 17
                }
                cells[SIMD2(x,z)] = entries
            }
            return cells
        }
        let path = try read("line",limit:4_194_304)
        let route = try path.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> (Double,[SIMD2<Double>]) in
            let n = Int(raw.loadUnaligned(as:UInt32.self))
            let start = 20 + 8 * Int(raw.loadUnaligned(fromByteOffset:16,as:UInt32.self))
            let length = Double(raw.loadUnaligned(fromByteOffset:4,as:Float.self))
            guard n >= 32, start+20*n == raw.count, (100...100_000).contains(length) else { throw invalid }
            var points = [SIMD2<Double>]()
            for i in 0..<n {
                let p = SIMD2(Double(raw.loadUnaligned(fromByteOffset:start+12*i,as:Float.self)/scale),
                              Double(raw.loadUnaligned(fromByteOffset:start+12*i+8,as:Float.self)/scale))
                guard abs(p.x) < 3000, abs(p.y) < 3000 else { throw invalid }
                points.append(p)
            }
            return (length,points)
        }
        length = route.0
        line = route.1
        let archive = try read("ground",limit:48*1_048_576)
        var patches = [SIMD2<Int>:Tile](), relief = Data()
        try archive.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            let b = p.bindMemory(to:UInt8.self)
            func u32(_ i: Int) -> Int { Int(p.loadUnaligned(fromByteOffset:i,as:UInt32.self)) }
            var offset = 0
            while offset < p.count {
                guard offset+15 <= p.count else { throw invalid }
                let kind = b[offset+4], count = Int(p.loadUnaligned(fromByteOffset:offset+5,as:UInt16.self))
                let n = u32(offset+7), bytes = u32(offset+11)
                offset += 15
                let start = offset
                offset += bytes
                guard offset <= p.count else { throw invalid }
                if kind == 3 {
                    guard n == side, count == 1, bytes == 3*n*n else { throw invalid }
                    relief = Data(count:bytes)
                    relief.withUnsafeMutableBytes { dest in
                        let rgb = dest.bindMemory(to:UInt8.self)
                        for channel in [1,0,2] {
                            var vertical = [UInt8](repeating:0,count:n)
                            for j in 0..<n {
                                var color: UInt8 = 0
                                for i in 0..<n {
                                    let v = i+n*j
                                    vertical[i] &+= b[start+channel*n*n+v]
                                    color &+= vertical[i]
                                    rgb[3*v+channel] = color &+ (channel == 1 ? 0 : rgb[3*v+1])
                                }
                            }
                        }
                    }
                    continue
                }
                guard kind == 0, count > 0, (4...1024).contains(n), bytes == count*n*(8+4*n) else { throw invalid }
                let base = start + 8*count*n, plane = count*n*n
                for t in 0..<count {
                    func axis(_ offset: Int) -> [Float] {
                        (0..<n).map { p.loadUnaligned(fromByteOffset:offset+4*(n*t+$0),as:Float.self)/scale }
                    }
                    let x = axis(start), z = axis(start+4*n*count)
                    guard x.allSatisfy({abs($0)<10_000}), z.allSatisfy({abs($0)<10_000}) else { throw invalid }
                    let west = Double(x[1]).rounded(), north = Double(z[1]).rounded()
                    let width = Int((x[n-2]-x[1]).rounded())
                    guard width > 0, width <= 1024, width.isMultiple(of:cell) else { throw invalid }
                    var y = [Float](repeating:0,count:n*n)
                    for j in 0..<n {
                        var h: UInt32 = 0
                        for i in 0..<n {
                            let k = i+j*n, a = base+t*n*n+k
                            let lo = UInt32(b[a]) | UInt32(b[a+plane]) << 8
                            let hi = UInt32(b[a+2*plane]) << 16 | UInt32(b[a+3*plane]) << 24
                            h &+= lo | hi
                            y[k] = Float(bitPattern:h)/scale
                            guard abs(y[k])<10_000 else { throw invalid }
                        }
                    }
                    let tile = Tile(x:x,z:z,y:y,west:west,north:north,inverse:Double(n-3)/Double(width))
                    for i in 0..<(width/cell) {
                        for j in 0..<(width/cell) { patches[SIMD2(Int(west)/cell+i,Int(north)/cell+j)] = tile }
                    }
                }
            }
        }
        guard !patches.isEmpty, !relief.isEmpty else { throw invalid }
        tiles = patches
        chart = relief
    }

    func height(_ x: Double, _ z: Double) -> Double {
        guard abs(x)<10_000, abs(z)<10_000 else { return .nan }
        let key = SIMD2(Int((x/Double(grid)).rounded(.down)),Int((z/Double(grid)).rounded(.down)))
        return tiles[key]?.sample(x,z) ?? .nan
    }
    /// Each C++ proposal already probes the centre and all four tires.
    /// The small rim here is the tire radius, not another entire wheelbase.
    /// An unreachable top blocks the proposal. A jump can clear a low log.
    func support(_ x: Double, _ z: Double) -> Double {
        let bare = height(x,z)
        guard bare.isFinite else { return .nan }
        let a = x-post.x, b = z-post.y
        if abs(a*outward.y-b*outward.x)<2.19 && abs(a*outward.x+b*outward.y)<1.57 {
            return bare+stationHeight
        }
        let key = SIMD2(Int((x/6).rounded(.down)),Int((z/6).rounded(.down)))
        guard let entries = contacts[key] else { return bare }
        var h = bare
        for entry in entries {
            let q = entry.p, top = Double(q.w)
            if top <= h { continue }
            let dx = x-Double(q.x), dz = z-Double(q.y)
            let r = Double(q.z), d = dx*dx+dz*dz
            let reach = r+(entry.kind == 2 ? 0.28:0.065)
            if d>=reach*reach { continue }
            if entry.kind == 0 { h = top; continue }
            let core = r*(entry.kind == 2 ? 0.28:0.53)
            let u = min(1,max(0,(d.squareRoot()-core)/(reach-core)))
            let rim = u*u*(3-2*u)
            if entry.kind == 2 { h = max(h,bare+min(0.17,top-bare)*(1-rim)) }
            else { h = max(h,top-min(top-bare,0.122)*rim) }
        }
        return h
    }

    func surface(_ x: Double, _ z: Double) -> UInt8 {
        let i = min(size-1,max(0,Int((x-bounds.x)*2)))
        let j = min(size-1,max(0,Int((z-bounds.y)*2)))
        let k = 4*(i+j*size)
        if field[k] >= 115 {
            let road = field[k+1]
            return road >= 216 ? 5 : road >= 200 ? 6 : road >> 6
        }
        return field[k+2] > 24 ? 4 : 0
    }
}
