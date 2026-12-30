import SwiftUI

private let pine = Sunset.plum
private let spruce = Sunset.mulberry
private let ink = Sunset.night
private let paper = Sunset.birch
private let sand = Sunset.apricot
private let sun = Sunset.marigold
private let moss = Sunset.apricot
private func deskFont(_ size: CGFloat) -> Font { Sunset.sans(size) }
private func fast(_ size: CGFloat) -> Font { Sunset.action(size) }

/// One dispatcher for pointer, accessibility and controller focus.
struct Choice<Content:View>: View {
    let state: Dashboard
    let index: Int
    let content: Content
    init(_ state: Dashboard, _ index: Int, @ViewBuilder content: () -> Content) {
        self.state=state; self.index=index; self.content=content()
    }
    var body:some View {
        Button { state.click(index) } label: { content.contentShape(Rectangle()) }
            .buttonStyle(SunsetPress()).focusable(false)
            .onHover { if $0 { state.hover(index) } }
            .accessibilityAddTraits(state.focus == index ? [.isSelected]:[])
    }
}

// Coordinates in each 1536 × 1024 front drawing. The marks stay on the
// printed buttons even when the system reports a different button order.
private extension PadKind {
    var indicators: [(PadKey,CGFloat,CGFloat,CGFloat)] {
        let points: [(CGFloat,CGFloat,CGFloat)]
        switch self {
        case .compact,.zero2: return []
        case .pro3:
            points = [(1166,390,53),(1279,290,53),(1050,290,53),(1166,190,53),
                      (697,286,44),(837,286,44),(557,505,95),(973,505,95),
                      (371,209,37),(371,373,37),(290,291,37),(450,291,37)]
        case .bitdo:
            points = [(1208,554,64),(1338,444,64),(1065,444,64),(1205,335,64),
                      (660,436,46),(810,436,46),(548,662,100),(974,662,100),
                      (331,361,37),(331,524,37),(247,442,37),(418,442,37)]
        case .ps5:
            points = [(1204,400,52),(1303,301,52),(1104,301,52),(1204,202,52),
                      (441,154,35),(1093,154,35),(550,501,95),(982,501,95),
                      (332,225,39),(332,375,39),(257,300,39),(407,300,39)]
        case .ps4:
            points = [(1215,398,51),(1314,300,51),(1116,300,51),(1215,201,51),
                      (485,158,35),(1051,158,35),(544,507,94),(990,507,94),
                      (325,226,39),(325,370,39),(253,298,39),(397,298,39)]
        case .nintendo:
            points = [(1124,394,54),(1216,299,54),(1031,298,54),(1123,205,54),
                      (606,198,36),(929,198,36),(407,295,96),(943,507,96),
                      (570,415,35),(570,560,35),(499,488,35),(642,488,35)]
        case .switch2:
            points = [(1146,401,57),(1247,305,57),(1044,305,57),(1146,209,57),
                      (595,203,36),(938,203,36),(383,298,95),(938,506,95),
                      (562,424,35),(562,576,35),(488,499,35),(637,499,35)]
        case .xbox,.generic:
            points = [(1126,396,54),(1220,300,54),(1032,298,54),(1125,203,53),
                      (664,292,36),(871,292,36),(408,295,94),(943,510,94),
                      (581,454,31),(581,603,31),(505,529,31),(654,529,31)]
        }
        var keys: [PadKey] = eastA ? [.back,.accept,.north,.west] : [.accept,.back,.west,.north]
        keys += [.map,.menu,.l3,.r3,.up,.down,.left,.right]
        return zip(keys,points).map { ($0,$1.0,$1.1,$1.2) }
    }
}

