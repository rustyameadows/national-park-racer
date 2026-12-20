import SwiftUI
import simd

private let spruce = Color(red:0.024,green:0.147,blue:0.14)
private let fir = Color(red:0.052,green:0.234,blue:0.206)
private let paper = Color(red:1,green:0.975,blue:0.873)
private let amber = Color(red:1,green:0.77,blue:0.191)
private let mint = Color(red:0.53,green:0.91,blue:0.75)
private func face(_ n: CGFloat) -> Font { .custom("Lato-Black",fixedSize:n) }
private func trailItalic(_ n: CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:n) }
private func distance(_ d: Double) -> String {
    d < 1000 ? "\(Int(d.rounded())) m" : String(format:"%.1f km",d/1000)
}

struct ExploreHUD: View {
    let state: Dashboard
    var body: some View {
        if let s = state.explore {
            VStack(spacing:12) {
                HStack(alignment:.top) {
                    VStack(alignment:.leading,spacing:3) {
                        Text(s.stop.park.uppercased()+"   /   EXPLORE").tracking(1.3).font(face(13)).foregroundStyle(amber)
                        Text(s.stop.title).font(trailItalic(28))
                    }.padding(.horizontal,17).padding(.vertical,12).background(spruce.opacity(0.9),in:RoundedRectangle(cornerRadius:15))
                    Spacer()
                    if s.isWalk {
                        VStack(alignment:.trailing,spacing:7) {
                            HStack(spacing:14) {
                                Label("\(s.book.bag) in bag",systemImage:"bag.fill")
                                Label("\(s.book.stamps) stamps",systemImage:"seal.fill").foregroundStyle(amber)
                            }.font(face(18))
                            Text((s.requested ? "In bag  ·  ":"Requested  ·  ")+ExploreSession.names[s.request])
                                .font(face(15)).foregroundStyle(mint)
                        }.padding(.horizontal,17).padding(.vertical,13).background(spruce.opacity(0.9),in:RoundedRectangle(cornerRadius:15))
                    }
                }
                if !s.notice.isEmpty && s.eventAge < (s.lastFind == nil ? 4.6:2.75) {
                    Text(s.notice).font(trailItalic(22)).foregroundStyle(spruce).padding(.horizontal,20).padding(.vertical,10)
                        .background(amber,in:Capsule()).transition(.opacity)
                } else if let goal = s.destination ?? s.nearby.first.map({s.point($0)}) {
                    let delta = goal-s.position
                    let theta = atan2(delta.x,-delta.y)-(s.driver?.pose.heading ?? 0)
                    HStack(spacing:10) {
                        Image(systemName:"location.north.fill").rotationEffect(.radians(theta)).foregroundStyle(amber)
                        Text(s.destination == nil ? s.title(s.nearby.first ?? -1) : s.destinationTitle)
                        Text(distance(simd_length(delta))).foregroundStyle(mint).monospacedDigit()
                    }.font(face(18)).padding(.horizontal,18).padding(.vertical,10).background(spruce.opacity(0.88),in:Capsule())
                }
                Spacer()
            }.foregroundStyle(paper)
        }
    }
}

struct ExploreMap: View {
    let state: Dashboard
    var body: some View {
        GeometryReader { g in
            if let visit = state.explore {
                FieldBookPage(state:state,s:visit)
                    .frame(width:1090,height:660).scaleEffect(min(g.size.width/1150,g.size.height/714))
                    .position(x:g.size.width*0.5,y:g.size.height*0.5)
            }
        }
    }
}

