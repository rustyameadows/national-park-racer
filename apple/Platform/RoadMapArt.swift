import SwiftUI
import CryptoKit

private typealias L = RoadLocation
private typealias P = CGPoint
private typealias Ink = GraphicsContext
private let lake = Color(red:0.49,green:0.75,blue:0.76)
private let deep = Color(red:0.075,green:0.29,blue:0.28)
private let cream = Color(red:1,green:0.966,blue:0.829)
private let terra = Sunset.ember
private let bark = Color(red:0.37,green:0.31,blue:0.21)
private let sea = Color(red:0.64,green:0.82,blue:0.81)

private func line(_ c:inout Ink,_ color:Color,_ width:Double,_ points:[P]) {
    var p = Path(); p.addLines(points)
    c.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
}
private func dot(_ c:inout Ink,_ color:Color,_ center:P,_ r:Double) {
    c.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)),with:.color(color))
}
private func text(_ c:inout Ink,_ value:String,_ at:P,_ color:Color,_ size:Double,italic:Bool=false) {
    let label=Text(italic ? value.uppercased():value).font(italic ? Sunset.trail(size):Sunset.action(size)).tracking(italic ? Sunset.Face.trail.tracking(size):0).foregroundColor(color)
    c.draw(label,at:at)
}


private struct Outline {
    let state:Int, points:[RoadLocation]
    static let all: [Outline] = {
        let bytes=RoadBoundaries.table
        return bytes.withUnsafeBytes { raw in
            var result=[Outline](), i=0
            while i+3 <= bytes.count {
                let code = Int(raw[i]), n=Int(raw.loadUnaligned(fromByteOffset:i+1,as:UInt16.self))
                i+=3
                guard i+8*n <= bytes.count else { return [] }
                var p=[RoadLocation]()
                for _ in 0..<n {
                    let x=raw.loadUnaligned(fromByteOffset:i,as:Int32.self)
                    let y=raw.loadUnaligned(fromByteOffset:i+4,as:Int32.self)
                    p.append(.init(Double(x)/10000,Double(y)/10000)); i+=8
                }
                if n>=3 { result.append(Outline(state:code,points:p)) }
            }
            return result
        }
    }()
}

/// A north-up itinerary map uses a local tangent plane. The full US page
/// uses the Albers equal-area conic projection, with separately scaled insets.
struct RoadProjection: Sendable {
    static let size = CGSize(width:754,height:486)
    let route: Int?
    private let origin: RoadLocation
    private let scale: Double
    private let east: Double
    init(_ route:Int?) {
        self.route=route
        guard let route else { origin = .init(0,0); scale=1; east=1; return }
        let points=RoadRegion.all[route].stops
        let lons=points.map(\.lon), lats=points.map(\.lat)
        let w=lons.max()! - lons.min()!, h=lats.max()! - lats.min()!
        let center=L((lons.max()!+lons.min()!)/2,(lats.max()!+lats.min()!)/2)
        let e=cos(center.lat * .pi/180)
        origin=center; east=e; scale=min(432/max(0.01,w*e),303/max(0.01,h))
    }
    func callAsFunction(_ p:RoadLocation) -> CGPoint {
        if route != nil {
            return P(x:377+(p.lon-origin.lon)*east*scale,y:243+(origin.lat-p.lat)*scale)
        }
        if p.lat>50 {
            let lon = p.lon>0 ? p.lon-360:p.lon
            let a=(lon+153)*0.015
            let r = (90-p.lat)*4.21
            return P(x:92+r*sin(a),y:269+r*cos(a))
        }
        if p.lon < -145 { return P(x:176+(p.lon+160.5)*9.7,y:395+(22.5-p.lat)*10.25) }
        let n=0.602837
        let r=sqrt(max(0,1.349182-2*n*sin(p.lat * .pi/180)))/n
        let a=(p.lon+96) * .pi/180*n
        return P(x:34+(r*sin(a)+0.368226)*949.19,y:20+(r*cos(a)-1.055003)*949.19)
    }
}

