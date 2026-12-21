import Foundation
import simd
import Synchronization

private typealias GroundPoint = SIMD2<Double>

private func ease(_ f: Double) -> Double {
    let t = max(0, min(1, f))
    return t*t*(3-2*t)
}
private func cell(_ p: GroundPoint, size: Double) -> Int {
    Int(floor(p.x / size)) + 32768 * Int(floor(p.y / size))
}

/// The CPU side of a single completed Field.build. Coordinates are always
/// regional metres. Neither display scale nor UTM northing enters this grid.
final class RegionContact: Sendable {
    let center: SIMD2<Double>
    let code: String
    private let width: Int
    var radius: Double { Double(width/2) }
    private let height: [Float]
    private let mask: Data
    private let spans: [[Double]]
    private let courts, flares: Bool
    private struct Solid: Sendable {
        let point: GroundPoint
        let radius, top: Double
        let chip: Bool
    }
    private let grid: [Int:[Solid]]

    // The first drive is created before the stream starts. Restrict its
    // temporary contact to a surveyed apron, cut from the same worker grid.
    init(arrival content: ParkContent, district: DesertDistrict) throws {
        struct Arrival: Decodable {
            struct Sheet: Decodable { let x,z:Double, alt:[Float], type:[UInt8] }
            let start: Sheet
        }
        let pad = try JSONDecoder().decode(Arrival.self,from:content.manifest(district.code+"-contacts")).start
        guard pad.x == district.arrival.x.rounded(.towardZero), pad.z == district.arrival.y.rounded(.towardZero),
              pad.alt.count == 289, pad.type.count == 289,
              pad.alt.allSatisfy({ abs($0) < 1000 }), pad.type.allSatisfy({ $0 <= 6 }) else {
            throw ParkContentError.invalid(district.name+" arrival")
        }
        code = district.code
        spans = []; courts = false; flares = true
        width = 17
        center = SIMD2(pad.x,pad.z)
        height = pad.alt
        mask = Data(pad.type)
        grid = [:]
    }
    init(x: Double, z: Double, alt: Data, type: Data, mask: Data, colliders: Data, valleyBed: Data?,
         code: String = "JOTR", spans: [[Double]] = [], courts: Bool = false, flares: Bool = false) throws {
        let invalid = ParkContentError.invalid("Incomplete regional contact sheet")
        guard abs(x)<100_000, abs(z)<100_000, alt.count == 257*257*4, type.count == 257*257,
              mask.count == 1024*1024*4, colliders.count.isMultiple(of:20), colliders.count <= 20*65536,
              spans.allSatisfy({ $0.count == 10 }), valleyBed == nil || valleyBed?.count == alt.count else { throw invalid }
        self.code = code
        self.spans = spans
        self.courts = courts
        self.flares = flares
        width = 257
        center = SIMD2(x,z)
        self.mask = mask
        height = alt.withUnsafeBytes { Array($0.bindMemory(to:Float.self)) }
        guard height.allSatisfy({ abs($0)<10000 }) else { throw invalid }
        // Six-metre bins and insertion order from stands.js. Offers the
        // same contact order at overlaps as the terrain worker.
        grid = try colliders.withUnsafeBytes { raw in
            let data = raw.bindMemory(to:Float.self)
            var bins = [Int:[Solid]]()
            for i in stride(from:0,to:data.count,by:5) {
                let p = GroundPoint(Double(data[i]),Double(data[i+1]))
                let r = Double(data[i+2]), h = Double(data[i+3])
                guard abs(p.x)<100_000, abs(p.y)<100_000, r>0, r<=64, abs(h)<10000,
                      data[i+4] == 0 || data[i+4] == 1 else { throw invalid }
                let item = Solid(point:p,radius:r,top:h,chip:data[i+4] != 0)
                let d = r+1.12
                for j in Int(floor((p.y-d)/6))...Int(floor((p.y+d)/6)) {
                    for k in Int(floor((p.x-d)/6))...Int(floor((p.x+d)/6)) {
                        bins[k+j*32768,default:[]].append(item)
                    }
                }
            }
            return bins
        }
    }
    func distance(_ p: SIMD2<Double>) -> Double { simd_abs(p-center).max() }
    static func insetOutline(_ p: SIMD2<Double>) -> Double {
        let x = p.x, z = p.y
        guard (552...1112).contains(x), (-564...56).contains(z) else { return 10000 }
        let a = max(abs(x-768),abs(z+64))-100
        let b = max(abs(x-833)-262,abs(z+344)-202)
        let c = max(abs(x-749)-32,abs(z+560)-36)
        let d = max(abs(x-918)-65,abs(z+96)-112)
        return min(a,b,c,d)
    }
    func insetGap(_ p: SIMD2<Double>) -> Double {
        guard code == "JOTR", (384...1088).contains(center.x), (-704...192).contains(center.y),
              center.x<1088 || center.y <= -128 else { return 10000 }
        return max(Self.insetOutline(p),distance(p)-100)
    }
    /// A bridge is an independent banked plane above the wash. Use its
    /// actual skew and the worker's mode-specific width on both approaches.
    private func deck(_ p: GroundPoint) -> Double? {
        for b in spans {
            let u = (p.x-b[0])*b[2]+(p.y-b[1])*b[3]
            let v = (p.y-b[1])*b[2]-(p.x-b[0])*b[3]
            if abs(u-b[8]*v) < b[7]+0.19, abs(v) < b[9]+0.125 { return b[4]+b[5]*u+b[6]*v }
        }
        return nil
    }
    func altitude(_ p: SIMD2<Double>) -> Double {
        if let top = deck(p) { return top }
        let u = p.x-center.x+radius, v = p.y-center.y+radius
        guard u>=0, v>=0, u<2*radius, v<2*radius else { return .nan }
        let i = Int(u), j = Int(v), k = i+j*width
        let s = u-Double(i), t = v-Double(j)
        let h: Double
        if s+t <= 1 {
            h = Double(height[k])*(1-s-t) + Double(height[k+1])*s + Double(height[k+width])*t
        } else {
            h = Double(height[k+width+1])*(s+t-1) + Double(height[k+width])*(1-s) + Double(height[k+1])*(1-t)
        }
        return code == "JOTR" ? h + Self.entryLift(p.x,p.y) : h
    }
    private func index(_ p: GroundPoint) -> Int {
        let i = Int(floor((p.x-center.x)*2+0.5))+512
        let j = Int(floor((p.y-center.y)*2+0.5))+512
        return (i+1024*j)*4
    }
    // The blue channel stores extra road width on graded desert approaches.
    func water(_ p: SIMD2<Double>) -> Double { flares ? 0 : Double(mask[index(p)+2])/255 }
    func surface(_ p: SIMD2<Double>, margin: Double = 0) -> UInt8 {
        if width == 17 {
            guard distance(p) <= radius else { return 0 }
            return mask[Int(floor(p.x-center.x+8.5))+width*Int(floor(p.y-center.y+8.5))]
        }
        if deck(p) != nil { return 5 }
        let i = index(p), v = Int(mask[i+1]), kind = v & 7
        if courts {
            switch mask[i+3] {
            case 249: return 5
            case 248: return 6
            case 247: return 0
            default: break
            }
        }
        if kind != 0 {
            let d = abs(32*(Int(mask[i])-128)+(v>>3))
            let width = kind == 6 ? 3.64 : kind == 5 ? 2.85 : kind == 2 ? 1.2192 : 2.35
            let flare = flares ? Double(mask[i+2])/24 : 0
            if Double(d)/384 < width+flare+0.14*margin {
                switch kind {
                case 2,3,5,6: return 5
                case 4: return 6
                case 1: return 1
                default: return 0
                }
            }
        }
        if Double(mask[i+3]) < 8+margin { return 1 }
        return !flares && mask[i+2]>75 ? 4:0
    }
    func top(_ p: SIMD2<Double>, floor: Double, limit: Double, tires: Bool) -> Double {
        guard let near = grid[cell(p,size:6)] else { return floor }
        var h = floor
        for item in near where (!tires || item.chip) && item.top >= h && item.top <= limit {
            if simd_distance_squared(item.point,p)<item.radius*item.radius { h = item.top }
        }
        return h
    }
    func push(_ p: SIMD2<Double>, radius: Double, limit: Double, chip: Double) -> SIMD2<Double> {
        guard let near = grid[cell(p,size:6)] else { return p }
        var q = p
        for item in near where item.top >= limit+(item.chip ? chip:0) {
            let step = q-item.point, gap = radius+item.radius
            let rr = simd_length_squared(step)
            if rr >= gap*gap { continue }
            if rr < 1e-10 { q.x += gap }
            else { q += step*(gap/rr.squareRoot()-1) }
        }
        return q
    }
    /// Slabs, sidewalks and the three raised entrance islands from arrivals.js.
    private static func entryLift(_ x: Double, _ z: Double) -> Double {
        if abs(x-12741.7)<3 && abs(z+6489.5)<3 {
            let angle = 214.7*Double.pi/180
            let dx = x-12741.7, dz = z+6489.5
            let u = dx*cos(angle)+dz*sin(angle), v = dx*sin(angle)-dz*cos(angle)
            return 0.08*ease((1.97-abs(u))/0.24)*ease((1.85-abs(v))/0.24)
        }
        if x>34552 && x<34584 && z>36596 && z<36664 {
            let d = z-36630
            let sidewalk = 0.093*ease((1.01-abs(x-34573.33-0.035*d))/0.26)*ease((29.74-abs(d))/0.25)
            let slab = 0.08*ease((1.97-abs(d))/0.24)*ease((3.425-abs(x-34577.426))/0.24)
            let curb = 0.11*ease((0.198-abs(x-34557.35-0.043*d))/0.176)*ease((22.72-abs(d))/0.3)
            return max(sidewalk,slab,curb)
        }
        let booth = abs(x-12391.49)<4 && abs(z+7024.88)<16
        guard booth || (abs(x+8132.9)<=39 && abs(z+8261.4)<=56) else { return 0 }
        let dx = booth ? x-12391.49 : x+8132.9
        let dz = booth ? z+7024.88 : z+8261.4
        let yaw = (booth ? 178.3 : 160.3)*Double.pi/180
        let u = dx*cos(yaw)+dz*sin(yaw), v = dx*sin(yaw)-dz*cos(yaw)
        func curb(_ at: Double,_ r: Double,_ lo: Double,_ hi: Double) -> Double {
            0.139*ease((r+0.15-hypot(u-at,max(0,lo+r-v,v-hi+r)))/0.309)
        }
        if booth { return curb(0,1.825,-13.44,14.67) }
        return curb(-1,1.72,-46.62,25.73)+curb(6.51,1.72,-46.62,22.45)+curb(12.854,0.562,-26.67,16.438)
    }
}