private struct FieldBookPage: View {
    let state: Dashboard
    let s: ExploreSession
    @State private var zoom = false
    @State private var error = ""
    var ids: [Int] { s.suggestions() }
    var tabs: [String] { ["Map","Journal","Parks"] }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                VStack(alignment:.leading,spacing:1) {
                    Text(s.stop.park.uppercased()+"   /   EXPLORE").font(face(13)).tracking(1.45).foregroundStyle(amber)
                    Text(s.stop.title).font(trailItalic(33))
                }
                Spacer()
                HStack(spacing:3) {
                    ForEach(tabs.indices,id:\.self) { i in
                        Button { s.menuTab = i; s.menuIndex = 0 } label: {
                            Text(tabs[i]).font(face(18)).foregroundStyle(s.menuTab == i ? spruce:paper)
                                .frame(width:104,height:41).background(s.menuTab == i ? amber:Color.clear,in:Capsule())
                        }
                    }
                }.padding(4).background(fir,in:Capsule())
                Button { state.command(.resume) } label: {
                    Image(systemName:"xmark").font(.system(size:17,weight:.black)).frame(width:48,height:48).background(fir,in:Circle())
                }.accessibilityLabel("Return to drive").padding(.leading,12)
            }
            HStack(alignment:.top,spacing:24) {
                chart
                VStack(alignment:.leading,spacing:11) {
                    if s.menuTab == 2 { parks }
                    else if s.menuTab == 1 { journal }
                    else { destinations }
                    Spacer(minLength:0)
                    if !error.isEmpty { Text(error).font(face(15)).foregroundStyle(amber) }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:495)
            HStack(spacing:19) {
                Text((state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder:"Q / E")+"   Tabs")
                Text("↑ ↓   Select")
                Text(state.ok+"   "+(s.menuTab == 2 ? "Visit":"Navigate"))
                if s.menuTab == 0 && s.isWalk && ids.indices.contains(s.menuIndex) {
                    Button { activate(travel:true) } label: {
                        Text((state.pad ? state.padKind.west:"X")+"   Travel to approach").foregroundStyle(amber)
                    }
                }
                Spacer()
                Button { state.command(.resume) } label: { Text(state.back+"   Return to drive").foregroundStyle(mint) }
            }.font(face(16))
        }
        .padding(25).foregroundStyle(paper).background(spruce,in:RoundedRectangle(cornerRadius:26))
        .onChange(of:s.action) { old,new in activate(travel:new<old) }
        .onChange(of:s.menuTab) { _,_ in error = "" }
    }

    private var chart: some View {
        ZStack(alignment:.bottomTrailing) {
            VisitChart(s:s,state:state,zoom:zoom) { id in
                if let index = ids.firstIndex(of:id) { s.menuIndex = index; s.menuTab = 0 }
                s.choose(id)
            }
            HStack(spacing:8) {
                Text("N ↑").font(face(15))
                Button { zoom.toggle() } label: {
                    Label(zoom ? "Full map":"Zoom in",systemImage:zoom ? "minus.magnifyingglass":"plus.magnifyingglass")
                }.font(face(15))
            }.padding(.horizontal,14).padding(.vertical,10).background(spruce.opacity(0.90),in:Capsule()).padding(12)
        }.frame(width:551,height:495).background(fir).clipShape(RoundedRectangle(cornerRadius:15))
    }
    @ViewBuilder private var destinations: some View {
        if s.isWalk {
            Text("Lost & Found").font(trailItalic(27))
            Text("Drive through a ring to collect a find. Bring your bag to the station for stamps.")
                .font(face(16)).foregroundStyle(paper.opacity(0.84)).fixedSize(horizontal:false,vertical:true)
            ForEach(Array(ids.enumerated()),id:\.element) { i,id in
                let bonus = id>=0 && !s.requested && s.kind(id)==s.request
                row(i,id<0 ? "house.fill":bonus ? "star.fill":"bag.fill",s.title(id),
                    id<0 ? "\(s.book.bag) to return" : (bonus ? "Requested  ·  ":"")+s.sites[id].title,
                    distance(simd_distance(s.point(id),s.position)))
            }
            row(ids.count,"figure.hiking",s.guide ? "End trail guide":"Follow the nature trail",s.stop.title+" loop")
            row(ids.count+1,"arrow.counterclockwise","Return to trailhead","Start the drive again")
        } else {
            Text("Plan your drive").font(trailItalic(27))
            Text("Click the map to mark a destination. Follow the direction arrow as you explore.").font(face(17))
                .fixedSize(horizontal:false,vertical:true)
            row(0,"signpost.right.fill",s.guide ? "End trail guide":"Follow the 2.75 km loop","Skull Rock and Jumbo Rocks")
            row(1,"arrow.counterclockwise","Return to start",s.stop.title)
            row(2,"car.fill",s.stop.code=="SKUL" ? "Visit Jumbo Rocks":"Visit Skull Rock","Joshua Tree")
            Button { s.menuTab = 2; s.menuIndex = 2 } label: {
                VStack(alignment:.leading,spacing:6) {
                    Label("Lost & Found",systemImage:"bag.fill").font(trailItalic(23)).foregroundStyle(amber)
                    Text("Visit Hidden Valley, Hall of Mosses or Cook’s Meadow to help the rangers.").font(face(16))
                        .fixedSize(horizontal:false,vertical:true)
                }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(fir,in:RoundedRectangle(cornerRadius:13))
            }
        }
        if s.pin != nil || s.target != nil {
            Button { s.choose(nil) } label: { Label("Clear destination",systemImage:"xmark.circle.fill").font(face(16)).foregroundStyle(mint) }
        }
    }
    private func row(_ i: Int,_ symbol: String,_ title: String,_ note: String,_ value: String = "") -> some View {
        let selected = i==s.menuIndex
        return Button { s.menuIndex = i; activate(travel:false) } label: {
            HStack(spacing:13) {
                Image(systemName:symbol).font(.system(size:20,weight:.bold)).frame(width:27)
                VStack(alignment:.leading,spacing:3) {
                    Text(title).font(face(18))
                    Text(note).font(face(14)).opacity(0.78)
                }.lineLimit(1).minimumScaleFactor(0.79)
                Spacer(minLength:0)
                Text(value).font(face(16)).monospacedDigit()
            }.padding(.horizontal,13).frame(height:52).foregroundStyle(selected ? spruce:paper)
                .background(selected ? amber:fir,in:RoundedRectangle(cornerRadius:11))
        }.onHover { over in if over { s.menuIndex = i } }
    }
    @ViewBuilder private var parks: some View {
        Text("Choose a trailhead").font(trailItalic(27))
        ForEach(ExploreStop.all.indices,id:\.self) { i in
            let site = ExploreStop.all[i]
            row(i,site.code == s.stop.code ? "location.fill":"mountain.2.fill",site.title,site.park+"  ·  "+site.note)
        }
        Text("Each ranger station keeps its own bag, requests and patch collection.").font(face(16))
            .foregroundStyle(mint).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder private var journal: some View {
        Text("Field journal").font(trailItalic(28))
        if !s.isWalk {
            Text("Ranger stations").font(face(18)).foregroundStyle(amber)
            Text("Visit a station to start collecting patches. Each park keeps a separate journal on this Mac.").font(face(17))
            ForEach(2..<5,id:\.self) { i in
                let site = ExploreStop.all[i]
                row(i-2,"seal.fill",site.title,site.park)
            }
        } else {
            HStack(spacing:8) {
                score("Bag",s.book.bag); score("Returned",s.book.returned)
                score("Stamps",s.book.stamps); score("Best haul",s.book.best)
            }
            Label((s.requested ? "Packed  ·  ":"Request  ·  ")+ExploreSession.names[s.request]+"    +1 stamp",systemImage:"star.fill")
                .font(face(18)).foregroundStyle(amber)
            if s.book.bag == 0 {
                Text("Your bag is empty. Look for gold rings and a teal ring for the ranger’s request.").font(face(16))
                    .fixedSize(horizontal:false,vertical:true)
            } else {
                let contents = s.book.pockets.indices.compactMap { i in
                    s.book.pockets[i] == 0 ? nil : ExploreSession.names[i]+" ×\(s.book.pockets[i])"
                }
                Text(contents.joined(separator:"  ·  ")).font(face(15)).lineLimit(4).minimumScaleFactor(0.75)
            }
            HStack(spacing:10) {
                ForEach(0..<3,id:\.self) { i in
                    let n = s.book.awards[i]
                    VStack(spacing:5) {
                        Image(systemName:patchArt[i]).font(.system(size:28,weight:.bold)).frame(width:58,height:58)
                            .background(n>0 ? amber:fir,in:Circle()).foregroundStyle(n>0 ? spruce:paper.opacity(0.38))
                            .overlay(Circle().strokeBorder(n>0 ? spruce:mint.opacity(0.45),style:StrokeStyle(lineWidth:2,dash:[3,3])).padding(4))
                        Text(s.patches[i]).font(face(15))
                        Text(n==0 ? "Locked":"×\(n)").font(face(13)).foregroundStyle(mint)
                    }.frame(maxWidth:.infinity)
                }
            }.padding(.vertical,5)
            Text("\(s.book.next) more stamp\(s.book.next == 1 ? "":"s") to the next patch").font(face(16))
            row(0,"house.fill","Ranger station","Navigate to the return window")
            if s.recovered { Text("Your journal was restored from backup.").font(face(14)).foregroundStyle(mint) }
        }
    }
    private var patchArt: [String] {
        if s.stop.code == "OLYM" { return ["leaf.fill","tree.fill","drop.fill"] }
        if s.stop.code == "YOSE" { return ["mountain.2.fill","camera.macro","water.waves"] }
        return ["sun.max.fill","mountain.2.fill","tree.fill"]
    }
    private func score(_ name: String,_ count: Int) -> some View {
        VStack(spacing:4) {
            Text("\(count)").font(trailItalic(27)).foregroundStyle(amber)
            Text(name).font(face(14))
        }.frame(maxWidth:.infinity).padding(.vertical,10).background(fir,in:RoundedRectangle(cornerRadius:12))
    }
    private func change(_ site: ExploreStop) {
        if site.code == s.stop.code { _ = s.driver?.reset(); state.command(.resume); return }
        state.exploreCode = site.code
        state.command(.explore)
    }
    private func activate(travel: Bool) {
        let i = s.menuIndex
        if s.menuTab == 2 { change(ExploreStop.all[i%ExploreStop.all.count]); return }
        if s.menuTab == 1 && !s.isWalk { change(ExploreStop.all[2+i%3]); return }
        if s.menuTab == 1 || ids.indices.contains(i) {
            let id = s.menuTab == 1 ? ExploreSession.desk : ids[i]
            if travel {
                guard s.visit(id) else { error = "No safe approach here. Try another find."; return }
            } else { s.choose(id) }
        } else if i==ids.count { s.toggleGuide() }
        else if i==ids.count+1 { _ = s.driver?.reset() }
        else { change(ExploreStop.all[s.stop.code == "SKUL" ? 1:0]); return }
        state.command(.resume)
    }
}

