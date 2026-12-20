import SwiftUI

struct ExploreMap: View {
    let state: Dashboard
    let spruce = Color(red:0.045,green:0.18,blue:0.157)
    let gold = Color(red:1,green:0.79,blue:0.34)
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Skull Rock").font(.system(size:24,weight:.heavy,design:.rounded))
                Spacer()
                Text("N  ↑").bold().foregroundStyle(gold)
            }
            if let image = state.image {
                Canvas { context, size in
                    let width = min(size.width,size.height)
                    let scale = width / 218
                    let center = CGPoint(x:size.width/2,y:size.height/2)
                    func spot(_ p: SIMD2<Double>) -> CGPoint {
                        CGPoint(x:center.x+p.x*scale,y:center.y+p.y*scale)
                    }
                    let rect = CGRect(origin:spot(SIMD2(-1056,-320)),
                                      size:CGSize(width:1344*scale,height:1216*scale))
                    context.draw(Image(decorative:image,scale:1),in:rect)
                    let bound = LocalWorld.radius*scale
                    let area = Path(ellipseIn: CGRect(x:center.x-bound,y:center.y-bound,width:2*bound,height:2*bound))
                    var outside = Path(CGRect(origin:.zero,size:size))
                    outside.addPath(area)
                    context.fill(outside,with:.color(spruce.opacity(0.34)),style:FillStyle(eoFill:true))
                    context.stroke(area,with:.color(spruce.opacity(0.7)),style:StrokeStyle(lineWidth:1.5,dash:[5,4]))
                    var history = Path()
                    if let start = state.trail.first {
                        history.move(to:spot(start))
                        for p in state.trail.dropFirst() { history.addLine(to:spot(p)) }
                        context.stroke(history,with:.color(.blue.opacity(0.72)),style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
                    }
                    context.draw(Text("SKULL ROCK").font(.system(size:11,weight:.black)).foregroundColor(spruce),at:spot(SIMD2(44.6,-16)))
                    context.draw(Text("PARK BLVD").font(.system(size:10,weight:.bold)).foregroundColor(spruce),at:spot(SIMD2(-28,-24)))
                    let pin = spot(state.position)
                    context.translateBy(x:pin.x,y:pin.y)
                    context.rotate(by:.radians(state.heading))
                    var arrow = Path()
                    arrow.move(to:CGPoint(x:0,y:-13))
                    arrow.addLine(to:CGPoint(x:9,y:10))
                    arrow.addLine(to:CGPoint(x:0,y:6))
                    arrow.addLine(to:CGPoint(x:-9,y:10))
                    arrow.closeSubpath()
                    context.stroke(arrow,with:.color(.white),style:StrokeStyle(lineWidth:4,lineJoin:.round))
                    context.fill(arrow,with:.color(.blue))
                }.clipShape(RoundedRectangle(cornerRadius:12))
            }
            HStack {
                Text("The dashed line marks the drive area.").font(.callout)
                Spacer()
                Text((state.pad ? state.padKind.view : "M") + "  ·  Return to drive").bold().foregroundStyle(gold)
            }
        }.padding(20).frame(maxWidth:650,maxHeight:670).background(spruce,in:RoundedRectangle(cornerRadius:22)).padding(26)
    }
}