/// Contacts common to every rolling sheet. Only the completed sheet pointer
/// changes. A detached camera temporarily retains its parked sheet as well.
final class RegionalTerrain: Sendable {
    let companion: SkullRockGround?
    let bounds: SIMD4<Double>
    private let granite: RegionalGranite?
    private let code: String
    private let boundary: ParkBoundary
    private struct State: Sendable { var active, parked: RegionContact? }
    private let state = Mutex(State())
    init(content: ParkContent, code: String, companion: SkullRockGround?) throws {
        self.companion = companion
        self.code = code
        let boundary = try ParkBoundary(content:content,code:code)
        self.boundary = boundary
        bounds = boundary.bounds
        granite = code == "JOTR" ? try RegionalGranite(content:content,datum:boundary.datum) : nil
        if let district = DesertDistrict.find(code) { install(try RegionContact(arrival:content,district:district)) }
    }
    func install(_ patch: RegionContact) {
        guard patch.code == code else { return }
        state.withLock { $0.active = patch }
    }
    func park() { state.withLock { $0.parked = $0.active } }
    func unpark(restore: Bool) {
        state.withLock {
            if restore, let saved = $0.parked { $0.active = saved }
            $0.parked = nil
        }
    }
    func sheet(_ p: SIMD2<Double>) -> RegionContact? {
        state.withLock {
            if let page = $0.active, page.distance(p)<page.radius-0.1 { return page }
            if let page = $0.parked, page.distance(p)<page.radius-0.1 { return page }
            return nil
        }
    }
    func gap(_ p: SIMD2<Double>, sheet: RegionContact?) -> Double {
        guard let sheet else { return -1 }
        let available = (sheet.radius == 128 ? 121:7)-sheet.distance(p)
        return available < 0 ? available : min(available,boundary.gap(p))
    }
    func obstacle(_ p: SIMD2<Double>, sheet: RegionContact, eye: Double) -> Double {
        granite?.obstacle(p,sheet:sheet,eye:eye) ?? sheet.top(p,floor:-1000,limit:1e6,tires:false)
    }
    func support(_ p: SIMD2<Double>, sheet: RegionContact, base: Double, limit: Double) -> Double {
        granite?.support(p,sheet:sheet,base:base,limit:limit) ?? sheet.top(p,floor:base,limit:limit,tires:true)
    }
    func push(_ p: SIMD2<Double>, sheet: RegionContact, radius: Double, limit: Double, chip: Double) -> SIMD2<Double> {
        granite?.push(p,sheet:sheet,radius:radius,limit:limit,chip:chip)
            ?? sheet.push(p,radius:radius,limit:limit,chip:chip)
    }
}

