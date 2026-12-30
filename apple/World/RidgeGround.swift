import Foundation
import simd

/// Terrain sheets for the mountain and island stops. Each one holds
/// unscaled metres. The earth, bridge and tunnel can share an XZ coordinate.
final class RidgeGround: Sendable {
    typealias Point = SIMD2<Double>
    struct Sheet: Decodable, Sendable {
        let bounds, limit: SIMD4<Int32>
        let pitch: Int
        let field, road: ParkBlock
        var width: Int { Int(bounds.z-bounds.x)/pitch+1 }
        var depth: Int { Int(bounds.w-bounds.y)/pitch+1 }
    }
    struct Outpost: Decodable, Sendable {
        struct Search: Decodable, Sendable {
            let title: String
            let points: [Point]
        }
        let post,outward,arrival: Point
        let shelf:Double?
        let sites: [Search]
        func valid(_ areas:[Sheet]) -> Bool {
            func contains(_ p:Point) -> Bool {
                areas.contains { piece in
                    let b=SIMD4<Double>(piece.limit)
                    return p.x>=b.x && p.y>=b.y && p.x<b.z && p.y<b.w
                }
            }
            return abs(shelf ?? 0)<10000 && sites.count==5 && Set(sites.map(\.title)).count==5 &&
                abs(simd_length(outward)-1)<0.0001 && contains(post) && contains(arrival) &&
                contains(post+outward*3.35) && sites.allSatisfy {
                    (1...64).contains($0.title.count) && $0.points.count==4 && $0.points.allSatisfy(contains)
                }
        }
    }
    struct Manifest: Decodable, Sendable {
        let outpost: Outpost
        struct Far: Decodable, Sendable {
            let x,z:Int, field:ParkBlock
            let heightUnit:Float?
            // Original sheets have 2,049 samples in each direction. The
            // island sheets extend to both peaks at the same 32 m pitch.
            let columns,rows:Int?
            var width:Int { columns ?? 2049 }
            var depth:Int { rows ?? 2049 }
            var valid:Bool {
                guard (-131072...131072).contains(x),(-131072...131072).contains(z),
                      (129...4097).contains(width),(129...4097).contains(depth),
                      // Some Sierra sheets end on a 2,048 m half patch.
                      // The draw list splits only those boundary patches.
                      (width-1)%64==0,(depth-1)%64==0 else {return false}
                return field.size==width*depth*2
            }
            var unit:Float { heightUnit ?? 0.0625 }
        }
        let version: Int, code: String, utm: SIMD3<Double>, sun: SIMD3<Float>
        let areas: [Sheet]
        let horizon: Far
        let geometry: [String:ParkBlock]
        let banks: [SIMD3<Int>]?
        let crossing: [SIMD3<Double>]?
        let floes: [SIMD4<Int>]?
    }
    /// A 128 m page of offsets refines each parent triangle. Its outer
    /// edge is shared with the next page. An absent page has zero offset.
    struct Relief: Sendable {
        let pixels: [Int16]
        let columns,rows:Int
        let spacing,stride,tags:Int
        let bounds:SIMD4<Int32>
        init(_ data:Data,_ sheet:Sheet) throws {
            let bad=ParkContentError.invalid("Regional relief pages")
            bounds=sheet.bounds
            columns=Int(bounds.z-bounds.x)/128
            rows=Int(bounds.w-bounds.y)/128
            let count=columns*rows, size=data.count/2-count
            // The 16 m regional sheet refines to 2 m. Its second plane
            // carries the local cover, water and tunnel opening flags.
            let sparse=sheet.pitch==16
            spacing=sparse ? 2:1
            stride=128/spacing+1
            let words=stride*stride*(sparse ? 2:1)
            tags=sparse ? count+size/2:0
            guard (sheet.pitch==4 || sparse), columns>0, rows>0, data.count%2==0, size>0,
                  size%words==0, Int(bounds.z-bounds.x)==columns*128,
                  Int(bounds.w-bounds.y)==rows*128 else {throw bad}
            pixels=data.withUnsafeBytes { Array($0.bindMemory(to:Int16.self)) }
            guard pixels.prefix(count).allSatisfy({$0>=0 && Int($0)<=size/words}) else {throw bad}
        }
        func active(_ x:Int32, _ z:Int32) -> Bool {
            let i=Int(x-bounds.x)>>7,j=Int(z-bounds.y)>>7
            return i>=0 && j>=0 && i<columns && j<rows && pixels[j*columns+i]>0
        }
        func kind(_ p:Point) -> UInt8? {
            if tags==0 { return nil }
            let x=Int((p.x-Double(bounds.x)).rounded(.down)),z=Int((p.y-Double(bounds.y)).rounded(.down))
            guard x>=0,z>=0,x<columns*128,z<rows*128 else {return nil}
            let page=Int(pixels[(z>>7)*columns+(x>>7)])-1
            guard page>=0 else {return nil}
            let k=tags+page*stride*stride+(((z&127)+1)/2)*stride+((x&127)+1)/2
            return UInt8(UInt16(bitPattern:pixels[k])>>8)
        }
        func height(_ p:Point) -> Double {
            let x=p.x-Double(bounds.x), z=p.y-Double(bounds.y)
            guard x>=0,z>=0,x<Double(columns*128),z<Double(rows*128) else {return 0}
            let i=Int(x),j=Int(z),page=Int(pixels[(j>>7)*columns+(i>>7)])-1
            if page<0 {return 0}
            let k=columns*rows+page*stride*stride+((j&127)/spacing)*stride+(i&127)/spacing
            let a=Double(pixels[k]),b=Double(pixels[k+1]),c=Double(pixels[k+stride]),d=Double(pixels[k+stride+1])
            let s=(x-Double(i/spacing*spacing))/Double(spacing)
            let t=(z-Double(j/spacing*spacing))/Double(spacing)
            return (s+t<=1 ? a+(b-a)*s+(c-a)*t : d+(c-d)*(1-s)+(b-d)*(1-t))/64
        }
    }
    struct Area: Sendable {
        let sheet: Sheet
        let pixels: [UInt32]
        let detail: Relief?
        let routeEdges: Range<Int>
        let hasRoad: Bool
        func gap(_ p: Point) -> Double {
            let v=SIMD4<Double>(sheet.limit)
            return min(min(p.x-v.x,v.z-p.x),min(p.y-v.y,v.w-p.y))
        }
        func earth(_ p: Point) -> (height:Double,kind:UInt8) {
            let u=(p.x-Double(sheet.bounds.x))/Double(sheet.pitch)
            let v=(p.y-Double(sheet.bounds.y))/Double(sheet.pitch)
            let x=min(max(u,0),Double(sheet.width-1)), z=min(max(v,0),Double(sheet.depth-1))
            let i=min(Int(x),sheet.width-2),j=min(Int(z),sheet.depth-2)
            let k=j*sheet.width+i
            let s=x-Double(i),t=z-Double(j)
            func y(_ n:Int) -> Double { Double(Int(pixels[n]&65535)-32768)/16 }
            let a=y(k), b=y(k+1), c=y(k+sheet.width), d=y(k+sheet.width+1)
            let h = s+t<=1 ? a+(b-a)*s+(c-a)*t : d+(c-d)*(1-s)+(b-d)*(1-t)
            return (h+(detail?.height(p) ?? 0),detail?.kind(p) ?? UInt8(pixels[k+(s>0.5 ? 1:0)+(t>0.5 ? sheet.width:0)]>>24))
        }
    }
    struct Sample: Sendable {
        var h: Double
        var kind: UInt8
        var water: Double
        var deep: Bool { water>0.75 }
        var structure: Int
        var clearance: Double
    }
    private struct Edge: Sendable {
        let p,d: Point
        let inverse,length,h,rise,bank,delta,width: Double
        let kind: UInt8, structure: Int, main: Bool, accessRoad: Bool
    }
    private struct Collider: Sendable {
        let p:Point
        let base,top,radius:Double
    }
    let manifest: Manifest
    private let hasGravelRoads, passage: Bool
    let canyonCountry: Bool
    let areas: [Area]
    private let banks: Banks?
    private let crust: Crust?
    private let segments: [Edge]
    private let lanes: [Int:[Int]]
    private let solids: [Int:[Collider]]
    static func key(_ p:Point) -> Int { Int(floor(p.x/8))+Int(floor(p.y/8))*32768 }

