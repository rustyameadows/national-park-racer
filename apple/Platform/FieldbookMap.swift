import SwiftUI
import simd

/// North-up projection in regional metres. The selected photo stays fixed
/// under zoom. Tapping a stack of nearby pins cycles through those frames.
struct FieldbookMap: View {
    let book: Fieldbook
    let chart: CGImage?
    let compact: Bool
    private let ink = Color(red:0.02,green:0.15,blue:0.14)
    private let mint = Color(red:0.42,green:0.99,blue:0.84)
    private let gold = Color(red:1,green:0.77,blue:0.19)

    var body: some View {
        GeometryReader { geo in
            let atlas = book.session.atlas
            let b = book.session.ground.localBounds
            let start = book.session.ground.toRegion([b.x,b.y])
            let chartRect = CGRect(x:start.x,y:start.y,width:b.z,height:b.w)
            let extent = atlas?.extent ?? chartRect
            let w = Double(geo.size.width), h = Double(geo.size.height)
            let scale = 0.91 * min(w/Double(extent.width),h/Double(extent.height)) * book.zoom
            let focus = book.zoom == 1 ? SIMD2(Double(extent.midX),Double(extent.midY)) : (book.selected?.stamp.point ?? book.live.point)
            let origin = focus - SIMD2(w,h)/(2*scale)
            let pixel: (SIMD2<Double>)->CGPoint = { p in
                let d = (p-origin)*scale
                return CGPoint(x:d.x,y:d.y)
            }
            Canvas { context,size in
                var world = context
                world.scaleBy(x:scale,y:scale)
                world.translateBy(x:-origin.x,y:-origin.y)
                if let atlas {
                    if let outside=atlas.backdrop {
                        world.draw(Image(decorative:outside.image,scale:1),in:outside.frame)
                    }
                    world.draw(Image(decorative:atlas.relief,scale:1),in:atlas.reliefRect)
                    let visible = CGRect(x:origin.x,y:origin.y,width:w/scale,height:h/scale)
                    var border = Path(visible)
                    border.addPath(Path(atlas.outline))
                    world.fill(border,with:.color(ink.opacity(0.66)),style:FillStyle(eoFill:true))
                    for line in atlas.lines where line.bounds.intersects(visible) && (DesertDistrict.find(atlas.code) != nil || line.kind<=2 || book.zoom>3) {
                        world.stroke(Path(book.zoom>3 ? line.ink:line.thumbnail),
                                     with:.color(line.kind == 0 ? ink.opacity(0.7):.white.opacity(0.76)),
                                     lineWidth:(line.kind==0 ? 1.6:0.85)/scale)
                    }
                } else if let chart {
                    world.draw(Image(decorative:chart,scale:1),in:chartRect)
                }
                func dot(_ p:CGPoint, _ radius:Double, _ color:Color) {
                    context.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
                }
                for photo in book.photos where photo.id != book.selected?.id {
                    let q = pixel(photo.stamp.point)
                    dot(q,compact ? 4:7,ink)
                    dot(q,compact ? 2.5:4.5,photo.stamp.favorite ? gold:.white)
                }
                let own = pixel(book.live.point)
                let active = book.selected.map { pixel($0.stamp.point) }
                if let active {
                    var route = Path()
                    route.move(to:own); route.addLine(to:active)
                    context.stroke(route,with:.color(ink),style:StrokeStyle(lineWidth:1.6,dash:[4,4]))
                    dot(active,compact ? 8:14,ink)
                    dot(active,compact ? 6:11,gold)
                    if !compact {
                        context.draw(Text(Image(systemName:"camera.fill")).font(.system(size:13)).foregroundColor(ink),at:active)
                    }
                }
                let r = compact ? 6.0:10.0
                let angle = Double(book.live.bearing)*Double.pi/180
                let front = SIMD2(sin(angle),-cos(angle))*r, side = SIMD2(-front.y,front.x)*0.75
                let here = SIMD2(Double(own.x),Double(own.y))
                var arrow = Path()
                for (i,q) in [here+front*1.76,here-front+side,here-front*0.5,here-front-side].enumerated() {
                    let t = CGPoint(x:q.x,y:q.y)
                    if i == 0 { arrow.move(to:t) } else { arrow.addLine(to:t) }
                }
                arrow.closeSubpath()
                context.stroke(arrow,with:.color(ink),style:StrokeStyle(lineWidth:4,lineJoin:.round))
                context.fill(arrow,with:.color(mint))
            }
            .background(ink).clipped().contentShape(Rectangle())
            .onTapGesture { at in
                if compact { book.show(.map); return }
                let close = book.photos.indices.filter {
                    let p = pixel(book.photos[$0].stamp.point)
                    return hypot(p.x-at.x,p.y-at.y) <= 17
                }
                if let i = close.first(where:{ $0>book.index }) ?? close.first { book.select(i) }
            }
            .overlay(alignment:.topTrailing) {
                if !compact {
                    HStack(spacing:8) {
                        Button { book.input(.lt) } label: { Image(systemName:"minus.circle.fill") }.accessibilityLabel("Zoom out")
                        Button { book.input(.r3) } label: { Text("Fit").font(.custom("Lato-Black",fixedSize:16)) }
                        Button { book.input(.rt) } label: { Image(systemName:"plus.circle.fill") }.accessibilityLabel("Zoom in")
                    }.font(.system(size:25)).padding(8).background(ink,in:Capsule()).padding(10)
                }
            }
            .overlay(alignment:.bottomLeading) {
                HStack(spacing:12) {
                    Label("You",systemImage:"location.north.fill").foregroundStyle(mint)
                    if book.selected != nil { Label("Shot",systemImage:"camera.fill").foregroundStyle(gold) }
                }.font(.custom("Lato-Black",fixedSize:compact ? 12:15))
                    .padding(.horizontal,10).padding(.vertical,6).background(ink,in:Capsule()).padding(8).allowsHitTesting(false)
            }
        }
    }
}