struct RoadMarker {
    let index: Int, anchor, center:CGPoint, label:String, box:CGRect
}
@MainActor struct RoadMap:View {
    let trips:RoadTrips
    var bleed:CGFloat = 0
    private var projection:RoadProjection { RoadProjection(trips.route) }
    private static let sheet = CGRect(origin:.zero,size:RoadProjection.size)
    private static let terrain = Bundle.main.url(forResource:"RoadRelief",withExtension:"bin")
        .flatMap { RoadElevation(url:$0) }
    private static func relief(_ code:Int)->Color {
        switch code {
        case 2,41,53,50,23,33,54: return Sunset.color(0xffcc91)
        case 4,49,32,35: return Sunset.color(0xef895a)
        case 6,8,48,31,40,46: return Sunset.color(0xffb768)
        case 15,13,51,26,39,42,47,27,16,37: return Sunset.color(0xffde8d)
        default: return Sunset.color(0xffe7a6)
        }
    }
    static func markers(_ pins:[RoadTrips.Pin],route:Int?)->[RoadMarker] {
        let projection=RoadProjection(route)
        var placed=[RoadMarker]()
        for (i,pin) in pins.enumerated() {
            let at=projection(pin.point)
            var center=at
            // Search beyond the first six rings when southeast Utah,
            // Arizona and the Mojave share one national map.
            for ring in 0..<(route == nil ? 14:7) {
                let count=max(1,ring*8)
                var found=false
                for j in 0..<count {
                    let angle = Double(j)*2*Double.pi/Double(count)+Double(i)*1.3
                    let radius = Double(ring)*14.0
                    let q=P(x:at.x+cos(angle)*radius,y:at.y+sin(angle)*radius)
                    if !sheet.insetBy(dx:22,dy:24).contains(q) { continue }
                    if placed.contains(where:{hypot($0.center.x-q.x,$0.center.y-q.y)<41}) { continue }
                    center=q; found=true; break
                }
                if found { break }
            }
            let caption=pin.caption
            placed.append(RoadMarker(index:i,anchor:at,center:center,
                                     label:caption?.title ?? pin.name,box:caption?.box ?? .zero))
        }
        return placed
    }
    var body: some View {
        let pins=trips.pins, route=trips.route, active=trips.index
        let marks=Self.markers(pins,route:route)
        let project=projection, page=trips.section
        ZStack(alignment:.topLeading) {
            Canvas { c,_ in
                c.translateBy(x:0,y:bleed)
                Self.base(&c,project,bleed:bleed)
                if let route {
                    Self.itinerary(&c,route,project,marks)
                } else {
                    Self.countryside(&c,project)
                }
                for m in marks where m.anchor != m.center {
                    line(&c,cream,4,[m.anchor,m.center]); line(&c,deep,1.5,[m.anchor,m.center]); dot(&c,deep,m.anchor,3.5)
                }
                for m in marks {
                    if !m.box.isEmpty {
                        let box=Path(roundedRect:m.box,cornerRadius:8)
                        c.fill(box,with:.color(m.index==active ? Sunset.plum:cream))
                        c.stroke(box,with:.color(m.index==active ? Sunset.marigold:deep.opacity(0.2)),lineWidth:m.index==active ? 2:0.8)
                        let ink=m.index==active ? cream:deep
                        if let caption=pins[m.index].caption {
                            text(&c,caption.place,P(x:m.box.midX,y:m.box.midY-9),ink,12)
                            text(&c,m.label,P(x:m.box.midX,y:m.box.midY+8),ink,15)
                        }
                    }
                }
                if route == nil {
                    let title=page == .trips ? "REGIONAL TRIPS":page == .explore ? "EXPLORE AREAS":"RACE COURSES"
                    let banner=Path(roundedRect:CGRect(x:289,y:454,width:176,height:27),cornerRadius:6)
                    c.fill(banner,with:.color(Sunset.plum))
                    text(&c,title,P(x:377,y:467.5),Sunset.birch,13)
                }
            }
            ForEach(marks,id:\.index) { marker in
                let i=marker.index
                Button { trips.select(i) } label: {
                    RoadShield(number:i+1,selected:i==active,available:page == .explore && route == nil ? pins[i].explore != nil:pins[i].playable,
                               route:route != nil || page == .explore)
                        .frame(width:42,height:44).contentShape(Rectangle())
                }.position(x:marker.center.x,y:marker.center.y+bleed).help(pins[i].caption?.place ?? pins[i].name)
                    .accessibilityLabel(pins[i].caption.map { $0.place+", "+$0.title } ?? pins[i].name)
                if !marker.box.isEmpty {
                    Color.clear.contentShape(Rectangle()).frame(width:marker.box.width,height:marker.box.height)
                        .onTapGesture { trips.select(i) }.position(x:marker.box.midX,y:marker.box.midY+bleed)
                }
            }
        }.frame(width:754,height:486+2*bleed).clipped()
    }
    private static func base(_ c:inout Ink,_ f:RoadProjection,bleed:CGFloat) {
        let rect=Self.sheet.insetBy(dx:0,dy:-bleed)
        c.fill(Path(rect),with:.linearGradient(Gradient(colors:[sea,lake]),startPoint:.zero,endPoint:P(x:400,y:486)))
        for j in -2...17 {
            for k in 0...11 where (j+k)%3 == 0 {
                let x=Double(k*72+abs(j%2)*29), y=Double(j*32)
                line(&c,cream.opacity(0.28),1.4,[P(x:x,y:y),P(x:x+3,y:y+1.4),P(x:x+7,y:y),P(x:x+11,y:y+1.5),P(x:x+15,y:y)])
            }
        }
        // Canada and Mexico lie beyond the Census outline. Show the adjacent
        // land, in particular the far bank of the Rio Grande in Big Bend.
        if let route = f.route, route == 9 || route == 4 {
            if route == 9 { c.fill(Path(rect),with:.color(Color(red:0.81,green:0.76,blue:0.61))) }
            else if let grid=terrain?.image(route) {
                c.draw(Image(decorative:grid,scale:1),in:rect)
            }
        }
        var borders = [Int:Path]()
        for polygon in Outline.all {
            if let route = f.route {
                if route == 6 && polygon.state != 15 { continue }
                if route != 6 && [2,15].contains(polygon.state) { continue }
            }
            let points=polygon.points.map { f($0) }
            var loop=Path(); loop.addLines(points); loop.closeSubpath()
            guard loop.boundingRect.intersects(rect) else { continue }
            borders[polygon.state,default:Path()].addPath(loop)
        }
        let states=borders.keys.sorted()
        for state in states {
            guard let path=borders[state] else { continue }
            c.stroke(path,with:.color(deep.opacity(0.19)),style:StrokeStyle(lineWidth:8,lineJoin:.round))
            c.stroke(path,with:.color(cream),style:StrokeStyle(lineWidth:4.7,lineJoin:.round))
        }
        for state in states {
            guard let path=borders[state] else { continue }
            let region=f.route.map { landscapeTint($0,state:state) }
            c.fill(path,with:.color(region ?? relief(state)),style:FillStyle(eoFill:true))
            c.stroke(path,with:.color(bark.opacity(0.58)),style:StrokeStyle(lineWidth:0.9,lineJoin:.round))
        }
        if let route=f.route, let grid=terrain?.image(route) {
            var shaded=c
            shaded.opacity = 0.46
            shaded.draw(Image(decorative:grid,scale:1).interpolation(.high),in:Self.sheet)
        }
        for k in -1...11 {
            let x=Double(k)*68
            line(&c,deep.opacity(0.065),0.75,[P(x:x,y:rect.minY),P(x:x,y:rect.maxY)])
            line(&c,deep.opacity(0.065),0.75,[P(x:0,y:x),P(x:754,y:x)])
        }
        if f.route == nil {
            for x in [251.0,502] {
                c.fill(Path(CGRect(x:x-12,y:rect.minY,width:24,height:rect.height)),with:.linearGradient(
                    Gradient(stops:[.init(color:.clear,location:0),.init(color:deep.opacity(0.12),location:0.495),
                                    .init(color:cream.opacity(0.30),location:0.5),.init(color:.clear,location:1)]),
                    startPoint:P(x:x-12,y:0),endPoint:P(x:x+12,y:0)))
            }
        }
        stamp(&c,"Compass rose",P(x:697,y:411),112)
    }
    // The state fills and printed relief share the stop projection. Give the
    // ridges a warmer, flatter tint than the navigable terrain survey.
    private static func landscapeTint(_ route:Int,state:Int) -> Color {
        switch route {
        case 5:
            return Sunset.color([51:0xc8e2bd,54:0xb0d2b6,37:0xeee1ae,47:0xf6e7b9,24:0x91c2ae][state] ?? 0xdce3bb)
        case 1,4,6,7:
            return Sunset.color([0xf4daa0,0xece7b0,0xafd6bc,0xcce4b2][state%4])
        default:
            return Sunset.color([0xfdc881,0xf2cd94,0xffdf9f,0xfca56c][state%4])
        }
    }
    private static func stamp(_ c:inout Ink,_ key:String,_ p:P,_ width:CGFloat) {
        guard let file=DeskArt.icons[key] else { return }
        c.draw(artwork(file),in:CGRect(x:p.x-width/2,y:p.y-width/2,width:width,height:width))
    }
    private static func countryside(_ c:inout Ink,_ f:RoadProjection) {
        let cordillera = [(-120.0,47.2),(-121.4,45.4),(-121.8,43.6),(-120,39.9),(-119.0,37.5),
                          (-114,47.0),(-112,45.8),(-110,44.4),(-109,42.6),(-106.2,40.4),(-106,38.6),(-105.7,36.87),
                          (-78.5,39.3),(-80,37.86),(-82.3,36.5),(-83.45,35.58),(-69.5,45.6)]
        for (i,loc) in cordillera.enumerated() {
            stamp(&c,i<12 ? "Snowcaps":"Peaks",f(L(loc.0,loc.1)),CGFloat([44,38,50,43][i%4]))
        }
        for loc in [(-117.9,46),(-115.6,47.25),(-92.8,47.1),(-91,46.9),(-89.6,45.5),(-84.5,44),(-76,42.7),(-72,43.8),
                    (-71.2,44.6),(-74.6,41.7),(-86.65,34),(-83.5,32.9),(-81.3,33.9),(-88,32),(-94,34.3),(-93,35.7)] {
            let p=f(L(loc.0,loc.1)); stamp(&c,"Pine",p,24); stamp(&c,"Pine",P(x:p.x+8,y:p.y+3),16)
        }
        for loc in [(-109.1,36.9),(-111,34.2),(-106.8,34.1),(-103.9,32.6),(-115.9,39.9)] {
            stamp(&c,"Butte",f(L(loc.0,loc.1)),31)
        }
        for i in 0..<34 {
            let x=Double((i*31)%156)+278, y=Double((i*27)%156)+96
            for k in [-1.0,0,1] { line(&c,bark.opacity(0.25),0.9,[P(x:x,y:y),P(x:x+k*3,y:y-4+abs(k)*2)]) }
        }
        for (a,b,label) in [(-99.5,43.45,"GREAT  PLAINS"),(-99.4,31.5,"T E X A S"),(-85.4,39.4,"OHIO  VALLEY"),
                             (-91.5,42.14,"IOWA"),(-89.4,45.2,""),(-113.6,43.1,"IDAHO"),(-107.5,47.2,"MONTANA")] where !label.isEmpty {
            text(&c,label,f(L(a,b)),bark.opacity(0.64),10)
        }
        text(&c,"A L A S K A",P(x:78,y:449),deep,10)
        text(&c,"H A W A I ʻ I",P(x:192,y:457),deep,10)
        text(&c,"Atlantic",P(x:705,y:266),deep.opacity(0.7),14,italic:true)
        text(&c,"Ocean",P(x:705,y:281),deep.opacity(0.7),14,italic:true)
        text(&c,"Gulf of Mexico",P(x:467,y:406),deep.opacity(0.72),15,italic:true)
        for p in [P(x:650,y:322),P(x:432,y:437)] { stamp(&c,"Sailboat",p,49) }
        for p in [P(x:72,y:380),P(x:87,y:371),P(x:102,y:385)] { stamp(&c,"Snowcaps",p,34) }
    }
    private static func itinerary(_ c:inout Ink,_ route:Int,_ f:RoadProjection,_ marks:[RoadMarker]) {
        let region=RoadRegion.all[route], points=region.stops.map { f($0) }
        // A continuous printed ribbon with a slight S curve between anchors.
        // Each shield's foot remains at the geographic position of its stop.
        var path=Path(); path.move(to:points[0])
        for (i,p) in points.dropFirst().enumerated() {
            let a=points[i], x=p.x-a.x, y=p.y-a.y
            let q=min(0.13,20/max(hypot(x,y),1))*(i%2==0 ? 1.0:-1.0)
            path.addCurve(to:p,control1:P(x:a.x+x*0.33-y*q,y:a.y+y*0.33+x*q),
                          control2:P(x:a.x+x*0.67+y*q,y:a.y+y*0.67-x*q))
        }
        for (color,weight) in [(cream,14.0),(Sunset.plum,10.5),(Sunset.marigold,6.3),(Sunset.ember,4.0)] {
            c.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
        }
        for p in points { dot(&c,terra,p,4) }
        // Protect geography, stop labels and the route first. Secondary
        // lettering can move slightly or drop away. Artwork gets last choice.
        let road=path.cgPath.copy(strokingWithWidth:19,lineCap:.round,lineJoin:.round,miterLimit:4)
        var occupied=marks.map { $0.box.insetBy(dx:-5,dy:-5) }
        occupied += marks.map { CGRect(x:$0.center.x-24,y:$0.center.y-26,width:48,height:52) }
        occupied += [CGRect(x:654,y:355,width:83,height:100),CGRect(x:281,y:452,width:192,height:28)]
        if route==9 { occupied += [CGRect(x:330,y:420,width:104,height:28),CGRect(x:337,y:51,width:88,height:28)] }
        func site(for size:CGSize,near p:P,offsets:[P]) -> P? {
            let valid=sheet.insetBy(dx:9,dy:9)
            for delta in offsets {
                let x=min(valid.maxX-size.width/2,max(valid.minX+size.width/2,p.x+delta.x))
                let y=min(valid.maxY-size.height/2,max(valid.minY+size.height/2,p.y+delta.y))
                let bounds=CGRect(x:x-size.width/2,y:y-size.height/2,width:size.width,height:size.height)
                if occupied.contains(where:bounds.intersects) { continue }
                if road.intersects(CGPath(rect:bounds,transform:nil)) { continue }
                occupied.append(bounds.insetBy(dx:-3,dy:-3))
                return P(x:x,y:y)
            }
            return nil
        }
        let features:[[(Double,Double,String)]] = [
            [(-118.55,35.73,"Sierra Nevada"),(-114.98,36.13,"Las Vegas"),(-114.93,34.93,"Mojave Desert"),(-116.92,33.76,"Palm Springs")],
            [(-122.42,37.77,"San Francisco"),(-117.19,34.06,"Los Angeles"),(-119.45,37.92,"Sierra Nevada"),(-127.3,36.9,"Pacific Ocean")],
            [(-109.57,37.622,"Blanding"),(-109.55,37.36,"Comb Ridge"),(-110.2,37.46,"Cedar Mesa"),(-110.2,37.08,"San Juan River")],
            [(-112.01,38.06,"Dixie National Forest"),(-111.6,37.77,"Escalante"),(-111.22,37.53,"Escalante Canyons"),(-110.90,38.10,"Capitol Reef")],
            [(-123.36,48.43,"Victoria"),(-122.33,47.6,"Seattle"),(-124.31,48.34,"Strait of Juan de Fuca"),(-120.91,48.06,"Cascades")],
            [(-80.62,38.1,"West Virginia"),(-79.32,36.48,"Piedmont"),(-82.55,35.60,"Asheville"),(-84.51,35.94,"Tennessee")],
            [(-155.62,19.82,"Mauna Kea"),(-155.60,19.48,"Mauna Loa"),(-154.66,19.53,"Pacific Ocean")],
            [(-119.8,36.74,"Fresno"),(-118.93,37.64,"Mammoth Lakes"),(-118.37,37.34,"Bishop"),(-120.16,37.94,"Sierra Nevada")],
            [(-112.44,35.25,"Williams"),(-111.65,35.20,"Flagstaff"),(-112.5,36.13,"Grand Canyon"),(-110.72,35.76,"Painted Desert")],
            [(-103.53,29.32,"Terlingua"),(-103.53,29.07,"México"),(-103.11,29.40,"Big Bend"),(-103.03,29.12,"Rio Grande")]
        ]
        for (lon,lat,name) in features[route] {
            let p=f(L(lon,lat))
            guard sheet.insetBy(dx:61,dy:45).contains(p), !points.contains(where:{hypot($0.x-p.x,$0.y-p.y)<63}) else { continue }
            // Keep geographic anchors fixed. Only shift the lettering.
            var at=p
            switch name {
            case "Escalante": at.y+=20
            case "San Francisco": at.x-=69
            case "Blanding": at.y-=19
            case "Comb Ridge", "Painted Desert": at.y-=12
            case "Seattle": at.y+=11
            case "Rio Grande": at.y+=27
            case "Strait of Juan de Fuca": at.y+=9
            default: break
            }
            let label=Text(name.uppercased()).font(Sunset.trail(16)).tracking(Sunset.Face.trail.tracking(16)).foregroundColor(deep.opacity(0.82))
            let ink=c.resolve(label)
            let size=ink.measure(in:sheet.size)
            let offsets=[P.zero,P(x:-22,y:0),P(x:22,y:0),P(x:0,y:-20),P(x:0,y:20)]
            guard let labelAt=site(for:CGSize(width:size.width+4,height:size.height+3),near:at,offsets:offsets) else { continue }
            if name=="Escalante" || name=="San Francisco" { dot(&c,deep,p,3) }
            c.draw(ink,at:labelAt)
        }
        let stamps:[[(Double,Double)]] = [
            [(0.12,0.3),(0.86,0.65),(0.28,0.79)],[(0.2,0.45),(0.875,0.295),(0.86,0.51)],
            [(0.19,0.31),(0.80,0.38),(0.30,0.59)],[(0.08,0.48),(0.87,0.70),(0.44,0.83)],
            [(0.19,0.42),(0.84,0.72),(0.36,0.88)],[(0.72,0.77),(0.22,0.32),(0.87,0.59)],
            [(0.78,0.37),(0.19,0.37),(0.75,0.75)],[(0.73,0.66),(0.23,0.37),(0.2,0.67)],
            [(0.15,0.4),(0.77,0.33),(0.74,0.77)],[(0.18,0.30),(0.73,0.2),(0.40,0.40)]
        ]
        for (i,stamp) in stamps[route].enumerated() {
            let proposed=P(x:stamp.0*754,y:stamp.1*486)
            let offsets=[P.zero,P(x:-43,y:0),P(x:43,y:0),P(x:0,y:-43),P(x:0,y:43)]
            guard let at=site(for:CGSize(width:56,height:46),near:proposed,offsets:offsets) else { continue }
            let motif:[String]
            switch route {
            case 0: motif=["Joshua tree","Butte","Cactus"]
            case 1: motif=["Sailboat","Pine","Peaks"]
            case 2,3,8,9: motif=["Butte","Peaks","Cactus"]
            case 4: motif=["Sailboat","Snowcaps","Pine"]
            case 6: motif=["Sailboat","Peaks","Sailboat"]
            case 7: motif=["Snowcaps","Pine","Pine"]
            default: motif=["Pine","Peaks","Pine"]
            }
            let name=motif[i]
            Self.stamp(&c,name,at,name=="Pine" ? 45:66)
            if name=="Pine" { Self.stamp(&c,name,P(x:at.x+17,y:at.y+6),31) }
        }
        if route==9 {
            text(&c,"M É X I C O",P(x:384,y:435),bark.opacity(0.68),15)
            text(&c,"T E X A S",P(x:379,y:65),bark.opacity(0.68),15)
        }
        text(&c,"ITINERARY   ·   NOT TO SCALE",P(x:377,y:466),deep.opacity(0.76),11)
    }
}