    init(_ content: ParkContent, district: DesertDistrict) throws {
        let code=district.code
        let error=ParkContentError.invalid("Regional terrain for "+code)
        let catalog=try JSONDecoder().decode(Manifest.self,from:content.manifest(code+"-ridge"))
        guard catalog.version==1, catalog.code==code,catalog.utm==district.utm,catalog.outpost.valid(catalog.areas),
              catalog.horizon.unit==(district.isIsland ? 0.25:district.usesHighHorizon ? 0.125:0.0625),
              catalog.areas.count==(code=="SMKY" ? 3:1),catalog.horizon.valid,
              let block=catalog.geometry["solids"],block.size%20==0 else { throw error }
        var pieces=[Area](),segments=[Edge](),lanes=[Int:[Int]](),solids=[Int:[Collider]]()
        let gravel=district.isUtahPlateau || district.isSierra
        for sheet in catalog.areas {
            guard simd_abs(SIMD4<Double>(sheet.bounds)).max()<60000, (district.usesSparseRelief ? sheet.pitch==16:[1,2,4].contains(sheet.pitch)),
                  (2...8193).contains(sheet.width),(2...8193).contains(sheet.depth),
                  sheet.field.size==sheet.width*sheet.depth*4,sheet.road.size%32==0 else { throw error }
            let cells=try content.load(sheet.field).withUnsafeBytes { Array($0.bindMemory(to:UInt32.self)) }
            let detail:Relief?
            if district.usesSparseRelief || code=="HAVO" || code=="COCR" {
                guard let block=catalog.geometry["relief"] else {throw error}
                detail=try Relief(content.load(block),sheet)
            } else { detail=nil }
            let first=segments.count
            try content.load(sheet.road).withUnsafeBytes { bytes in
                let v=bytes.bindMemory(to:Float.self)
                guard v.count>=16 && v.allSatisfy({abs($0)<60000}) && v.last==0 else { throw error }
                for j in stride(from:0,to:v.count-8,by:8) where v[j+7]>0 {
                    let a=Point(Double(v[j]),Double(v[j+2]))
                    let b=Point(Double(v[j+8]),Double(v[j+10]))
                    let d=b-a, length=simd_length(d)
                    let w=Double(v[j+4])
                    guard length<2.5,w>0,w<=(code=="LEOC" ? 9.5:8), [1,2,3,5,6].contains(v[j+5]), [0,1,2].contains(v[j+6]) else { throw error }
                    if length<0.0001 {continue}
                    let index=segments.count
                    // Contact 3 includes the old Maverick Road and island
                    // turnouts. A kart can rejoin these without promoting
                    // them over a through lane in the junction solver.
                    let kind=UInt8(v[j+5])
                    let accessRoad=kind==3 || kind==5 || (gravel && kind==6)
                    segments.append(Edge(p:a,d:d,inverse:1/(length*length),length:length,
                        h:Double(v[j+1]),rise:Double(v[j+9]-v[j+1]),bank:Double(v[j+3]),delta:Double(v[j+11]-v[j+3]),
                        width:w,kind:kind,structure:Int(v[j+6]),main:v[j+7]==2,accessRoad:accessRoad))
                    let low=simd_min(a,b)-(w+1), high=simd_max(a,b)+(w+1)
                    for z in Int(floor(low.y/8))...Int(floor(high.y/8)) {
                        for x in Int(floor(low.x/8))...Int(floor(high.x/8)) {
                            lanes[x+32768*z,default:[]].append(index)
                        }
                    }
                }
            }
            let range=first..<segments.count
            let hasRoad=segments[range].contains { $0.accessRoad }
            pieces.append(Area(sheet:sheet,pixels:cells,detail:detail,routeEdges:range,hasRoad:hasRoad))
        }
        try content.load(block).withUnsafeBytes { bytes in
            let v=bytes.bindMemory(to:Float.self)
            guard v.allSatisfy({abs($0)<60000}) else { throw error }
            for j in stride(from:0,to:v.count,by:5) {
                let p=Point(Double(v[j]),Double(v[j+1])), r=Double(v[j+4])
                guard (0.01...16).contains(r), v[j+2]<v[j+3] else { throw error }
                let value=Collider(p:p,base:Double(v[j+2]),top:Double(v[j+3]),radius:r)
                for z in Int(floor((p.y-r-1.2)/8))...Int(floor((p.y+r+1.2)/8)) {
                    for x in Int(floor((p.x-r-1.2)/8))...Int(floor((p.x+r+1.2)/8)) {
                        solids[x+z*32768,default:[]].append(value)
                    }
                }
            }
        }
        banks=(code=="AKAK" || district.isCalifornia || district.usesHighHorizon || district.isUtahPlateau) ? try Banks(content,catalog,ground:pieces[0]):nil
        crust=code=="HAVO" || code=="COCR" ? try Crust(content,catalog):nil
        hasGravelRoads=gravel
        hasTent=district.isUtahPlateau && code != "AMPH"
        passage=district.isPassage
        canyonCountry=district.isCanyonCountry
        self.manifest=catalog; self.segments=segments; self.lanes=lanes; self.solids=solids; areas=pieces
    }