private struct ParkBoundary: Sendable {
    struct Survey: Decodable {
        struct Files: Decodable { let lines: ParkBlock }
        let files: Files
        let bounds, utm: [Double]
    }
    struct Edge: Sendable {
        let x, z, dx, dz, inverse: Double
    }
    let bounds: SIMD4<Double>
    let datum: Double
    let rows: [Int:[Edge]]
    init(content: ParkContent, code: String) throws {
        let survey = try JSONDecoder().decode(Survey.self,from:content.manifest(code+"-region"))
        guard survey.bounds.count==4, survey.utm.count==3, survey.utm[2]==(DesertDistrict.find(code)?.utm.z ?? 1270),
              survey.bounds[2]>0, survey.bounds[3]>0 else { throw ParkContentError.invalid("Regional datum") }
        bounds = SIMD4(survey.bounds)
        datum = survey.utm[2]
        let bytes = try content.load(survey.files.lines)
        var bins = [Int:[Edge]]()
        try bytes.withUnsafeBytes { data in
            let ints = data.bindMemory(to:Int32.self)
            var i = 0
            while i < ints.count {
                guard i+4 <= ints.count else { throw ParkContentError.invalid("Short boundary header") }
                let kind = ints[i], n = Int(ints[i+1])
                i += 4
                guard n>=0, i+2*n<=ints.count else { throw ParkContentError.invalid("Short boundary line") }
                if kind == 0 {
                    var x = 0, z = 0
                    for j in 0..<n {
                        let dx = Int(ints[i+2*j]), dz = Int(ints[i+2*j+1])
                        guard abs(dx)<2_000_000, abs(dz)<2_000_000 else { throw ParkContentError.invalid("Invalid park boundary") }
                        if j>0 && (dx != 0 || dz != 0) {
                            let e = Edge(x:Double(x)*0.1,z:Double(z)*0.1,dx:Double(dx)*0.1,dz:Double(dz)*0.1,
                                         inverse:100/Double(dx*dx+dz*dz))
                            for row in Int(floor((min(e.z,e.z+e.dz)-30)/256))...Int(floor((max(e.z,e.z+e.dz)+30)/256)) {
                                bins[row,default:[]].append(e)
                            }
                        }
                        x += dx; z += dz
                    }
                }
                i += n*2
            }
        }
        guard !bins.isEmpty else { throw ParkContentError.invalid("Missing park boundary") }
        rows = bins
    }
    /// Odd-even rings include the inholdings, unlike a rectangular clamp.
    func gap(_ p: GroundPoint) -> Double {
        guard let row = rows[Int(floor(p.y/256))] else { return -30 }
        var odd = false, best = 900.0
        for e in row {
            if (e.z>p.y) != (e.z+e.dz>p.y) && p.x<e.x+e.dx*(p.y-e.z)/e.dz { odd.toggle() }
            let x = p.x-e.x, z = p.y-e.z
            if abs(x)>abs(e.dx)+30 || abs(z)>abs(e.dz)+30 { continue }
            let f = max(0,min(1,(x*e.dx+z*e.dz)*e.inverse))
            let a = x-f*e.dx, b = z-f*e.dz
            best = min(best,a*a+b*b)
        }
        return (odd ? 1 : -1)*best.squareRoot()
    }
}

