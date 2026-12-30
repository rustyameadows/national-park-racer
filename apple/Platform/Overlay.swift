import SwiftUI
import CoreText

private let pine = Color(red:0.024,green:0.147,blue:0.14)
private let spruce = Color(red:0.052,green:0.234,blue:0.206)
private let ink = Color(red:0.028,green:0.132,blue:0.121)
private let paper = Color(red:1,green:0.975,blue:0.873)
private let sand = Color(red:0.985,green:0.906,blue:0.692)
private let sun = Color(red:1,green:0.77,blue:0.191)
private let moss = Color(red:0.58,green:0.80,blue:0.62)
private func deskFont(_ size: CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
private func fast(_ size: CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:size) }

@MainActor enum DeskArt {
    // A 4K stop photograph expands to about 32 MiB. Keep the seven most
    // recently used full-size pictures, while retaining the small icons.
    static var images: [String:NSImage] = [:]
    static var recent: [String] = []
    static func remember(_ file:String) {
        guard file.hasSuffix(".webp"), file.count>=9,
              let d=DesertDistrict.find(String(file.prefix(4))),d.isRidge else { return }
        recent.removeAll { $0==file }
        recent.append(file)
        if recent.count>7 { images.removeValue(forKey:recent.removeFirst()) }
    }
    static var folder: URL { Bundle.main.resourceURL!.appendingPathComponent("Desk") }
    static func register() {
        for file in ["Lato-Black.ttf","Lato-HeavyItalic.ttf"] {
            CTFontManagerRegisterFontsForURL(folder.appendingPathComponent(file) as CFURL,.process,nil)
        }
    }
}

@MainActor func artwork(_ file: String) -> Image {
    DeskArt.remember(file)
    if let image = DeskArt.images[file] { return Image(nsImage:image) }
    guard let image = NSImage(contentsOf:DeskArt.folder.appendingPathComponent(file)) else {
        return Image(systemName:"photo")
    }
    DeskArt.images[file] = image
    return Image(nsImage:image)
}

private struct TrailLines: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0...39 {
                var p = Path()
                for j in 0...200 {
                    let a = .pi * Double(j)/100
                    let r = Double(i)*22 + 45 + 17*cos(5*a) + 44*sin(3*a+Double(i)*0.065)
                    let x = size.width*0.76 + 1.32*r*cos(a)
                    let y = size.height*0.70 + r*sin(a)
                    if j == 0 { p.move(to:CGPoint(x:x,y:y)) }
                    else { p.addLine(to:CGPoint(x:x,y:y)) }
                }
                ctx.stroke(p,with:.color(paper.opacity(0.055)),lineWidth:i%5 == 0 ? 2.2 : 1.05)
            }
        }.allowsHitTesting(false)
    }
}