    func area(_ p:Point) -> Area {
        if areas.count==1 { return areas[0] }
        return areas.max(by: { $0.gap(p)<$1.gap(p) })!
    }
    func gap(_ p:Point)->Double { area(p).gap(p) }
    func streamDistance(_ p:Point,level:Double) -> Double {
        banks?.streamDistance(p,level:level) ?? .infinity
    }
    func lakeSurface(_ p:Point) -> Double? {
        guard let water=banks?.surface(p,above:area(p).earth(p).height),water.kind==80 else { return nil }
        return water.height
    }
    func sample(_ p:Point,cap:Double = .infinity,drive:Point?=nil) -> Sample {
        let bed=area(p).earth(p)
        let earth: (height:Double,kind:UInt8)
        if let crust, bed.kind<80 {
            earth=(crust.surface(p,above:bed.height),bed.kind)
        } else if passage {
            // Shore cells describe appearance. Use the drawn basin
            // footprint for buoyancy, walk checks and the detached lens.
            earth=banks?.surface(p,above:bed.height) ?? (bed.height,0)
        } else {
            earth=banks?.surface(p,above:bed.height) ?? bed
        }
        var result=Sample(h:earth.height,kind:earth.kind==80 ? 4:0,
                          water:earth.kind==80 ? 1:earth.kind==81 ? 0.29:0,structure:0,clearance:.infinity)
        guard let list=lanes[Self.key(p)] else { return result }
        var nearest=Double.infinity
        for id in list {
            let r=segments[id]
            let q=p-r.p
            let f=max(0,min(1,simd_dot(q,r.d)*r.inverse))
            let distance=simd_length_squared(q-r.d*f)
            // Keep the through lane continuous across a junction. A lower
            // trail is still reachable when the height cap excludes the deck.
            // A through road can be secondary to a trail circuit in the
            // atlas (the Parkway over Johnson Farm at Abbott Lake).
            // The grove footbridge and PCH both cross a drivable lane. For
            // a guided pass, identify the deck by its tangent even on a
            // resumed drive. Manual driving uses the previous wheel height.
            let deckCrossing = (banks?.hasOpenings == true || manifest.code=="DECP") && r.structure==1
            if deckCrossing, let drive, !vehicleRoad(r.kind) || abs(simd_dot(r.d,drive)) < 0.7*r.length { continue }
            let upper = deckCrossing && distance<=r.width*r.width
            let priority = upper ? -100.0 : (r.main || vehicleRoad(r.kind) ? 0.0:50.0)
            let score=distance+priority+(distance>r.width*r.width ? 100:0)
            if score>=nearest || distance>(r.width+0.48)*(r.width+0.48) { continue }
            let lane=(q.y*r.d.x-q.x*r.d.y)/r.length
            let deck=r.h+r.rise*f+lane*(r.bank+r.delta*f)
            if r.structure==1 && deck>cap+0.12 { continue }
            let blend=min(1,max(0,(sqrt(distance)-r.width)/0.48))
            let height=deck+(r.structure==0 ? blend*(earth.height-deck):0)
            if r.structure==1 && blend>0.05 {continue}
            nearest=score
            result=Sample(h:height,kind:r.kind,water:0,
                          structure:r.structure,clearance:r.width-abs(lane))
        }
        return result
    }
    // The camera and the listener share the same deck thickness.
    var landscapeDepth:Double {
        if manifest.code=="DECP" { return 2.42 }
        if manifest.code=="LEOC" { return 0.73 }
        return areas.first?.sheet.pitch==16 ? 1.4:2
    }

