import SwiftUI
import Observation

@MainActor @Observable final class Dashboard {
    enum Mode { case loading, driving, paused, map, failed(String) }
    var mode = Mode.loading
    var speed = 0
    var charge = 0.0
    var position = SIMD2<Double>.zero
    var heading = 0.0
    var muted = false
    var showHints = true
    var nearEdge = false
    var image: CGImage?
    var trail: [SIMD2<Double>] = []
}

private let spruce = Color(red:0.067,green:0.16,blue:0.137)
private let paper = Color(red:1,green:0.972,blue:0.875)
private let gold = Color(red:1,green:0.79,blue:0.34)

struct Overlay: View {
    let state: Dashboard
    var body: some View {
        ZStack {
            switch state.mode {
            case .loading:
                spruce
                VStack(spacing:16) {
                    Image(systemName:"mountain.2.fill").font(.system(size:42)).foregroundStyle(gold)
                    Text("PARKBOUND").font(.system(size:34,weight:.black,design:.rounded)).tracking(1)
                    Text("Opening Skull Rock…").font(.headline)
                    ProgressView().controlSize(.small)
                }
            case .failed(let message):
                spruce
                VStack(spacing:14) {
                    Text("Couldn’t open Skull Rock").font(.title.bold())
                    Text(message).multilineTextAlignment(.center).textSelection(.enabled)
                }.padding(44)
            case .driving:
                driving
            case .paused:
                Color.black.opacity(0.33)
                VStack(alignment:.leading,spacing:18) {
                    Text("SKULL ROCK    /    JOSHUA TREE").tracking(1.3).font(.caption.bold()).foregroundStyle(gold)
                    Text("Drive paused").font(.system(size:35,weight:.heavy,design:.rounded))
                    Grid(alignment:.leading,horizontalSpacing:48,verticalSpacing:9) {
                        hint("W A S D  /  Arrows","Drive and steer")
                        hint("Space","Hold to charge, release to jump")
                        hint("Shift","Boost")
                        hint("Drag  /  Scroll","Orbit and zoom")
                        hint("M  /  R","Map and restart")
                        hint("H  /  F","Hints and sound")
                    }.font(.system(size:15,weight:.medium))
                    Divider().overlay(paper.opacity(0.3))
                    Label("Press Esc or Return to resume",systemImage:"play.fill").bold().foregroundStyle(gold)
                }.fixedSize().padding(32).background(spruce.opacity(0.96),in:RoundedRectangle(cornerRadius:24))
            case .map:
                Color.black.opacity(0.4)
                localMap
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(paper)
            .fontDesign(.rounded)
    }

    private func hint(_ key: String, _ title: String) -> some View {
        GridRow { Text(key).foregroundStyle(gold).bold(); Text(title) }
    }

    private var driving: some View {
        VStack(alignment:.leading) {
            HStack(spacing:10) {
                Image(systemName:"mountain.2.fill").font(.title2).foregroundStyle(gold)
                VStack(alignment:.leading,spacing:2) {
                    Text("JOSHUA TREE").tracking(1.4).font(.system(size:9,weight:.bold)).foregroundStyle(gold)
                    Text("Skull Rock").font(.system(size:18,weight:.heavy,design:.rounded))
                }
                if state.muted { Image(systemName:"speaker.slash.fill").padding(.leading,6) }
            }.padding(.horizontal,16).padding(.vertical,10).background(spruce.opacity(0.9),in:RoundedRectangle(cornerRadius:15))
            Spacer()
            HStack(alignment:.bottom) {
                if state.nearEdge {
                    Label("Edge of the preview  ·  Turn back or press R",systemImage:"arrow.uturn.left")
                        .font(.headline).padding(14).background(spruce,in:Capsule())
                } else if state.showHints {
                    HStack(spacing:16) {
                        key("WASD","Drive")
                        key("Space","Jump")
                        key("⇧","Boost")
                        key("M","Map")
                        key("Esc","Pause")
                    }.padding(12).background(spruce.opacity(0.88),in:RoundedRectangle(cornerRadius:15))
                }
                Spacer()
                VStack(spacing:4) {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text("\(state.speed)").font(.system(size:34,weight:.black,design:.rounded)).monospacedDigit()
                        Text("km/h").font(.system(size:13,weight:.bold))
                    }
                    if state.charge > 0 {
                        Capsule().fill(paper.opacity(0.28)).frame(width:82,height:5)
                            .overlay(alignment:.leading) { Capsule().fill(gold).frame(width:82*state.charge) }
                    }
                }.frame(minWidth:80).padding(.horizontal,13).padding(.vertical,8)
                    .background(spruce.opacity(0.9),in:RoundedRectangle(cornerRadius:16))
            }
        }.padding(22)
    }
    private func key(_ title: String, _ detail: String) -> some View {
        HStack(spacing:5) {
            Text(title).font(.system(size:12,weight:.black,design:.rounded)).foregroundStyle(spruce)
                .padding(.horizontal,6).frame(minHeight:21).background(paper,in:RoundedRectangle(cornerRadius:5))
            Text(detail).font(.system(size:13,weight:.bold,design:.rounded))
        }
    }

    private var localMap: some View {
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
                Text("M  ·  Return to drive").bold().foregroundStyle(gold)
            }
        }.padding(20).frame(maxWidth:650,maxHeight:670).background(spruce,in:RoundedRectangle(cornerRadius:22)).padding(26)
    }
}