struct Overlay: View {
    let state: Dashboard
    private var photo: String { state.course.photo }
    private var focus: Int { state.focus }
    private func cover(_ file:String) -> some View {
        GeometryReader { g in
            artwork(file).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped()
        }
    }
    var body: some View {
        ZStack {
            if let panel = state.outings.panel {
                switch panel {
                case .roads: RoadTripsView(state:state,trips:state.outings.trips,thumbnail:artwork)
                case .book:
                    if let book = state.fieldbook { FieldbookView(state:state,book:book) }
                default: OutingMenu(state:state,outing:state.outings)
                }
            } else if state.outings.replay.active && state.mode == .driving {
                ReplayHUD(state:state,outing:state.outings)
            } else {
                currentScreen
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(paper)
            .font(deskFont(19)).buttonStyle(.plain)
    }

    @ViewBuilder private var currentScreen: some View {
            switch state.mode {
            case .desk: SunsetHome(state:state)
            case .destinations: SunsetExplore(state:state)
            case .setup: SunsetSetup(state:state)
            case .courses: SunsetCourses(state:state)
            case .crossing:
                if let ride=state.ferry,!ride.clean { ferryHUD(ride) }
            case .driving, .finish:
                RaceOverlay(state:state)
                if state.mode == .driving && state.explore != nil && !state.hideHUD && state.cameraInfo == nil {
                    FreestyleToast(state:state,score:state.outings.score)
                }
            case .map:
                if state.race != nil { RaceOverlay(state:state) }
                else {
                    Color.black.opacity(0.44)
                    ExploreMap(state:state)
                }
            case .studio:
                if !state.hideHUD { studio }
            case .loading where state.tripLeg(state.opening) != nil:
                if let leg=state.tripLeg(state.opening) { tripArrival(leg) }
            default:
                if state.mode == .paused { Color.black.opacity(0.48) }
                else { Sunset.panel; TrailLines() }
                GeometryReader { g in
                    let scale = min(g.size.width/1180,g.size.height/736)
                    screens.frame(width:1180,height:736)
                        .scaleEffect(scale).position(x:g.size.width*0.5,y:g.size.height*0.5)
                }
            }
    }

    private func ferryHUD(_ ride:FerryRide) -> some View {
        GeometryReader { g in
            let unit=min(g.size.width/1180,g.size.height/660)
            HStack(spacing:17) {
                SunsetIcon("ferry.fill",33,plain:true).foregroundStyle(sun)
                VStack(alignment:.leading,spacing:3) {
                    Text("Coupeville to Port Townsend").font(fast(24))
                    Text("Washington  ·  Next stop  ·  Olympic National Park").font(deskFont(15)).foregroundStyle(sand)
                }
                Spacer()
                Text(ride.angle.name).font(deskFont(17)).foregroundStyle(sand)
                SunsetCommand(title:"Continue",shortcut:state.ok,primary:true) { state.input(.accept) }
            }.padding(.horizontal,24).frame(width:1004,height:80)
                .background(pine.opacity(0.92),in:RoundedRectangle(cornerRadius:22))
                .scaleEffect(unit).position(x:g.size.width/2,y:g.size.height-70*unit)
        }
    }

    // Replace the loading card during a real scene change. No extra input,
    // minimum screen time, or inter-park road is inserted into a race.
    private func tripArrival(_ leg:Dashboard.TripLeg) -> some View {
        let exploring = state.opening == .explore
        let c=leg.course
        let place=leg.trip.stops[leg.index].caption.place
        let image=exploring ? state.exploreArt : (c.code=="GRSM" ? "SMKY-2.webp":c.photo)
        let detail=exploring ? c.title+"  ·  "+state.visitModes[state.visitMode] :
            (c.isStage ? "Stage" : "3 laps")+"  ·  "+c.trail
        return ZStack {
            cover(image)
            LinearGradient(stops:[.init(color:.clear,location:0.37),
                                  .init(color:pine.opacity(0.67),location:0.72),
                                  .init(color:pine,location:1)],startPoint:.top,endPoint:.bottom)
            GeometryReader { g in
                let unit=min(g.size.width/1180,g.size.height/660)
                VStack(alignment:.leading,spacing:0) {
                    HStack(spacing:12) {
                        SunsetIcon(["far-west-texas","mojave-madness"].contains(leg.trip.id) ? "sun.max.fill":leg.trip.id=="island-time" ? "water.waves":"leaf.fill",28,plain:true).foregroundStyle(sun)
                        Text(leg.trip.name.uppercased()).tracking(1.3)
                        Text("·  "+leg.label).foregroundStyle(sand)
                    }.font(deskFont(17)).padding(.horizontal,20).frame(height:46)
                        .background(pine.opacity(0.94),in:Capsule())
                    Spacer()
                    Text(place.uppercased()).font(Sunset.trail(18)).tracking(Sunset.Face.trail.tracking(18))
                        .lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(sun)
                    SunsetTitle(text:state.loading,size:69)
                        .frame(height:85,alignment:.leading).padding(.bottom,7)
                    Text(detail).font(deskFont(24)).lineLimit(1).minimumScaleFactor(0.65)
                    HStack(spacing:0) {
                        ForEach(leg.trip.stops.indices,id:\.self) { i in
                            let active=i==leg.index
                            let stop=leg.trip.stops[i]
                            let title=Course.all.first(where:{ $0.code==stop.race })?.title ?? stop.name
                            if i>0 { Rectangle().fill(paper.opacity(0.42)).frame(height:2).padding(.horizontal,18) }
                            HStack(spacing:9) {
                                Text(String(i+1)).font(deskFont(16)).frame(width:29,height:29)
                                    .foregroundStyle(active ? pine:paper)
                                    .background(active ? sun:.clear,in:Circle())
                                    .overlay(Circle().strokeBorder(active ? sun:paper.opacity(0.7),lineWidth:2))
                                Text(title).font(deskFont(18)).lineLimit(1)
                                    .foregroundStyle(active ? sun:paper.opacity(0.9))
                            }.fixedSize()
                        }
                    }.padding(.top,35)
                }.frame(width:1060,height:g.size.height/unit-86,alignment:.leading)
                    .scaleEffect(unit).position(x:g.size.width*0.5,y:g.size.height*0.5)
            }
        }
    }

    @ViewBuilder private var screens: some View {
        switch state.mode {
        case .loading:
            ZStack {
                if state.opening == .launchRace { cover(photo) }
                else {
                    SunsetLandscape()
                    SunsetSign(width:705).offset(y:-60)
                }
                LinearGradient(colors:[.clear,pine.opacity(0.04),pine],startPoint:.top,endPoint:.bottom)
                VStack { Spacer(); HStack(spacing:20) {
                    ProgressView().controlSize(.large).colorScheme(.dark)
                    Text("Opening "+state.loading+"…").font(fast(38)).lineLimit(1).minimumScaleFactor(0.72)
                }.padding(.horizontal,42).padding(.bottom,55) }
            }
        case .lobby: lobby
        case .drivers: drivers
        case .settings: SunsetSettings(state:state)
        case .paused: SunsetPause(state:state)
        case .controls: SunsetControls(state:state)
        case .guide: ItemGuide(state:state)
        case .tester: controllerTest
        case .failed(let problem):
            VStack(spacing:24) {
                SunsetIcon("exclamationmark.triangle.fill",67,plain:true).foregroundStyle(sun)
                Text("Couldn’t start the drive").font(fast(46))
                Text(problem).multilineTextAlignment(.center).frame(maxWidth:720)
                action(0,"Return to desk",icon:"arrow.uturn.left").frame(width:320)
            }
        default: EmptyView()
        }
    }

    private func key(_ text:String, _ label:String) -> some View {
        HStack(spacing:9) {
            Text(text).font(deskFont(16)).foregroundStyle(ink).padding(.horizontal,9)
                .frame(minWidth:28,minHeight:27).background(paper,in:RoundedRectangle(cornerRadius:7))
            Text(label).font(deskFont(17))
        }
    }
    private func footer() -> some View {
        SunsetBack(action:state.goBack)
    }
    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(deskFont(16)).tracking(2.2).foregroundStyle(sun)
    }
    private func heading(_ title:String, _ caption:String, icon:String) -> some View {
        HStack(spacing:15) {
            SunsetIcon(icon,38)
            Text(title).font(fast(49))
            Spacer()
            label(caption)
        }.frame(height:74)
    }
    private func action(_ i:Int,_ label:String,icon:String,height:CGFloat = 58) -> some View {
        SunsetActionRow(state:state,index:i,title:label,icon:icon,height:height)
    }
    private var drivers: some View {
        VStack(spacing:12) {
            heading("Choose a driver","\(focus+1)  /  12",icon:"steeringwheel")
            HStack(spacing:32) {
                VStack(spacing:4) {
                    ZStack {
                        Circle().fill(sun).frame(width:356).overlay(Circle().stroke(sand,lineWidth:6))
                        artwork("kart_\(focus).webp").resizable().scaledToFit().frame(width:425,height:382).shadow(color:.black.opacity(0.4),radius:19,y:20)
                    }
                    Text(ParkGeometry.driverNames[focus]).font(fast(53))
                    Text(Dashboard.species[focus]).font(deskFont(22)).foregroundStyle(moss)
                }.frame(width:456)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:13),count:4),spacing:13) {
                    ForEach(0..<12,id:\.self) { i in
                        Choice(state,i) {
                            VStack(spacing:0) {
                                artwork("face_\(i).webp").resizable().scaledToFit().padding(.horizontal,8).padding(.top,7).frame(height:107)
                                Text(ParkGeometry.driverNames[i]).font(fast(20)).frame(height:37)
                            }.frame(maxWidth:.infinity).foregroundStyle(focus == i ? ink:paper)
                                .background(focus == i ? sun:spruce,in:RoundedRectangle(cornerRadius:17))
                                .overlay(RoundedRectangle(cornerRadius:17).strokeBorder(focus == i ? paper:paper.opacity(0.12),lineWidth:focus == i ? 3:1.5))
                                .scaleEffect(focus == i ? 1.06:1)
                        }
                    }
                }
            }
            Spacer()
            HStack {
                footer()
                Spacer()
                SunsetCommand(title:"Inspect kart",shortcut:state.pad ? state.buttonLabel(.north):"Z") { state.click(focus,.north) }
                Button { state.click(focus) } label: { SunsetCTA(title:"Select driver",height:43) }
                    .buttonStyle(SunsetPress()).focusable(false).padding(.leading,12)
            }
        }.padding(.horizontal,53).padding(.vertical,28)
    }
    private var studio: some View {
        let names = DriverActing.cueNames
        let index = state.studioCue.flatMap { names.indices.contains($0) ? $0 : nil }
        return VStack {
            HStack(spacing:16) {
                VStack(alignment:.leading) {
                    label("Model Studio")
                    Text(state.name).font(fast(32))
                }
                Spacer()
                Button { state.cycleCue(1) } label: {
                    HStack(spacing:9) {
                        SunsetIcon("theatermasks.fill",25,plain:true).foregroundStyle(sun)
                        VStack(alignment:.leading,spacing:2) {
                            Text(index.map { "GESTURE  \($0+1) / \(names.count)" } ?? "GESTURES")
                                .font(deskFont(12)).tracking(1.1).foregroundStyle(moss)
                            Text(index.map { names[$0] } ?? "Auto preview")
                                .font(fast(21)).lineLimit(1).minimumScaleFactor(0.85)
                        }.frame(width:127,alignment:.leading)
                        SunsetIcon("chevron.right",15,plain:true)
                    }.padding(.horizontal,12).frame(height:60)
                        .background(spruce,in:RoundedRectangle(cornerRadius:13))
                        .contentShape(Rectangle())
                }.focusable(false).accessibilityLabel("Next gesture")
                    .accessibilityValue(index.map { names[$0] } ?? "Auto preview")
                SunsetBack(title:"Close",size:18) { state.command(.desk) }
            }.padding(20).background(pine.opacity(0.85),in:RoundedRectangle(cornerRadius:20))
            Spacer()
            Text(StudioRig.details[state.studioDetail]+"   ·   "+StudioRig.angles[state.studioIndex])
                .font(fast(21)).padding(.horizontal,24).padding(.vertical,12).background(pine.opacity(0.9),in:Capsule())
        }.padding(22)
    }
}