    // Use the level it approached from. Keep the eye below the box girder
    // or the tunnel lining, and never treat the rock above as a road.
    func flightSpace(_ p:Point, eye:Double) -> (base:Double, roof:Double, land:Bool) {
        let top=sample(p)
        if manifest.code=="SEQU" {
            let local=TunnelLog.local(p)
            if abs(local.x)<1.78 && abs(local.y)<2.88 {
                let height=TunnelLog.roof(local)
                if abs(local.y)<2.49 && eye<top.h+height {
                    return (top.h,top.h+height-0.16,true)
                }
                // Free flight can clear the upper bark. The top of the
                // tree is not a valid place to put a kart or hiker.
                return (top.h+3.57-0.158*local.y,.infinity,false)
            }
        }
        if top.structure==1 && eye<top.h-0.12 {
            let under=sample(p,cap:eye)
            let bed=under.h
            // The grove footbridge has two longitudinal timbers hanging
            // 0.80 m below the walking surface (California structures.py).
            let depth:Double
            if !vehicleRoad(top.kind) { depth = manifest.code=="BALD" ? 0.80:0.55 }
            else { depth = manifest.code=="ABBT" ? 0.93:landscapeDepth }
            let roof=top.h-depth-0.28
            if roof>bed+1.42 { return (bed,roof,!under.deep && (!passage || under.water==0)) }
        }
        if top.structure==2 {
            // roads.py uses a 5.18 m half ellipse above a 2.76 m wall.
            let lateral=max(0,4.4-top.clearance)/5.18
            let lining=top.h+2.76+4.35*sqrt(max(0,1-lateral*lateral))
            if eye<top.h+7.25 { return (top.h,lining-0.31,true) }
            return (max(area(p).earth(p).height,lining+0.5),.infinity,false)
        }
        if let banks,banks.hasOpenings {
            // The ocean is a plane at the same local datum in all four
            // surveys. Use the water surface, never the submerged DEM.
            let base=banks.pacific ? max(0.78,top.h) : top.h
            if let arch=banks.opening(p) {
                let ceiling=arch.soffit-0.17
                if ceiling>base+1.42 && eye<arch.soffit {
                    return (base,ceiling,false)
                }
                return (max(base,arch.crown),.infinity,false)
            }
            return (base,.infinity,top.water==0 && (!banks.pacific || top.h>0.78))
        }
        return (top.h,.infinity,!top.deep && (!passage || top.water==0))
    }
    // A wheel reaches about 0.39 m from the centre, with 0.085 m
    // clearance. Keep the underside on the solid until all wheels clear.
    func landingTop(_ p:Point,limit:Double) -> Double {
        var top = -Double.infinity
        for c in solids[Self.key(p)] ?? [] where c.top<=limit && c.top>top {
            let radius=c.radius+0.48
            if simd_distance_squared(c.p,p)<radius*radius { top=c.top }
        }
        return top
    }
    func obstacle(_ p:Point,eye:Double) -> Double? {
        var best:Double?
        for c in solids[Self.key(p)] ?? [] where eye>=c.base && simd_distance_squared(c.p,p)<c.radius*c.radius {
            best=max(best ?? -.infinity,c.top)
        }
        return best
    }
    // Classify the through road for junction priority and guided drives.
    // Manual travel uses the whole ground sheet, including dirt and trails.
    private func vehicleRoad(_ kind:UInt8) -> Bool { kind==5 || (hasGravelRoads && kind==6) }

