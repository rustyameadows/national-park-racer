import AppKit
import SwiftUI
import simd

private let pine = Color(red:0.024,green:0.147,blue:0.14)
private let forest = Color(red:0.052,green:0.234,blue:0.206)
private let cream = Color(red:1,green:0.975,blue:0.873)
private let sun = Color(red:1,green:0.77,blue:0.191)
private let celadon = Color(red:0.53,green:0.91,blue:0.75)
private let clay = Color(red:0.76,green:0.21,blue:0.12)
private func atlasFace(_ size:Double) -> Font { .custom("Lato-Black",fixedSize:size) }
private func measure(_ d:Double)->String {
    d < 1000 ? "\(Int(d.rounded())) m":String(format:"%.1f km",d/1000)
}

struct RegionIndex: View {
    let s:ExploreSession
    let state:Dashboard
    let atlas:ParkAtlas
    private var siteMode:Bool { s.atlasCamp != nil }
    private var list:[Int] { siteMode ? s.atlasSites:Array(atlas.stops.indices) }
    private var selection:Int { s.atlasCamp ?? s.atlasStop }
    private var windowStart: Int {
        let i = list.firstIndex(of:selection) ?? 0
        return max(0,min(i-3,list.count-7))
    }
    private var visibleRows: [Int] { Array(list.dropFirst(windowStart).prefix(7)) }
    private var stop:ParkAtlas.Stop { atlas.stops[s.atlasStop] }
    private var driveCard:ParkAtlas.DriveCard? {
        guard s.cursor == nil, s.atlasCanGuide else { return nil }
        return atlas.driveCard(s.atlasStop)
    }
    private var detail:String {
        if s.cursor != nil { return "Select the point under the crosshair or pin it." }
        if let site = s.currentSite {
            return stop.name+"   ·   "+measure(simd_distance(site.label,site.point))+" from the road"
        }
        if s.atlasTarget != nil { return "Travel to this point or pin it for later." }
        if let driveCard { return driveCard.line }
        let altitude = stop.elevation.map { "   ·   \($0) m elevation" } ?? ""
        if let g = s.highlightedGuide { return g.title+"   ·   "+measure(g.span)+" guided drive"+altitude }
        if !s.atlasSites.isEmpty { return stop.sub+"   ·   \(s.atlasSites.count) sites" }
        return stop.detail(walking:s.walking)+(stop.walk == nil ? altitude:"")
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(siteMode ? stop.name:"\(atlas.stops.count) "+(s.inUtah ? "scenic drives":"stops")).font(.custom("Lato-HeavyItalic",fixedSize:25))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if !atlas.camps.isEmpty { Button { s.browseSites() } label: {
                    let key = state.pad ? "":"L"
                    Label(key+"   "+(siteMode ? "All stops":s.atlasSites.isEmpty ? "517 campsites":"\(s.atlasSites.count) sites"),
                          systemImage:siteMode ? "arrow.uturn.left":"tent.fill")
                        .font(atlasFace(15)).foregroundStyle(celadon).padding(.horizontal,12).padding(.vertical,8)
                        .background(forest,in:Capsule())
                } }
            }
            VStack(spacing:3) {
                ForEach(visibleRows,id:\.self) { i in entry(i) }
                Spacer(minLength:0)
            }.frame(maxHeight:.infinity,alignment:.top)
            .background(pine).background { AtlasWheel(session:s).padding(2) }
            VStack(alignment:.leading,spacing:5) {
                HStack {
                    Text(s.cursor != nil ? "Map point":s.atlasName).font(.custom("Lato-HeavyItalic",fixedSize:23)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    if let driveCard {
                        Text("\(driveCard.elevation) m elevation").font(atlasFace(15)).foregroundStyle(celadon)
                    } else {
                        Text(measure(simd_distance(s.absolute,s.atlasDestination))).font(atlasFace(16)).foregroundStyle(celadon)
                    }
                }
                Text(detail).font(atlasFace(15)).lineLimit(1).minimumScaleFactor(0.72).foregroundStyle(cream.opacity(0.86))
                HStack(spacing:6) {
                    let action = s.cursor != nil ? "Select point":s.findingMe ? "Show":"Go here"
                    button(state.ok+"   "+action,primary:true) { s.goAtlas() }
                    if s.atlasCanGuide {
                        button((state.pad ? state.padKind.north:"G")+"   Guide") { s.goAtlas(guided:true) }
                    } else if !siteMode && s.atlasTarget == nil {
                        button("Zoom in") { s.focusStop(s.atlasStop,zoom:true) }
                    }
                    button((state.pad ? state.padKind.west:"P")+"   Pin") { s.pinAtlas() }
                }.padding(.top,5)
            }.padding(13).background(forest,in:RoundedRectangle(cornerRadius:14))
            HStack {
                if s.previous != nil {
                    Button { if s.undo() { s.dismissMap() } } label: {
                        Label(state.pad ? "Undo travel":"U   Undo travel",systemImage:"arrow.uturn.backward")
                    }
                }
                Spacer()
                Button { s.stepAtlas(-7) } label: {
                    Image(systemName:"chevron.up").frame(width:26,height:22)
                }.accessibilityLabel("Previous seven")
                Text("\(windowStart+1)–\(windowStart+visibleRows.count) / \(list.count)").monospacedDigit()
                Button { s.stepAtlas(7) } label: {
                    Image(systemName:"chevron.down").frame(width:26,height:22)
                }.accessibilityLabel("Next seven")
                Spacer()
                Button { s.mapKey(.r3) } label: { Text((state.pad ? state.buttonLabel(.r3):"Home")+"   Whole park") }
            }.font(atlasFace(15)).foregroundStyle(celadon).padding(.horizontal,4)
        }.frame(width:465,height:495,alignment:.topLeading)
    }
    private func button(_ caption:String,primary:Bool=false,action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(caption).font(atlasFace(15)).lineLimit(1).minimumScaleFactor(0.72)
                .frame(maxWidth:.infinity,minHeight:34).foregroundStyle(primary ? pine:cream)
                .background(primary ? sun:pine,in:Capsule())
        }
    }
    private func entry(_ i:Int)->some View {
        let active = selection==i && s.atlasTarget == nil
        let camp = siteMode && atlas.camps.indices.contains(i) ? atlas.camps[i]:nil
        let destination = camp?.point ?? atlas.stops[i].arrival(walking:s.walking)
        let name = camp?.title ?? atlas.stops[i].name
        let mark = camp?.id ?? "\(i+1)"
        return Button {
            if siteMode { s.focusSite(i) } else { s.focusStop(i,zoom:active) }
        } label: {
            HStack(spacing:9) {
                Text(mark).font(atlasFace(13)).monospacedDigit().frame(width:37,height:23)
                    .foregroundStyle(active ? pine:cream).background(active ? sun:pine,in:Capsule())
                Text(name).font(atlasFace(16)).foregroundStyle(active ? sun:cream).lineLimit(1).minimumScaleFactor(0.76)
                Spacer(minLength:2)
                if let camp {
                    Text(measure(simd_distance(camp.point,camp.label))+" to table").font(atlasFace(13)).foregroundStyle(celadon)
                } else if !atlas.sites(atlas.stops[i].camp ?? "").isEmpty {
                    Image(systemName:"tent.fill").foregroundStyle(celadon)
                } else if atlas.canGuide(i) {
                    Image(systemName:"point.topleft.down.to.point.bottomright.curvepath.fill").foregroundStyle(celadon)
                }
                Text(measure(simd_distance(s.absolute,destination))).font(atlasFace(13)).monospacedDigit()
                    .foregroundStyle(cream.opacity(0.84)).frame(width:68,alignment:.trailing)
            }.padding(.horizontal,9).frame(height:36).background(active ? forest:forest.opacity(0.36),in:RoundedRectangle(cornerRadius:10))
        }.accessibilityLabel(name)
    }
}