extension Overlay {
    private func stick(_ title:String, _ v: SIMD2<Float>) -> some View {
        VStack(spacing:8) {
            ZStack {
                Circle().strokeBorder(moss.opacity(0.6),lineWidth:2)
                Rectangle().frame(width:1).opacity(0.3)
                Rectangle().frame(height:1).opacity(0.3)
                Circle().fill(sun).frame(width:22,height:22)
                    .offset(x:CGFloat(v.x)*49,y:-CGFloat(v.y)*49)
            }.frame(width:120,height:120)
            Text(title).font(deskFont(16))
        }
    }
    private func padButton(_ live:Bool, _ key:PadKey, _ label:String, _ width:CGFloat = 49, _ height:CGFloat = 49) -> some View {
        let active = live && state.reading.keys.contains(key)
        return Text(label).font(deskFont(height < 40 ? 14:21)).foregroundStyle(active ? ink:paper)
            .frame(width:width,height:height)
            .background(active ? sun:pine,in:RoundedRectangle(cornerRadius:width == height ? 25:10))
            .overlay(RoundedRectangle(cornerRadius:width == height ? 25:10).stroke(active ? paper:ink,lineWidth:2))
            .compositingGroup().shadow(color:ink.opacity(0.3),radius:0,y:active ? 0:4)
            .accessibilityValue(active ? "Pressed":"Released")
    }
    private func compactFace(_ model:PadKind, live:Bool) -> some View {
        let flipped = model.eastA
        return ZStack {
            HStack {
                padButton(live,.lb,"L",119,40)
                Spacer()
                padButton(live,.rb,"R",119,40)
            }.padding(.horizontal,36).offset(y:-120)
            RoundedRectangle(cornerRadius:85).fill(paper).frame(height:202)
                .overlay(RoundedRectangle(cornerRadius:85).stroke(sand,lineWidth:5))
            HStack(spacing:0) {
                ZStack {
                    RoundedRectangle(cornerRadius:9).fill(pine).frame(width:43,height:137)
                    RoundedRectangle(cornerRadius:9).fill(pine).frame(width:137,height:43)
                    ForEach([PadKey.up,.right,.down,.left],id:\.self) { key in
                        let down = live && state.reading.keys.contains(key)
                        SunsetIcon("arrowtriangle."+key.rawValue+".fill",21,plain:true)
                            .foregroundStyle(down ? sun:paper)
                            .offset(x:key == .left ? -47:key == .right ? 47:0,
                                    y:key == .up ? -47:key == .down ? 47:0)
                    }
                }.frame(width:155)
                Spacer()
                HStack(spacing:8) {
                    padButton(live,.map,"Select",65,30)
                    padButton(live,.menu,"Start",61,30)
                }.offset(y:26)
                Spacer()
                ZStack {
                    padButton(live,flipped ? .west:.north,flipped ? "X":"Y").offset(y:-48)
                    padButton(live,flipped ? .accept:.back,flipped ? "A":"B").offset(x:48)
                    padButton(live,flipped ? .back:.accept,flipped ? "B":"A").offset(y:48)
                    padButton(live,flipped ? .north:.west,flipped ? "Y":"X").offset(x:-48)
                }.frame(width:155)
            }.padding(.horizontal,24)
        }.frame(width:522,height:260)
    }
    private var compactTest: some View {
        HStack(spacing:53) {
            VStack(spacing:21) {
                compactFace(state.padKind,live:true)
                Text(state.padKind.title).font(fast(28))
                Text("Press a button to see it light up.").foregroundStyle(moss)
            }
            VStack(alignment:.leading,spacing:17) {
                label("Driving & exploring")
                key("D-pad","Drive, walk or fly")
                key("A / B","Gas / brake and reverse")
                key("Y","Boost")
                key("L / R","Jump or trick in Explore")
                key("Select + A","Step out or get in")
                key("Select + hold X","Free camera")
                key("X + D-pad","Look on foot or in flight")
                key("Select / Start","Map / pause")
            }.frame(width:392,alignment:.leading)
        }.frame(maxWidth:.infinity)
    }
    private func padFront(_ model:PadKind, width:CGFloat, live:Bool = false) -> some View {
        let scale = width/1536
        return ZStack {
            if model.isCompact {
                compactFace(model,live:live).scaleEffect(width/545)
            } else {
                artwork(model.rawValue+"-front.webp").resizable().scaledToFit()
                if live {
                    ForEach(model.indicators,id:\.0) { point in
                        if state.reading.keys.contains(point.0) {
                            let size = point.3*2*scale+4
                            Circle().fill(sun).blendMode(.multiply)
                                .overlay(Circle().stroke(sun,lineWidth:4))
                                .overlay(Circle().stroke(ink,lineWidth:1.5).padding(-2))
                                .frame(width:size,height:size)
                                .position(x:point.1*scale,y:point.2*scale)
                        }
                    }
                }
            }
        }.frame(width:width,height:width*2/3)
    }

