import Foundation
import simd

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
        let campIds: [Int]?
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
    /// Original x, z, cumulative metres and desired speed from the park drive.
    let itinerary, introduction: [SIMD4<Double>]
    let campground: JumboAtlas?
    static let west = 9_264.0
    static let north = 1_480.0
    static let width = 1_344.0
    static let depth = 1_216.0
    static let utahStart = DesertDistrict.cedar.arrival
    static let utahHeading = DesertDistrict.cedar.bearing
    private static let datum = 46.0
    private static let columns = 2_689, rows = 2_433
    private static let tilesAcross = 84, tilesDeep = 76
    private let bed, lookup, caps: [Int16]
    private let surfaces: Data

    let code: String
    let walk: VisitSurvey?
    private let area: RegionalTerrain?
    let ridge: RidgeGround?
    var regional: Bool { area != nil || ridge != nil }
    var district: DesertDistrict? { DesertDistrict.find(code) }
    var regionCode: String { district?.code ?? "JOTR" }
    var companion: SkullRockGround? { area?.companion }
    var trailSurvey: VisitSurvey? { walk ?? companion?.walk }
    var regionOrigin: SIMD3<Double> {
        code == "SKUL" || code == "JUMB" ? SIMD3(10320,46,1800) : .zero
    }
    var localBounds: SIMD4<Double> {
        if let ridge {
            let a=ridge.areas.map { SIMD4<Double>($0.sheet.limit) }
            let l=a.map(\.x).min()!, t=a.map(\.y).min()!
            return [l,t,a.map(\.z).max()!-l,a.map(\.w).max()!-t]
        }
        if district != nil, let area { return area.bounds }
        return walk?.bounds ?? SIMD4(-1056,-320,Self.width,Self.depth)
    }
    var bounds: SIMD4<Double> {
        guard let area else { return localBounds }
        return area.bounds-SIMD4(regionOrigin.x,regionOrigin.z,0,0)
    }
    func toRegion(_ p: SIMD2<Double>) -> SIMD2<Double> { p + SIMD2(regionOrigin.x,regionOrigin.z) }
    func fromRegion(_ p: SIMD2<Double>) -> SIMD2<Double> { p - SIMD2(regionOrigin.x,regionOrigin.z) }
    func install(_ patch: RegionContact) { area?.install(patch) }
    func parkContact() { area?.park() }
    func restoreContact() { area?.unpark(restore:true) }
    func discardParkedContact() { area?.unpark(restore:false) }

    init(content: ParkContent, code: String = "SKUL", allowRegion: Bool = true) throws {
        self.code = code
        if let district=DesertDistrict.find(code),district.isRidge {
            ridge=try RidgeGround(content,district:district)
            area=nil; walk=nil; routes=nil; itinerary=[]; introduction=[]; campground=nil
            lookup=[]; caps=[]; bed=[]; surfaces=Data()
            return
        }
        ridge=nil
        if DesertDistrict.find(code) != nil {
            // A fully streamed desert has no permanently loaded
            // walk mesh, Skull Rock insert or campground catalogue.
            area = try RegionalTerrain(content:content,code:code,companion:nil)
            walk = nil; routes = nil; itinerary = []; introduction = []; campground = nil
            lookup = []; caps = []; bed = []; surfaces = Data()
            return
        }
        if allowRegion && ["SKUL","JUMB","JOTR"].contains(code) &&
            !CommandLine.arguments.contains("--local-only") &&
            ["JOTR-kit.json","region-worker.js"].allSatisfy({ FileManager.default.fileExists(atPath:content.root.appendingPathComponent($0).path) }) {
            let other = try SkullRockGround(content:content,code:code == "JOTR" ? "SKUL":"JOTR",allowRegion:false)
            area = try RegionalTerrain(content:content,code:"JOTR",companion:other)
        } else { area = nil }
        if ["JOTR","OLYM","YOSE"].contains(code) {
            walk = try VisitSurvey(content:content,code:code)
            routes = nil; itinerary = []; introduction = []; campground = nil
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
        func samples(_ geometry:String,_ profile:String) throws -> [SIMD4<Double>] {
            if meta.files[geometry] == nil && meta.files[profile] == nil { return [] }
            guard let tour = meta.files[geometry], let pace = meta.files[profile] else {
                throw ParkContentError.invalid("Missing guided drive profile")
            }
            guard tour.size == pace.size*3, pace.size%4 == 0, (16...400_000).contains(pace.size)
            else { throw ParkContentError.invalid("Guided drive survey") }
            let line = try content.load(tour), speeds = try content.load(pace)
            return try line.withUnsafeBytes { path in
                try speeds.withUnsafeBytes { velocity in
                    let xyz = path.bindMemory(to:Float.self), speed = velocity.bindMemory(to:Float.self)
                    var values = [SIMD4<Double>]()
                    for i in speed.indices {
                        let p = SIMD4(Double(xyz[3*i]),Double(xyz[3*i+1]),Double(xyz[3*i+2]),Double(speed[i]))
                        guard p.x >= -1056, p.x < 288, p.y >= -320, (p.y < 896), (p.z > (values.last?.z ?? -1)),
                              p.z < 10_000, p.w>0, p.w<=30 else { throw ParkContentError.invalid("Guided drive sample") }
                        values.append(p)
                    }
                    return values
                }
            }
        }
        itinerary = try samples("tour","pace")
        introduction = try samples("look","slow")
        if let draws = meta.files["draws"] {
            routes = try JSONDecoder().decode(RouteTable.self, from: content.load(draws)).routes
        } else {
            routes = nil
        }
        let region = content.root.appendingPathComponent("JOTR-region.json")
        if FileManager.default.fileExists(atPath:region.path) {
            campground = try JumboAtlas(data:content.manifest("JOTR-region"),routes:routes)
        } else { campground = nil }
    }

    private func localContains(x: Double, z: Double) -> Bool {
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

    private func localAltitude(x: Double, z: Double) -> Double {
        guard localContains(x: x, z: z) else { return .nan }
        if let walk { return walk.height(x-10320,z-1800)+46 }
        let (u, v) = pitch(x: x, z: z)
        let column = Int(u), row = Int(v)
        let fx = u - Double(column), fz = v - Double(row)
        let a = row * Self.columns + column, b = a + Self.columns
        let near = Double(bed[a]) * (1 - fx) + Double(bed[a + 1]) * fx
        let far = Double(bed[b]) * (1 - fx) + Double(bed[b + 1]) * fx
        return (near * (1 - fz) + far * fz) / 128 + Self.datum
    }

    private func localSurface(x: Double, z: Double) -> UInt8 {
        guard localContains(x: x, z: z) else { return 0 }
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

    private func localTop(x: Double, z: Double) -> Double? {
        guard localContains(x: x, z: z) else { return nil }
        return high(Int(((x - Self.west) * 4).rounded()), Int(((z - Self.north) * 4).rounded()))
    }

    /// Same four-corner eligibility test as floorOn in stone-contacts.js.
    /// A crown outside reach contributes zero, preserving the underlying bed.
    private func localSupport(x: Double, z: Double, altitude: Double, cap: Double) -> Double {
        guard localContains(x: x, z: z) else { return .nan }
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
    private func localFloor(x: Double, z: Double) -> Double {
        if let walk {
            guard localContains(x:x,z:z) else { return .nan }
            return walk.support(x-10320,z-1800)+46
        }
        return localSupport(x: x, z: z, altitude: localAltitude(x: x, z: z), cap: .infinity)
    }

    /// Resolve the horizontal overlap separately from the reachable floor.
    /// No depenetration occurs when the footprint clears a rock's crown.
    private func localContact(x: Double, z: Double, radius: Double, limit: Double, chip: Double) -> (x: Double, z: Double) {
        guard localContains(x: x, z: z), radius >= 0, radius.isFinite else { return (x, z) }
        if let walk {
            let q = walk.contact(SIMD2(x-10320,z-1800),radius:radius,limit:limit-46,chip:chip)
            return (q.x+10320,q.y+1800)
        }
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
        init(_ site:RidgeGround.Outpost.Search) {
            title=site.title
            points=site.points
        }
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
    struct Lookout: Decodable, Sendable {
        let title, note, source: String
        let s: Double
        let eye, target: SIMD3<Float>
        let fov: Float
    }
    struct Navigation: Decodable, Sendable {
        let lookouts: [Lookout]
        let mapping: [Int]
    }
    let nav: Navigation
    let scale: Float
    let bounds: SIMD4<Double>
    let field, chart, water: Data
    private let bridges: [Bridge]
    private let deck: [SIMD2<Int>:[Int]]
    private let boards: [SIMD2<Double>]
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
        self.scale = scale
        let nav = try JSONDecoder().decode(Navigation.self,from:content.manifest(code+"-views"))
        guard nav.lookouts.count == 5, nav.mapping.count == 50,
              nav.lookouts.allSatisfy({ (10...120).contains($0.fov) && $0.s >= 0 &&
                  simd_abs($0.eye).max() < 10000 && simd_abs($0.target).max() < 50000 &&
                  simd_distance_squared($0.eye,$0.target)>0.001 }) else { throw invalid }
        self.nav = nav
        let water = try read("water",limit:side*side)
        guard water.count == side*side else { throw invalid }
        self.water = water
        bridges = Bridge.spans(code)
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
        guard nav.lookouts.allSatisfy({ $0.s < route.0 }) else { throw invalid }
        let spans = path.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> [SIMD2<Double>] in
            let count = Int(raw.loadUnaligned(fromByteOffset:16,as:UInt32.self))
            return (0..<count).map { i in SIMD2<Double>(raw.loadUnaligned(fromByteOffset:20+8*i,as:SIMD2<Float>.self)) }
        }
        guard spans.count<128, spans.allSatisfy({ $0.x>=0 && $0.y>$0.x && $0.y<=route.0 }) else { throw invalid }
        boards = spans
        var cells = [SIMD2<Int>:[Int]]()
        if !spans.isEmpty {
            for (j,p) in route.1.enumerated() {
                let station = Double(j)*route.0/Double(route.1.count)
                guard spans.contains(where:{ station >= $0.x-1 && station <= $0.y+1 }) else { continue }
                let key = SIMD2(Int(floor(p.x/6)),Int(floor(p.y/6)))
                for i in -1...1 { for k in -1...1 { cells[key &+ SIMD2(i,k),default:[]].append(j) } }
            }
        }
        deck = cells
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

    private func bare(_ x: Double, _ z: Double) -> Double {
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
        let p = SIMD2(x,z)
        if let bridge = bridges.first(where:{ $0.contains(p) }) {
            return bridge.timber ? 2 : abs(dot(p-bridge.a,bridge.side))>bridge.road ? 3:5
        }
        if deckLift(p) != nil { return 2 }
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

extension VisitSurvey {
    /// Deck profile from crossings.gd. The bridge and the underlying riverbed
    /// remain separate so the navigable strip can span the deep-water mask.
    private struct Bridge: Sendable {
        let a, axis, side: SIMD2<Double>
        let start, end, length, crown, halfWidth, road, extra: Double
        let timber: Bool
        init(_ low: SIMD3<Double>,_ high: SIMD3<Double>,_ rise: Double,_ width: Double,
             road: Double? = nil, extra: Double = 0) {
            a = SIMD2(low.x,low.z)
            let d = SIMD2(high.x,high.z)-a
            axis = normalize(d)
            side = SIMD2(axis.y,-axis.x)
            length = simd_length(d)
            start = low.y; end = high.y; crown = rise
            halfWidth = width/2; self.road = (road ?? width)/2
            self.extra = extra; timber = road == nil
        }
        func contains(_ p: SIMD2<Double>) -> Bool {
            let d = p-a, u = dot(d,axis), v = dot(d,side)
            return u>=0 && u<=length && v > -halfWidth && v < halfWidth+extra
        }
        func floor(_ p: SIMD2<Double>) -> Double {
            let d = p-a, t = min(1,max(0,dot(d,axis)/length))
            return start+(end-start)*t+crown*4*t*(1-t)+(abs(dot(d,side))>road ? 0.08:0)
        }
        static func spans(_ code: String) -> [Self] {
            if code == "OLYM" { return [Self([-131.57,-12.671,163.42],[-127.28,-12.126,155.33],0.253,2.32)] }
            guard code=="YOSE" else { return [] }
            return [
                Self([147.60,1.018,182],[139.81,1.68,245],0.47,11.90,road:7.24,extra:3.34),
                Self([-357.32,1.54,-17.31],[-328.49,1.286,-2.21],0.21,8.22,road:7.32),
                Self([-349.54,0.548,-30.68],[-322.50,0.49,-14.52],0.16,3.81),
                Self([-173.56,-0.91,217.60],[-123.80,-1.06,263.95],0.52,3.26),
                Self([-238.74,0.653,-98.17],[-275.73,0.44,-106.9],0.24,3.12),
                Self([-331.14,0.98,-115.91],[-351.85,0.88,-100.59],0.14,3.12)
            ]
        }
    }

    private func deckLift(_ p: SIMD2<Double>) -> Double? {
        guard !deck.isEmpty, let samples = deck[SIMD2(Int(floor(p.x/6)),Int(floor(p.y/6)))] else { return nil }
        var nearest = 1.112*1.112, station = -1.0, foot = p
        for j in samples {
            let a = line[j], d = line[(j+1)%line.count]-a
            let t = min(1,max(0,dot(p-a,d)/max(1e-8,dot(d,d))))
            let q = a+d*t, dist = simd_distance_squared(q,p)
            if dist < nearest {
                nearest = dist; foot = q; station = (Double(j)+t)*length/Double(line.count)
            }
        }
        for span in boards where station>=span.x && station<=span.y {
            let t = min(1,min(station-span.x,span.y-station)/2.4)
            return bare(foot.x,foot.y)+0.0725+0.19*t*t*(3-2*t)
        }
        return nil
    }
    func walkingUp(_ p: SIMD2<Double>) -> Double {
        let onBridge = bridges.contains { $0.contains(p) }
        func sample(_ x: Double,_ z: Double) -> Double { onBridge ? height(x,z):bare(x,z) }
        let dx = sample(p.x+0.43,p.y)-sample(p.x-0.43,p.y)
        let dz = sample(p.x,p.y+0.43)-sample(p.x,p.y-0.43)
        return 0.86 / sqrt(0.86*0.86+dx*dx+dz*dz)
    }
    func height(_ x: Double, _ z: Double) -> Double {
        let p = SIMD2(x,z)
        var y = bare(x,z)
        guard y.isFinite else { return .nan }
        if let deck = bridges.first(where:{ $0.contains(p) }) { y = max(y,deck.floor(p)) }
        if let raised = deckLift(p) { y = max(y,raised) }
        return y
    }
    func contact(_ p: SIMD2<Double>, radius: Double, limit: Double, chip: Double) -> SIMD2<Double> {
        let cell = SIMD2(Int(floor(p.x/6)),Int(floor(p.y/6)))
        var out = p
        if let nearby = contacts[cell] {
            for obstacle in nearby where obstacle.kind != 2 {
                let q = obstacle.p
                guard limit + (obstacle.kind == 1 ? chip:0) <= Double(q.w) else { continue }
                let center = SIMD2(Double(q.x),Double(q.y)), reach = radius+Double(q.z)
                let offset = out-center, d = dot(offset,offset)
                if d < reach*reach { out = center+(d>1e-8 ? normalize(offset) : SIMD2(1,0))*reach }
            }
        }
        let right = SIMD2(outward.y,-outward.x)
        let a = dot(out-post,right), b = dot(out-post,outward)
        let dx = 2.19+radius-abs(a), dz = 1.57+radius-abs(b)
        if dx>0 && dz>0 && limit<height(post.x,post.y)+stationHeight {
            out += dx<dz ? right*(a<0 ? -dx:dx) : outward*(b<0 ? -dz:dz)
        }
        return out
    }
    func waterLevel(_ p: SIMD2<Double>) -> Double {
        let n = size/2
        let u = p.x-bounds.x-0.5, v = p.y-bounds.y-0.5
        let x = max(0,min(n-2,Int(floor(u)))), z = max(0,min(n-2,Int(floor(v))))
        let i = z*n+x, t = min(1,max(0,u-Double(x))), f = min(1,max(0,v-Double(z)))
        let a = Double(water[i])*(1-t)+Double(water[i+1])*t
        let b = Double(water[i+n])*(1-t)+Double(water[i+n+1])*t
        return (a*(1-f)+b*f)/255
    }
    func deep(_ p: SIMD2<Double>) -> Bool {
        let n = size/2
        let x = min(n-1,max(0,Int(p.x-bounds.x))), z = min(n-1,max(0,Int(p.y-bounds.y)))
        return water[z*n+x]>=96 && waterLevel(p)>0.75 && !bridges.contains(where:{ $0.contains(p) })
    }
    func coordinates(_ p: SIMD2<Double>) -> SIMD2<Double> {
        let uv = simd_clamp((p-SIMD2(bounds.x,bounds.y))*(4/bounds.z),.zero,SIMD2(repeating:4))
        let i = min(3,Int(uv.x)), j = min(3,Int(uv.y))
        let t = uv.x-Double(i), f = uv.y-Double(j)
        func point(_ x: Int, _ z: Int) -> SIMD2<Double> {
            let k = 2*(x+5*z)
            return SIMD2(Double(nav.mapping[k]),Double(nav.mapping[k+1]))*1e-7
        }
        let a = point(i,j)*(1-t)+point(i+1,j)*t
        let b = point(i,j+1)*(1-t)+point(i+1,j+1)*t
        return a*(1-f)+b*f
    }
}

extension SkullRockGround {
    func edge(_ p: SIMD2<Double>) -> Double {
        if let ridge { return ridge.gap(p) }
        let b = bounds
        return min(p.x-b.x,p.y-b.y,b.x+b.z-p.x,b.y+b.w-p.y)
    }
    func deep(_ p: SIMD2<Double>, below:Double = .infinity) -> Bool {
        guard edge(p)>=0 else { return false }
        if let ridge { return ridge.sample(p,cap:below).deep }
        if let area {
            let q = toRegion(p)
            if inHome(q) { return trailSurvey?.deep(q) ?? false }
            if rockGap(q)>=0 { return false }
            return (area.sheet(q)?.water(q) ?? 0)>0.75
        }
        return walk?.deep(p) ?? false
    }
    func waterLevel(_ p: SIMD2<Double>) -> Double {
        guard edge(p)>=0 else { return 0 }
        if let ridge { return ridge.sample(p).water }
        if let area {
            let q = toRegion(p)
            if inHome(q) { return trailSurvey?.waterLevel(q) ?? 0 }
            if rockGap(q)>=0 { return 0 }
            return area.sheet(q)?.water(q) ?? 0
        }
        return walk?.waterLevel(p) ?? 0
    }
    func normal(_ p: SIMD2<Double>, span: Double = 0.7, below:Double = .infinity) -> SIMD3<Double> {
        func y(_ x: Double,_ z: Double) -> Double {
            if let ridge {return ridge.sample([x,z],cap:below).h}
            return elevation(SIMD2(x,z))
        }
        return normalize(SIMD3(y(p.x-span,p.y)-y(p.x+span,p.y),2*span,
                               y(p.x,p.y-span)-y(p.x,p.y+span)))
    }
    func walkingUp(_ p: SIMD2<Double>, below:Double = .infinity) -> Double {
        if ridge != nil {return normal(p,span:0.43,below:below).y}
        if let area {
            let q = toRegion(p)
            if inHome(q), (area.sheet(q)?.insetGap(q) ?? 1e4)>=16, let survey = trailSurvey { return survey.walkingUp(q) }
            return normal(p,span:0.43).y
        }
        return walk?.walkingUp(p) ?? normal(p,span:0.43).y
    }
    // Short lava shelves and overlapping trail ends can have a vertical
    // lip even on level ground. Test the wider grade across the step so a
    // bumpy patch can be traversed without making cliff faces climbable.
    func lowStep(at p: SIMD2<Double>, rise: Double, below: Double) -> Bool {
        guard let ridge, abs(rise) <= 0.65 else { return false }
        let hit=ridge.sample(p,cap:below)
        return hit.structure==0 && hit.water==0 && normal(p,span:1.05,below:below).y>0.81
    }
    func safe(_ p: SIMD2<Double>, walking: Bool, below:Double = .infinity) -> Bool {
        let r = walking ? 0.27:0.42
        guard p.x.isFinite, p.y.isFinite, ready(p,margin:regional ? 1:r),
              !deep(p,below:below), normal(p,below:below).y>0.79,
              normal(p,span:0.43,below:below).y>0.735 else { return false }
        // The map and free camera choose a point before the final heading.
        // Leave wheel room all around it, testing the requested bridge level.
        if !walking, let ridge {
            for i in 0..<8 {
                let a=Double(i)*Double.pi/4
                if ridge.sample(p+SIMD2(cos(a),sin(a))*r,cap:below).deep { return false }
            }
        }
        let x = p.x+10320, z = p.y+1800
        let h = (ridge?.sample(p,cap:below).h ?? elevation(p))+46
        guard h.isFinite else { return false }
        let q = contact(x:x,z:z,radius:r,limit:h+0.12,chip:0)
        return abs(q.x-x)<0.0001 && abs(q.z-z)<0.0001
    }
    /// Search the same six rings used by a free-camera landing. A click in
    /// water never silently transports the player to the opposite bank.
    func safeSpot(_ p: SIMD2<Double>, walking: Bool, radius: Double = 4.32, aerial: Bool = false, below:Double = .infinity) -> SIMD2<Double>? {
        guard p.x.isFinite, p.y.isFinite, radius.isFinite, radius>=0, ready(p,margin:0), !deep(p,below:below) else { return nil }
        let rings = Int(min(24,radius/0.72+1e-6))
        let minimum = walking ? 0.864:0.928
        for ring in 0...rings {
            let count = max(1,8*ring)
            for i in 0..<count {
                let a = 2*Double.pi*Double(i)/Double(count)
                let q = p+SIMD2(cos(a),sin(a))*(0.72*Double(ring))
                guard safe(q,walking:walking,below:below) else { continue }
                if aerial && !(normal(q,span:0.43,below:below).y>=minimum && normal(q,span:0.76,below:below).y>=minimum &&
                    normal(q,span:0.23,below:below).y>=minimum-0.031) { continue }
                return q
            }
        }
        return nil
    }
}

/// The atlas marks the table, while the road arrival is the point on the
/// corrected lane nearest the numbered post. Some tables share a turnout.
struct JumboAtlas: Sendable {
    typealias Point = SIMD2<Double>
    struct Site: Sendable {
        let number: Int
        let table, post, arrival: Point
        var heading: Double { atan2(table.x-arrival.x,arrival.y-table.y) }
    }
    private struct Region: Decodable {
        let jumbo: [Table]?
        let jumboApproach: [String:Point]?
        let jumboRoads: [Lane]?
    }
    private static let origin = Point(10320,1800)
    private struct Table: Decodable {
        let id: String, point: Point
        init(from decoder:any Decoder) throws {
            var row = try decoder.unkeyedContainer()
            id = try row.decode(String.self)
            point = try Point(row.decode(Double.self),row.decode(Double.self))-origin
            guard row.isAtEnd else { throw ParkContentError.invalid("Campsite row") }
        }
    }
    private struct Lane: Decodable {
        let id: Int, line: [Point]
        init(from decoder:any Decoder) throws {
            var row = try decoder.unkeyedContainer()
            id = try row.decode(Int.self)
            _ = try row.decode(Int.self)
            _ = try row.decode(Double.self)
            _ = try row.decode(Double.self)
            let flat = try row.decode([Double].self)
            guard (4...2048).contains(flat.count), flat.count.isMultiple(of:2) else {
                throw ParkContentError.invalid("Campground lane")
            }
            line = stride(from:0,to:flat.count,by:2).map { Point(flat[$0],flat[$0+1])-origin }
            _ = try row.decode(Double.self)
            _ = try row.decode(Double.self)
            guard row.isAtEnd else { throw ParkContentError.invalid("Campground lane endpoints") }
        }
    }
    let sites: [Site], roads: [[Point]]
    init?(data:Data,routes:SkullRockGround.Routes?) throws {
        let region = try JSONDecoder().decode(Region.self,from:data)
        if region.jumbo == nil && region.jumboApproach == nil && region.jumboRoads == nil { return nil }
        let invalid = ParkContentError.invalid("Incomplete Jumbo Rocks campsite atlas")
        guard let rows = region.jumbo, let posts = region.jumboApproach, let lanes = region.jumboRoads,
              rows.count==124, posts.count==124, lanes.count==25, Set(lanes.map(\.id)).count==25 else { throw invalid }
        func valid(_ p:Point)->Bool {
            (-1056...288).contains(p.x) && (-320...896).contains(p.y)
        }
        guard lanes.allSatisfy({ $0.line.allSatisfy(valid) }) else { throw invalid }
        if let routes, let ids = routes.campIds {
            guard ids.count==routes.camp.count, Set(ids)==Set(lanes.map(\.id)) else { throw invalid }
            for (i,id) in ids.enumerated() {
                let road = routes.camp[i]
                guard let line = lanes.first(where:{ $0.id==id })?.line,
                      let a = road.first, let b = road.last,
                      simd_distance(Point(a[0],a[1]),line[0])<0.03,
                      simd_distance(Point(b[0],b[1]),line[line.count-1])<0.03 else { throw invalid }
            }
        }
        let roads = lanes.map(\.line)
        var sites = [Site]()
        for row in rows {
            guard let id = Int(row.id), (1...124).contains(id), let coordinate = posts[row.id],
                  valid(row.point), valid(coordinate-Self.origin) else { throw invalid }
            let post = coordinate-Self.origin
            var nearest = Point.zero, distance = Double.infinity
            for line in roads {
                for j in 1..<line.count {
                    let a = line[j-1], b = line[j]-a
                    let t = min(1,max(0,dot(post-a,b)/max(1e-9,dot(b,b))))
                    let q = a+b*t, d = simd_distance_squared(q,post)
                    if d<distance { nearest = q; distance = d }
                }
            }
            guard distance<400 else { throw invalid }
            sites.append(Site(number:id,table:row.point,post:post,arrival:nearest))
        }
        guard Set(sites.map(\.number)).count==124 else { throw invalid }
        self.roads = roads
        self.sites = sites.sorted { $0.number<$1.number }
    }
}

// C++ and the camera retain the original 10320/46/1800 chassis convention.
// Conversions are relative to the loaded scene, never to a moving patch.
extension SkullRockGround {
    private typealias Point = SIMD2<Double>
    private static let chassis = Point(10320,1800)
    private var yBias: Double { 46-regionOrigin.y }
    private func regionPoint(_ x: Double,_ z: Double) -> Point {
        toRegion(Point(x,z)-Self.chassis)
    }
    private func rockGap(_ p: Point) -> Double {
        guard district == nil else { return -.infinity }
        return min(p.x-Self.west,p.y-Self.north,Self.west+Self.width-p.x,Self.north+Self.depth-p.y)
    }
    private func trailGap(_ p: Point) -> Double {
        guard let b = trailSurvey?.bounds else { return -.infinity }
        return min(p.x-b.x,p.y-b.y,b.x+b.z-p.x,b.y+b.w-p.y)
    }
    private var rock: SkullRockGround { walk == nil ? self : (companion ?? self) }

    /// Includes both permanent sites even if the stream is working elsewhere.
    /// A speculative or failed build can never enlarge the accepted footprint.
    func ready(_ local: SIMD2<Double>, margin: Double = 3) -> Bool {
        guard local.x.isFinite, local.y.isFinite, margin.isFinite, margin>=0 else { return false }
        guard let area else { return edge(local)>=margin }
        let p = toRegion(local)
        if rockGap(p)>=margin { return true }
        let home = trailGap(p)
        let tile = area.sheet(p)
        if home>=margin {
            // A start inside the detailed campground must wait for its
            // road and solids, even though an older walk mesh lies below.
            // The Park Boulevard guide starts exactly on this outline.
            // A wheel may be in the inset even when the kart center is
            // outside, and bedLevel blends both surveys for 16 m.
            let inset = RegionContact.insetOutline(p)
            if inset >= 16+margin { return true }
            guard let tile, area.gap(p,sheet:tile)>=margin else { return false }
            return inset >= 0 || tile.insetGap(p)<0
        }
        return area.gap(p,sheet:tile)>=margin
    }
    func contains(x: Double, z: Double) -> Bool {
        guard regional else { return localContains(x:x,z:z) }
        return ready(Point(x,z)-Self.chassis,margin:0)
    }
    private func inHome(_ p: Point) -> Bool {
        guard let b = trailSurvey?.bounds else { return false }
        return p.x>=b.x && p.y>=b.y && p.x<b.x+b.z && p.y<b.y+b.w
    }
    private func trailAt(_ p: Point, _ tile: RegionContact?) -> VisitSurvey? {
        inHome(p) && (tile?.insetGap(p) ?? 1e4)>=0 ? trailSurvey:nil
    }
    private func bedLevel(_ p: Point, _ tile: RegionContact?) -> Double {
        if rockGap(p)>=0 { return rock.localAltitude(x:p.x,z:p.y) }
        if inHome(p), let survey = trailSurvey {
            let d = tile?.insetGap(p) ?? 1e4
            if d>=16 { return survey.height(p.x,p.y) }
            guard let tile else { return .nan }
            let lower = tile.altitude(p)
            if d <= -2 { return lower }
            let t = (d+2)/18
            return lower+(survey.height(p.x,p.y)-lower)*t*t*(3-2*t)
        }
        return tile?.altitude(p) ?? .nan
    }
    func altitude(x: Double, z: Double) -> Double {
        if let ridge {return ridge.sample(regionPoint(x,z)).h+yBias}
        guard let area else { return localAltitude(x:x,z:z) }
        let p = regionPoint(x,z)
        return bedLevel(p,area.sheet(p))+yBias
    }
    func elevation(_ local: SIMD2<Double>) -> Double {
        if !regional, let walk { return walk.height(local.x,local.y) }
        let p = toRegion(local)
        if rockGap(p)>=0 { return rock.localFloor(x:p.x,z:p.y)-regionOrigin.y }
        return altitude(x:local.x+10320,z:local.y+1800)-46
    }
    func surface(x: Double, z: Double, floorY: Double = .infinity) -> UInt8 {
        if let ridge {return ridge.sample(regionPoint(x,z),cap:floorY-yBias+0.25).kind}
        guard let area else { return localSurface(x:x,z:z) }
        let p = regionPoint(x,z)
        if rockGap(p)>=0 { return rock.localSurface(x:p.x,z:p.y) }
        let sheet = area.sheet(p)
        if let survey = trailAt(p,sheet) { return survey.surface(p.x,p.y) }
        return sheet?.surface(p) ?? 0
    }
    func top(x: Double, z: Double) -> Double? {
        if let ridge {return ridge.obstacle(regionPoint(x,z),eye:.infinity).map { $0+yBias }}
        guard let area else { return localTop(x:x,z:z) }
        let p = regionPoint(x,z)
        if rockGap(p)>=0 { return rock.localTop(x:p.x,z:p.y).map { $0+yBias } }
        guard let tile = area.sheet(p), trailAt(p,tile)==nil else { return nil }
        let h = area.obstacle(p,sheet:tile,eye:.infinity)
        return h > -1000 ? h+yBias:nil
    }
    func obstacle(_ at: SIMD2<Double>, eye: Double) -> Double? {
        if let ridge {return ridge.obstacle(at,eye:eye)}
        let p = toRegion(at)
        if let area, let tile = area.sheet(p), rockGap(p)<0, trailAt(p,tile)==nil {
            return area.obstacle(p,sheet:tile,eye:eye+regionOrigin.y)-regionOrigin.y
        }
        if rockGap(p)>=0 { return rock.localTop(x:p.x,z:p.y).map { $0-regionOrigin.y } }
        return nil
    }
    func support(x: Double, z: Double, altitude: Double, cap: Double) -> Double {
        if let ridge {return ridge.sample(regionPoint(x,z),cap:cap-yBias).h+yBias}
        guard let area else { return localSupport(x:x,z:z,altitude:altitude,cap:cap) }
        let p = regionPoint(x,z)
        if rockGap(p)>=0 { return rock.localSupport(x:p.x,z:p.y,altitude:altitude-yBias,cap:cap-yBias)+yBias }
        let tile = area.sheet(p)
        if trailAt(p,tile) != nil { return altitude }
        guard let tile else { return .nan }
        return area.support(p,sheet:tile,base:altitude-yBias,limit:cap-yBias)+yBias
    }
    func floor(x: Double, z: Double) -> Double {
        if let ridge {return ridge.sample(regionPoint(x,z)).h+yBias}
        guard let area else { return localFloor(x:x,z:z) }
        let p = regionPoint(x,z)
        if rockGap(p)>=0 { return rock.localFloor(x:p.x,z:p.y)+yBias }
        let tile = area.sheet(p)
        if let survey = trailAt(p,tile) {
            let h = survey.support(p.x,p.y)
            if let tile, tile.insetGap(p)<16 {
                return h + (bedLevel(p,tile)-survey.height(p.x,p.y))+yBias
            }
            return h+yBias
        }
        guard let tile else { return .nan }
        return area.support(p,sheet:tile,base:bedLevel(p,tile),limit:.infinity)+yBias
    }
    /// C++ checks each tire and the centre independently. Preserve the
    /// reach ceiling so a low passage can stay beneath the arch or a shelter.
    func landingTop(x:Double,z:Double,cap:Double) -> Double {
        guard let ridge else { return -.infinity }
        return ridge.landingTop(regionPoint(x,z),limit:cap-yBias)+yBias
    }
    func wheelFloor(x: Double, z: Double, cap: Double, previous: Double = .infinity) -> Double {
        if let ridge {
            let p=regionPoint(x,z)
            guard x.isFinite,z.isFinite,ridge.gap(p)>0 else {return .nan}
            if cap.isFinite && simd_distance_squared(p,ridge.push(p,radius:0.085,limit:cap-yBias))>1e-10 {return .nan}
            let hit=ridge.sample(p,cap:cap-yBias)
            // All surveyed terrain carries the wheels, including the space
            // between trails. A deck can carry a kart over deep water.
            guard !hit.deep else { return .nan }
            let h=hit.h+yBias
            // Let the suspension take the step over successive 120 Hz
            // ticks. Never apply this to placement, elevated decks or walls.
            if h>cap, previous.isFinite, cap>previous,
               lowStep(at:p,rise:h-previous,below:cap-yBias) {
                return cap
            }
            return h
        }
        guard let area else { return localFloor(x:x,z:z) }
        let p = regionPoint(x,z)
        if rockGap(p)>=0 { return rock.localFloor(x:p.x,z:p.y)+yBias }
        let tile = area.sheet(p)
        if district == nil, RegionContact.insetOutline(p)<0 && (tile?.insetGap(p) ?? 1e4)>=0 { return .nan }
        if trailAt(p,tile) != nil { return floor(x:x,z:z) }
        guard let tile, area.gap(p,sheet:tile)>=0 else { return .nan }
        let h = bedLevel(p,tile), reach = cap.isFinite ? cap-yBias : h+0.22
        if cap.isFinite {
            let q = area.push(p,sheet:tile,radius:0.085,limit:reach,chip:0)
            if simd_distance_squared(p,q)>1e-10 { return .nan }
        }
        return area.support(p,sheet:tile,base:h,limit:reach)+yBias
    }
    func contact(x: Double, z: Double, radius: Double, limit: Double, chip: Double) -> (x: Double, z: Double) {
        if let ridge {
            guard x.isFinite,z.isFinite,radius.isFinite else { return (x,z) }
            let q=ridge.push(regionPoint(x,z),radius:radius,limit:limit-yBias)+Self.chassis
            return (q.x,q.y)
        }
        guard let area else { return localContact(x:x,z:z,radius:radius,limit:limit,chip:chip) }
        guard radius.isFinite, radius>=0, radius<128, x.isFinite, z.isFinite else { return (x,z) }
        let p = regionPoint(x,z), q: Point
        if rockGap(p)>=0 {
            let v = rock.localContact(x:p.x,z:p.y,radius:radius,limit:limit-yBias,chip:chip)
            q = Point(v.x,v.z)
        } else {
            let tile = area.sheet(p)
            if let survey = trailAt(p,tile) { q = survey.contact(p,radius:radius,limit:limit-yBias,chip:chip) }
            else if let tile { q = area.push(p,sheet:tile,radius:radius,limit:limit-yBias,chip:chip) }
            else { return (x,z) }
        }
        let result = fromRegion(q)+Self.chassis
        return (result.x,result.y)
    }
}
