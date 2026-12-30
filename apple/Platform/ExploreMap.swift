import AppKit
import SwiftUI
import simd

private let spruce = Color(red:0.024,green:0.147,blue:0.14)
private let fir = Color(red:0.052,green:0.234,blue:0.206)
private let paper = Color(red:1,green:0.975,blue:0.873)
private let amber = Color(red:1,green:0.77,blue:0.191)
private let mint = Color(red:0.53,green:0.91,blue:0.75)
private let vermilion = Color(red:0.76,green:0.21,blue:0.12)
private func face(_ n: CGFloat) -> Font { .custom("Lato-Black",fixedSize:n) }
private func trailItalic(_ n: CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:n) }
private func distance(_ d: Double) -> String {
    d < 1000 ? "\(Int(d.rounded())) m" : String(format:"%.2f km",d/1000)
}

struct ExploreHUD: View {
    let state: Dashboard
    var body: some View {
        if let s = state.explore {
            VStack(spacing:12) {
                HStack(alignment:.top) {
                    VStack(alignment:.leading,spacing:3) {
                        let park=s.stop.park.uppercased()
                        ViewThatFits(in:.horizontal) {
                            Text(park+"   /   "+(s.touring ? "GUIDED VISIT":"EXPLORE"))
                                .tracking(1.3).fixedSize()
                            Text(park).tracking(0.6)
                        }.font(face(13)).foregroundStyle(amber)
                        Text(s.stop.title).font(trailItalic(28))
                    }
                    // Keep the park name outside the central trick and stamp column.
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth:s.touring ? 525:322,alignment:.leading)
                    .fixedSize(horizontal:true,vertical:false)
                    .padding(.horizontal,17).padding(.vertical,12).background(spruce.opacity(0.9),in:RoundedRectangle(cornerRadius:15))
                    Spacer()
                    if s.touring { tourStatus(s) }
                    else if state.cameraInfo == nil && (s.isWalk || (s.localFinds && (s.target != nil || s.book.bag>0))) { radio(s) }
                }
                if s.atLookout { lookout(s) }
                else if !s.touring && state.cameraInfo == nil {
                    if state.outings.score.showingFeedback {
                        direction(s).frame(maxWidth:305,alignment:.leading)
                            .frame(maxWidth:.infinity,alignment:.leading)
                    } else { direction(s) }
                }
                Spacer()
            }.foregroundStyle(paper)
        }
    }
    private func radio(_ s: ExploreSession) -> some View {
        Button {
            if s.ground.ridge != nil {state.outings.act(.cases)}
            else {state.command(.toggleMap);s.openMap(journal:true)}
        } label: {
            VStack(alignment:.trailing,spacing:5) {
                HStack {
                    Image(systemName:s.book.quiet ? "speaker.slash.fill":"antenna.radiowaves.left.and.right")
                    Text("LOST & FOUND").tracking(1.3)
                    Spacer()
                    Text(state.pad ? "Hold ↓":"L")
                }.font(face(13)).foregroundStyle(amber)
                HStack(spacing:14) {
                    Label("\(s.book.bag) in bag",systemImage:"bag.fill")
                    Label("\(s.book.stamps) stamps",systemImage:"seal.fill")
                }.font(face(17))
                Text((s.requested ? "In bag  ·  ":"Requested  ·  ")+ExploreSession.names[s.request])
                    .font(face(15)).foregroundStyle(mint)
            }.frame(width:225).padding(.horizontal,17).padding(.vertical,12)
                .background(spruce.opacity(0.91),in:RoundedRectangle(cornerRadius:15))
        }.buttonStyle(.plain)
    }
    private func tourStatus(_ s: ExploreSession) -> some View {
        let status = s.completed ? "Visit complete" : s.running ? (s.atLookout ? "Continuing in \(Int(ceil(s.hold))) s":s.introductory ? "Skull Rock overlook":s.regionalGuide == nil ? "Following the loop":"Guided drive"):"Guide paused"
        return VStack(alignment:.trailing,spacing:6) {
            Text(status).font(trailItalic(21)).foregroundStyle(amber)
            Text(distance(s.tourMetres)+"   /   "+distance(s.routeLength)).monospacedDigit().font(face(16))
            if s.isRegionalDrive {
                Text((state.pad ? "↓":"G")+"   Free drive   ·   Steer to take over")
                    .font(face(14)).foregroundStyle(mint)
            } else {
                Text((state.pad ? "↓":"G")+(s.running && !s.atLookout ? "   Pause":"   Continue")+"     "+state.ok+"   Take over")
                    .font(face(14)).foregroundStyle(mint)
            }
        }.padding(.horizontal,17).padding(.vertical,12).background(spruce.opacity(0.91),in:RoundedRectangle(cornerRadius:15))
    }
    private func lookout(_ s: ExploreSession) -> some View {
        let item = s.lookouts[s.lookoutIndex]
        return VStack {
            Spacer()
            HStack {
                VStack(alignment:.leading,spacing:7) {
                    HStack(spacing:10) {
                        Text("\(s.lookoutIndex+1) / \(s.lookouts.count)").font(face(14)).foregroundStyle(amber)
                        Text(item.title).font(trailItalic(23))
                    }
                    Text(item.note).font(face(16)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                    HStack {
                        Text(item.source).foregroundStyle(mint)
                        Spacer()
                        Text((state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder:"Q / E")+"   Views").foregroundStyle(amber)
                    }.font(face(13))
                }.frame(width:420,alignment:.leading).padding(16).background(spruce.opacity(0.91),in:RoundedRectangle(cornerRadius:15))
                Spacer()
            }.padding(.bottom,64)
        }.frame(maxHeight:.infinity)
    }
    @ViewBuilder private func direction(_ s: ExploreSession) -> some View {
        if !s.notice.isEmpty && s.notice != s.stop.title && s.eventAge < (s.lastFind == nil ? 4.6:2.75) {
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
        } else if let i = s.lookouts.indices.first(where:{ simd_distance(s.viewpoint($0),s.position)<13 }) {
            Text(state.ok+"   View   ·   "+s.lookouts[i].title).font(face(18))
                .padding(.horizontal,18).padding(.vertical,10).background(spruce.opacity(0.88),in:Capsule())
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
    @State private var parksVisible = false
    private var shoulders: String { state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder:"Q / E" }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            header
            HStack(alignment:.top,spacing:24) {
                VisitChart(s:s,state:state)
                VStack(alignment:.leading,spacing:9) {
                    if parksVisible { parks }
                    else if s.atlasOpen, let atlas = s.atlas { RegionIndex(s:s,state:state,atlas:atlas) }
                    else if s.journalOpen { journal }
                    else if s.campsOpen { campsites }
                    else { destinations }
                    Spacer(minLength:0)
                }.frame(width:465,height:495,alignment:.topLeading)
            }.frame(height:495)
            footer
        }
        .padding(25).foregroundStyle(paper).buttonStyle(.plain).background(spruce,in:RoundedRectangle(cornerRadius:26))
        .onChange(of:s.menuTab) { _,_ in parksVisible = false }
        .onChange(of:s.menuIndex) { _,_ in parksVisible = false }
    }
    private var header: some View {
        HStack {
            VStack(alignment:.leading,spacing:1) {
                Text(s.stop.park.uppercased()+"   /   EXPLORE").font(face(13)).tracking(1.45).foregroundStyle(amber)
                Text(s.atlasOpen ? "Park atlas":s.stop.title).font(trailItalic(33)).lineLimit(1).minimumScaleFactor(0.66)
            }
            Spacer()
            HStack(spacing:3) {
                if s.atlas == nil {
                    tab("Map",!parksVisible && s.menuTab==0) { parksVisible = false; s.openMap() }
                } else if !s.inDesert {
                    tab("Trail guide",!parksVisible && s.menuTab==0) { parksVisible = false; s.showTrailGuide() }
                }
                if s.atlas != nil {
                    tab("Park atlas",!parksVisible && s.atlasOpen) { parksVisible = false; s.openAtlas() }
                }
                if s.isWalk {
                    tab("Lost & Found",!parksVisible && s.journalOpen) { parksVisible = false; s.openMap(journal:true) }
                }
                if !s.camps.isEmpty {
                    tab("Campsites",!parksVisible && s.campsOpen) { parksVisible = false; s.openCamps() }
                }
                tab("Photos  J",false) { state.outings.act(.album) }
                tab("Parks",parksVisible) { parksVisible.toggle() }
            }.padding(4).background(fir,in:Capsule())
            Button { state.command(.resume) } label: {
                Image(systemName:"xmark").font(.system(size:17,weight:.black)).frame(width:48,height:48).background(fir,in:Circle())
            }.accessibilityLabel("Close map").padding(.leading,12)
        }.frame(height:60)
    }
    private func tab(_ name:String, _ selected:Bool, action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Text(name).font(face(18)).foregroundStyle(selected ? spruce:paper)
                .padding(.horizontal,14).frame(height:41).background(selected ? amber:Color.clear,in:Capsule())
        }
    }
    private var footer: some View {
        HStack(spacing:21) {
            if !s.mapError.isEmpty { Text(s.mapError).foregroundStyle(amber) }
            else if parksVisible { Text("Choose a trailhead to visit another park.") }
            else if s.atlasOpen {
                Text(state.compactPad ? "X + D-pad   Pan" : state.pad ? "Left stick   Pan":"WASD / Drag   Pan")
                Text(state.compactPad ? "L / R   Zoom" : state.pad ? "Right stick   Zoom":"Wheel   Zoom")
                Text("↑ ↓   Select")
                Text("← →   Guides")
                Text((state.pad ? state.buttonLabel(.l3):"R")+"   Find me")
                if !s.inDesert { Text((state.pad ? state.padKind.start:"T")+"   Trail guide") }
            }
            else if s.journalOpen {
                Text(shoulders+"   Select")
                Text(state.ok+"   Track")
                Text((state.pad ? state.padKind.west:"I")+"   Start nearby")
                Text((state.pad ? state.padKind.north:"K")+"   Radio")
            } else if s.campsOpen {
                Text(shoulders+"   Select site")
                Text(state.ok+"   Travel")
                Text(state.compactPad ? "X + D-pad   Cursor" : state.pad ? "Left stick   Cursor":"Click number   Pin")
                Text(state.pad ? "↑ ↓   Zoom":"Right-click   Travel")
            } else if state.pad {
                Text(state.compactPad ? "X + D-pad   Cursor":"Left stick   Cursor")
                Text(state.ok+"   Pin / view")
                Text(state.buttonLabel(.rt)+"   Travel")
                Text("↑ ↓   Zoom")
                Text(shoulders+"   Select")
            } else {
                Text("Wheel   Zoom")
                Text("Drag   Pan")
                Text("Click   Pin / view")
                Text("Right-click   Travel")
                Text("Q / E   Select")
            }
            if s.atlas != nil && !s.atlasOpen && !parksVisible {
                Text((state.pad ? state.buttonLabel(.lt):"C")+"   Park atlas").foregroundStyle(amber)
            }
            Spacer(minLength:6)
            Button {
                if parksVisible { parksVisible = false }
                else if s.atlasOpen || !s.closeJournal() { state.command(.resume) }
            } label: {
                Text(state.back+"   "+(parksVisible || s.journalOpen || s.campsOpen ? "Back":"Close map")).foregroundStyle(mint)
            }
        }.font(face(16)).lineLimit(1).minimumScaleFactor(0.75).frame(height:20)
    }
    @ViewBuilder private var destinations: some View {
        HStack {
            Text(s.isWalk ? "Scenic lookouts":"Explore Joshua Tree").font(trailItalic(27))
            Spacer()
            Text(distance(s.routeLength)+" loop").font(face(16)).foregroundStyle(mint)
        }
        if s.localRunUp {
            action(state.ok+"   "+s.pinTitle,primary:true) { s.mapKey(.accept) }
        } else {
            Text("Click a name to pin it. Click the red line to join the loop, or right-click a spot to travel there.")
                .font(face(16)).foregroundStyle(paper.opacity(0.87)).fixedSize(horizontal:false,vertical:true)
        }
        ForEach(s.lookouts.indices,id:\.self) { i in
            let item = s.lookouts[i]
            row(!s.localRunUp && s.menuIndex==i,"\(i+1)",item.title,s.visited.contains(i) ? "Visited":"",distance(simd_distance(s.position,s.viewpoint(i)))) {
                if s.lookout(i) { s.dismissMap() }
            }
        }
        if !s.isWalk {
            ForEach(s.places.indices,id:\.self) { i in
                let site = s.places[i]
                row(s.menuIndex==i,"\(i+1)",site.name,"Travel here",distance(simd_distance(s.position,site.point))) {
                    if s.travel(to:site.point,heading:site.heading) { s.dismissMap() }
                }
            }
            Button { s.openCamps() } label: {
                VStack(alignment:.leading,spacing:8) {
                    Label("Jumbo Rocks campsites",systemImage:"tent.fill").font(trailItalic(23)).foregroundStyle(amber)
                    Text("Find all 124 numbered sites. Choose a table to pin it, or arrive by road facing your site.")
                        .font(face(16)).fixedSize(horizontal:false,vertical:true)
                    Text((state.pad ? "D-pad right":"L")+"   Browse campsites").font(face(15)).foregroundStyle(mint)
                }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(fir,in:RoundedRectangle(cornerRadius:13))
            }
        }
        HStack(spacing:8) {
            action((state.pad ? state.padKind.north:"G")+"   "+(s.touring ? s.running && !s.atLookout ? "Pause guide":"Continue":"Guided visit"),primary:true) { s.mapKey(.north) }
            action((state.pad ? "←":"T")+"   Return to trail") { s.mapKey(.left) }
        }.padding(.top,4)
        HStack(spacing:8) {
            action((state.pad ? state.buttonLabel(.l3):"U")+"   Previous spot") { s.mapKey(.l3) }.disabled(s.previous==nil).opacity(s.previous==nil ? 0.48:1)
            action((state.pad ? state.padKind.west:"X")+"   Clear pin") { s.mapKey(.west) }.disabled(s.pin==nil && s.target==nil)
                .opacity(s.pin==nil && s.target==nil ? 0.48:1)
        }
        if let pin = s.pin {
            HStack {
                Label("Map pin  ·  "+distance(simd_distance(s.position,pin)),systemImage:"mappin.circle.fill")
                Spacer()
                Button {
                    if let camp = s.camp(at:pin) { if s.visitCamp(camp.number-1) { s.dismissMap() } }
                    else if s.travel(to:pin) { s.dismissMap() }
                } label: { Text(s.walking ? "Walk here":"Drive here").foregroundStyle(amber) }
            }.font(face(16)).padding(.horizontal,6).foregroundStyle(mint)
        } else if s.isWalk {
            Text((state.pad ? "D-pad right":"L")+"   Lost & Found      ·      \(s.visited.count) of \(s.lookouts.count) views visited")
                .font(face(15)).foregroundStyle(mint)
        }
    }
    private func row(_ selected:Bool,_ mark:String,_ title:String,_ detail:String,_ value:String,
                     action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:12) {
                Text(mark).font(face(15)).frame(width:27,height:27)
                    .background(selected ? spruce:paper.opacity(0.13),in:Circle()).foregroundStyle(selected ? paper:mint)
                VStack(alignment:.leading,spacing:1) {
                    Text(title).font(face(17))
                    if !detail.isEmpty { Text(detail).font(face(13)).opacity(0.83) }
                }.lineLimit(1).minimumScaleFactor(0.78)
                Spacer(minLength:0)
                Text(value).font(face(15)).monospacedDigit()
            }.padding(.horizontal,13).frame(height:46).foregroundStyle(selected ? spruce:paper)
                .background(selected ? amber:fir,in:RoundedRectangle(cornerRadius:11))
        }
    }
    private func action(_ label:String, primary:Bool=false, perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Text(label).font(face(16)).lineLimit(1).minimumScaleFactor(0.78).padding(.horizontal,6)
                .frame(maxWidth:.infinity,minHeight:38).foregroundStyle(primary ? spruce:paper)
                .background(primary ? mint:fir,in:RoundedRectangle(cornerRadius:11))
        }
    }
    @ViewBuilder private var parks: some View {
        Text("Choose a trailhead").font(trailItalic(27))
        ForEach(ExploreStop.all.indices,id:\.self) { i in
            let site = ExploreStop.all[i]
            row(site.code == s.stop.code,"\(i+1)",site.title,site.park+"  ·  "+site.note,"") {
                if site.code == s.stop.code { parksVisible = false }
                else { state.exploreCode = site.code; state.depart() }
            }
        }
        Text("Each ranger station keeps its own bag, requests and patch collection.").font(face(16))
            .foregroundStyle(mint).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder private var campsites: some View {
        if let site = s.campsite {
            HStack {
                Text("Jumbo Rocks Campground").font(trailItalic(26))
                Spacer()
                Text("\(s.camps.count) sites").font(face(16)).foregroundStyle(mint)
            }
            Text("Each number marks a picnic table. Travel places you on the road facing your site.")
                .font(face(16)).foregroundStyle(paper.opacity(0.87)).fixedSize(horizontal:false,vertical:true)
            VStack(spacing:10) {
                HStack(spacing:6) {
                    campStep(-10,"−10"); campStep(-1,"−")
                    VStack(spacing:2) {
                        Text("SITE").tracking(1.2).font(face(13)).foregroundStyle(mint)
                        Text("\(site.number)").font(trailItalic(34)).foregroundStyle(amber).monospacedDigit()
                    }.frame(maxWidth:.infinity)
                    campStep(1,"+"); campStep(10,"+10")
                }
                Text(distance(simd_distance(site.arrival,s.position))+" to the road   ·   "+distance(simd_distance(site.arrival,site.table))+" to the table")
                    .font(face(15)).foregroundStyle(paper.opacity(0.87))
            }.padding(15).background(fir,in:RoundedRectangle(cornerRadius:13))
            HStack(spacing:8) {
                action(s.pin==site.table ? "Clear pin":"Pin site") {
                    if s.pin==site.table { s.choose(nil) } else { s.mark(site.table) }
                }
                action(s.walking ? "Walk here":"Drive here",primary:true) {
                    if s.visitCamp(site.number-1) { s.dismissMap() }
                }
            }
            Text("Jump to a group").font(face(16)).foregroundStyle(mint).padding(.top,5)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:4),spacing:7) {
                ForEach(0..<8,id:\.self) { i in
                    let a = i*16+1, b = min(a+15,s.camps.count)
                    let selected = (a...b).contains(site.number)
                    Button { s.focusCamp(a-1) } label: {
                        Text("\(a)–\(b)").font(face(15)).frame(maxWidth:.infinity,minHeight:35)
                            .foregroundStyle(selected ? spruce:paper).background(selected ? amber:fir,in:RoundedRectangle(cornerRadius:10))
                    }
                }
            }
            HStack(spacing:8) {
                action((state.pad ? state.buttonLabel(.l3):"U")+"   Previous spot") { s.mapKey(.l3) }.disabled(s.previous==nil)
                action("Whole map") { s.openMap() }
            }.padding(.top,4)
        }
    }
    private func campStep(_ delta:Int,_ title:String) -> some View {
        Button { s.stepCamp(delta) } label: {
            Text(title).font(face(18)).frame(width:56,height:42).background(spruce,in:RoundedRectangle(cornerRadius:10))
        }
    }
    @ViewBuilder private var journal: some View {
        HStack {
            Text("Lost & Found").font(trailItalic(26))
            Spacer()
            Button { s.toggleRadio() } label: {
                Label(s.book.quiet ? "Radio off":"Radio on",systemImage:s.book.quiet ? "speaker.slash.fill":"antenna.radiowaves.left.and.right")
                    .font(face(15)).foregroundStyle(mint)
            }
        }
        HStack(spacing:8) {
            score("Bag",s.book.bag); score("Returned",s.book.returned)
            score("Stamps",s.book.stamps); score("Best haul",s.book.best)
        }
        Label((s.requested ? "Packed  ·  ":"Request  ·  ")+ExploreSession.names[s.request]+"     +1 stamp",systemImage:"star.fill")
            .font(face(16)).foregroundStyle(amber)
        ForEach(s.mapRows.indices,id:\.self) { i in
            let id = s.mapRows[i], desk = id == ExploreSession.desk
            let note = desk ? "\(s.book.bag) to return":s.sites[id].title
            row(s.menuIndex==i,desk ? "R":"\(i+1)",s.title(id),note,distance(simd_distance(s.point(id),s.position))) {
                s.selectHint(i)
            }
        }
        HStack(spacing:8) {
            let active = s.selectedHint != nil && (s.target == s.selectedHint || (s.selectedHint == ExploreSession.desk && s.destination == s.window))
            action(active ? "Stop tracking":"Track",primary:true) { s.trackHint(nearby:false) }
            action("Start nearby") { s.trackHint(nearby:true) }
        }
        HStack(spacing:8) {
            ForEach(0..<3,id:\.self) { i in
                let n = s.book.awards[i]
                HStack(spacing:6) {
                    Image(systemName:patchArt[i]).font(.system(size:15,weight:.bold)).frame(width:32,height:32)
                        .background(n>0 ? amber:fir,in:Circle()).foregroundStyle(n>0 ? spruce:paper.opacity(0.45))
                        .overlay(Circle().strokeBorder(n>0 ? spruce:mint.opacity(0.45),style:StrokeStyle(lineWidth:1,dash:[3,2])).padding(3))
                    VStack(alignment:.leading,spacing:2) {
                        Text(s.patches[i]).font(face(13))
                        Text(n==0 ? "Locked":"×\(n)").font(face(12)).foregroundStyle(mint)
                    }.lineLimit(1).minimumScaleFactor(0.78)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        Text(pocketText).font(face(14)).foregroundStyle(paper.opacity(0.87)).lineLimit(2).minimumScaleFactor(0.75)
    }
    private var pocketText: String {
        if s.recovered { return "Your journal was restored from backup." }
        let contents = s.book.pockets.indices.compactMap { i in
            s.book.pockets[i] == 0 ? nil : ExploreSession.names[i]+" ×\(s.book.pockets[i])"
        }
        if !contents.isEmpty { return contents.joined(separator:"  ·  ") }
        return "\(s.book.next) more stamp\(s.book.next == 1 ? "":"s") to the next patch. Follow the rings to fill your bag."
    }
    private var patchArt: [String] {
        if s.stop.code == "OLYM" { return ["leaf.fill","tree.fill","drop.fill"] }
        if s.stop.code == "YOSE" { return ["mountain.2.fill","camera.macro","water.waves"] }
        return ["sun.max.fill","mountain.2.fill","tree.fill"]
    }
    private func score(_ name: String,_ count: Int) -> some View {
        VStack(spacing:1) {
            Text("\(count)").font(trailItalic(21)).foregroundStyle(amber)
            Text(name).font(face(13))
        }.frame(maxWidth:.infinity).padding(.vertical,5).background(fir,in:RoundedRectangle(cornerRadius:10))
    }
}

private struct VisitChart: View {
    typealias Point = ExploreSession.Point
    let s: ExploreSession
    let state: Dashboard
    var body: some View {
        ZStack(alignment:.bottomTrailing) {
            ChartInput(session:s)
            if s.atlasOpen, let atlas = s.atlas {
                RegionChart(s:s,atlas:atlas,heading:s.driver?.pose.heading ?? state.heading).allowsHitTesting(false)
            } else {
            Canvas { ctx,size in
                let area = Path(CGRect(origin:.zero,size:size))
                ctx.clip(to:area)
                ctx.fill(area,with:.color(fir))
                let b = s.chartBounds
                let box = CGRect(origin:place(Point(b.x,b.y)),size:CGSize(width:b.z*s.mapScale,height:b.w*s.mapScale))
                if let chart = s.localChart(state.image) { ctx.draw(Image(decorative:chart,scale:1),in:box) }
                if !s.isWalk {
                    for road in s.jumboRoads {
                        trace(&ctx,road,spruce.opacity(0.58),max(2.8,s.mapScale*4.2))
                        trace(&ctx,road,paper,max(1.5,s.mapScale*3.4))
                    }
                }
                trace(&ctx,s.trail,paper.opacity(0.90),4.5,closed:true)
                trace(&ctx,s.trail,vermilion,2.6,closed:true)
                trace(&ctx,s.trailHistory,Color(red:0,green:0.51,blue:0.48),3.2)
                if s.campsOpen, let site = s.campsite {
                    trace(&ctx,[site.table,site.arrival],spruce,2.8)
                    let p = place(site.arrival)
                    let dot = Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10))
                    ctx.fill(dot,with:.color(mint)); ctx.stroke(dot,with:.color(spruce),lineWidth:2)
                } else if let hint = s.selectedHint { pointer(&ctx,s.point(hint),pin:false) }
                else if let goal = s.destination { pointer(&ctx,goal,pin:s.pin != nil) }
                let items = s.annotations()
                for item in items { leader(&ctx,item) }
                for item in items.reversed() { badge(&ctx,item) }
                arrow(&ctx)
                if let cursor = s.cursor {
                    let ring = Path(ellipseIn:CGRect(x:cursor.x-9,y:cursor.y-9,width:18,height:18))
                    ctx.stroke(ring,with:.color(spruce),lineWidth:5)
                    ctx.stroke(ring,with:.color(.white),lineWidth:2.6)
                    ctx.fill(Path(ellipseIn:CGRect(x:cursor.x-2.5,y:cursor.y-2.5,width:5,height:5)),with:.color(spruce))
                }
            }.allowsHitTesting(false)
            }
            VStack(alignment:.leading) {
                Text("N ↑").font(face(14)).padding(.horizontal,10).padding(.vertical,7).background(spruce.opacity(0.9),in:Capsule())
                Spacer()
                if s.atlasOpen {
                    let m = 100/s.mapScale
                    let unit = pow(10,floor(log10(m)))
                    let length = floor(m/unit)*unit
                    HStack(spacing:8) {
                        Rectangle().frame(width:length*s.mapScale,height:2)
                        Text(distance(length)).font(face(13)).monospacedDigit()
                    }.padding(.horizontal,10).padding(.vertical,7).background(spruce.opacity(0.9),in:Capsule())
                } else if let walk = s.activeWalk {
                    let p = s.cursor.map(s.unproject) ?? s.pin ?? s.position
                    let geo = walk.coordinates(s.ground.toRegion(p))
                    Text(String(format:"%.5f° N   %.5f° W",abs(geo.x),abs(geo.y)))
                        .font(face(13)).monospacedDigit().padding(.horizontal,10).padding(.vertical,7)
                        .background(spruce.opacity(0.9),in:Capsule())
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(11).allowsHitTesting(false)
            HStack(spacing:1) {
                if s.atlasOpen { tool("location.fill","Find me") { s.findMe() } }
                tool("minus","Zoom out") { s.mapZoom(-1) }
                Button { s.resetMap() } label: {
                    Text(String(format:s.mapLevel>10 ? "%.0f×":"%.1f×",s.mapLevel)).font(face(15)).monospacedDigit().frame(width:53,height:36)
                }.accessibilityLabel("Reset map")
                tool("plus","Zoom in") { s.mapZoom(1) }
            }.padding(3).background(spruce.opacity(0.93),in:Capsule()).padding(9)
        }.frame(width:551,height:495).background(fir).clipShape(RoundedRectangle(cornerRadius:15))
    }
    private func tool(_ symbol:String,_ name:String,action:@escaping ()->Void) -> some View {
        Button(action:action) { Image(systemName:symbol).font(.system(size:15,weight:.black)).frame(width:36,height:36) }
            .accessibilityLabel(name)
    }
    private func place(_ p:Point)->CGPoint { cg(s.project(p)) }
    private func cg(_ p: Point) -> CGPoint { CGPoint(x:p.x,y:p.y) }
    private func trace(_ ctx:inout GraphicsContext,_ points:[Point],_ color:Color,_ width:CGFloat,closed:Bool=false) {
        guard let p = points.first else { return }
        var path = Path()
        path.move(to:place(p))
        for q in points.dropFirst() { path.addLine(to:place(q)) }
        if closed { path.closeSubpath() }
        ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    private func pointer(_ ctx:inout GraphicsContext,_ goal:Point,pin:Bool) {
        let spot = place(goal)
        var path = Path()
        path.move(to:place(s.position)); path.addLine(to:spot)
        ctx.stroke(path,with:.color(spruce),style:StrokeStyle(lineWidth:2,dash:[5,4]))
        if pin {
            let ring = Path(ellipseIn:CGRect(x:spot.x-7,y:spot.y-7,width:14,height:14))
            ctx.fill(ring,with:.color(vermilion)); ctx.stroke(ring,with:.color(.white),lineWidth:2)
        }
    }
    private func leader(_ ctx:inout GraphicsContext,_ item:ExploreSession.Annotation) {
        var p = Path()
        p.move(to:cg(item.anchor)); p.addLine(to:cg(item.center))
        ctx.stroke(p,with:.color(paper),lineWidth:3)
        ctx.stroke(p,with:.color(spruce),lineWidth:1.35)
        if item.isName {
            let dot = Path(ellipseIn:CGRect(x:item.anchor.x-3,y:item.anchor.y-3,width:6,height:6))
            ctx.fill(dot,with:.color(spruce)); ctx.stroke(dot,with:.color(paper),lineWidth:1.4)
        }
    }
    private func badge(_ ctx:inout GraphicsContext,_ item:ExploreSession.Annotation) {
        let at = cg(item.center)
        if item.isName {
            let p = item.center-item.half
            let b = CGRect(x:p.x,y:p.y,width:2*item.half.x,height:2*item.half.y)
            let selected = item.camp != nil && item.camp == s.selectedCamp
            let shape = Path(roundedRect:b,cornerRadius:7)
            ctx.fill(shape,with:.color(selected ? amber:spruce.opacity(0.92)))
            if selected { ctx.stroke(shape,with:.color(.white),lineWidth:2) }
            ctx.draw(Text(item.label).font(face(12)).foregroundColor(selected ? spruce:paper),at:at)
            return
        }
        let i = item.index, selected = s.menuIndex==i
        let id = s.journalOpen ? s.mapRows[i]:nil
        let desk = id == ExploreSession.desk
        let special = id.map { $0 >= 0 && s.kind($0)==s.request && !s.requested } ?? s.visited.contains(i)
        let tint = desk ? spruce:special ? mint:amber
        let r:Double = selected ? 15:12
        let circle = Path(ellipseIn:CGRect(x:at.x-r,y:at.y-r,width:2*r,height:2*r))
        ctx.fill(circle,with:.color(tint))
        ctx.stroke(circle,with:.color(selected ? .white:spruce),lineWidth:selected ? 3:1.5)
        ctx.draw(Text(desk ? "R":"\(i+1)").font(face(15)).foregroundColor(desk ? paper:spruce),at:at)
    }
    private func arrow(_ ctx:inout GraphicsContext) {
        var draw = ctx
        let pin = place(s.position)
        draw.translateBy(x:pin.x,y:pin.y)
        draw.rotate(by:.radians(s.driver?.pose.heading ?? state.heading))
        var arrow = Path()
        arrow.move(to:CGPoint(x:0,y:-13)); arrow.addLine(to:CGPoint(x:9,y:10))
        arrow.addLine(to:CGPoint(x:0,y:6)); arrow.addLine(to:CGPoint(x:-9,y:10)); arrow.closeSubpath()
        draw.stroke(arrow,with:.color(.white),style:StrokeStyle(lineWidth:4,lineJoin:.round))
        draw.fill(arrow,with:.color(.blue))
    }
}

/// The map lives in a scaled SwiftUI panel. Convert window points in AppKit
/// before hit testing, so trackpad and mouse stay aligned at any window size.
private struct ChartInput: NSViewRepresentable {
    let session: ExploreSession
    func makeNSView(context: Context) -> InputView { InputView() }
    func updateNSView(_ view: InputView,context: Context) { view.session = session }
    final class InputView: NSView {
        typealias Point = ExploreSession.Point
        weak var session: ExploreSession?
        private var down = Point.zero
        private var prior = Point.zero
        private var dragging = false
        override var isFlipped: Bool { true }
        private func pixel(_ event:NSEvent) -> Point {
            let p = convert(event.locationInWindow,from:nil)
            return Point(p.x/max(1,bounds.width),p.y/max(1,bounds.height))*ExploreSession.chartSize
        }
        override func mouseDown(with event:NSEvent) {
            down = pixel(event); prior = down; dragging = false
        }
        override func mouseDragged(with event:NSEvent) {
            let point = pixel(event)
            if !dragging && simd_distance(point,down)<4.5 { return }
            dragging = true
            session?.mapPan(point-prior)
            prior = point
        }
        override func mouseUp(with event:NSEvent) {
            let p = pixel(event)
            guard !dragging, p.x>=0, p.y>=0, p.x<551, p.y<495 else { return }
            session?.selectMap(p,travel:event.modifierFlags.contains(.control))
        }
        override func rightMouseDown(with event:NSEvent) {
            session?.selectMap(pixel(event),travel:true)
        }
        override func otherMouseDown(with event:NSEvent) {
            if event.buttonNumber==2 { session?.resetMap() }
        }
        override func scrollWheel(with event:NSEvent) {
            let y = event.scrollingDeltaY
            guard y != 0 else { return }
            let delta = event.hasPreciseScrollingDeltas ? max(-1,min(1,y/55)):(y>0 ? 1.0:-1.0)
            session?.mapZoom(delta,at:pixel(event))
        }
        override func magnify(with event:NSEvent) {
            session?.mapZoom(log(max(0.1,1+event.magnification))/log(1.55),at:pixel(event))
        }
    }
}