    private var padCaption: String {
        guard state.padName != nil else { return "Waiting for a controller" }
        let count = state.devices.filter { !$0.isEmpty }.count
        if state.padSetup == .test && count > 1 {
            return "Pad \(state.testingSeat+1)  /  \(count)  ·  Tap the other D-pad to switch"
        }
        return "Pad \(state.testingSeat+1)  /  \(count) connected"
    }
    private var reportedName: String {
        state.padReportedName ?? state.padName ?? "Connect via Bluetooth or USB"
    }

    private func layoutChoice(_ layout:PadLayout, focus:PadLayout) -> some View {
        let selected = layout == focus, applied = state.padName != nil && state.padLayout == layout
        let fill = selected ? sun : spruce
        return Button { state.applyLayout(layout) } label: {
            Group {
                if let model = layout.model {
                    VStack(spacing:0) {
                        padFront(model,width:174)
                            .frame(maxWidth:.infinity).frame(height:126)
                            .background(Color.white,in:RoundedRectangle(cornerRadius:11))
                        Text(layout.title).font(deskFont(18)).lineLimit(1).minimumScaleFactor(0.85).frame(height:41)
                    }.padding(5).padding(.bottom,-3)
                } else {
                    HStack(spacing:18) {
                        Text("Automatic").font(fast(25))
                        if state.padName != nil {
                            Text(state.padDetected.title).font(deskFont(18)).lineLimit(1)
                            Text("macOS  ·  "+reportedName).font(deskFont(17)).lineLimit(1)
                                .foregroundStyle(selected ? ink:moss)
                        } else { Text(reportedName).font(deskFont(18)) }
                        Spacer()
                        if state.padMatch != nil { Text("Reset button match").font(deskFont(16)) }
                    }.padding(.horizontal,21).padding(.trailing,30).frame(height:62)
                }
            }.foregroundStyle(selected ? ink:paper)
                .background(fill,in:RoundedRectangle(cornerRadius:15))
                .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(selected ? paper:paper.opacity(0.2),lineWidth:selected ? 2.5:1))
                .overlay(alignment:layout == .automatic ? .trailing:.topTrailing) {
                    if applied {
                        SunsetIcon("checkmark.circle.fill",23,plain:true)
                            .foregroundStyle(ink).background(sun,in:Circle()).padding(11)
                    }
                }
        }.focusable(false)
            .onHover { if $0 { state.hoverLayout(layout) } }
            .accessibilityLabel(layout.title)
            .accessibilityValue(applied ? "Selected":"")
    }
    private func layoutHint(_ layout:PadLayout) -> String {
        guard let model = layout.model else { return "Use the layout detected by macOS" }
        if model.isPS { return "× at the bottom  ·  ○ on the right" }
        if model == .generic { return "Use Match buttons to set the printed order" }
        let buttons = model.eastA ? "A on the right  ·  B at the bottom" : "A at the bottom  ·  B on the right"
        return model.isCompact ? "D-pad only  ·  "+buttons : buttons
    }
    private func layoutPicker(_ focus:PadLayout) -> some View {
        VStack(spacing:16) {
            heading("Choose controller",padCaption,icon:"gamecontroller.fill")
            layoutChoice(.automatic,focus:focus)
            Grid(horizontalSpacing:14,verticalSpacing:15) {
                ForEach(0..<2,id:\.self) { row in
                    GridRow {
                        ForEach(0..<PadLayout.columns,id:\.self) { column in
                            let layout = PadLayout.allCases[1+row*PadLayout.columns+column]
                            layoutChoice(layout,focus:focus)
                        }
                    }
                }
            }
            Spacer(minLength:0)
            HStack(spacing:22) {
                Button { state.input(.back) } label: { key(state.back,"Cancel") }.focusable(false)
                Spacer()
                if state.padName != nil {
                    Text(layoutHint(focus)).foregroundStyle(moss).font(deskFont(17))
                    key(state.pad ? "D-pad":"← ↑ ↓ →","Move")
                    Button { state.input(.accept) } label: {
                        key(state.pad ? state.ok+" or "+state.padKind.start : "Enter","Use controller")
                    }.focusable(false)
                } else { Text("Connect a controller to choose its layout.").foregroundStyle(moss) }
            }.frame(height:42)
        }.padding(.horizontal,60).padding(.vertical,39)
    }

    private func matchPicker(_ progress:ButtonMatch) -> some View {
        let step = min(progress.inputs.count,3)
        let current = state.buttonLabel(FaceMap.keys[step])
        return VStack(spacing:15) {
            heading("Match buttons",padCaption,icon:"gamecontroller.fill")
            Spacer()
            HStack(spacing:56) {
                VStack(spacing:18) {
                    padFront(state.padKind,width:430)
                        .frame(width:480,height:330)
                        .background(Color.white,in:RoundedRectangle(cornerRadius:23))
                    Text(state.padName ?? state.padKind.title).font(fast(26)).lineLimit(1)
                }
                VStack(alignment:.leading,spacing:23) {
                    label("Button \(step+1) of 4")
                    Text("Press "+current).font(fast(54))
                    Text("Use the letters or symbols printed on your controller. Release each button before the next one.")
                        .font(deskFont(21)).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                    HStack(spacing:18) {
                        ForEach(FaceMap.keys.indices,id:\.self) { i in
                            let fill = i == step ? sun : i < step ? moss : spruce
                            Text(state.buttonLabel(FaceMap.keys[i])).font(deskFont(31))
                                .frame(width:66,height:66).foregroundStyle(i <= step ? ink:paper)
                                .background(fill,in:Circle())
                                .overlay(alignment:.bottomTrailing) {
                                    if i < step {
                                        SunsetIcon("checkmark.circle.fill",18,plain:true).foregroundStyle(ink)
                                            .background(paper,in:Circle())
                                    }
                                }
                        }
                    }
                    Text(progress.warning.isEmpty ? "All four buttons apply together." : progress.warning)
                        .font(deskFont(18)).foregroundStyle(progress.warning.isEmpty ? moss:sun)
                }.frame(width:437,alignment:.leading)
            }
            Spacer()
            HStack {
                Button { state.input(.menu) } label: { key(state.padKind.start+"  /  Esc","Cancel") }.focusable(false)
                Spacer()
                Button { state.resetButtons() } label: {
                    key(state.padKind.view+"  /  R","Restore default buttons")
                }.focusable(false)
            }.frame(height:42)
        }.padding(.horizontal,60).padding(.vertical,39)
    }
    @ViewBuilder private var controllerTest: some View {
        switch state.padSetup {
        case .test: liveController
        case .choose(let focus): layoutPicker(focus)
        case .match(let progress): matchPicker(progress)
        }
    }

    private var setupActions: some View {
        let pad = state.padKind
        return HStack(spacing:16) {
            Button { state.chooseController() } label: {
                HStack(spacing:15) {
                    Text("Choose controller").font(fast(22))
                    Text(state.padName == nil ? "Tab" : pad.leftShoulder+" + "+pad.shoulder+"  /  Tab")
                        .font(deskFont(16)).padding(.horizontal,9).frame(height:27)
                        .background(paper,in:RoundedRectangle(cornerRadius:7))
                }.padding(.horizontal,18).frame(height:50)
                    .foregroundStyle(ink).background(sun,in:RoundedRectangle(cornerRadius:12))
            }.focusable(false)
            if state.padName != nil {
                Button { state.input(.map) } label: {
                    HStack(spacing:13) {
                        Text("Match buttons").font(fast(22))
                        Text(pad.view+"  /  M").font(deskFont(16)).foregroundStyle(ink)
                            .padding(.horizontal,9).frame(height:27).background(paper,in:RoundedRectangle(cornerRadius:7))
                    }.padding(.horizontal,18).frame(height:50)
                        .background(spruce,in:RoundedRectangle(cornerRadius:12))
                }.focusable(false)
                Spacer()
                Text("macOS  ·  "+reportedName).font(deskFont(17)).lineLimit(1).foregroundStyle(moss)
            } else { Spacer() }
        }
    }
    private var liveController: some View {
        let r = state.reading
        let triggers = [r.triggers.x,r.triggers.y]
        return VStack(spacing:16) {
            heading("Test controller",padCaption,icon:"gamecontroller.fill")
            setupActions
            Spacer(minLength:0)
            if state.padKind.isCompact {
                compactTest
            } else {
                HStack(spacing:50) {
                    VStack(spacing:13) {
                        padFront(state.padName == nil ? .generic:state.padKind,width:432,live:true)
                            .frame(width:490,height:320)
                            .background(Color.white,in:RoundedRectangle(cornerRadius:23))
                        Text(state.padName == nil ? "Connect via Bluetooth or USB" :
                             (state.padLayout == .automatic ? "Automatic  ·  ":"")+state.padKind.title).font(fast(26))
                        Text(state.vibrating ? "Press "+state.buttonLabel(.accept)+" to test vibration" :
                                "Move the sticks and press any button").foregroundStyle(moss)
                    }
                    VStack(spacing:26) {
                        HStack(spacing:60) {
                            stick("Left stick",r.left)
                            stick("Right stick",r.right)
                        }
                        ForEach(0..<2,id:\.self) { i in
                            HStack(spacing:14) {
                                Text(state.buttonLabel(i == 0 ? .lt:.rt)+" trigger").font(deskFont(16)).frame(width:115,alignment:.leading)
                                GeometryReader { g in
                                    Capsule().fill(moss.opacity(0.32))
                                    Capsule().fill(sun).frame(width:g.size.width*CGFloat(triggers[i]))
                                }.frame(height:11)
                                Text("\(Int(triggers[i]*100))%").font(deskFont(15)).frame(width:47,alignment:.trailing)
                            }
                        }
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4),spacing:9) {
                            ForEach(PadKey.allCases,id:\.self) { button in
                                let on = r.keys.contains(button)
                                Text(state.buttonLabel(button)).font(deskFont(14)).frame(maxWidth:.infinity).frame(height:32)
                                    .foregroundStyle(on ? pine:paper).background(on ? sun:spruce,in:RoundedRectangle(cornerRadius:8))
                            }
                        }
                    }.frame(width:438)
                }
            }
            Spacer()
            HStack {
                if state.padName != nil {
                    if state.padMatch != nil { SunsetCaption("Buttons matched",icon:"checkmark.circle.fill",size:20).foregroundStyle(sun) }
                    Text(state.savesLayout ? "Layout saved on this Mac" : "Layout for this connection").foregroundStyle(moss)
                    Spacer()
                }
                Button { state.click(0,.menu) } label: {
                    key(state.padName == nil ? "Esc":state.padKind.start+"  /  Esc","Back to controls")
                }.focusable(false)
            }
        }.padding(.horizontal,60).padding(.vertical,39)
    }
}