private struct Choice<Content:View>: View {
    let state: Dashboard
    let index: Int
    let content: Content
    init(_ state: Dashboard, _ index: Int, @ViewBuilder content: () -> Content) {
        self.state = state; self.index = index; self.content = content()
    }
    var body: some View {
        content.contentShape(Rectangle()).onTapGesture { state.click(index) }
            .onHover { if $0 { state.hover(index) } }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { state.click(index) }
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
                else { pine; TrailLines() }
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
                Image(systemName:"ferry.fill").font(.system(size:28)).foregroundStyle(sun)
                VStack(alignment:.leading,spacing:3) {
                    Text("Coupeville to Port Townsend").font(fast(24))
                    Text("Washington  ·  Next stop  ·  Olympic National Park").font(deskFont(15)).foregroundStyle(sand)
                }
                Spacer()
                if state.trip.hints {
                    Text("←  →   View · "+ride.angle.name+"      ↑   Hide").font(deskFont(16))
                }
                Button { state.input(.accept) } label: {
                    Text(state.ok+"   Continue").font(deskFont(17)).foregroundStyle(pine)
                        .padding(.horizontal,18).frame(height:42).background(sun,in:Capsule())
                }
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
                        Image(systemName:["far-west-texas","mojave-madness"].contains(leg.trip.id) ? "sun.max.fill":leg.trip.id=="island-time" ? "water.waves":"leaf.fill").foregroundStyle(sun)
                        Text(leg.trip.name.uppercased()).tracking(1.3)
                        Text("·  "+leg.label).foregroundStyle(sand)
                    }.font(deskFont(17)).padding(.horizontal,20).frame(height:46)
                        .background(pine.opacity(0.94),in:Capsule())
                    Spacer()
                    Text(place.uppercased()).font(deskFont(18)).tracking(2.4).foregroundStyle(sun)
                    Text(state.loading).font(fast(68)).lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.bottom,5)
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
        case .desk: desk
        case .loading:
            cover(state.opening == .launchRace ? photo : "parkbound.png")
            LinearGradient(colors:[.clear,pine.opacity(0.12),pine],startPoint:.top,endPoint:.bottom)
            VStack { Spacer(); HStack(spacing:20) {
                ProgressView().controlSize(.large)
                Text("Opening "+state.loading+"…").font(fast(38))
            }.padding(.bottom,55) }
        case .lobby: lobby
        case .destinations: destinations
        case .setup: setup
        case .courses: courses
        case .drivers: drivers
        case .settings: settings
        case .paused: paused
        case .controls: controls
        case .guide: ItemGuide(state:state)
        case .tester: controllerTest
        case .failed(let problem):
            VStack(spacing:24) {
                Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(sun).font(.system(size:58))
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
    private func footer(_ hint:String = "") -> some View {
        HStack(spacing:25) {
            if state.mode != .desk {
                Button { state.click(focus,.back) } label: { key(state.back,"Back") }.focusable(false)
            }
            if !hint.isEmpty { Text(hint).font(deskFont(17)).foregroundStyle(moss) }
            Spacer()
            if let name = state.padName {
                Label(name,systemImage:"gamecontroller.fill").font(deskFont(16)).foregroundStyle(moss).lineLimit(1)
            }
            key(state.pad ? "✚" : "← ↑ ↓ →","Move")
            key(state.ok,"Select")
        }.frame(height:42)
    }
    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(deskFont(16)).tracking(2.2).foregroundStyle(sun)
    }
    private func heading(_ title:String, _ caption:String, icon:String) -> some View {
        HStack(spacing:15) {
            Image(systemName:icon).font(.system(size:31,weight:.bold)).foregroundStyle(sun)
            Text(title).font(fast(49))
            Spacer()
            label(caption)
        }.frame(height:74)
    }
    private func action(_ i:Int, _ label:String, icon:String, height:CGFloat = 58) -> some View {
        let selected = focus == i
        return Choice(state,i) {
            HStack(spacing:15) {
                Image(systemName:icon).frame(width:26)
                Text(label).font(fast(26)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Image(systemName:"chevron.right").font(.system(size:17,weight:.black))
            }.padding(.horizontal,20).frame(height:height)
                .foregroundStyle(selected ? ink : paper)
                .background(selected ? sun : spruce,in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(selected ? paper.opacity(0.9) : paper.opacity(0.16),lineWidth:selected ? 2.4 : 1.4))
                .shadow(color:.black.opacity(0.20),radius:3,y:4)
        }
    }
    private var roads: some View {
        Button { state.outings.act(.roads) } label: {
            HStack(spacing:10) {
                Image(systemName:"map.fill")
                Text("Road trips").font(fast(23))
                Text(state.pad ? (state.mode == .desk && !state.compactPad ? state.buttonLabel(.rt)+" · ":"")+state.buttonLabel(.map):(state.mode == .desk ? "M":"Y")).font(deskFont(14)).padding(6)
                    .foregroundStyle(pine).background(sun,in:RoundedRectangle(cornerRadius:6))
            }.padding(.horizontal,17).frame(height:50).foregroundStyle(paper)
                .background(pine.opacity(0.96),in:Capsule())
                .overlay(Capsule().stroke(sand.opacity(0.65),lineWidth:1.6))
        }
    }
    private var desk: some View {
        ZStack(alignment:.top) {
            artwork("parkbound.png").resizable().scaledToFit().frame(width:1180)
            VStack(spacing:0) {
                Spacer()
                LinearGradient(stops:[.init(color:.clear,location:0),.init(color:pine.opacity(0.63),location:0.45),.init(color:pine,location:0.8)],startPoint:.top,endPoint:.bottom).frame(height:183)
                pine.frame(height:104)
            }
            VStack(spacing:22) {
                Spacer()
                HStack { Spacer(); roads }.padding(.bottom,-5)
                HStack(spacing:13) {
                    ForEach(state.menu.indices,id:\.self) { i in
                        let active = focus == i
                        Choice(state,i) {
                            HStack(spacing:12) {
                                if i == 3 {
                                    artwork("face_\(state.trip.driver).webp").resizable().scaledToFit().frame(width:46,height:58)
                                } else {
                                    Image(systemName:state.icons[i]).font(.system(size:i<2 ? 25:22,weight:.bold))
                                }
                                VStack(alignment:.leading,spacing:3) {
                                    Text(state.menu[i]).font(fast(i == 1 ? 23:26))
                                    Text(["\(Course.all.count) courses","2 players","Park atlas",state.name,"Your trip","Input guide"][i]).font(deskFont(15)).opacity(0.79)
                                }
                            }.lineLimit(1).minimumScaleFactor(0.84).frame(maxWidth:.infinity).frame(height:91)
                                .foregroundStyle(active ? ink:paper)
                                .background(active ? sun:spruce,in:RoundedRectangle(cornerRadius:19))
                                .overlay(RoundedRectangle(cornerRadius:19).strokeBorder(active ? paper:paper.opacity(0.27),lineWidth:active ? 3:1.6))
                                .background { RoundedRectangle(cornerRadius:19).fill(active ? Color.orange:ink).offset(y:5) }
                                .shadow(color:.black.opacity(0.28),radius:7,y:7).offset(y:active ? -6:0)
                        }
                    }
                }
                HStack(spacing:16) {
                    if state.compactPad {
                        Label(state.padName ?? "D-pad",systemImage:"gamecontroller.fill").foregroundStyle(moss)
                        Spacer()
                        key("D-pad","Choose")
                        key("X","Explore")
                        key("Y","Watch")
                        key("Start","Controls")
                        key(state.ok,"Select")
                    } else {
                        key("← →",state.course.title)
                        key("↑ ↓",state.name)
                        Text(state.levels[state.trip.level]+"   ·   "+state.rulesName+"   ·   "+(state.trip.lastRow ? "12th":"5th"))
                            .foregroundStyle(moss).font(deskFont(16))
                        Spacer()
                        key(state.pad ? state.buttonLabel(.rt):"E","Explore")
                        key(state.pad ? state.buttonLabel(.north):"Tab","Watch")
                        key(state.ok,"Race")
                    }
                }.frame(height:42)
            }.padding(.horizontal,39).padding(.bottom,20)
        }.clipped()
    }

    private func row(_ i:Int, _ text:String, _ value:String, height:CGFloat = 58) -> some View {
        let active = focus == i
        return HStack(spacing:0) {
            Choice(state,i) {
                Text(text).font(deskFont(21)).padding(.leading,19).frame(maxWidth:.infinity,alignment:.leading).frame(height:height)
            }
            arrow(i,false)
            Choice(state,i) {
                Text(value).font(fast(21)).lineLimit(1).minimumScaleFactor(0.65).frame(width:204,height:height)
            }
            arrow(i,true)
        }.foregroundStyle(active ? ink:paper)
            .background(active ? sun:spruce,in:RoundedRectangle(cornerRadius:13))
            .onHover { if $0 { state.hover(i) } }
    }
    private func arrow(_ i:Int, _ forward:Bool) -> some View {
        Button { state.click(i,forward ? .right:.left) } label: {
            Image(systemName:forward ? "chevron.right":"chevron.left").font(.system(size:17,weight:.black))
                .frame(width:47,height:45).contentShape(Rectangle())
        }.focusable(false)
    }
    private var setup: some View {
        VStack(spacing:12) {
            heading(state.splitSetup ? "Split screen" : "Race setup",state.splitSetup ? "2 players  /  10 rivals" : state.course.isStage ? "Point to point":"Three laps",icon:"flag.checkered.2.crossed")
            HStack(spacing:35) {
                VStack(alignment:.leading,spacing:13) {
                    ZStack(alignment:.bottomLeading) {
                        cover(photo)
                        LinearGradient(colors:[.clear,.black.opacity(0.03),.black.opacity(0.8)],startPoint:.top,endPoint:.bottom)
                        VStack(alignment:.leading,spacing:4) {
                            label(state.course.region)
                            Text(state.course.title).font(fast(46)).lineLimit(1).minimumScaleFactor(0.75)
                            Text(state.course.trail).font(deskFont(20))
                        }.padding(25)
                    }.frame(height:369).clipShape(RoundedRectangle(cornerRadius:21))
                        .overlay(RoundedRectangle(cornerRadius:21).strokeBorder(sand,lineWidth:4))
                        .onTapGesture { state.click(1) }
                    HStack(spacing:15) {
                        artwork("kart_\(state.trip.driver).webp").resizable().scaledToFit().frame(width:137,height:126)
                        VStack(alignment:.leading,spacing:2) {
                            Text(state.name).font(fast(32))
                            Text(Dashboard.species[state.trip.driver]).font(deskFont(17)).foregroundStyle(moss)
                        }
                        Spacer()
                        if state.splitSetup {
                            Text("+").foregroundStyle(moss)
                            artwork("kart_\(state.trip.secondDriver).webp").resizable().scaledToFit().frame(width:117,height:118)
                            Text(ParkGeometry.driverNames[state.trip.secondDriver]).font(fast(29))
                        } else if let record = state.trip.best[state.course.code] {
                            VStack(alignment:.trailing,spacing:4) {
                                label(state.course.isStage ? "Best time":"Best lap")
                                Text(raceTime(record)).font(fast(27))
                            }
                        }
                    }.contentShape(Rectangle()).onTapGesture { state.click(state.splitSetup ? 0:2) }
                }.frame(width:555)
                VStack(spacing:8) {
                    ForEach(state.setup.indices,id:\.self) { i in row(i+1,state.setup[i].0,state.setup[i].1,height:state.setup.count == 8 ? 44:53) }
                    Spacer(minLength:3)
                    Text(state.splitSetup ? "Pick your drivers and controllers on the next screen." : state.trip.format == 2 ? "Just you and the clock. Set a personal best." :
                         state.trip.format == 1 ? "Watch the field race. Take the wheel at any time." :
                         ["Pick up a mystery pin and use its item to pass rivals.",
                          "Drift and draft to earn boosts. No item pickups.",
                          "Race on handling and slipstream alone."][state.trip.rules])
                        .foregroundStyle(moss).font(deskFont(17)).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                    action(0,state.splitSetup ? "Choose players" : ["Start race","Watch race","Start time trial"][state.trip.format],icon:state.splitSetup ? "gamecontroller.fill":"flag.checkered",height:62)
                }.frame(height:508)
            }
            Spacer(minLength:0)
            footer("←  →   Change option")
        }.padding(.horizontal,54).padding(.vertical,30)
    }
    private var courses: some View {
        VStack(spacing:14) {
            heading("All races",Course.all[focus].isStage ? "Point to point  ·  "+Course.all[focus].region:Course.all[focus].region,icon:"map.fill")
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:15),count:Course.columns),spacing:9) {
                ForEach(Course.all.indices,id:\.self) { i in
                    let c = Course.all[i]
                    Choice(state,i) {
                        VStack(spacing:0) {
                            cover(c.photo).frame(height:Course.all.count>5*Course.columns ? 48:60)
                            HStack(spacing:6) {
                                if c.isStage { Image(systemName:"point.topleft.down.to.point.bottomright.curvepath.fill").font(.system(size:14,weight:.bold)) }
                                Text(c.title).font(fast(19)).lineLimit(1).minimumScaleFactor(0.71)
                            }.padding(.horizontal,6).frame(maxWidth:.infinity).frame(height:32)
                        }.foregroundStyle(focus == i ? ink:paper)
                            .background(focus == i ? sun:spruce).clipShape(RoundedRectangle(cornerRadius:14))
                            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(focus == i ? sun:paper.opacity(0.19),lineWidth:focus == i ? 4:1))
                            .scaleEffect(focus == i ? 1.035:1)
                    }
                }
            }
            Spacer()
            footer(Course.all[focus].trail)
        }.padding(.horizontal,47).padding(.vertical,27)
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
                Button { state.click(focus,.north) } label: { key(state.pad ? state.padKind.north:"Z","Inspect kart") }.focusable(false)
                footer()
            }
        }.padding(.horizontal,53).padding(.vertical,28)
    }
    private var settings: some View {
        HStack(spacing:55) {
            VStack(alignment:.leading,spacing:16) {
                label("Parkbound")
                Text("Trip settings").font(fast(53))
                Text(["Accelerate automatically when you release the brake. You still steer and drift.",
                      "Engine, race cues and menu feedback.","Show driving controls as you play.",
                      state.renderingHint,
                      "Feel boosts, landings and race starts on supported controllers.", "Accelerate automatically for Player 2. The brake always takes priority."][focus])
                    .font(deskFont(21)).lineSpacing(5).foregroundStyle(moss).frame(height:146,alignment:.topLeading)
                Button { state.click(focus,.back) } label: { key(state.back,"Done") }.focusable(false)
            }.frame(width:357,alignment:.leading)
            VStack(spacing:9) {
                ForEach(state.settings.indices,id:\.self) { i in row(i,state.settings[i].0,state.settings[i].1,height:state.secondary == nil ? 57:51) }
            }.frame(width:606)
        }
    }
    private var paused: some View {
        VStack(alignment:.leading,spacing:11) {
            label(state.disconnected ? (state.missing.isEmpty ? "Controller disconnected" : "Reconnect " + state.missing.sorted().map { "P\($0+1)" }.joined(separator:" + ")) : (state.race == nil ? state.exploringStop.title : state.course.title))
            Text(state.race == nil ? "Visit paused":"Race paused").font(fast(45))
            if state.compactPad {
                Text(state.race == nil ? "↑ ↓   Choose   ·   X   Postcard   ·   B   Resume" : "↑ ↓   Choose   ·   A   Select   ·   B   Resume")
                    .font(deskFont(16)).foregroundStyle(moss)
            } else if state.race == nil {
                Text(state.pad ? state.buttonLabel(.west)+"   Postcard    ·    ↑ ↓   Zoom    ·    ← →   Sky":"O   Postcard    ·    ±   Zoom    ·    N / F   Sky").font(deskFont(16)).foregroundStyle(moss)
            } else {
                Text((state.race?.rules == .full ? "Items on":"Items off")+"    ·    Auto gas "+(state.trip.autoGas ? "on":"off")+"    ·    Rumble "+(state.trip.rumble ? "on":"off")).font(deskFont(16)).foregroundStyle(moss)
            }
            if state.race == nil {
                Button { state.outings.act(.activities) } label: {
                    HStack {
                        Image(systemName:"figure.outdoor.cycle")
                        Text("Explore activities").font(fast(23))
                        Spacer()
                        Text(state.pad ? state.buttonLabel(.north):"Y").font(deskFont(17))
                    }.padding(.horizontal,20).frame(height:46).foregroundStyle(ink).background(moss,in:RoundedRectangle(cornerRadius:14))
                }
            }
            ForEach(state.pauseRows.indices,id:\.self) { i in
                action(i,state.pauseRows[i],icon:["play.fill","arrow.clockwise","map.fill","gearshape.fill","gamecontroller.fill","sun.max.fill","cloud.sun.fill","house.fill"][i],height:50)
            }
        }.frame(width:424).padding(32).background(pine.opacity(0.96),in:RoundedRectangle(cornerRadius:29))
    }
    private var studio: some View {
        let names = DriverActing.cueNames
        let index = state.studioCue.flatMap { names.indices.contains($0) ? $0 : nil }
        let hint = state.buttonLabel(.accept)
        return VStack {
            HStack(spacing:16) {
                VStack(alignment:.leading) {
                    label("Model Studio")
                    Text(state.name).font(fast(32))
                }
                Spacer()
                Button { state.cycleCue(1) } label: {
                    HStack(spacing:9) {
                        Image(systemName:"theatermasks.fill").font(.system(size:21)).foregroundStyle(sun)
                        VStack(alignment:.leading,spacing:2) {
                            Text(index.map { "GESTURE  \($0+1) / \(names.count)" } ?? "GESTURES")
                                .font(deskFont(12)).tracking(1.1).foregroundStyle(moss)
                            Text(index.map { names[$0] } ?? "Auto preview")
                                .font(fast(21)).lineLimit(1).minimumScaleFactor(0.85)
                        }.frame(width:127,alignment:.leading)
                        Text("E / "+hint).font(deskFont(14)).foregroundStyle(ink)
                            .fixedSize().padding(.horizontal,8).frame(height:27).background(sun,in:RoundedRectangle(cornerRadius:7))
                        Image(systemName:"chevron.right").font(.system(size:13,weight:.black))
                    }.padding(.horizontal,12).frame(height:60)
                        .background(spruce,in:RoundedRectangle(cornerRadius:13))
                        .contentShape(Rectangle())
                }.focusable(false).accessibilityLabel("Next gesture")
                    .accessibilityValue(index.map { names[$0] } ?? "Auto preview")
                Button { state.command(.desk) } label: { key(state.back,"Close") }.focusable(false)
            }.padding(20).background(pine.opacity(0.85),in:RoundedRectangle(cornerRadius:20))
            Spacer()
            Text(state.compactPad ? "← →   Details    ·    L / R   Driver    ·    X + D-pad   Orbit    ·    Select + A   Replay" : "1–8   "+StudioRig.details[state.studioDetail]+"      ·      V   "+StudioRig.angles[state.studioIndex]+"      ·      ← →   Driver      ·      Space   Replay")
                .font(fast(22)).padding(.horizontal,24).padding(.vertical,12).background(pine.opacity(0.9),in:Capsule())
        }.padding(22)
    }
}