    // The paper atlas simplifies curves and uses several different legends.
    // Rejoin the physical lane on this same terrain sheet, including its
    // height under bridges. A trail-only area (e.g. Sugarlands) stays local.
    func nearestRoute(to p:Point,walking:Bool) -> (point:Point,heading:Double,level:Double)? {
        let here=area(p)
        let road=here.hasRoad && !walking
        // At a junction (e.g. ʻAkaka Falls) the last metres of a spur
        // may actually be covered by the trail. Only sample the candidates
        // individually if the closest point is on the wrong surface.
        func matches(_ q:Point,_ level:Double) -> Bool {
            if !road { return true }
            let kind=sample(q,cap:level+0.52).kind
            return kind==3 || vehicleRoad(kind)
        }
        for check in [false,true] {
            var best=Double.infinity
            var hit:(point:Point,heading:Double,level:Double)?
            for edge in segments[here.routeEdges] where !road || edge.accessRoad {
                let t=min(1,max(0,simd_dot(p-edge.p,edge.d)*edge.inverse))
                let q=edge.p+edge.d*t
                let distance=simd_distance_squared(p,q)
                guard distance<best, here.gap(q)>=2 else { continue }
                let level=edge.h+edge.rise*t
                if check && !matches(q,level) { continue }
                best=distance
                hit=(q,atan2(edge.d.x,-edge.d.y),level)
            }
            guard let hit else { return nil }
            if check || matches(hit.point,hit.level) { return hit }
        }
        return nil
    }

