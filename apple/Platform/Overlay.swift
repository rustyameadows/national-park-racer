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
    static var images: [String:NSImage] = [:]
    static var folder: URL { Bundle.main.resourceURL!.appendingPathComponent("Desk") }
    static func register() {
        for file in ["Lato-Black.ttf","Lato-HeavyItalic.ttf"] {
            CTFontManagerRegisterFontsForURL(folder.appendingPathComponent(file) as CFURL,.process,nil)
        }
    }
}

@MainActor func artwork(_ file: String) -> Image {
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

struct Overlay: View {
    let state: Dashboard
    private var photo: String { state.course.code+".jpg" }
    private var focus: Int { state.focus }
    private func cover(_ file:String) -> some View {
        GeometryReader { g in
            artwork(file).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped()
        }
    }
    var body: some View {
        ZStack {
            switch state.mode {
            case .driving, .finish: RaceOverlay(state:state)
            case .map:
                if state.race != nil { RaceOverlay(state:state) }
                else {
                    Color.black.opacity(0.44)
                    ExploreMap(state:state).contentShape(Rectangle()).onTapGesture { state.command(.resume) }
                }
            case .studio:
                if !state.hideHUD { studio }
            default:
                if state.mode == .paused { Color.black.opacity(0.48) }
                else { pine; TrailLines() }
                GeometryReader { g in
                    let scale = min(g.size.width/1180,g.size.height/736)
                    screens.frame(width:1180,height:736)
                        .scaleEffect(scale).position(x:g.size.width*0.5,y:g.size.height*0.5)
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(paper)
            .font(deskFont(19)).buttonStyle(.plain)
    }

    @ViewBuilder private var screens: some View {
        switch state.mode {
        case .desk: desk
        case .loading:
            cover(state.race != nil || state.loading == state.course.title ? photo : "parkbound.png")
            LinearGradient(colors:[.clear,pine.opacity(0.12),pine],startPoint:.top,endPoint:.bottom)
            VStack { Spacer(); HStack(spacing:20) {
                ProgressView().controlSize(.large)
                Text("Opening "+state.loading+"…").font(fast(38))
            }.padding(.bottom,55) }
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
                HStack(spacing:13) {
                    ForEach(0..<5,id:\.self) { i in
                        let active = focus == i
                        Choice(state,i) {
                            HStack(spacing:12) {
                                if i == 2 {
                                    artwork("face_\(state.trip.driver).webp").resizable().scaledToFit().frame(width:60,height:65)
                                } else {
                                    Image(systemName:state.icons[i]).font(.system(size:i<2 ? 30:25,weight:.bold))
                                }
                                VStack(alignment:.leading,spacing:3) {
                                    Text(state.menu[i]).font(fast(29))
                                    Text(["13 courses","Skull Rock",state.name,"Your trip","Input guide"][i]).font(deskFont(15)).opacity(0.79)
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
                HStack { label("National Park Racer"); footer() }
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
            heading("Race setup","Three laps",icon:"flag.checkered.2.crossed")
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
                        if let record = state.trip.best[state.course.code] {
                            VStack(alignment:.trailing,spacing:4) {
                                label("Best lap")
                                Text(raceTime(record)).font(fast(27))
                            }
                        }
                    }.contentShape(Rectangle()).onTapGesture { state.click(2) }
                }.frame(width:555)
                VStack(spacing:11) {
                    ForEach(state.setup.indices,id:\.self) { i in row(i+1,state.setup[i].0,state.setup[i].1,height:state.trip.format == 2 ? 61:51) }
                    Spacer(minLength:3)
                    Text(state.trip.format == 2 ? "Just you and the clock. Set a personal best." :
                         state.trip.format == 1 ? "Watch the field race. Take the wheel at any time." :
                         ["Pick up a mystery pin and use its item to pass rivals.",
                          "Drift and draft to earn boosts. No item pickups.",
                          "Race on handling and slipstream alone."][state.trip.rules])
                        .foregroundStyle(moss).font(deskFont(17)).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                    action(0,["Start race","Watch race","Start time trial"][state.trip.format],icon:"flag.checkered",height:74)
                }.frame(height:508)
            }
            Spacer(minLength:0)
            footer("←  →   Change option")
        }.padding(.horizontal,54).padding(.vertical,30)
    }
    private var courses: some View {
        VStack(spacing:14) {
            heading("All races",Course.all[focus].region,icon:"map.fill")
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:16),count:5),spacing:17) {
                ForEach(Course.all.indices,id:\.self) { i in
                    let c = Course.all[i]
                    Choice(state,i) {
                        VStack(spacing:0) {
                            cover(c.code+".jpg").frame(height:109)
                            Text(c.title).font(fast(19)).lineLimit(1).minimumScaleFactor(0.71)
                                .padding(.horizontal,6).frame(maxWidth:.infinity).frame(height:43)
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
                      "Limits the Metal render resolution. The interface always uses the display resolution.",
                      "Adjust orbit speed when using a controller.","Reverse the vertical camera axis on your controller.",
                      "Increase this if your sticks drift at rest.","Swap the two main face buttons for menus and pedals.",
                      "Feel boosts, landings and race starts on supported controllers."][focus])
                    .font(deskFont(21)).lineSpacing(5).foregroundStyle(moss).frame(height:146,alignment:.topLeading)
                Button { state.click(focus,.back) } label: { key(state.back,"Done") }.focusable(false)
            }.frame(width:357,alignment:.leading)
            VStack(spacing:9) {
                ForEach(state.settings.indices,id:\.self) { i in row(i,state.settings[i].0,state.settings[i].1,height:57) }
            }.frame(width:606)
        }
    }
    private var paused: some View {
        VStack(alignment:.leading,spacing:11) {
            label(state.disconnected ? "Controller disconnected" : (state.race == nil ? "Joshua Tree" : state.course.title))
            Text(state.race == nil ? "Drive paused":"Race paused").font(fast(47)).padding(.bottom,9)
            ForEach(state.pauseRows.indices,id:\.self) { i in
                action(i,state.pauseRows[i],icon:["play.fill","arrow.clockwise","map.fill","gearshape.fill","gamecontroller.fill","house.fill"][i])
            }
        }.frame(width:376).padding(32).background(pine.opacity(0.96),in:RoundedRectangle(cornerRadius:29))
    }
    private var studio: some View {
        VStack {
            HStack {
                VStack(alignment:.leading) {
                    label("Model Studio")
                    Text(state.name).font(fast(32))
                }
                Spacer()
                Button { state.command(.desk) } label: { key(state.back,"Close") }.focusable(false)
            }.padding(20).background(pine.opacity(0.85),in:RoundedRectangle(cornerRadius:20))
            Spacer()
            Text("‹    "+["Hero","Front","Left","Rear","Rear three-quarter","Right","Top","Chase"][state.studioIndex]+"    ›")
                .font(fast(22)).padding(.horizontal,24).padding(.vertical,12).background(pine.opacity(0.9),in:Capsule())
        }.padding(22)
    }
}

extension Overlay {
    private var controls: some View {
        let p = state.padKind
        let pad = state.padName == nil ? PadKind.xbox : p
        let entries = [
            ["Drive / brake","W / S",pad.confirm(swapped:state.trip.swap)+" / "+pad.cancel(swapped:state.trip.swap)],
            ["Steer","A / D","Left stick or D-pad"],
            ["Drift in a race","Hold Space",pad.shoulder],
            ["Charge a jump in Explore","Hold Space","Either shoulder"],
            ["Use item","E",pad.leftShoulder],
            ["Boost","Shift",pad.triggers+" or "+pad.north],
            ["Orbit / center","Drag / R","Right stick / R3"],
            ["View / look back","Z / hold X","D-pad ↑ / hold "+pad.west],
            ["Map / pause","M / Esc",pad.view+" / "+pad.start],
            ["Take over in Watch","Enter",pad.confirm(swapped:state.trip.swap)]
        ]
        return VStack(spacing:13) {
            heading("Controls",state.padName ?? "Standard layout",icon:"gamecontroller.fill")
            HStack(spacing:0) {
                label("Action").frame(width:425,alignment:.leading)
                label("Keyboard").frame(width:280,alignment:.leading)
                label("Controller").frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,25)
            VStack(spacing:0) {
                ForEach(entries.indices,id:\.self) { i in
                    let entry = entries[i]
                    HStack(spacing:0) {
                        Text(entry[0]).frame(width:425,alignment:.leading)
                        Text(entry[1]).foregroundStyle(sand).frame(width:280,alignment:.leading)
                        Text(entry[2]).frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(.horizontal,25).frame(height:42).background(i%2==0 ? spruce : pine.opacity(0.7))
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
    private var controllerTest: some View {
        let r = state.reading
        let triggers = [r.triggers.x,r.triggers.y]
        return VStack(spacing:16) {
            heading("Test controller",state.padName == nil ? "Waiting for a controller" : "Connected",icon:"gamecontroller.fill")
            HStack(spacing:50) {
                VStack(spacing:13) {
                    artwork((state.padName == nil ? "generic" : state.padKind.rawValue)+"-front.webp")
                        .resizable().scaledToFit().padding(25).frame(width:490,height:320)
                        .background(Color.white,in:RoundedRectangle(cornerRadius:23))
                    Text(state.padName ?? "Connect via Bluetooth or USB").font(fast(26))
                    Text(state.vibrating ? "Press confirm to test vibration" : "Move the sticks and press any button").foregroundStyle(moss)
                }
                VStack(spacing:26) {
                    HStack(spacing:60) {
                        stick("Left stick",r.left)
                        stick("Right stick",r.right)
                    }
                    ForEach(0..<2,id:\.self) { i in
                        HStack(spacing:14) {
                            Text(i == 0 ? "Left trigger":"Right trigger").font(deskFont(16)).frame(width:115,alignment:.leading)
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
            Spacer()
            Button { state.click(0,.menu) } label: {
                key(state.padName == nil ? "Esc":state.padKind.start+"  /  Esc","Back to controls")
            }.focusable(false)
        }.padding(.horizontal,60).padding(.vertical,39)
    }
}
