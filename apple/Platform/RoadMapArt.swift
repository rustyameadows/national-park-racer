import SwiftUI
import CryptoKit

private typealias L = RoadLocation
private typealias P = CGPoint
private typealias Ink = GraphicsContext
private let lake = Color(red:0.49,green:0.75,blue:0.76)
private let deep = Color(red:0.075,green:0.29,blue:0.28)
private let cream = Color(red:1,green:0.966,blue:0.829)
private let terra = Color(red:0.82,green:0.27,blue:0.13)
private let bark = Color(red:0.37,green:0.31,blue:0.21)
private let sage = Color(red:0.33,green:0.53,blue:0.39)
private let plum = Color(red:0.36,green:0.32,blue:0.39)
private let gold = Color(red:1,green:0.79,blue:0.22)
private let sandstone = Color(red:0.92,green:0.64,blue:0.35)
private let sea = Color(red:0.64,green:0.82,blue:0.81)

private func polygon(_ c:inout Ink,_ color:Color,_ points:[P]) {
    var p = Path(); p.addLines(points); p.closeSubpath()
    c.fill(p,with:.color(color))
}
private func line(_ c:inout Ink,_ color:Color,_ width:Double,_ points:[P]) {
    var p = Path(); p.addLines(points)
    c.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
}
private func dot(_ c:inout Ink,_ color:Color,_ center:P,_ r:Double) {
    c.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)),with:.color(color))
}
private func text(_ c:inout Ink,_ value:String,_ at:P,_ color:Color,_ size:Double,italic:Bool=false) {
    let label=Text(value).font(.custom(italic ? "Lato-HeavyItalic":"Lato-Black",fixedSize:size)).foregroundColor(color)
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
    private var projection:RoadProjection { RoadProjection(trips.route) }
    private static let sheet = CGRect(origin:.zero,size:RoadProjection.size)
    private static let terrain = Bundle.main.url(forResource:"RoadRelief",withExtension:"bin")
        .flatMap { RoadElevation(url:$0) }
    private static func relief(_ code:Int)->Color {
        switch code {
        case 2,41,53,50,23,33,54: return Color(red:0.62,green:0.76,blue:0.57)
        case 4,49,32,35: return Color(red:0.95,green:0.77,blue:0.51)
        case 6,8,48,31,40,46: return Color(red:0.93,green:0.83,blue:0.60)
        case 15,13,51,26,39,42,47,27,16,37: return Color(red:0.76,green:0.82,blue:0.61)
        default: return Color(red:0.89,green:0.86,blue:0.65)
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
            placed.append(RoadMarker(index:i,anchor:at,center:center,label:"",box:.zero))
        }
        guard let route else { return placed }
        var labeled=[RoadMarker]()
        for marker in placed {
            let site=pins[marker.index].placeStudy
            let label=site?.title ?? RoadRegion.all[route].names[marker.index]
            let width=max(Double(label.count)*7.65+25,Double(site?.area.count ?? 0)*6.5+20)
            let height=site == nil ? 28.0 : 46.0, p=marker.center
            if let site, site.canyonCountry {
                // The drive doubles back to the southwest at Moki.
                // Alternate captions so both gravel roads stay visible.
                let west=site == .moki || site == .goosenecks
                let x=west ? p.x-width-30 : p.x+30
                let box=CGRect(x:x,y:p.y-height/2,width:width,height:height)
                labeled.append(RoadMarker(index:marker.index,anchor:marker.anchor,center:p,label:label,box:box))
                continue
            }
            // Three shields on the same bench. Hang the park names off
            // either side of the ridge, leaving the chain of turns visible.
            if let site, site.staircase {
                let x:Double, y:Double
                switch site {
                case .hogback: x=p.x-width-33; y=p.y-26
                case .longCanyon: x=min(744-width,p.x-width/3); y=p.y-66
                default: x=p.x-width/2; y=p.y+51
                }
                let box=CGRect(x:x,y:y-height/2,width:width,height:height)
                labeled.append(RoadMarker(index:marker.index,anchor:marker.anchor,center:p,label:label,box:box))
                continue
            }
            // The wider park captions sit inland until the last turn,
            // where the compass is on the right.
            let direction = (p.x > 377 ? 1.0 : -1.0) * (site == nil ? 1.0 : -1.0)
            // The last leg runs diagonally through the lower corners
            // of a centred caption. Give the route a wider margin there.
            let gap = site == .pointSur || site == .carrillo ? 38.0 : 22.0
            var best=CGRect.zero
            outer: for side in [direction,-direction] {
                for dy in [0.0,-32,32,-59,59] {
                    let x = p.x+side*(width/2+gap)
                    let box = CGRect(x:max(10,min(744-width,x-width/2)),y:p.y-height/2+dy,width:width,height:height)
                    if !sheet.insetBy(dx:6,dy:6).contains(box) { continue }
                    if placed.contains(where:{ box.insetBy(dx:-18,dy:-18).contains($0.center) }) { continue }
                    if labeled.contains(where:{ box.insetBy(dx:-5,dy:-4).intersects($0.box) }) { continue }
                    best=box; break outer
                }
            }
            labeled.append(RoadMarker(index:marker.index,anchor:marker.anchor,center:p,label:label,box:best))
        }
        return labeled
    }
    var body: some View {
        let pins=trips.pins, route=trips.route, active=trips.index
        let marks=Self.markers(pins,route:route)
        let project=projection, page=trips.section
        ZStack(alignment:.topLeading) {
            Canvas { c,_ in
                Self.base(&c,project)
                if let route {
                    Self.itinerary(&c,route,project)
                } else {
                    Self.countryside(&c,project)
                }
                for m in marks where m.anchor != m.center {
                    line(&c,cream,4,[m.anchor,m.center]); line(&c,deep,1.5,[m.anchor,m.center]); dot(&c,deep,m.anchor,3.5)
                }
                for m in marks {
                    if !m.box.isEmpty {
                        c.fill(Path(roundedRect:m.box,cornerRadius:7),with:.color(m.index==active ? deep:cream.opacity(0.98)))
                        let ink=m.index==active ? cream:deep
                        if let site=pins[m.index].placeStudy {
                            text(&c,site.area,P(x:m.box.midX,y:m.box.midY-9),ink,12)
                            text(&c,m.label,P(x:m.box.midX,y:m.box.midY+8),ink,15)
                        } else {
                            text(&c,m.label,P(x:m.box.midX,y:m.box.midY),ink,14)
                        }
                    }
                }
                if route == nil {
                    let title=page == .trips ? "REGIONAL TRIPS":page == .explore ? "EXPLORE AREAS":"RACE COURSES"
                    text(&c,title,P(x:378,y:468),deep,12)
                }
            }
            ForEach(marks,id:\.index) { marker in
                let i=marker.index
                Button { trips.select(i) } label: {
                    RoadShield(number:i+1,selected:i==active,available:page == .explore && route == nil ? pins[i].explore != nil:pins[i].playable,
                               route:route != nil || page == .explore)
                        .frame(width:42,height:44).contentShape(Rectangle())
                }.position(marker.center).help(pins[i].placeStudy?.area ?? pins[i].name)
                    .accessibilityLabel(pins[i].placeStudy.map { $0.area+", "+$0.title } ?? pins[i].name)
                if !marker.box.isEmpty {
                    Color.clear.contentShape(Rectangle()).frame(width:marker.box.width,height:marker.box.height)
                        .onTapGesture { trips.select(i) }.position(x:marker.box.midX,y:marker.box.midY)
                }
            }
        }.frame(width:754,height:486).clipShape(RoundedRectangle(cornerRadius:18))
            .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(cream.opacity(0.72),lineWidth:2))
    }
    private static func base(_ c:inout Ink,_ f:RoadProjection) {
        let rect=Self.sheet
        c.fill(Path(rect),with:.linearGradient(Gradient(colors:[sea,lake]),startPoint:.zero,endPoint:P(x:400,y:486)))
        for j in 0...15 {
            for k in 0...11 where (j+k)%3 == 0 {
                let x=Double(k*72+j%2*29), y=Double(j*32)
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
            c.fill(path,with:.color(relief(state)),style:FillStyle(eoFill:true))
            c.stroke(path,with:.color(bark.opacity(0.58)),style:StrokeStyle(lineWidth:0.9,lineJoin:.round))
        }
        if let route=f.route, let grid=terrain?.image(route) {
            var shaded=c
            shaded.opacity = 0.62
            shaded.draw(Image(decorative:grid,scale:1),in:rect)
        }
        for k in 0...11 {
            let x=Double(k)*68
            line(&c,deep.opacity(0.08),0.7,[P(x:x,y:0),P(x:x,y:486)])
            line(&c,deep.opacity(0.08),0.7,[P(x:0,y:x),P(x:754,y:x)])
        }
        if f.route == nil {
            for x in [251.0,502] {
                line(&c,deep.opacity(0.055),4,[P(x:x-1,y:0),P(x:x-1,y:486)])
                line(&c,cream.opacity(0.22),1.5,[P(x:x+1,y:0),P(x:x+1,y:486)])
            }
        }
        compass(&c,P(x:706,y:409))
    }
    private static func compass(_ c:inout Ink,_ p:P) {
        var dial=c
        dial.translateBy(x:p.x,y:p.y)
        dot(&dial,cream.opacity(0.48),.zero,27)
        dial.stroke(Path(ellipseIn:CGRect(x:-22,y:-22,width:44,height:44)),with:.color(deep),lineWidth:1)
        for _ in 0..<4 {
            polygon(&dial,deep,[P(x:0,y:-28),P(x:0,y:0),P(x:-5,y:0)])
            polygon(&dial,cream,[P(x:0,y:-28),P(x:0,y:0),P(x:5,y:0)])
            dial.rotate(by:.degrees(90))
        }
        dot(&dial,terra,.zero,3)
        text(&dial,"N",P(x:0,y:-35),deep,12)
    }
    private static func countryside(_ c:inout Ink,_ f:RoadProjection) {
        let cordillera = [(-120.0,47.2),(-121.4,45.4),(-121.8,43.6),(-120,39.9),(-119.0,37.5),
                          (-114,47.0),(-112,45.8),(-110,44.4),(-109,42.6),(-106.2,40.4),(-106,38.6),(-105.7,36.87),
                          (-78.5,39.3),(-80,37.86),(-82.3,36.5),(-83.45,35.58),(-69.5,45.6)]
        for (i,loc) in cordillera.enumerated() {
            mountain(&c,f(L(loc.0,loc.1)),Double([15,12,17,13][i%4]),i<12)
        }
        for loc in [(-117.9,46),(-115.6,47.25),(-92.8,47.1),(-91,46.9),(-89.6,45.5),(-84.5,44),(-76,42.7),(-72,43.8),
                    (-71.2,44.6),(-74.6,41.7),(-86.65,34),(-83.5,32.9),(-81.3,33.9),(-88,32),(-94,34.3),(-93,35.7)] {
            let p=f(L(loc.0,loc.1)); pine(&c,p,12); pine(&c,P(x:p.x+7,y:p.y+2),8)
        }
        for loc in [(-109.1,36.9),(-111,34.2),(-106.8,34.1),(-103.9,32.6),(-115.9,39.9)] {
            butte(&c,f(L(loc.0,loc.1)),16)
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
        text(&c,"Atlantic",P(x:689,y:266),deep.opacity(0.7),17,italic:true)
        text(&c,"Ocean",P(x:688,y:284),deep.opacity(0.7),17,italic:true)
        text(&c,"Gulf of Mexico",P(x:467,y:406),deep.opacity(0.72),15,italic:true)
        for p in [P(x:650,y:322),P(x:432,y:437)] { boat(&c,p,16) }
        for p in [P(x:72,y:380),P(x:87,y:371),P(x:102,y:385)] { mountain(&c,p,13,true) }
    }
    private static func itinerary(_ c:inout Ink,_ route:Int,_ f:RoadProjection) {
        let region=RoadRegion.all[route], points=region.stops.map { f($0) }
        // Printed schematic. A dashed line records stop order only.
        let features:[[(Double,Double,String)]] = [
            [(-118.55,35.73,"Sierra Nevada"),(-114.98,36.13,"Las Vegas"),(-114.93,34.93,"Mojave Desert"),(-116.92,33.76,"Palm Springs")],
            [(-122.42,37.77,"San Francisco"),(-117.19,34.06,"Los Angeles"),(-119.45,37.92,"Sierra Nevada"),(-127.3,36.9,"Pacific Ocean")],
            [(-109.57,37.622,"Blanding"),(-109.55,37.36,"Comb Ridge"),(-110.2,37.46,"Cedar Mesa"),(-110.2,37.08,"San Juan River")],
            [(-112.01,38.06,"Dixie National Forest"),(-111.6,37.77,"Escalante"),(-111.22,37.53,"Escalante Canyons"),(-110.90,38.10,"Capitol Reef")],
            [(-123.36,48.43,"Victoria"),(-122.33,47.6,"Seattle"),(-124.31,48.34,"Strait of Juan de Fuca"),(-120.91,48.06,"Cascades")],
            [(-80.05,38.1,"West Virginia"),(-79.32,36.48,"Piedmont"),(-82.55,35.60,"Asheville"),(-84.35,36.55,"Tennessee")],
            [(-155.62,19.82,"Mauna Kea"),(-155.60,19.48,"Mauna Loa"),(-154.66,19.53,"Pacific Ocean")],
            [(-119.8,36.74,"Fresno"),(-118.93,37.64,"Mammoth Lakes"),(-118.37,37.34,"Bishop"),(-120.16,37.94,"Sierra Nevada")],
            [(-112.44,35.25,"Williams"),(-111.65,35.20,"Flagstaff"),(-112.5,36.13,"Grand Canyon"),(-110.72,35.76,"Painted Desert")],
            [(-103.53,29.32,"Terlingua"),(-103.53,29.07,"México"),(-103.11,29.40,"Big Bend"),(-103.03,29.12,"Rio Grande")]
        ]
        for (lon,lat,name) in features[route] {
            let p=f(L(lon,lat))
            guard sheet.insetBy(dx:61,dy:45).contains(p), !points.contains(where:{hypot($0.x-p.x,$0.y-p.y)<63}) else { continue }
            // The itinerary runs right through the city. Keep its dot in
            // place and set its name over the water, clear of the dashes.
            if region.id=="grand-staircase", name=="Escalante" {
                dot(&c,deep,p,3)
                text(&c,name,P(x:p.x,y:p.y+20),deep.opacity(0.82),14,italic:true)
            } else if region.id=="canyon-country", name=="Blanding" || name=="Comb Ridge" {
                // Leave the two Utah captions below these place names on both map layers.
                text(&c,name,P(x:p.x,y:p.y-(name=="Blanding" ? 19 : 12)),deep.opacity(0.82),14,italic:true)
            } else if region.id=="california-dreamin", name=="San Francisco" {
                dot(&c,deep,p,3)
                text(&c,name,P(x:p.x-69,y:p.y),deep.opacity(0.82),14,italic:true)
            } else {
                text(&c,name,p,deep.opacity(0.82),14,italic:true)
            }
        }
        let stamps:[[(Double,Double)]] = [
            [(0.12,0.3),(0.86,0.65),(0.28,0.79)],[(0.2,0.45),(0.875,0.295),(0.86,0.51)],
            [(0.19,0.31),(0.80,0.38),(0.30,0.59)],[(0.08,0.48),(0.87,0.70),(0.44,0.83)],
            [(0.19,0.42),(0.85,0.59),(0.36,0.88)],[(0.72,0.77),(0.22,0.32),(0.84,0.52)],
            [(0.78,0.37),(0.19,0.37),(0.75,0.75)],[(0.73,0.66),(0.23,0.37),(0.2,0.67)],
            [(0.15,0.4),(0.78,0.37),(0.74,0.77)],[(0.18,0.30),(0.73,0.2),(0.40,0.40)]
        ]
        for (i,stamp) in stamps[route].enumerated() {
            let at=P(x:stamp.0*754,y:stamp.1*486)
            if points.contains(where:{ hypot($0.x-at.x,$0.y-at.y)<72 }) { continue }
            if [0,2,3,8,9].contains(route) {
                if i==0 { butte(&c,at,31); butte(&c,P(x:at.x+24,y:at.y),18) }
                else { mountain(&c,at,16,false) }
            } else if (route==1 && i==0) || (route==6 && i != 1) { boat(&c,at,19) }
            else if route==7 || route==4 { mountain(&c,at,24,true) }
            else { pine(&c,at,24); pine(&c,P(x:at.x+11,y:at.y+4),17) }
        }
        if route==9 {
            text(&c,"M É X I C O",P(x:384,y:435),bark.opacity(0.68),15)
            text(&c,"T E X A S",P(x:379,y:65),bark.opacity(0.68),15)
        }
        var path=Path(); path.move(to:points[0])
        for p in points.dropFirst() { path.addLine(to:p) }
        c.stroke(path,with:.color(cream),style:StrokeStyle(lineWidth:8,lineCap:.round,lineJoin:.round))
        c.stroke(path,with:.color(terra),style:StrokeStyle(lineWidth:4.1,lineCap:.round,lineJoin:.round,dash:[9,7]))
        for p in points { dot(&c,terra,p,4) }
        text(&c,"ITINERARY   ·   NOT TO SCALE",P(x:377,y:466),deep.opacity(0.76),11)
    }
}

private struct RoadShield: View {
    let number:Int,selected:Bool,available:Bool,route:Bool
    var body:some View {
        Canvas { c,_ in
            var path=Path()
            path.move(to:P(x:7,y:9))
            path.addQuadCurve(to:P(x:35,y:9),control:P(x:21,y:2))
            path.addLine(to:P(x:35,y:23))
            path.addQuadCurve(to:P(x:21,y:37),control:P(x:34,y:33))
            path.addQuadCurve(to:P(x:7,y:23),control:P(x:8,y:33))
            path.closeSubpath()
            var shadow=c; shadow.translateBy(x:0,y:2)
            shadow.stroke(path,with:.color(deep.opacity(0.4)),lineWidth:5)
            c.fill(path,with:.color(selected ? gold:route && !available ? plum:deep))
            c.stroke(path,with:.color(selected ? terra:cream),lineWidth:selected ? 3.3:2.1)
            text(&c,String(number),P(x:21,y:20),selected ? deep:cream,15)
        }
    }
}

private func pine(_ c:inout Ink,_ p:P,_ height:Double) {
    var d=c
    d.translateBy(x:p.x,y:p.y)
    d.scaleBy(x:height/20,y:height/20)
    line(&d,bark,2,[P(x:0,y:0),P(x:0,y:-7)])
    polygon(&d,deep,[P(x:0,y:-20),P(x:5,y:-11),P(x:3,y:-11),P(x:7,y:-4),
                     P(x:-7,y:-4),P(x:-3,y:-11),P(x:-5,y:-11)])
    polygon(&d,sage,[P(x:0,y:-20),P(x:0,y:-4),P(x:-7,y:-4),P(x:-3,y:-11),P(x:-5,y:-11)])
}
private func mountain(_ c:inout Ink,_ p:P,_ r:Double,_ snow:Bool) {
    var d=c; d.translateBy(x:p.x,y:p.y); d.scaleBy(x:r/20,y:r/20)
    polygon(&d,sage,[P(x:-18,y:0),P(x:-4,y:-16),P(x:11,y:0)])
    polygon(&d,deep,[P(x:-9,y:0),P(x:4,y:-23),P(x:21,y:0)])
    polygon(&d,snow ? Color(red:0.39,green:0.57,blue:0.63):sage,
            [P(x:-9,y:0),P(x:4,y:-23),P(x:2,y:-7),P(x:6,y:0)])
    if snow {
        polygon(&d,cream,[P(x:-2,y:-12),P(x:4,y:-23),P(x:12,y:-12),P(x:6,y:-15),P(x:3,y:-11),P(x:1,y:-14)])
    }
}
private func butte(_ c:inout Ink,_ p:P,_ r:Double) {
    var d=c; d.translateBy(x:p.x,y:p.y); d.scaleBy(x:r/25,y:r/25)
    polygon(&d,sandstone,[P(x:-18,y:0),P(x:-12,y:-5),P(x:-10,y:-15),P(x:-7,y:-15),P(x:-6,y:-20),
                          P(x:5,y:-20),P(x:7,y:-14),P(x:12,y:-12),P(x:13,y:-5),P(x:18,y:0)])
    polygon(&d,terra,[P(x:-2,y:-20),P(x:5,y:-20),P(x:7,y:-14),P(x:12,y:-12),P(x:13,y:-5),P(x:18,y:0),
                      P(x:1,y:0),P(x:-4,y:-5),P(x:-1,y:-8)])
    line(&d,bark.opacity(0.5),1.4,[P(x:-19,y:0),P(x:20,y:0)])
}
private func cactus(_ c:inout Ink,_ p:P,_ r:Double) {
    var d=c; d.translateBy(x:p.x,y:p.y); d.scaleBy(x:r/20,y:r/20)
    line(&d,deep,3,[P(x:0,y:0),P(x:0,y:-20)])
    line(&d,deep,2.8,[P(x:0,y:-9),P(x:5,y:-12),P(x:6,y:-17)])
    line(&d,deep,2.6,[P(x:0,y:-7),P(x:-6,y:-10),P(x:-6,y:-14)])
}
private func boat(_ c:inout Ink,_ p:P,_ r:Double) {
    var d=c; d.translateBy(x:p.x,y:p.y); d.scaleBy(x:r/20,y:r/20)
    polygon(&d,deep,[P(x:-12,y:-3),P(x:12,y:-3),P(x:7,y:2),P(x:-8,y:2)])
    polygon(&d,cream,[P(x:-10,y:-5),P(x:0,y:-21),P(x:0,y:-5)])
    polygon(&d,terra,[P(x:2,y:-17),P(x:9,y:-5),P(x:2,y:-5)])
    line(&d,cream,1.5,[P(x:-15,y:3.2),P(x:9,y:3.2)])
}

/// Small screen-printed landscapes. The same motifs appear on the folded map.
struct RoadPrint:View {
    let region:Int
    var body: some View {
        Canvas { c,size in
            c.scaleBy(x:size.width/228,y:size.height/120)
            let desert=[0,2,3,8,9].contains(region)
            let coast=[1,4,6].contains(region)
            let sky = desert ? Color(red:0.97,green:0.54,blue:0.32):Color(red:0.29,green:0.61,blue:0.73)
            c.fill(Path(CGRect(x:0,y:0,width:228,height:120)),with:.linearGradient(
                Gradient(colors:[sky,desert ? gold:cream]),startPoint:.zero,endPoint:P(x:90,y:90)))
            dot(&c,cream,P(x:154,y:40),22)
            for j in 0...4 {
                let start = 23+Double(j%3*12), y=Double(19+j*4)
                line(&c,cream.opacity(0.54),1.7,[P(x:start,y:y),P(x:start+Double(j*9+29),y:y)])
            }
            for j in 0..<3 {
                let x=175+Double(j*11), y=15+Double(j%2*6)
                line(&c,deep.opacity(0.72),1.15,[P(x:x-4,y:y),P(x:x,y:y+2.5),P(x:x+4,y:y-1)])
            }
            for j in 0...2 {
                var path=[P(x:0,y:121)]
                for i in 0...18 {
                    let a=Double(i), y=Double(66+j*15)+cos(a*0.4+Double(j)*3)*9+sin(a*0.89+Double(j))*3.5
                    path.append(P(x:a*13,y:y))
                }
                path.append(P(x:234,y:121))
                let paints = desert ? [plum.opacity(0.67),terra,sandstone]:[deep.opacity(0.43),sage,deep]
                polygon(&c,paints[j],path)
            }
            if desert {
                butte(&c,P(x:83,y:84),65); butte(&c,P(x:142,y:82),33)
                if region==0 {
                    line(&c,deep,6,[P(x:34,y:111),P(x:36,y:80),P(x:32,y:65),P(x:35,y:48)])
                    line(&c,deep,5,[P(x:35,y:81),P(x:20,y:71),P(x:17,y:60)])
                    line(&c,deep,4,[P(x:31,y:67),P(x:48,y:63),P(x:53,y:52)])
                    for p in [P(x:17,y:58),P(x:35,y:46),P(x:54,y:52)] {
                        for k in 0..<9 {
                            let a=Double(k)*0.7
                            line(&c,deep,2.3,[p,P(x:p.x+cos(a)*9,y:p.y+sin(a)*9)])
                        }
                    }
                } else { cactus(&c,P(x:29,y:108),53); cactus(&c,P(x:47,y:107),30) }
            } else if coast {
                polygon(&c,lake,[P(x:48,y:77),P(x:228,y:68),P(x:228,y:120),P(x:17,y:120)])
                for j in 0...6 {
                    let x=Double(75+(j*59)%120), y=Double(79+(j*11)%32)
                    line(&c,cream.opacity(0.64),1.8,[P(x:x,y:y),P(x:x+15,y:y)])
                }
                boat(&c,P(x:165,y:94),27)
                if region==6 {
                    polygon(&c,plum,[P(x:0,y:87),P(x:58,y:42),P(x:78,y:42),P(x:135,y:79)])
                    line(&c,terra,4,[P(x:64,y:44),P(x:73,y:51),P(x:70,y:54),P(x:97,y:72)])
                } else { pine(&c,P(x:37,y:112),89); pine(&c,P(x:65,y:104),65) }
            } else {
                mountain(&c,P(x:91,y:85),58,true); mountain(&c,P(x:137,y:83),39,true)
                pine(&c,P(x:30,y:106),82); pine(&c,P(x:59,y:115),58); pine(&c,P(x:202,y:107),72)
            }
            if !coast {
                var road=Path()
                road.move(to:P(x:92,y:121))
                road.addCurve(to:P(x:154,y:86),control1:P(x:112,y:92),control2:P(x:188,y:106))
                road.addCurve(to:P(x:128,y:121),control1:P(x:218,y:106),control2:P(x:144,y:95))
                road.closeSubpath()
                c.fill(road,with:.color(cream))
            }
            for i in 0..<1450 {
                let a=Double(i)
                let x=(sin(a*3.61)*19111).truncatingRemainder(dividingBy:228)
                let y=(cos(a*1.389)*11173).truncatingRemainder(dividingBy:120)
                dot(&c,i%2==0 ? cream.opacity(0.22):bark.opacity(0.16),P(x:abs(x),y:abs(y)),0.48)
            }
        }
    }
}

/// The outline, terrain measurements and destination points stay separate.
/// In particular, shaded ridges or valleys never change a waypoint or imply
/// that the dotted itinerary is a surveyed road. See Tools/roadmap/README.md.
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
                    ink=grade+SIMD3(repeating:shade*51-contour)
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
