import CoreGraphics
import CryptoKit
import Foundation
import simd

/// One immutable, north-up regional survey. Coordinates are the production
/// east/south metres around each park datum, independent of the current renderer.
/// CGPath lacks Sendable annotations. Both the outline and line ink are
/// immutable copies. The worker reads only validated blocks and URL values.
struct ParkAtlas: @unchecked Sendable {
    typealias Point = SIMD2<Double>
    struct Stop: Decodable, Sendable {
        let i: Int, name, sub: String
        let heading, x, z: Double
        let mode, camp: String?
        let view: Double?
        let minutes, elevation: Int?
        var point: Point { Point(x,z) }

        // A named overlook and its parking loop can be hundreds of
        // metres apart. Keep both arrivals independent of terrain access.
        struct Walk: Decodable, Sendable {
            let x, z, heading: Double
            var point: Point { Point(x,z) }
        }
        let walk: Walk?
        var subject: Point { walk?.point ?? point }
        func arrival(walking: Bool) -> Point { walking ? subject:point }
        func bearing(walking: Bool) -> Double { walking ? (walk?.heading ?? heading):heading }
        func detail(walking: Bool) -> String {
            guard walk != nil else { return sub }
            return walking ? sub : "Start at the turnout  ·  Choose Walk to start on the path"
        }
        func squaredDistance(to p: Point) -> Double {
            min(simd_distance_squared(point,p),simd_distance_squared(subject,p))
        }
    }
    struct Landmark: Decodable, Sendable {
        let name: String
        let point: Point
        /// Metres above sea level, unlike patch heights relative to utm.z.
        let elevation: Double
        init(from decoder: any Decoder) throws {
            var row = try decoder.unkeyedContainer()
            name = try row.decode(String.self)
            point = Point(try row.decode(Double.self),try row.decode(Double.self))
            elevation = try row.decode(Double.self)
            guard row.isAtEnd, !name.isEmpty, simd_abs(point).max()<100_000,
                  (-100...6000).contains(elevation) else { throw ParkContentError.invalid("Atlas landmark") }
        }
    }
    struct Camp: Decodable, Sendable {
        let camp, id: String
        let label: Point
        let arrival: SIMD3<Double>
        var point: Point { Point(arrival.x,arrival.y) }
        var heading: Double { arrival.z }
        var key: String { camp+"/"+id }
        var title: String {
            if camp=="cotton" && id=="A22" { return "Camp host" }
            if id.hasPrefix("G") { return "Group site "+id.dropFirst() }
            if camp=="ryan" && id=="32" { return "Bike camp" }
            return "Site "+id
        }
    }
    struct Guide: Sendable {
        let stop: Int, title: String, span, heading: Double
        let samples: [SIMD4<Double>]
        let display: [Point]
        func sample(_ distance: Double) -> SIMD4<Double> {
            let d = min(max(0,distance),span)
            let i = min(samples.count-2,Int(d*Double(samples.count-1)/span))
            let a = samples[i], b = samples[i+1]
            let t = max(0,min(1,(d-a.z)/(b.z-a.z)))
            return a+(b-a)*t
        }
        func point(_ distance: Double) -> Point {
            let a = sample(distance)
            return Point(a.x,a.y)
        }
        func bearing(_ distance: Double) -> Double {
            let d = point(distance+2.2)-point(distance-2.2)
            return atan2(d.x,-d.y)
        }
        func closest(to p: Point) -> (distance:Double, station:Double) {
            // Search coarse chords first, then the 0.42 m survey near the
            // best sample. Include the short final interval at the far end.
            var best = Double.infinity, slot = 0
            for (j,q) in display.enumerated() {
                let d = simd_distance_squared(p,q)
                if d < best { best = d; slot = min(j*23,samples.count-1) }
            }
            var along = samples[slot].z
            for i in max(0,slot-25)...min(samples.count-1,slot+25) {
                let q = samples[i], d = simd_distance_squared(p,Point(q.x,q.y))
                if d < best { best = d; along = q.z }
            }
            return (sqrt(best),along)
        }
    }
    struct Line: @unchecked Sendable {
        let kind: Int, name: String, points: [Point], bounds: CGRect
        let ink: CGPath, thumbnail: CGPath
        init(kind:Int,name:String,points:[Point]) {
            self.kind = kind; self.name = name; self.points = points
            func path(_ step: Double) -> CGPath {
                let path = CGMutablePath()
                var last = points[0]
                path.move(to:CGPoint(x:last.x,y:last.y))
                for i in 1..<points.count {
                    let p = points[i]
                    if i+1<points.count && simd_distance_squared(p,last)<step*step { continue }
                    path.addLine(to:CGPoint(x:p.x,y:p.y)); last = p
                }
                if kind==0 { path.closeSubpath() }
                return path.copy()!
            }
            ink = path(0); thumbnail = path(kind==1 ? 70:16)
            bounds = ink.boundingBoxOfPath.insetBy(dx:-0.1,dy:-0.1)
        }
    }
    struct RoadPoint: Sendable {
        let point:Point, heading:Double, name:String, kind:Int, distance:Double
    }
    /// Island and sparse districts carry an indexed relief sheet. The full
    /// overview remains available at every zoom. The route picker, loaded
    /// map and offscreen capture all read the same north-up pixels.
    private struct Paper: Decodable {
        let step:Int, palette:[UInt8], indices:ParkBlock