struct RegionChart: View {
    typealias Point = ExploreSession.Point
    let s:ExploreSession
    let atlas:ParkAtlas
    let heading:Double
    @State private var tiles = [Int:CGImage]()
    private var visible:CGRect {
        let q = s.atlasPixel(.zero)
        return CGRect(x:q.x,y:q.y,width:551/s.mapScale,height:495/s.mapScale)
    }
    var body:some View {
        let area = visible
        let keys = atlas.visibleTiles(area,scale:s.mapScale)
        let scale = s.mapScale
        let marks = s.atlasMarkers()
        Canvas { ctx,size in
            let page = Path(CGRect(origin:.zero,size:size))
            ctx.clip(to:page)
            ctx.fill(page,with:.color(Color(red:0.66,green:0.6,blue:0.49)))
            var map = ctx
            map.scaleBy(x:scale,y:scale)
            map.translateBy(x:-area.minX,y:-area.minY)
            if let outside=atlas.backdrop {
                map.draw(Image(decorative:outside.image,scale:1),in:outside.frame)
            }
            map.draw(Image(decorative:atlas.relief,scale:1),in:atlas.reliefRect)
            for key in keys {
                guard let tile = tiles[key] else { continue }
                map.draw(Image(decorative:tile,scale:1),in:atlas.tileRect(key))
            }
            var outside = Path(area)
            outside.addPath(Path(atlas.outline))
            map.fill(outside,with:.color(pine.opacity(atlas.reliefStep<128 ? 0.26:0.53)),style:FillStyle(eoFill:true))
            map.stroke(Path(atlas.outline),with:.color(pine.opacity(0.8)),lineWidth:1.8/scale)
            roads(&map,area,scale)
            if let route = s.highlightedGuide { trace(&ctx,route.display,clay,width:3.7) }
            trace(&ctx,s.trailHistory.map(s.ground.toRegion),Color(red:0.02,green:0.5,blue:0.45),width:3.1)
            if let site = s.currentSite {
                trace(&ctx,[site.label,site.point],clay,width:2.6)
                circle(&ctx,pixel(site.point),5,celadon)
            }
            if scale>0.043 {
                var labels=marks.map { CGRect(x:$0.center.x-19,y:$0.center.y-19,width:38,height:38) }
                for peak in atlas.landmarks {
                    let pt=pixel(peak.point)
                    let box=CGRect(x:pt.x-65,y:pt.y-46,width:130,height:54)
                    guard box.minX>0,box.maxX<size.width,box.minY>32,box.maxY<size.height-28,
                          !labels.contains(where:{ $0.intersects(box) }) else { continue }
                    labels.append(box)
                    let symbol = atlas.landmarkTypes[peak.name] ?? .peak
                    let icon = Text(Image(systemName:symbol.symbol)).font(.system(size:15)).foregroundColor(pine)
                    ctx.draw(icon,at:pt)
                    let label=CGRect(x:pt.x-65,y:pt.y-37,width:130,height:22)
                    ctx.fill(Path(roundedRect:label,cornerRadius:8),with:.color(pine.opacity(0.88)))
                    ctx.draw(Text(peak.name).font(atlasFace(12)).foregroundColor(cream),at:CGPoint(x:pt.x,y:label.midY))
                }
            }
            for item in marks where simd_distance_squared(item.center,item.anchor)>1 {
                var line = Path(); line.move(to:cg(item.anchor)); line.addLine(to:cg(item.center))
                ctx.stroke(line,with:.color(pine.opacity(0.8)),lineWidth:1.5)
                circle(&ctx,cg(item.anchor),1.7,cream)
            }
            if let route = s.framedGuide, let a = route.display.first, let b = route.display.last {
                if simd_distance(a,b)*scale>13 {
                    circle(&ctx,pixel(b),5.6,cream)
                    circle(&ctx,pixel(b),3.2,clay)
                }
                circle(&ctx,pixel(a),4.4,sun)
            }
            for item in marks.reversed() { badge(&ctx,item) }
            if let point = s.atlasTarget { circle(&ctx,pixel(point),6,sun) }
            if let pin = s.pin, s.currentSite.map({ simd_distance(s.ground.toRegion(pin),$0.label)>0.5 }) ?? true {
                let p = pixel(s.ground.toRegion(pin))
                let icon = Text(Image(systemName:"mappin.circle.fill")).font(.system(size:23,weight:.black)).foregroundColor(clay)
                circle(&ctx,p,10.5,cream)
                ctx.draw(icon,at:p)
            }
            player(&ctx)
            if s.mapLevel < 1.4 {
                let plate = Path(roundedRect:CGRect(x:77,y:13,width:398,height:27),cornerRadius:14)
                ctx.fill(plate,with:.color(pine.opacity(0.86)))
                let title=DesertDistrict.find(atlas.code)?.locationTitle ?? "Joshua Tree   /   National Park"
                ctx.draw(Text(title.uppercased()).tracking(1.45)
                    .font(atlasFace(12)).foregroundColor(cream),at:CGPoint(x:276,y:26))
            }
            if let cursor = s.cursor {
                let ring = Path(ellipseIn:CGRect(x:cursor.x-9,y:cursor.y-9,width:18,height:18))
                ctx.stroke(ring,with:.color(pine),lineWidth:5); ctx.stroke(ring,with:.color(.white),lineWidth:2)
                circle(&ctx,cg(cursor),2,pine)
            }
        }.task(id:keys) {
            let resident = tiles.filter { keys.contains($0.key) }
            var next = resident
            for key in keys where resident[key] == nil {
                guard !Task.isCancelled else { return }
                let source = atlas
                let image = await Task.detached(priority:.utility) { source.tile(key) }.value
                if let image { next[key] = image }
            }
            if !Task.isCancelled { tiles = next }
        }
    }
    private func cg(_ p:Point)->CGPoint { CGPoint(x:p.x,y:p.y) }
    private func pixel(_ q:Point)->CGPoint { cg(s.atlasProject(q)) }
    private func roads(_ map:inout GraphicsContext,_ area:CGRect,_ scale:Double) {
        let lines = atlas.lines.filter { $0.kind>0 && $0.bounds.intersects(area) }
        for shadow in [true,false] {
            for line in lines {
                if (line.kind==1 && scale<0.039) || (line.kind==4 && scale<0.009) { continue }
                let path = Path(scale<0.06 ? line.thumbnail:line.ink)
                if line.kind==1 {
                    if shadow { continue }
                    map.stroke(path,with:.color(clay.opacity(0.88)),style:StrokeStyle(lineWidth:max(1.25/scale,0.85),
                               lineCap:.round,dash:[3.5/scale,3.1/scale]))
                } else {
                    let width = line.kind==6 ? max(2.0,scale*6.5):line.kind==5 ? max(1.4,scale*4.8):max(1.1,scale*3.8)
                    let color = shadow ? pine.opacity(0.78):line.kind==4 ? Color(red:0.92,green:0.7,blue:0.43):cream
                    map.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:(width+(shadow ? 1.8:0))/scale,
                               lineCap:.round,lineJoin:.round))
                }
            }
        }
    }
    private func trace(_ ctx:inout GraphicsContext,_ points:[Point],_ color:Color,width:Double) {
        guard let first = points.first else { return }
        var path = Path(); path.move(to:pixel(first))
        for p in points.dropFirst() { path.addLine(to:pixel(p)) }
        ctx.stroke(path,with:.color(cream.opacity(0.89)),style:StrokeStyle(lineWidth:width+2,lineJoin:.round))
        ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineJoin:.round))
    }
    private func circle(_ ctx:inout GraphicsContext,_ p:CGPoint,_ r:Double,_ color:Color) {
        let path = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r))
        ctx.fill(path,with:.color(color)); ctx.stroke(path,with:.color(pine),lineWidth:1.5)
    }
    private func badge(_ ctx:inout GraphicsContext,_ m:ExploreSession.Annotation) {
        let active = m.camp.map { $0==s.atlasCamp } ?? (s.atlasCamp == nil && s.atlasTarget == nil && m.index==s.atlasStop)
        let center = cg(m.center)
        let box = CGRect(x:center.x-m.half.x,y:center.y-m.half.y,width:2*m.half.x,height:2*m.half.y)
        let badge = Path(roundedRect:box,cornerRadius:m.camp == nil ? 10:5)
        let tint = active ? sun:m.camp == nil ? pine:cream
        ctx.fill(badge,with:.color(tint))
        ctx.stroke(badge,with:.color(active ? clay:m.camp == nil ? cream:pine),lineWidth:active ? 2.5:1.2)
        ctx.draw(Text(m.label).font(atlasFace(12)).foregroundColor(active || m.camp != nil ? pine:cream),at:center)
    }
    private func player(_ ctx:inout GraphicsContext) {
        var draw = ctx
        let pin = pixel(s.absolute)
        draw.translateBy(x:pin.x,y:pin.y)
        draw.rotate(by:.radians(heading))
        var arrow = Path()
        arrow.move(to:CGPoint(x:0,y:-11)); arrow.addLine(to:CGPoint(x:8,y:9))
        arrow.addLine(to:CGPoint(x:0,y:5)); arrow.addLine(to:CGPoint(x:-8,y:9)); arrow.closeSubpath()
        draw.stroke(arrow,with:.color(.white),style:StrokeStyle(lineWidth:4,lineJoin:.round))
        draw.fill(arrow,with:.color(.blue))
    }
}

/// The atlas index has the same seven-row window under AppKit, VoiceOver,
/// controller navigation and off-screen captures. Consume only wheel events.
/// Buttons beneath this view retain normal hit testing and accessibility.
private struct AtlasWheel: NSViewRepresentable {
    let session: ExploreSession
    func makeNSView(context:Context)->Wheel { Wheel() }
    func updateNSView(_ view:Wheel,context:Context) { view.session = session }
    final class Wheel: NSView {
        weak var session:ExploreSession?
        private var delta = 0.0
        override func hitTest(_ point:NSPoint) -> NSView? {
            guard NSApp.currentEvent?.type == .scrollWheel else { return nil }
            return super.hitTest(point)
        }
        override func scrollWheel(with event:NSEvent) {
            guard event.momentumPhase.isEmpty, let session else { return }
            if event.phase == .began { delta = 0 }
            delta += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1:36)
            let rows = max(-6,min(6,Int(delta/32)))
            if rows != 0 { session.stepAtlas(-rows); delta = delta.truncatingRemainder(dividingBy:32) }
        }
    }
}