private struct RoadShield: View {
    let number:Int,selected:Bool,available:Bool,route:Bool
    var body:some View {
        Canvas { c,_ in
            if selected {
                c.translateBy(x:21,y:21); c.scaleBy(x:1.18,y:1.18); c.translateBy(x:-21,y:-21)
            }
            var path=Path()
            path.move(to:P(x:7,y:9))
            path.addQuadCurve(to:P(x:35,y:9),control:P(x:21,y:2))
            path.addLine(to:P(x:35,y:23))
            path.addQuadCurve(to:P(x:21,y:37),control:P(x:34,y:33))
            path.addQuadCurve(to:P(x:7,y:23),control:P(x:8,y:33))
            path.closeSubpath()
            var shadow=c; shadow.translateBy(x:0,y:2)
            shadow.stroke(path,with:.color(deep.opacity(0.4)),lineWidth:5)
            c.fill(path,with:.color(selected ? Sunset.marigold:route && !available ? Sunset.redwood:Sunset.plum))
            if selected { c.stroke(path,with:.color(cream),lineWidth:6) }
            c.stroke(path,with:.color(selected ? terra:cream),lineWidth:selected ? 2.6:1.7)
            text(&c,String(number),P(x:21,y:20),selected ? Sunset.plum:cream,16)
        }
    }
}