        func draw(_ content:ParkContent,_ bounds:SIMD4<Double>) throws -> CGImage {
            let error=ParkContentError.invalid("Regional atlas relief")
            guard [2,4,8,16].contains(step),palette.count==768 else { throw error }
            let width=Int(bounds.z)/step, height=Int(bounds.w)/step
            guard width*height==indices.size, width<=4608,height<=4096 else { throw error }
            return try image(content.load(indices),width:width,height:height)
        }
        // The interactive sheet is much wider than the book. Put the actual
        // 32 m horizon behind it, in a quieter tint outside the ink border.
        // These pixels have no roads, hits or destinations of their own.
        func distantRelief(_ content:ParkContent,code:String) throws -> (CGImage,CGRect) {
            struct Header:Decodable { let horizon:RidgeGround.Manifest.Far }
            let f=try JSONDecoder().decode(Header.self,from:content.manifest(code+"-ridge")).horizon
            let high=DesertDistrict.find(code)?.usesHighHorizon == true
            guard f.valid, f.unit==(high ? 0.125 : 0.0625) else {throw ParkContentError.invalid("Atlas horizon")}
            let field=try content.load(f.field)
            let canyon=DesertDistrict.find(code)?.isArizona == true
            let scale=Double(f.unit)*16
            let w=(f.width-1)/4,h=(f.depth-1)/4
            var values=[UInt8](repeating:0,count:w*h)
            field.withUnsafeBytes { raw in
                let v=raw.bindMemory(to:UInt16.self)
                for z in 0..<h {
                    for x in 0..<w {
                        let i=(4*z+2)*f.width+(4*x+2)
                        let dx=Int(v[i+2])-Int(v[i-2])
                        let dz=Int(v[i+2*f.width])-Int(v[i-2*f.width])
                        let shade=7.5+7.5*tanh((0.82*Double(dx)+0.57*Double(dz))*(3.8*scale/2048))
                        let tint=high ? min(3,max(0,(Int(v[i])-32288)/2400)) : canyon
                            ? min(10,max(3,(Int(v[i])-9600)/3100))
                            : min(3,max(0,(Int(v[i])-31808)/4800))
                        values[z*w+x]=UInt8(16*tint+Int(shade.rounded()))
                    }
                }
            }
            let frame=CGRect(x:f.x,y:f.z,width:w*128,height:h*128)
            return (try image(Data(values),width:w,height:h),frame)
        }
        private func image(_ pixels:Data,width:Int,height:Int) throws -> CGImage {
            guard pixels.count==width*height, palette.count==768,
                  let rgb=CGColorSpace(name:CGColorSpace.sRGB),
                  let color=palette.withUnsafeBufferPointer({ values in
                      CGColorSpace(indexedBaseSpace:rgb,last:255,colorTable:values.baseAddress!)
                  }),let data=CGDataProvider(data:pixels as CFData),
                  let image=CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:8,
                                  bytesPerRow:width,space:color,bitmapInfo:CGBitmapInfo(rawValue:0),
                                  provider:data,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
            else { throw ParkContentError.invalid("Atlas image") }
            return image
        }
    }
    // Keep semantic categories in the shared atlas. The Mac chooses
    // SF Symbols here. Older sheets contain only untyped summits.
    enum LandmarkType:String,Decodable,Sendable {
        case peak, forest, water, coast, bridge, field, road, harbor, dam, light, ferry, fort, town, walk
        var symbol:String {
            switch self {
            case .peak: "mountain.2.fill"
            case .forest: "tree.fill"
            case .water: "water.waves"
            case .coast: "beach.umbrella.fill"
            case .bridge: "road.lanes"
            case .field: "leaf.fill"
            case .road: "point.topleft.down.to.point.bottomright.curvepath"
            case .harbor: "sailboat.fill"
            case .dam: "water.waves.and.arrow.trianglehead.down"
            case .light: "light.beacon.max.fill"
            case .ferry: "ferry.fill"
            case .fort: "building.columns.fill"
            case .town: "building.2.fill"
            case .walk: "figure.hiking"
            }
        }
    }
    private struct Catalogue: Decodable {
        let paper:Paper?
        struct Route: Decodable {
            let stop:Int, catalogue:String?, title:String?, span:Double?, heading:Double?
            let first, count:Int?
        }
        struct Trace: Decodable { let kind, name:Int, xy:[Double] }
        let version:Int, code:String, sha256:String
        let stops:[Stop], camps:[Camp], guides:[Route], names:[String], lines:[Trace]
        let landmarks:[Landmark]?
        let landmarkTypes:[String:LandmarkType]?
        let coarse:Int, bounds:SIMD4<Double>, utm:SIMD3<Double>
        let ridges:ParkBlock, cells:[String:ParkBlock]
    }
    let code: String
    let stops:[Stop], camps:[Camp], guides:[Guide], lines:[Line]
    let landmarks:[Landmark]
    let landmarkTypes:[String:LandmarkType]
    let bounds:SIMD4<Double>, utm:SIMD3<Double>
    let outline:CGPath, extent:CGRect, relief:CGImage
    let backdrop:(image:CGImage,frame:CGRect)?
    let reliefStep:Double
    var openingBounds:CGRect {
        if reliefStep<128 {
            let edge=0.057*max(extent.width,extent.height)
            return extent.insetBy(dx:-edge,dy:-edge)
        }
        return extent.insetBy(dx:-4800,dy:-3400)
    }
    var reliefRect:CGRect {
        let half=reliefStep*0.5
        return CGRect(x:bounds.x-half,y:bounds.y-half,
                      width:Double(relief.width)*reliefStep,height:Double(relief.height)*reliefStep)
    }
    private let cells:[Int:ParkBlock], content:ParkContent
    private let byCamp:[String:[Int]]
    var campStops: [Stop] { stops.filter { stop in stop.camp.map { byCamp[$0] != nil } ?? false } }
    func sites(_ id:String) -> [Int] { byCamp[id] ?? [] }
    func guide(_ stop:Int) -> Guide? { guides.first { $0.stop==stop } }
    /// The list already gives the distance to the departure. Describe the
    /// journey itself here. Minutes come from the sampled guide speeds.
    struct DriveCard {
        let direction: String
        let minutes: Int
        let miles: Double
        let elevation: Int
        var line: String {
            let distance = String(format:"%.1f mi",miles)
            return direction+"   ·   "+distance+"   ·   about \(minutes) min"
        }
    }
    func driveCard(_ index: Int) -> DriveCard? {
        guard let route = guide(index), DesertDistrict.find(code)?.hasWalkingStarts == true else { return nil }
        let stop = stops[index]
        guard let minutes = stop.minutes, minutes > 0, let height = stop.elevation else { return nil }
        let direction: String = switch (code, route.title) {
        case ("BONI", "Volcano to grassland"): "Loop Road to Wupatki"
        case ("WUPA", "Grassland to volcano"): "Loop Road to Sunset Crater Volcano"
        default: stop.sub
        }
        return DriveCard(direction:direction, minutes:minutes, miles:route.span/1609.344, elevation:height)
    }
    func canGuide(_ stop:Int) -> Bool { (code=="JOTR" && stop==1) || guide(stop) != nil }
    func contains(_ p:Point)->Bool {
        p.x.isFinite && p.y.isFinite && extent.contains(CGPoint(x:p.x,y:p.y)) &&
            outline.contains(CGPoint(x:p.x,y:p.y),using:.evenOdd)
    }
    func nearestStop(_ p:Point,onlyCamp:Bool = false) -> Int {
        (onlyCamp ? campStops:stops).min { $0.squaredDistance(to:p)<$1.squaredDistance(to:p) }?.i ?? 0
    }
    /// Overlapping routes share road geometry. A driver who takes the
    /// wheel keeps their chosen route while still facing down that road.
    /// Looking up captions and directions never changes the selection.
    func roadGuide(at point: Point, heading: Double, resuming: Int?,
                   onLevel: ((Point, Point)->Bool)? = nil) -> (route:Guide,station:Double)? {
        var best: (Guide,Double)?
        var score = -Double.infinity
        for route in guides {
            var squared = 4.3*4.3, index: Int?
            for (i,q) in route.samples.enumerated() {
                let distance = simd_distance_squared(Point(q.x,q.y),point)
                if distance>=squared { continue }
                if let onLevel {
                    // One drive crosses itself at Sequit Creek. Either of
                    // its two passages can have the nearer centreline.
                    let v=route.point(q.z+1.2)-route.point(q.z-1.2)
                    if !onLevel(Point(q.x,q.y),normalize(v)) { continue }
                }
                squared=distance; index=i
            }
            guard let i=index else { continue }
            let a = route.samples[i], station = a.z
            guard station<route.span-1.2 else { continue }
            if code=="JOTR" { return (route,station) }
            let b = route.samples[min(route.samples.count-1,i+3)]
            let along = cos(atan2(b.x-a.x,a.y-b.y)-heading)
            if route.stop == resuming && along>0.2 { return (route,station) }
            let rank = 2*along - 0.37*sqrt(squared) + (station<10 ? 1.5:0)
            if rank>score { score=rank; best=(route,station) }
        }
        return best
    }
    func nearestGuide(_ point:Point) -> (guide:Guide, distance:Double, station:Double)? {
        var best: (guide:Guide, distance:Double, station:Double)?
        for guide in guides {
            let hit = guide.closest(to:point)
            if hit.distance < (best?.distance ?? .infinity) { best = (guide,hit.distance,hit.station) }
        }
        return best
    }
    func nearest(_ p:Point, radius:Double=55, minimum:Int=1)->RoadPoint? {
        let area = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
        var best = radius*radius, answer: RoadPoint?
        for line in lines where line.kind>=minimum && line.bounds.intersects(area) {
            for j in 1..<line.points.count {
                let a = line.points[j-1], d = line.points[j]-a
                let q = a+d*min(1,max(0,dot(p-a,d)/max(1e-12,dot(d,d))))
                let dist = simd_distance_squared(q,p)
                if dist<best {
                    best = dist
                    answer = RoadPoint(point:q,heading:atan2(d.x,-d.y),name:line.name,kind:line.kind,distance:sqrt(dist))
                }
            }
        }
        return answer
    }