private extension Overlay {
    var lobby: some View {
        VStack(spacing:14) {
            heading("Choose players",state.course.title,icon:"rectangle.split.2x1.fill")
            HStack(spacing:22) { player(0); player(1) }
            HStack(spacing:24) {
                SunsetBack(action:state.goBack)
                if state.devices.contains(where:{ !$0.isEmpty }) {
                    SunsetCommand(title:"Swap controllers",shortcut:state.pad ? state.padKind.north : "Tab") { state.swapSeats() }
                }
                Spacer()
                if state.ready == [true,true] {
                    Button { state.command(.launchRace) } label: { SunsetCTA(title:"Start race",height:53,focused:true) }
                        .buttonStyle(SunsetPress()).focusable(false)
                } else {
                    Text("Both players choose a driver and ready up.").font(deskFont(18)).foregroundStyle(moss)
                }
            }.frame(height:58)
        }.padding(.horizontal,54).padding(.vertical,28)
    }

    func player(_ seat: Int) -> some View {
        let index = state.padIndex(seat)
        let connected = state.devices.indices.contains(index) && !state.devices[index].isEmpty
        let style = state.layouts.indices.contains(index) ? state.layouts[index] : PadKind.generic
        let arrows = state.usesArrows(seat)
        let pick = connected ? style.confirm(swapped:state.trip.swap) : (!arrows ? "Space":"Enter")
        let automatic = seat == 0 ? state.trip.autoGas : state.trip.secondGas
        let toggle = connected ? style.west : (!arrows ? "T":"I")
        let driver = state.pair[seat]
        let accent = seat == 0 ? sun : Sunset.apricot
        let ready = state.ready[seat]
        return VStack(spacing:10) {
            HStack(spacing:12) {
                Text("P\(seat+1)").font(fast(24)).foregroundStyle(ink).padding(.horizontal,12).padding(.vertical,5)
                    .background(accent,in:RoundedRectangle(cornerRadius:8))
                SunsetCaption(state.deviceLabel(seat),icon:connected ? "gamecontroller.fill":"keyboard")
                    .font(deskFont(20)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:0)
                SunsetCommand(title:"Auto gas "+(automatic ? "on":"off"),shortcut:toggle,primary:automatic,size:15) {
                    state.join(seat,.west)
                }.fixedSize()
            }
            ZStack {
                Circle().fill(accent).frame(width:211,height:211)
                artwork("kart_\(driver).webp").resizable().scaledToFit().frame(width:307,height:239)
                    .shadow(color:.black.opacity(0.3),radius:13,y:9)
                HStack {
                    playerArrow(seat,false)
                    Spacer()
                    playerArrow(seat,true)
                }
            }
            Text(ParkGeometry.driverNames[driver]).font(fast(35))
            Text(Dashboard.species[driver]).font(deskFont(18)).foregroundStyle(moss)
            Button { state.join(seat,.accept) } label: {
                Group {
                    if ready { SunsetCaption("Ready",icon:"checkmark.circle.fill",size:20).font(fast(22)) }
                    else { SunsetPrompt(key:pick,title:"Ready up",size:21) }
                }.frame(maxWidth:.infinity).frame(height:52).foregroundStyle(ready ? ink:paper)
                    .background(ready ? accent:pine,in:RoundedRectangle(cornerRadius:13))
            }.buttonStyle(SunsetPress(travel:2)).focusable(false).padding(.top,8)
        }.padding(23).frame(maxWidth:.infinity,maxHeight:.infinity).background(spruce,in:RoundedRectangle(cornerRadius:23))
            .overlay(RoundedRectangle(cornerRadius:23).strokeBorder(accent.opacity(ready ? 1:0.32),lineWidth:ready ? 4:2))
    }
    func playerArrow(_ seat:Int,_ forward:Bool) -> some View {
        Button { state.join(seat,forward ? .right:.left) } label: {
            SunsetIcon(forward ? "chevron.right":"chevron.left",21,plain:true)
                .frame(width:50,height:50).background(pine,in:Circle())
        }.focusable(false)
    }

}