extension Overlay {
    private var controls: some View {
        let p = state.padKind
        let pad = state.padName == nil ? PadKind.xbox : p
        let compact = pad.isCompact
        let entries = state.controlsPage == 0 ? [
            ["Accelerate / brake, then reverse","W / S",compact ? "A / B or ↑ / ↓" : pad.confirm(swapped:false)+" / "+pad.cancel(swapped:false)],
            ["Steer","A / D",compact ? "D-pad ← →":"Left stick or D-pad"],
            ["Drift in a race","Hold Space",pad.shoulder],
            ["Jump / trick in the air","Hold / tap Space","Either shoulder"],
            ["Use item","E",pad.leftShoulder],
            ["Boost","Shift",compact ? "Y":pad.triggers+" or "+pad.north],
            ["Look around / center","Drag or arrows / R",compact ? "X + D-pad on foot / Select + B":"Right stick / R3"],
            ["View / look back","Z / hold X",compact ? "Select + X / hold X":"D-pad ↑ / hold "+pad.west],
            ["Map / pause","M / P or Esc",pad.view+" / "+pad.start],
            ["Night / weather","N / F",compact ? "Pause → Light or Weather":"Explore pause ← / →"],
            ["Auto drive / guide","G",compact ? "Select + Y":"D-pad ↓"]
        ] : [
            ["Step out / get in","V",compact ? "Select + A":"L3"],
            ["Free camera","Tab",compact ? "Select + hold X":"Hold D-pad ↑"],
            ["Move on foot or in flight","W A S D",compact ? "D-pad":"Left stick"],
            ["Rise / descend","E / Q",pad.shoulder+" / "+pad.leftShoulder],
            ["Fly faster","Shift",compact ? "L + R":pad.triggers],
            ["Pin / land / return","Space / Enter / Tab",pad.north+" / "+pad.confirm(swapped:false)+" / "+pad.cancel(swapped:false)],
            ["Mouse look / zoom","C / wheel or ±",compact ? "X + D-pad / Select + X or Y":"Right stick / ↑ ↓ in flight"],
            ["Lost & Found","L",compact ? "Select + hold Y":"Hold D-pad ↓"],
            ["Track / start nearby in journal","Enter / I",pad.confirm(swapped:false)+" / "+pad.west],
            ["Return to trail / undo travel","T / U",compact ? "On map, ← / Select + A":"On map, ← / L3"],
            ["Postcard","O",pad.west+" in flight, tour or pause"]
        ]
        return VStack(spacing:13) {
            HStack {
                Text("Controls").font(fast(47))
                Spacer()
                Button { state.controlsPage = 1-state.controlsPage } label: {
                    key(state.pad ? pad.leftShoulder+" / "+pad.shoulder:"Tab",state.controlsPage == 0 ? "Explore & free camera  ›":"Driving & racing  ›")
                }
            }.frame(height:74)
            HStack(spacing:0) {
                label("Action").frame(width:425,alignment:.leading)
                label("Keyboard").frame(width:280,alignment:.leading)
                label(compact ? (state.padName ?? "D-pad"):"Controller").frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,25)
            VStack(spacing:0) {
                ForEach(entries.indices,id:\.self) { i in
                    let entry = entries[i]
                    HStack(spacing:0) {
                        Text(entry[0]).frame(width:425,alignment:.leading)
                        Text(entry[1]).foregroundStyle(sand).frame(width:280,alignment:.leading)
                        Text(entry[2]).frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(.horizontal,25).frame(height:38).background(i%2==0 ? spruce : pine.opacity(0.7))
                }
            }.clipShape(RoundedRectangle(cornerRadius:15))
            Spacer()
            HStack(spacing:14) {
                action(0,"Test controller",icon:"gamecontroller.fill").frame(width:320)
                action(1,"Item guide",icon:"sparkles").frame(width:254)
                action(2,"Back",icon:"arrow.uturn.left").frame(width:194)
                Spacer()
                key(state.ok,"Select")
            }
        }.padding(.horizontal,63).padding(.vertical,38)
    }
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
            .shadow(color:ink.opacity(0.3),radius:0,y:active ? 0:4)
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
                        Image(systemName:"arrowtriangle."+key.rawValue+".fill")
                            .font(.system(size:18,weight:.black)).foregroundStyle(down ? sun:paper)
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
                        Image(systemName:"checkmark.circle.fill").font(.system(size:23,weight:.bold))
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
                                        Image(systemName:"checkmark.circle.fill").foregroundStyle(ink)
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
                    if state.padMatch != nil { Label("Buttons matched",systemImage:"checkmark.circle.fill").foregroundStyle(sun) }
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
                Button { state.goBack() } label: { key(state.back,"Back") }.focusable(false)
                if state.devices.contains(where:{ !$0.isEmpty }) {
                    Button { state.swapSeats() } label: { key(state.pad ? state.padKind.north : "Tab","Swap controllers") }.focusable(false)
                }
                Spacer()
                if state.ready == [true,true] {
                    Button { state.command(.launchRace) } label: {
                        Label("Start race   ·   "+state.ok,systemImage:"flag.checkered")
                            .font(fast(25)).foregroundStyle(ink).padding(.horizontal,24).frame(height:57)
                            .background(sun,in:RoundedRectangle(cornerRadius:14))
                    }.focusable(false)
                } else {
                    Text("Connect up to two controllers by USB or Bluetooth.").font(deskFont(17)).foregroundStyle(moss)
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
        let steering = style.isCompact ? "D-pad" : "Stick to steer"
        let controls = connected ? "\(steering)   ·   \(pick) gas   ·   \(style.shoulder) drift   ·   \(style.leftShoulder) item   ·   \(style.north) boost"
                                 : !arrows ? "WASD drive    ·    Space drift    ·    E item    ·    Shift boost"
                                 : "Arrows drive    ·    , drift    ·    / item    ·    . boost"
        let automatic = seat == 0 ? state.trip.autoGas : state.trip.secondGas
        let toggle = connected ? style.west : (!arrows ? "T":"I")
        let driver = state.pair[seat]
        let accent = seat == 0 ? sun : Color(red:0.45,green:0.9,blue:0.85)
        let ready = state.ready[seat]
        return VStack(spacing:10) {
            HStack(spacing:12) {
                Text("P\(seat+1)").font(fast(24)).foregroundStyle(ink).padding(.horizontal,12).padding(.vertical,5)
                    .background(accent,in:RoundedRectangle(cornerRadius:8))
                Label(state.deviceLabel(seat),systemImage:connected ? "gamecontroller.fill":"keyboard")
                    .font(deskFont(20)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:0)
                Button { state.join(seat,.west) } label: {
                    Text(toggle+"  Auto gas "+(automatic ? "on":"off")).font(deskFont(15))
                        .padding(.horizontal,11).frame(height:32).foregroundStyle(automatic ? ink:paper)
                        .background(automatic ? accent:pine,in:Capsule())
                }.focusable(false).fixedSize()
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
            Text(controls).font(deskFont(16)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(paper.opacity(0.86))
            Button { state.join(seat,.accept) } label: {
                HStack {
                    Image(systemName:ready ? "checkmark.circle.fill" : "circle")
                    Text(ready ? "Ready" : pick+"   ·   Ready up").font(fast(23))
                }.frame(maxWidth:.infinity).frame(height:52).foregroundStyle(ready ? ink:paper)
                    .background(ready ? accent:pine,in:RoundedRectangle(cornerRadius:13))
            }.focusable(false).padding(.top,8)
            Text(connected ? (style.isCompact ? "Change driver with the D-pad":"Change driver with the stick or D-pad") : (!arrows ? "A  /  D   Change driver":"←  /  →   Change driver"))
                .font(deskFont(16)).foregroundStyle(moss)
        }.padding(23).frame(maxWidth:.infinity,maxHeight:.infinity).background(spruce,in:RoundedRectangle(cornerRadius:23))
            .overlay(RoundedRectangle(cornerRadius:23).strokeBorder(accent.opacity(ready ? 1:0.32),lineWidth:ready ? 4:2))
    }
    func playerArrow(_ seat:Int,_ forward:Bool) -> some View {
        Button { state.join(seat,forward ? .right:.left) } label: {
            Image(systemName:forward ? "chevron.right":"chevron.left").font(.system(size:24,weight:.black))
                .frame(width:50,height:50).background(pine,in:Circle())
        }.focusable(false)
    }

    private func journeyRow(_ label:String, _ text:String, _ change:@escaping (Int)->Void) -> some View {
        HStack(spacing:12) {
            Text(label).foregroundStyle(moss).font(deskFont(17))
            Spacer()
            Button { change(-1) } label: { Image(systemName:"chevron.left").frame(width:32,height:43) }
            Text(text).font(fast(22)).lineLimit(1).minimumScaleFactor(0.68).frame(width:210)
            Button { change(1) } label: { Image(systemName:"chevron.right").frame(width:32,height:43) }
        }.padding(.horizontal,15).background(spruce,in:RoundedRectangle(cornerRadius:14))
    }
    var destinations: some View {
        let site = state.exploringStop
        let stops = ExploreStop.all
        let selected = stops.firstIndex { $0.code == site.code } ?? 0
        // Keep each four-stop trip together while preserving the original
        // order, saved indices and single-step controller navigation.
        let visible = state.destinationRange
        return VStack(spacing:14) {
            HStack { heading("Explore",state.district.map { "\($0.stops) stops  ·  \($0.guides) guided drives" } ?? "Choose a park and a starting point",icon:"mountain.2.fill"); roads }
            HStack(spacing:33) {
                VStack(alignment:.leading,spacing:14) {
                    ZStack(alignment:.bottomLeading) {
                        cover(state.exploreArt)
                        LinearGradient(colors:[.clear,.black.opacity(0.07),.black.opacity(0.87)],startPoint:.top,endPoint:.bottom)
                        VStack(alignment:.leading,spacing:7) {
                            label(site.park)
                            Text(state.selectedRegionStop?.name ?? site.title).font(fast(42)).lineLimit(2).minimumScaleFactor(0.72)
                            Text(state.selectedRegionStop?.detail(walking:state.visitMode==1) ?? (site.code == "JOTR" ? "Choose a start below or open the park atlas.":site.note)).font(deskFont(18)).lineLimit(2).minimumScaleFactor(0.8)
                        }.padding(25)
                    }.frame(height:276).clipShape(RoundedRectangle(cornerRadius:20))
                        .overlay(RoundedRectangle(cornerRadius:20).strokeBorder(sand,lineWidth:4))
                    journeyRow("Travel",state.visitModes[state.visitMode],state.selectVisit)
                    journeyRow("Start at",state.arrivals.indices.contains(state.arrivalIndex) ? state.arrivals[state.arrivalIndex] : "Loop entrance",state.selectArrival)
                        .disabled(state.arrivals.count<2).opacity(state.arrivals.count<2 ? 0.6:1)
                    HStack(spacing:12) {
                        Button { state.depart() } label: {
                            Label("Start visit",systemImage:"arrow.right.circle.fill").font(fast(25))
                                .frame(maxWidth:.infinity,minHeight:58).foregroundStyle(ink).background(sun,in:RoundedRectangle(cornerRadius:15))
                        }
                        Button { state.depart(map:true) } label: {
                            Label("Map",systemImage:"map.fill").font(fast(23)).frame(width:143,height:58)
                                .background(spruce,in:RoundedRectangle(cornerRadius:15))
                        }.disabled(state.visitMode == 2).opacity(state.visitMode == 2 ? 0.4:1)
                    }
                }.frame(width:506)
                VStack(spacing:2) {
                    if visible.count < stops.count {
                        HStack {
                            Text("Destinations").font(deskFont(16))
                            Spacer()
                            Button { state.selectPark(visible.lowerBound-1-selected) } label: {
                                Image(systemName:"chevron.left").frame(width:40,height:32)
                            }.accessibilityLabel("Previous destinations")
                            Text("\(visible.lowerBound+1)–\(visible.upperBound)  /  \(stops.count)")
                                .font(deskFont(15)).monospacedDigit()
                            Button { state.selectPark(visible.upperBound-selected) } label: {
                                Image(systemName:"chevron.right").frame(width:40,height:32)
                            }.accessibilityLabel("Next destinations")
                        }.foregroundStyle(moss).padding(.leading,17)
                    }
                    ForEach(visible,id:\.self) { i in
                        let row = ExploreStop.all[i]
                        Choice(state,i) {
                            HStack(spacing:10) {
                                let district=DesertDistrict.find(row.code)
                                Image(systemName:district?.isArizona == true ? "mountain.2.fill":district?.isBend == true ? "sun.max.fill":district?.isIsland == true ? "water.waves":district != nil ? "mountain.2.fill":i>1 ? "backpack.fill":"car.fill").frame(width:26)
                                Text(row.code == "JOTR" ? "Joshua Tree atlas":row.title).font(fast(19)).lineLimit(1).minimumScaleFactor(0.8)
                                Spacer()
                                // The title at left already gives the name of each Arizona monument.
                                let monument = district?.isArizona == true && row.park == row.title + " National Monument"
                                let detail = monument ? "National Monument · Arizona" :
                                    (row.park == "Hawaiʻi Volcanoes National Park" ? "Hawaiʻi Island":row.park)
                                Text(detail).font(deskFont(16)).lineLimit(1).minimumScaleFactor(0.8).opacity(0.78)
                                Image(systemName:site.code == row.code ? "checkmark.circle.fill":"circle")
                            }.padding(.horizontal,16).frame(height:30).foregroundStyle(site.code == row.code ? ink:paper)
                                .background(site.code == row.code ? sun:spruce,in:RoundedRectangle(cornerRadius:14))
                        }
                    }
                    Spacer(minLength:4)
                    journeyRow("Light",Conditions.times[state.trip.time]) { i in
                        state.trip.time = (state.trip.time+3+i)%3; state.saveTrip(state.trip)
                    }
                    journeyRow("Weather",state.conditions.title) { i in
                        state.trip.weather = (state.trip.weather+4+i)%4; state.saveTrip(state.trip)
                    }
                }.frame(height:477,alignment:.top)
            }
            Spacer(minLength:0)
            HStack(spacing:23) {
                Button { state.goBack() } label: { key(state.back,"Back") }
                key("← →","Park")
                key("↑ ↓","Travel")
                key(state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder : "[  ]","Start at")
                Spacer()
                key(state.pad ? state.buttonLabel(.west):"M","Map")
                key(state.ok,"Start")
            }
        }.padding(.horizontal,52).padding(.vertical,29)
    }
}