    init(content:ParkContent,code:String = "JOTR") throws {
        let error = ParkContentError.invalid("Incomplete \(code) regional atlas")
        let district = DesertDistrict.find(code)
        guard code == "JOTR" || district != nil else { throw error }
        let d = try JSONDecoder().decode(Catalogue.self,from:content.manifest(code+"-atlas"))
        let expectedBounds = district?.bounds ?? [-32500,-19900,122880,65536]
        let cols = Int(expectedBounds.z)/2048, rows = Int(expectedBounds.w)/2048
        guard d.version==1, d.code==code, d.coarse==128, d.bounds == expectedBounds,
              district == nil || d.utm == district?.utm,
              d.lines.count==(district?.lines ?? 650), d.camps.count==(district == nil ? 517:0),
              d.stops.count==(district?.stops ?? 25), d.guides.count==(district?.guides ?? 10),
              Set(d.camps.map(\.key)).count==d.camps.count,
              Set(d.guides.map(\.stop)).count==d.guides.count,
              district == nil || d.landmarks?.count == district?.landmarks,
              d.stops.enumerated().allSatisfy({ $0.offset==$0.element.i && !$0.element.name.isEmpty }),
              d.cells.count==(district?.cells ?? 1111) else { throw error }
        if let district {
            guard d.stops.first?.point == district.arrival, d.stops.first?.heading == district.bearing else { throw error }
        }
        self.content = content; self.code = d.code; stops = d.stops; camps = d.camps
        landmarks = d.landmarks ?? []
        landmarkTypes = d.landmarkTypes ?? [:]
        if district?.usesHighHorizon == true || d.landmarkTypes != nil {
            guard landmarkTypes.count==landmarks.count,
                  Set(landmarks.map(\.name))==Set(landmarkTypes.keys) else {throw error}
        }
        bounds = d.bounds; utm = d.utm
        var byCamp = [String:[Int]]()
        for (i,camp) in d.camps.enumerated() { byCamp[camp.camp,default:[]].append(i) }
        self.byCamp = byCamp
        var tiles = [Int:ParkBlock]()
        for (key,tile) in d.cells {
            guard let i = Int(key), (0..<(cols*rows)).contains(i), [257*257*3,257*257*4].contains(tile.size) else { throw error }
            tiles[i] = tile
        }
        self.cells = tiles
        var lines = [Line]()
        let path = CGMutablePath()
        for l in d.lines {
            guard l.xy.count>=4, l.xy.count.isMultiple(of:2), l.xy.count<=100_000,
                  (0...6).contains(l.kind), d.names.indices.contains(l.name), l.xy.allSatisfy({ abs($0)<125_000 })
            else { throw error }
            let points = stride(from:0,to:l.xy.count,by:2).map { Point(l.xy[$0],l.xy[$0+1]) }
            let line = Line(kind:l.kind,name:d.names[l.name],points:points)
            lines.append(line)
            if l.kind==0 { path.addPath(line.ink) }
        }
        self.lines = lines; outline = path.copy()!
        extent = path.boundingBoxOfPath
        guard d.stops.allSatisfy({ stop in
            guard path.contains(CGPoint(x:stop.x,y:stop.z),using:.evenOdd) else { return false }
            guard let walk=stop.walk else { return true }
            // The Lower Falls walk starts at the pool, 3.74 km north
            // of the campground. Validate that shortcut separately.
            let limit:Double = switch code {
            case "HOGB": 3800
            case "DIAB": 1600 // Thunder Knob from Colonial Creek
            case "AMPH","BURR": 1200
            default: district?.isCalifornia == true || district?.usesHighHorizon == true ? 1500 : 600
            }
            return district?.hasWalkingStarts == true && walk.heading.isFinite &&
                path.contains(CGPoint(x:walk.x,y:walk.z),using:.evenOdd) && simd_distance(walk.point,stop.point)<limit
        }),
              d.camps.allSatisfy({ path.contains(CGPoint(x:$0.point.x,y:$0.point.y),using:.evenOdd) })
        else { throw error }
        if district?.isIsland == true || district?.usesSparseRelief == true {
            guard let paper=d.paper else { throw error }
            relief = try paper.draw(content,d.bounds)
            reliefStep=Double(paper.step)
            backdrop = district?.usesSparseRelief == true ? try paper.distantRelief(content,code:code) : nil
        } else {
            guard let image=SkullRockMap.relief(try content.load(d.ridges),width:cols*16+1,height:rows*16+1,step:128)
            else { throw error }
            relief=image
            backdrop=nil
            reliefStep=128
        }
        let file = content.root.appendingPathComponent(code+"-guides.bin")
        let size = (district?.samples ?? 61_463)*16
        guard try file.resourceValues(forKeys:[.fileSizeKey]).fileSize == size else { throw error }
        let bytes = try Data(contentsOf:file,options:.mappedIfSafe)
        guard bytes.count==size, SHA256.hash(data:bytes).map({String(format:"%02x",$0)}).joined()==d.sha256 else { throw error }
        var offset = 0, routes = [Guide]()
        for spec in d.guides {
            if code=="JOTR" && spec.stop==1 && spec.catalogue=="JOTR-skull" { continue }
            guard spec.first==offset, let n = spec.count, n>=2, n<=bytes.count/16-offset,
                  let span = spec.span, span>0, let h = spec.heading, let title = spec.title,
                  d.stops.indices.contains(spec.stop) else { throw error }
            var samples = [SIMD4<Double>](), display = [Point]()
            samples.reserveCapacity(n)
            try bytes.withUnsafeBytes { raw in
                for i in 0..<n {
                    let value = raw.loadUnaligned(fromByteOffset:(offset+i)*16,as:SIMD4<Float>.self)
                    let q = SIMD4<Double>(value)
                    guard abs(q.x)<100_000, abs(q.y)<100_000, (q.z > (samples.last?.z ?? -1)),
                          q.z<=span+0.01, (0.01...30).contains(q.w) else { throw error }
                    if i%23==0 || i+1==n { display.append(Point(q.x,q.y)) }
                    samples.append(q)
                }
            }
            guard samples[0].z==0, abs(samples[n-1].z-span)<0.01 else { throw error }
            routes.append(Guide(stop:spec.stop,title:title,span:span,heading:h,samples:samples,display:display))
            offset += n
        }
        guard routes.count==(district?.guides ?? 9), offset*16==bytes.count else { throw error }
        guides = routes
    }