    // controls.CAMP in the same local east / south metres as the shared corridor.
    static let tent:Point = [378.5,-5132.7]
    let hasTent:Bool

    enum Camp {
        case slickrock, rim, westRim, bridges

        var title:String {
            switch self {
            case .slickrock: "Slickrock camp   ·   First light over the Henry Mountains"
            case .rim,.westRim: "Rim camp   ·   Sunrise over the San Juan"
            case .bridges: "Natural Bridges   ·   Daybreak in the junipers"
            }
        }
    }

    // Camps follow the ground. The same site can be reached from any
    // entrance on the continuous survey, even after a long guided drive.
    func camp(at p:Point) -> Camp? {
        guard hasTent else { return nil }
        if !canyonCountry { return simd_distance_squared(p,Self.tent)<46*46 ? .slickrock:nil }
        if simd_distance_squared(p,[1615,11217])<38*38 { return .rim }
        if simd_distance_squared(p,[1484,11160])<34*34 { return .westRim }
        if simd_distance_squared(p,[-4408,-36953])<49*49 { return .bridges }
        return nil
    }
    func push(_ p:Point,radius:Double,limit:Double) -> Point {
        var q=p
        for c in solids[Self.key(p)] ?? [] where c.top>limit && c.base<limit+1.35 {
            let d=q-c.p
            let r=radius+c.radius
            let l=simd_length_squared(d)
            if l<r*r { q=c.p+(l<1e-12 ? Point(r,0):d*(r/sqrt(l))) }
        }
        return q
    }
}