private struct VisitChart: View {
    let s: ExploreSession
    let state: Dashboard
    let zoom: Bool
    let select: (Int) -> Void
    typealias Point = SIMD2<Double>

    /// Keep the numbered badges separate from each other and the blue kart.
    /// A leader line always terminates at the actual surveyed coordinate.
    private func badges(_ ids: [Int], _ center: Point, _ mid: Point, _ scale: Double) -> [Point] {
        let player = (s.position-center)*scale+mid
        var result = [Point]()
        for id in ids {
            let anchor = (s.point(id)-center)*scale+mid
            var p = anchor
            let bearing = atan2(anchor.y-player.y,anchor.x-player.x)
            outer: for radius in [0.0,32.0,48.0,64.0,82.0] {
                for step in 0..<12 {
                    let angle = bearing+Double((step+1)/2)*(step%2==0 ? 1.0 : -1.0)*Double.pi/6
                    let q = anchor+Point(cos(angle),sin(angle))*radius
                    if q.x<15 || q.y<15 || q.x>mid.x*2-15 || q.y>mid.y*2-15 { continue }
                    if simd_distance(q,player)<31 || result.contains(where:{ simd_distance($0,q)<30 }) { continue }
                    p = q
                    break outer
                }
            }
            result.append(p)
        }
        return result
    }
    var body: some View {
        GeometryReader { g in
            let b = s.ground.bounds
            let scale = min(g.size.width/b.z,g.size.height/b.w)*(zoom ? 4.8:1)
            let origin = Point(b.x,b.y)
            let mid = Point(g.size.width,g.size.height)*0.5
            let center = zoom ? s.position : origin+Point(b.z,b.w)*0.5
            let ids = s.suggestions()
            let labels = badges(ids,center,mid,scale)
            Canvas { ctx,size in
                func locate(_ p: Point) -> CGPoint {
                    let q = (p-center)*scale+mid
                    return CGPoint(x:q.x,y:q.y)
                }
                let box = CGRect(origin:locate(origin),size:CGSize(width:b.z*scale,height:b.w*scale))
                if let chart = state.image { ctx.draw(Image(decorative:chart,scale:1),in:box) }
                func trace(_ points: [Point],_ color: Color,_ width: CGFloat) {
                    guard let p = points.first else { return }
                    var line = Path()
                    line.move(to:locate(p))
                    for q in points.dropFirst() { line.addLine(to:locate(q)) }
                    ctx.stroke(line,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
                }
                trace(s.trail,paper.opacity(0.9),4)
                trace(s.trail,Color(red:0.74,green:0.30,blue:0.11),2)
                trace(state.trail,.blue,2.5)
                if let goal = s.destination {
                    var path = Path()
                    path.move(to:locate(s.position)); path.addLine(to:locate(goal))
                    ctx.stroke(path,with:.color(spruce),style:StrokeStyle(lineWidth:2,dash:[5,4]))
                    if s.pin != nil || s.guide {
                        let spot = locate(goal)
                        ctx.fill(Path(ellipseIn:CGRect(x:spot.x-7,y:spot.y-7,width:14,height:14)),with:.color(.red))
                    }
                }
                if !s.isWalk {
                    for (name,p) in [("SKULL ROCK",Point(45,-16)),("JUMBO ROCKS",Point(-521,627))] {
                        let a = locate(p)
                        ctx.draw(Text(name).font(face(13)).foregroundColor(spruce),at:CGPoint(x:a.x,y:a.y-22))
                    }
                }
                for i in ids.indices {
                    var path = Path()
                    path.move(to:locate(s.point(ids[i])))
                    path.addLine(to:CGPoint(x:labels[i].x,y:labels[i].y))
                    ctx.stroke(path,with:.color(paper),lineWidth:3)
                    ctx.stroke(path,with:.color(spruce),lineWidth:1.3)
                }
                for index in ids.indices.reversed() {
                    let id = ids[index], at = CGPoint(x:labels[index].x,y:labels[index].y)
                    let tint = id<0 ? spruce : s.kind(id) == s.request && !s.requested ? mint:amber
                    let selected = s.menuTab == 0 && index == s.menuIndex
                    let r: Double = selected ? 14:11
                    let circle = Path(ellipseIn:CGRect(x:at.x-r,y:at.y-r,width:2*r,height:2*r))
                    ctx.fill(circle,with:.color(tint))
                    ctx.stroke(circle,with:.color(selected ? .white:spruce),lineWidth:selected ? 3:1.3)
                    ctx.draw(Text(id<0 ? "R":"\(index+1)").font(face(14)).foregroundColor(id<0 ? paper:spruce),at:at)
                }
                let pin = locate(s.position)
                ctx.translateBy(x:pin.x,y:pin.y)
                ctx.rotate(by:.radians(state.heading))
                var arrow = Path()
                arrow.move(to:CGPoint(x:0,y:-13)); arrow.addLine(to:CGPoint(x:9,y:10))
                arrow.addLine(to:CGPoint(x:0,y:6)); arrow.addLine(to:CGPoint(x:-9,y:10)); arrow.closeSubpath()
                ctx.stroke(arrow,with:.color(.white),style:StrokeStyle(lineWidth:4,lineJoin:.round))
                ctx.fill(arrow,with:.color(.blue))
            }.contentShape(Rectangle()).onTapGesture { at in
                let p = (Point(at.x,at.y)-mid)/scale+center
                if let index = labels.firstIndex(where:{ simd_distance($0,Point(at.x,at.y))<16 }) { select(ids[index]) }
                else if p.x >= b.x && p.x < b.x+b.z && p.y >= b.y && p.y < b.y+b.w {
                    s.mark(p)
                }
            }
        }
    }
}