    // Match the web map's detail threshold and bound the number of 8 m DEMs
    // in flight. The coarse shading stays on screen until a tile is ready.
    func visibleTiles(_ rect:CGRect,scale:Double)->[Int] {
        guard reliefStep==128,scale>0.038 else { return [] }
        let cols = Int(bounds.z)/2048, rows = Int(bounds.w)/2048
        let x0 = max(0,Int(floor((rect.minX-bounds.x)/2048))), z0 = max(0,Int(floor((rect.minY-bounds.y)/2048)))
        let x1 = min(cols-1,Int(floor((rect.maxX-bounds.x)/2048))), z1 = min(rows-1,Int(floor((rect.maxY-bounds.y)/2048)))
        guard x0<=x1,z0<=z1,(x1-x0+1)*(z1-z0+1)<=20 else { return [] }
        var keys = [Int]()
        for z in z0...z1 { for x in x0...x1 where cells[z*cols+x] != nil { keys.append(z*cols+x) } }
        return keys
    }
    func tileRect(_ key:Int)->CGRect {
        let cols = Int(bounds.z)/2048
        return CGRect(x:bounds.x+Double(key%cols)*2048-4,y:bounds.y+Double(key/cols)*2048-4,width:2056,height:2056)
    }
    func tile(_ key:Int)->CGImage? {
        guard let block = cells[key], let raw = try? content.load(block) else { return nil }
        return SkullRockMap.relief(raw,width:257,height:257,step:8)
    }
}