/// Shared stone-contacts.js profiles. Each placement indexes a rotated
/// 193-wide crown, while an arch stores distinct upper and lower faces.
final class RegionalGranite: Sendable {
    private struct Kit: Decodable {
        struct Files: Decodable { let stoneCaps, arches: ParkBlock }
        let files: Files
    }
    private struct Tables: Decodable {
        let stones: [Stone]
        let canopies: [Shade]
    }
    private struct Shade: Decodable, Sendable {
        let x,z,c,s,w,d,roof: Double
        func offset(_ p: GroundPoint) -> GroundPoint {
            let a = p.x-x, b = p.y-z
            return GroundPoint(a*c+b*s,b*c-a*s)
        }
    }
    private struct Stone: Decodable, Sendable {
        let point, half, width, depth: GroundPoint
        let zero, lift: Double
        let index: Int
        init(from decoder:any Decoder) throws {
            var row = try decoder.unkeyedContainer()
            let key = try row.decode(String.self)
            let x = try row.decode(Double.self), z = try row.decode(Double.self)
            let w = try row.decode(Double.self), h = try row.decode(Double.self), d = try row.decode(Double.self)
            let yaw = try row.decode(Double.self)*Double.pi/180
            for _ in 0..<4 { _ = try row.decode(Double.self) }
            let level = try row.decode(Double.self)
            guard key.hasPrefix("rock"), let id = Int(key.dropFirst(4)), (12...512).contains(id),
                  abs(x)<100000, abs(z)<100000, w>0, h>0, d>0, max(w,h,d)<256, abs(level)<10000
            else { throw ParkContentError.invalid("Granite outline") }
            point = GroundPoint(x,z)
            let c = cos(yaw), s = sin(yaw)
            half = GroundPoint((abs(c)*w+abs(s)*d)*0.5+1.5,(abs(c)*d+abs(s)*w)*0.5+1.5)
            width = GroundPoint(c,s)*192/w
            depth = GroundPoint(-s,c)*192/d
            zero = level-0.366*h
            lift = h/4094
            index = (id-12)*193*193
        }
    }
    private let caps, arches: [UInt16]
    private let blocks: [Int:[Stone]]
    private let canopies: [Shade]
    private let datum: Double
    init(content: ParkContent, datum: Double) throws {
        self.datum = datum
        let tables = try JSONDecoder().decode(Tables.self,from:content.manifest("JOTR-contacts"))
        let kit = try JSONDecoder().decode(Kit.self,from:content.manifest("JOTR-kit"))
        let a = try content.load(kit.files.arches), c = try content.load(kit.files.stoneCaps)
        guard a.count==2*(4*97*97+2*49*49), c.count.isMultiple(of:193*193*2) else {
            throw ParkContentError.invalid("Truncated granite profile")
        }
        canopies = tables.canopies
        arches = a.withUnsafeBytes { Array($0.bindMemory(to:UInt16.self)) }
        var array = c.withUnsafeBytes { Array($0.bindMemory(to:UInt16.self)) }
        for i in stride(from:0,to:array.count,by:193) {
            for j in i+1..<i+193 { array[j] &+= array[j-1] }
        }
        caps = array
        var bins = [Int:[Stone]]()
        for item in tables.stones {
            guard item.index+193*193<=array.count else { throw ParkContentError.invalid("Unknown granite shape") }
            let lo = (item.point-item.half)/16, hi = (item.point+item.half)/16
            for j in Int(floor(lo.y))...Int(floor(hi.y)) {
                for i in Int(floor(lo.x))...Int(floor(hi.x)) { bins[i+j*32768,default:[]].append(item) }
            }
        }
        blocks = bins
    }
    private func shade(_ p: GroundPoint, pad: Double) -> Shade? {
        guard p.x>=33254 && p.x<=33323 && p.y>=29653 && p.y<=29804 else { return nil }
        return canopies.first {
            let q = $0.offset(p)
            return abs(q.x)<=$0.w*0.5+pad && abs(q.y)<=$0.d*0.5+pad
        }
    }
    private func local(_ p: GroundPoint) -> Bool {
        blocks[cell(p,size:16)] != nil || (abs(p.x-14431)<14 && abs(p.y-3037.5)<14)
            || (abs(p.x-14623.25)<8 && abs(p.y-2818.75)<8)
    }
    private func height(_ p: GroundPoint, head: Double = .infinity) -> Double {
        var high = -1000.0
        if p.x>=14418 && p.x<=14630 {
            let heart = p.x>14616
            let side = heart ? 49:97, size = side*side
            let i = Int(floor(4*(p.x-(heart ? 14623.25:14431))+0.5))+side/2
            let j = Int(floor(4*(p.y-(heart ? 2818.75:3037.5))+0.5))+side/2
            if i>=0 && i<side && j>=0 && j<side {
                let zero = (heart ? 1175.2:1168.5)-16-datum
                var at = (heart ? 4*97*97:0)+i+j*side
                for _ in 0..<(heart ? 1:2) {
                    if arches[at]>0 && zero+0.01*Double(arches[at+size])<=head {
                        high = max(high,zero+0.01*Double(arches[at]))
                    }
                    at += 2*size
                }
            }
        }
        guard let entries = blocks[cell(p,size:16)] else { return high }
        for item in entries {
            let delta = p-item.point
            let i = Int(floor(96.5+simd_dot(item.width,delta)))
            let j = Int(floor(96.5+simd_dot(item.depth,delta)))
            if i>=0 && i<193 && j>=0 && j<193 {
                let q = caps[item.index+j*193+i]
                if q != 0 { high = max(high,item.zero-datum+item.lift*Double(q-1)) }
            }
        }
        return high
    }
    func obstacle(_ p: SIMD2<Double>, sheet: RegionContact, eye: Double) -> Double {
        if let shade = shade(p,pad:0.12) {
            let y = sheet.altitude(SIMD2(shade.x,shade.z))+shade.roof
            if eye>y-0.362 && eye<=y+0.146 { return y }
        }
        return max(height(p,head:eye+0.15),sheet.top(p,floor:-1000,limit:1e6,tires:false))
    }
    func support(_ p: SIMD2<Double>, sheet: RegionContact, base: Double, limit: Double) -> Double {
        var h = base
        if let shade = shade(p,pad:0.374) {
            let top = sheet.altitude(SIMD2(shade.x,shade.z))+shade.roof
            if top<=limit { h = max(h,top) }
        }
        h = sheet.top(p,floor:h,limit:limit,tires:true)
        guard local(p) else { return h }
        let u = p*4
        let ix = floor(u.x), iz = floor(u.y)
        var out = h
        for x in [ix,ix+1] {
            for z in [iz,iz+1] {
                let y = height(SIMD2(x,z)*0.25)
                if y>=h && y<=limit { out += (1-abs(u.x-x))*(1-abs(u.y-z))*(y-h) }
            }
        }
        return out
    }
    func push(_ p: SIMD2<Double>, sheet: RegionContact, radius: Double, limit: Double, chip: Double) -> SIMD2<Double> {
        var point = p
        if let shade = shade(p,pad:radius) {
            let h = sheet.altitude(SIMD2(shade.x,shade.z))+shade.roof
            if limit<h && limit>h-1.305 {
                let q = shade.offset(p)
                let a = shade.w*0.5+radius-abs(q.x), b = shade.d*0.5+radius-abs(q.y)
                if a<b { point += GroundPoint(shade.c,shade.s)*(q.x<0 ? -a:a) }
                else { point += GroundPoint(-shade.s,shade.c)*(q.y<0 ? -b:b) }
            }
        }
        point = sheet.push(point,radius:radius,limit:limit,chip:chip)
        guard local(point) else { return point }
        let u = point*4, s = (radius+0.112)*4
        var sum = GroundPoint.zero, best = sum, depth = 0.0
        let x0 = Int(ceil(u.x-s)), x1 = Int(floor(u.x+s))
        let z0 = Int(ceil(u.y-s)), z1 = Int(floor(u.y+s))
        guard x0<=x1, z0<=z1 else { return point }
        for j in z0...z1 {
            for i in x0...x1 {
                let at = GroundPoint(Double(i),Double(j))
                let h = height(at*0.25,head:limit+1.18)
                if h<=limit+chip { continue }
                let reach = h<limit+0.28 ? s*0.88:s
                let d = simd_distance(u,at)
                if d>=reach { continue }
                let axis = d<1e-6 ? GroundPoint(0.0995,0.995):(u-at)/d
                if reach-d>depth { depth = reach-d; best = axis }
                sum += axis*(reach-d)
            }
        }
        guard depth>=0.00003 else { return point }
        let direction = sum/max(1e-8,simd_length(sum))
        return point+(simd_dot(direction,best)<0.33 ? best:direction)*(depth*0.2503)
    }
}