/// A large chapter header and a postage-sized preview use the same scene.
struct RoadPrint:View {
    let region:Int
    private var scene:SunsetLandscape.Scene {
        switch region {
        case 1,4,6: .coast
        case 5,7: .forest
        case 2,3,8: .canyon
        default: .desert
        }
    }
    var body: some View {
        ZStack {
            SunsetLandscape(scene:scene,sun:CGPoint(x:region==5 ? 0.60:0.65,y:0.43),horizon:0.52,trees:region==0)
            Canvas { c,size in
                // The same silhouettes appear on the selected trip and its
                // header. The lower third remains quiet for the title.
                c.scaleBy(x:size.width/490,y:size.height/213)
                let far=Sunset.redwood, near=Sunset.plum
                func ridge(_ points:[P],_ ink:Color) {
                    var path=Path()
                    path.addLines(points)
                    path.closeSubpath()
                    c.fill(path,with:.color(ink))
                }
                func p(_ x:Double,_ y:Double) -> P { P(x:x,y:y) }
                func pine(_ x:Double,_ y:Double,_ h:Double) {
                    let w=h*0.24
                    ridge([p(x,y-h),p(x+w*0.52,y-h*0.48),p(x+w*0.28,y-h*0.54),
                           p(x+w*0.85,y-h*0.23),p(x+w*0.47,y-h*0.32),p(x+w,y),
                           p(x-w,y),p(x-w*0.47,y-h*0.32),p(x-w*0.85,y-h*0.23),
                           p(x-w*0.28,y-h*0.54),p(x-w*0.52,y-h*0.48)],near)
                }
                switch region {
                case 1,4:
                    // Headlands, sea and the crossing to Port Townsend.
                    ridge([p(91,95),p(375,95),p(399,143),p(44,143)],Sunset.color(0x944151))
                    for j in 0..<8 {
                        let a=Double(j)
                        let x=284+17*cos(a*32)-a*6, y=96+4*a
                        line(&c,Sunset.tangerine.opacity(0.61-a*0.05),2,[p(x,y),p(x+34+a*7,y)])
                    }
                    ridge([p(0,65),p(88,72),p(126,89),p(197,94),p(141,101),p(146,111),p(202,122),p(0,158)],near)
                    ridge([p(359,121),p(371,95),p(430,79),p(490,53),p(490,143)],near)
                    if region==4 {
                        for i in 0..<8 {
                            pine(396+Double(i)*14,108-Double(i)*3,Double([60,45,73,62,50,42,74,69][i]))
                        }
                    } else {
                        ridge([p(118,94),p(121,57),p(127,57),p(130,94)],Sunset.birch)
                        ridge([p(116,57),p(124,49),p(132,57)],near)
                        line(&c,near,3,[p(120,66),p(128,66)])
                    }
                case 2:
                    var arch=Path()
                    arch.move(to:p(70,125))
                    arch.addCurve(to:p(264,129),control1:p(103,46),control2:p(207,36))
                    arch.addLine(to:p(222,129))
                    arch.addCurve(to:p(102,129),control1:p(194,61),control2:p(125,79))
                    arch.closeSubpath()
                    c.fill(arch,with:.color(near))
                case 3,8,9:
                    // Hoodoos, the South Rim and Big Bend's canyon walls.
                    for side in [0.0,1.0] {
                        var local=c
                        if side>0 { local.translateBy(x:490,y:0); local.scaleBy(x:-1,y:1) }
                        let n=region==3 ? 9:4
                        for i in 0..<n {
                            let a=Double(i), x=a*(region==3 ? 14:39)
                            let y=54+side*6+a*(region==3 ? 5:11)+sin(a*7+0.4)*10
                            let w=region==3 ? 13.0:44.0
                            var rock=Path()
                            rock.addLines([p(x-13,146),p(x,y+18),p(x+3,y),p(x+w*0.68,y-3),p(x+w,y+9),
                                           p(x+w*0.8,y+19),p(x+w*1.4,146)])
                            rock.closeSubpath(); local.fill(rock,with:.color(near))
                            line(&local,far,3,[p(x+3,y+6),p(x+w*0.62,y+3)])
                        }
                    }
                case 5:
                    for i in 0...100 {
                        let x=Double(i)*5, y=118-abs(x-270)*0.174+4*sin(x*0.042)+6*cos(x*0.017)
                        pine(x,y,9+sin(x)*4)
                    }
                case 6:
                    ridge([p(-12,131),p(53,98),p(114,78),p(181,45),p(212,44),p(234,58),
                           p(307,98),p(409,125),p(499,162)],far)
                    ridge([p(66,134),p(144,83),p(180,48),p(194,46),p(169,69),p(171,77),p(148,83),p(154,93)],near)
                case 7:
                    ridge([p(79,131),p(168,66),p(201,78),p(242,38),p(270,69),p(312,93),p(440,136)],far)
                    ridge([p(209,70),p(242,38),p(270,69),p(243,53),p(237,65),p(231,56)],Sunset.apricot)
                    for j in 0..<9 {
                        pine(373+Double(j)*15,122,Double([51,38,61,65,91,70,76,94,55][j]))
                    }
                default: break
                }
            }.clipped().allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// The outline, terrain measurements and destination points stay separate.
/// In particular, shaded ridges or valleys never change a waypoint or imply
/// that the printed itinerary is a surveyed road. See Tools/roadmap/README.md.
@MainActor final class RoadElevation {
    private let bytes:Data
    private var cache=[Int:CGImage]()
    init?(url:URL) {
        guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size==744_332,
              let bytes=try? Data(contentsOf:url,options:.mappedIfSafe),
              bytes.count==size, bytes.prefix(4)==Data("PBR1".utf8),
              SHA256.hash(data:bytes).map({String(format:"%02x",$0)}).joined()=="f2ab683f1a69ffb45e85d1d4f5705fb1254f1a62071a37f0de71aac07ec14182"
        else { return nil }
        self.bytes=bytes
    }
    func image(_ route:Int)->CGImage? {
        if let ready=cache[route] { return ready }
        guard RoadRegion.all.indices.contains(route) else { return nil }
        let w=240, h=155, offset=12+route*(w*h*2+32)
        let heights:[Double] = bytes.withUnsafeBytes { data in
            (0..<(w*h)).map { i in
                Double(data.loadUnaligned(fromByteOffset:offset+32+i*2,as:Int16.self))
            }
        }
        let coastal=[1,4,6].contains(route), desert=[0,2,3,8,9].contains(route)
        let typical=[115.0,206,46,68,155,46,96,135,55,48][route]
        let lo=heights.min() ?? 0, hi=heights.max() ?? 1
        let base=coastal ? 0:lo
        var rgb=[UInt8](repeating:0,count:w*h*4)
        for y in 0..<h {
            for x in 0..<w {
                let i=y*w+x, value=heights[i]
                let dx=(heights[i+(x+1<w ? 1:0)]-heights[i-(x>0 ? 1:0)])/typical
                let dy=(heights[i+(y+1<h ? w:0)]-heights[i-(y>0 ? w:0)])/typical
                let ink:SIMD3<Double>
                if (coastal && value<=0) || (route==0 && value < -90) {
                    ink=SIMD3(113,185,193)+SIMD3(repeating:max(-18,value*0.006))
                } else {
                    let level=min(1,max(0,(value-base)/max(hi-base,1)))
                    let peak:SIMD3<Double> = desert ? [166,125,94]:[110,141,111]
                    let valley:SIMD3<Double> = desert ? [251,221,162]:[217,223,170]
                    let grade=valley+(peak-valley)*(pow(level,0.75)*0.75)
                    let shade=(dx+dy*0.73)/sqrt(1+dx*dx+dy*dy)
                    let contour=abs(value.truncatingRemainder(dividingBy:200))<6 ? 8.0:0.0
                    ink=grade+SIMD3(repeating:shade*28-contour*0.55)
                }
                rgb[i*4]=UInt8(clamping:Int(ink.x))
                rgb[i*4+1]=UInt8(clamping:Int(ink.y))
                rgb[i*4+2]=UInt8(clamping:Int(ink.z))
                rgb[i*4+3]=255
            }
        }
        guard let provider=CGDataProvider(data:Data(rgb) as CFData),
              let space=CGColorSpace(name:CGColorSpace.sRGB),
              let image=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,space:space,
                        bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                        provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
        cache[route]=image
        return image
    }
}
