import SwiftUI

enum OutingAction: Equatable {
    case roads, activities, passport, album, cases, guide, roam, toggle, close
    case replay, retry, mark, bank, locate, clear
}

@MainActor @Observable final class Outings {
    enum Panel { case roads, activities, passport, book }
    let trips = RoadTrips()
    var panel: Panel?
    var score = FreestyleHUD()
    var replay = FreestyleReplay()
    var cards: [FreestyleCard] = []
    var index = 0
    var stamp = 0
    var fixed = false
    var revealed = false
    var tip = ""
    @ObservationIgnored var act: (OutingAction) -> Void = { _ in }
    struct Activity {
        let name, icon, note: String
        let action: OutingAction
        init(_ name:String, _ icon:String, _ note:String, _ action:OutingAction) {
            self.name = name; self.icon = icon; self.note = note; self.action = action
        }
    }
    var list: [Activity] {
        [
            .init("Freestyle","seal.fill",cards.isEmpty ? "Lines & records":"\(score.discovered) of \(cards.count) stamps",.passport),
            .init("Replay","gobackward",replay.duration > 0 ? String(format:"%.1f s of driving", replay.duration):"Record a drive",.replay),
            .init("Photographs","camera.fill","Revisit a viewpoint",.album),
            .init("Lost & Found","bag.fill","Follow a visitor’s clues",.cases),
            .init("Scenic drives","point.topleft.down.to.point.bottomright.curvepath.fill","Browse the guides",.guide),
            .init("Road trips","map.fill","Open the US map",.roads)
        ]
    }
    func input(_ key:PadKey) {
        tip = ""
        if key == .back || key == .menu { act(.close); return }
        if panel == .activities {
            switch key {
            case .up,.down: index = (index+3)%6
            case .right,.rb: index = (index+1)%6
            case .left,.lb: index = (index+5)%6
            case .accept: act(list[index].action)
            case .west: act(.mark)
            case .north: act(.retry)
            case .map: act(.roam)
            default: break
            }
        } else if panel == .passport {
            if key == .north { act(.toggle); return }
            if key == .rb { act(.bank); return }
            guard !cards.isEmpty else { return }
            switch key {
            case .accept:
                if revealed || cards[stamp].unlocked { act(.locate) } else { revealed = true }
            case .west: revealed.toggle()
            case .right,.left,.up,.down:
                let delta = key == .right ? 1 : key == .left ? -1 : key == .up ? -5:5
                stamp = (stamp+cards.count+delta)%cards.count
                revealed = false
            default: break
            }
        }
    }
}

private let pine = Color(red:0.024,green:0.147,blue:0.14)
private let fern = Color(red:0.062,green:0.257,blue:0.219)
private let bone = Color(red:1,green:0.975,blue:0.873)
private let wheat = Color(red:0.997,green:0.776,blue:0.202)
private let mint = Color(red:0.613,green:0.869,blue:0.729)
private func type(_ n:CGFloat) -> Font { .custom("Lato-Black",fixedSize:n) }
private func outingItalic(_ n:CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:n) }

struct OutingMenu: View {
    let state: Dashboard
    let outing: Outings
    private var passport: Bool { outing.panel == .passport }
    var body: some View {
        ZStack {
            pine
            GeometryReader { g in
                VStack(spacing:19) {
                    HStack {
                        VStack(alignment:.leading,spacing:5) {
                            Text(state.explore?.stop.park.uppercased() ?? "EXPLORE").tracking(2).foregroundStyle(wheat).font(type(16))
                            Text(passport ? "Freestyle passport":"Explore activities").font(outingItalic(49))
                        }
                        Spacer()
                        if passport {
                            link(.toggle,state.pad ? state.buttonLabel(.north):"Y",outing.score.active ? "Scoring on":"Scoring off",primary:outing.score.active)
                        }
                        link(.close,state.back,"Back")
                    }.frame(height:89)
                    if passport { stamps } else { activities }
                    footer
                }.frame(width:1080,height:681).scaleEffect(min(g.size.width/1160,g.size.height/736))
                    .position(x:g.size.width/2,y:g.size.height/2)
            }
        }.foregroundStyle(bone)
    }
    private func link(_ action:OutingAction,_ key:String,_ title:String,primary:Bool = false) -> some View {
        Button { outing.act(action) } label: {
            HStack(spacing:10) {
                Text(key).font(type(15)).opacity(0.8)
                Text(title).font(type(18))
            }.lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal,17).frame(height:44)
                .foregroundStyle(primary ? pine:bone).background(primary ? wheat:fern,in:Capsule())
        }
    }
    private var activities: some View {
        VStack(spacing:15) {
            ZStack(alignment:.bottomLeading) {
                artwork(state.exploreArt)
                    .resizable().scaledToFill().frame(width:1080,height:199).clipped()
                LinearGradient(colors:[pine.opacity(0.93),pine.opacity(0.08)],startPoint:.leading,endPoint:.trailing)
                HStack(alignment:.bottom) {
                    VStack(alignment:.leading,spacing:8) {
                        Text("FREE ROAM").font(type(15)).tracking(1.4).foregroundStyle(mint)
                        Text(state.explore?.stop.title ?? "Park road").font(outingItalic(36))
                        Text("Take a detour. Find a jump. Stop for a photo.").font(type(19))
                    }
                    Spacer()
                    link(.roam,state.pad ? state.buttonLabel(.map):"Space","Keep exploring",primary:true)
                }.padding(26)
            }.frame(height:199).clipShape(RoundedRectangle(cornerRadius:21))
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:3),spacing:14) {
                ForEach(outing.list.indices,id:\.self) { i in
                    let item = outing.list[i], active = i==outing.index
                    Button { outing.index = i; outing.act(item.action) } label: {
                        HStack(spacing:19) {
                            Image(systemName:item.icon).font(.system(size:32,weight:.bold)).frame(width:46)
                            VStack(alignment:.leading,spacing:6) {
                                Text(item.name).font(outingItalic(28))
                                Text(item.note).font(type(16)).opacity(0.8)
                            }
                            Spacer(minLength:0)
                        }.lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal,22)
                            .frame(height:116).foregroundStyle(active ? pine:bone)
                            .background(active ? wheat:fern,in:RoundedRectangle(cornerRadius:16))
                    }.onHover { if $0 { outing.index = i } }
                }
            }
        }.frame(height:468)
    }
    private var footer: some View {
        HStack {
            if !outing.tip.isEmpty {
                Text(outing.tip).font(type(18)).foregroundStyle(wheat)
            } else if passport {
                Text(state.pad ? "Hold a bumper, release to jump. Tap again in the air.":"Hold Space, release to jump. Tap again in the air.")
                    .font(type(18)).foregroundStyle(mint)
                Spacer()
                if outing.score.canBank { link(.bank,state.pad ? state.buttonLabel(.rb):"K","Bank \(outing.score.score.formatted())",primary:true) }
            } else {
                Text("↑ ↓ ← →   Choose    ·    "+state.ok+"   Open").font(type(18)).foregroundStyle(mint)
                Spacer()
                link(.mark,state.pad ? state.buttonLabel(.west):"X",outing.replay.hasMark ? "Replace mark":"Mark start")
                if outing.replay.hasMark { link(.clear,"","Clear") }
                link(.retry,state.pad ? state.buttonLabel(.north):"Y","Retry")
            }
        }.frame(height:52)
    }
    private var stamps: some View {
        HStack(spacing:23) {
            if !outing.cards.isEmpty {
                VStack(alignment:.leading,spacing:7) {
                    HStack {
                        Text(state.district?.park.uppercased() ?? "JOSHUA TREE").tracking(1.7)
                        Spacer()
                        Text("\(outing.score.discovered) / \(outing.cards.count)").monospacedDigit()
                    }.font(type(16)).padding(.horizontal,14).foregroundStyle(fern)
                    if let district=state.district, let atlas=state.parkAtlas, atlas.stops.indices.contains(outing.stamp) {
                        let stop=atlas.stops[outing.stamp]
                        ZStack(alignment:.bottomLeading) {
                            artwork("\(district.code)-\(stop.i).webp").resizable().scaledToFill()
                                .frame(width:527,height:173).clipped()
                            LinearGradient(colors:[pine.opacity(0.06),pine.opacity(0.88)],startPoint:.center,endPoint:.bottom)
                            HStack(alignment:.lastTextBaseline) {
                                Text(stop.name).font(outingItalic(29))
                                Spacer()
                                Text(district.name.uppercased()).font(type(13)).tracking(1.4).foregroundStyle(wheat)
                            }.padding(16)
                        }.frame(width:527,height:173).clipShape(RoundedRectangle(cornerRadius:14))
                    }
                    let columns=state.district != nil && outing.cards.count>10 ? 6:5
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:columns),spacing:4) {
                        ForEach(outing.cards.indices,id:\.self) { i in
                            let card = outing.cards[i]
                            Button {
                                if outing.stamp == i { outing.input(.accept) }
                                else { outing.stamp = i; outing.revealed = false; outing.tip = "" }
                            } label: { medallion(i,card) }
                            .accessibilityLabel(card.unlocked ? card.title:"Stamp \(i+1)")
                        }
                    }
                }.padding(20).frame(width:571,height:468).background(bone,in:RoundedRectangle(cornerRadius:18))
            }
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Label("Best line",systemImage:"trophy.fill").foregroundStyle(mint)
                    Spacer()
                    Text(outing.score.best.formatted()).font(outingItalic(29)).foregroundStyle(wheat)
                }
                Divider().overlay(mint.opacity(0.35))
                if outing.cards.indices.contains(outing.stamp) {
                    let card = outing.cards[outing.stamp]
                    let visible = card.unlocked || outing.revealed
                    HStack(spacing:15) {
                        if visible {
                            RangerStamp(id:card.id,number:outing.stamp+1)
                                .frame(width:83,height:83).rotationEffect(.degrees(-5))
                        }
                        VStack(alignment:.leading,spacing:5) {
                            Text(card.unlocked ? "STAMPED   ·   \(card.best.formatted()) PTS":"DISCOVERY   /   "+String(format:"%02d",outing.stamp+1))
                                .font(type(14)).tracking(1).foregroundStyle(wheat)
                            Text(visible ? card.title:"Uncharted").font(outingItalic(32))
                                .minimumScaleFactor(0.74).lineLimit(2).fixedSize(horizontal:false,vertical:true)
                        }
                    }
                    Text(visible ? card.detail:card.hint).font(type(19)).fixedSize(horizontal:false,vertical:true)
                    if visible && card.point != nil {
                        link(.locate,state.ok,"Pin on park map",primary:true)
                    } else if !visible {
                        Button { outing.input(.accept) } label: { Text(state.ok+"   Reveal challenge").font(type(17)).foregroundStyle(wheat) }
                    }
                } else {
                    Text("Free sessions").font(outingItalic(33))
                    Text("Bank a personal best on this drive. Look for local challenges in Joshua Tree, Southern Utah and the Mojave.")
                }
                Spacer(minLength:0)
                Text("Steer on the second tap to roll. Try a charged boost jump for a flip. Land clean and keep the line going.")
                    .font(type(17)).foregroundStyle(mint).fixedSize(horizontal:false,vertical:true)
            }.padding(28).frame(maxWidth:.infinity).frame(height:468).background(fern,in:RoundedRectangle(cornerRadius:18))
        }
    }
    private func medallion(_ i:Int,_ card:FreestyleCard) -> some View {
        let selected = outing.stamp == i
        return ZStack {
            if card.unlocked {
                RangerStamp(id:card.id,number:i+1)
                    .frame(width:82,height:82)
                    .rotationEffect(.degrees(Double((i*11)%15)-7))
            } else {
                StampOutline(family:StampDesign(card.id).family)
                    .stroke(fern.opacity(selected ? 0.66:0.26),style:StrokeStyle(lineWidth:2,dash:[4.5,3.6]))
                    .frame(width:72,height:72)
                Text(String(format:"%02d",i+1)).font(outingItalic(23)).foregroundStyle(pine.opacity(selected ? 1:0.52))
            }
        }.frame(maxWidth:.infinity).frame(height:94)
            .background(selected ? wheat:.clear,in:RoundedRectangle(cornerRadius:16))
            .contentShape(Rectangle())
    }
}

// Stable identities shared by the passport, large detail and live discovery.
// The silhouettes and line work are drawn at the final display resolution.
private struct StampDesign {
    let symbol: String
    let family: Int
    let ink: Color
    init(_ id:String) {
        let rust = Color(red:0.66,green:0.235,blue:0.114)
        let blue = Color(red:0.115,green:0.32,blue:0.45)
        let plum = Color(red:0.42,green:0.235,blue:0.33)
        let cedar = Color(red:0.38,green:0.30,blue:0.115)
        switch id {
        case "north-rim":     (symbol,family,ink) = ("hand.raised.fill",4,rust)
        case "sixty-six":     (symbol,family,ink) = ("road.lanes",3,blue)
        case "cinder-road":   (symbol,family,ink) = ("flame.fill",2,rust)
        case "cone-trail":    (symbol,family,ink) = ("arrow.up.right",0,cedar)
        case "cone-view":     (symbol,family,ink) = ("binoculars.fill",4,plum)
        case "basalt":        (symbol,family,ink) = ("arrow.triangle.swap",2,blue)
        case "breach":        (symbol,family,ink) = ("bird.fill",1,fern)
        case "caldera":       (symbol,family,ink) = ("chevron.up.2",0,rust)
        case "south-rim":     (symbol,family,ink) = ("arrow.triangle.2.circlepath",1,blue)
        case "motel":         (symbol,family,ink) = ("house.fill",3,plum)
        case "rail":          (symbol,family,ink) = ("tram.fill",1,rust)
        case "southern-flow": (symbol,family,ink) = ("arrow.uturn.backward",4,cedar)
        case "high-crest":    (symbol,family,ink) = ("wind",1,blue)
        case "kelbaker":      (symbol,family,ink) = ("bolt.fill",3,rust)
        case "fan-bend":      (symbol,family,ink) = ("arrow.turn.up.right",2,fern)
        case "dune-trail":    (symbol,family,ink) = ("hand.raised.fill",0,cedar)
        case "ripples":       (symbol,family,ink) = ("water.waves",1,blue)
        case "saddle":        (symbol,family,ink) = ("arrow.triangle.2.circlepath",3,plum)
        case "east-crest":    (symbol,family,ink) = ("sunrise.fill",4,rust)
        case "clearing":      (symbol,family,ink) = ("leaf.fill",2,cedar)
        case "east-dunes":    (symbol,family,ink) = ("bird.fill",4,plum)
        case "north-dunes":   (symbol,family,ink) = ("location.north.fill",0,blue)
        case "west-dunes":    (symbol,family,ink) = ("sunset.fill",2,rust)
        case "palette":       (symbol,family,ink) = ("paintpalette.fill",0,plum)
        case "south-fan":     (symbol,family,ink) = ("bolt.fill",1,fern)
        case "first-hill":    (symbol,family,ink) = ("arrow.up.forward",3,rust)
        case "high-cut":      (symbol,family,ink) = ("mountain.2.fill",1,blue)
        case "palette-spur":  (symbol,family,ink) = ("paintbrush.fill",4,plum)
        case "hairpin":       (symbol,family,ink) = ("arrow.uturn.left",2,rust)
        case "esses":         (symbol,family,ink) = ("waveform.path",3,blue)
        case "salt-flat":     (symbol,family,ink) = ("hare.fill",0,fern)
        case "desolation":    (symbol,family,ink) = ("arrow.triangle.2.circlepath",2,cedar)
        case "sea-level":     (symbol,family,ink) = ("arrow.down.to.line",4,blue)
        case "switchbacks": (symbol,family,ink) = ("arrow.triangle.swap",2,rust)
        case "gods":        (symbol,family,ink) = ("bird.fill",4,rust)
        case "muley":       (symbol,family,ink) = ("hand.raised.fill",1,blue)
        case "castle":      (symbol,family,ink) = ("chevron.up.2",3,cedar)
        case "rooster":     (symbol,family,ink) = ("arrow.triangle.2.circlepath",0,rust)
        case "sailors":     (symbol,family,ink) = ("sailboat.fill",1,plum)
        case "cedars":      (symbol,family,ink) = ("bolt.fill",2,fern)
        case "dugway":      (symbol,family,ink) = ("mountain.2.fill",4,plum)
        case "ascent":      (symbol,family,ink) = ("arrow.up.forward",3,blue)
        case "highways":    (symbol,family,ink) = ("gauge.with.dots.needle.67percent",0,cedar)
        case "first":   (symbol,family,ink) = ("bird.fill",0,blue)
        case "silk":    (symbol,family,ink) = ("wind",1,fern)
        case "crest":   (symbol,family,ink) = ("arrow.up.right",2,rust)
        case "gap":     (symbol,family,ink) = ("mountain.2.fill",3,rust)
        case "jumbo":   (symbol,family,ink) = ("waveform.path",1,blue)
        case "valley":  (symbol,family,ink) = ("sun.max.fill",4,fern)
        case "keys":    (symbol,family,ink) = ("arrow.down.right",2,blue)
        case "cholla":  (symbol,family,ink) = ("leaf.fill",3,fern)
        case "basin":   (symbol,family,ink) = ("bolt.fill",0,rust)
        case "arch":    (symbol,family,ink) = ("timer",1,plum)
        case "heart":   (symbol,family,ink) = ("heart.fill",4,rust)
        case "west":    (symbol,family,ink) = ("location.north.fill",3,blue)
        case "south":   (symbol,family,ink) = ("hare.fill",1,cedar)
        case "cove":    (symbol,family,ink) = ("chevron.up.2",2,fern)
        case "belle":   (symbol,family,ink) = ("arrow.triangle.2.circlepath",0,plum)
        case "tank":    (symbol,family,ink) = ("arrow.uturn.backward",3,plum)
        case "needle":  (symbol,family,ink) = ("scope",0,fern)
        case "triple":  (symbol,family,ink) = ("flame.fill",2,rust)
        case "variety": (symbol,family,ink) = ("sparkles",4,blue)
        default:        (symbol,family,ink) = ("crown.fill",4,cedar)
        }
    }
}

private struct StampOutline: Shape {
    let family: Int
    func path(in rect:CGRect) -> Path {
        let size = min(rect.width,rect.height)
        let box = CGRect(x:rect.midX-size/2,y:rect.midY-size/2,width:size,height:size)
        if family==0 { return Path(ellipseIn:box) }
        var p = Path()
        func pt(_ x:CGFloat,_ y:CGFloat) -> CGPoint { .init(x:box.minX+size*x,y:box.minY+size*y) }
        switch family {
        case 1:
            p.move(to:pt(0.03,0.44))
            p.addCurve(to:pt(0.97,0.44),control1:pt(0.03,-0.13),control2:pt(0.97,-0.13))
            p.addLine(to:pt(0.97,0.89))
            p.addQuadCurve(to:pt(0.90,0.96),control:pt(0.97,0.96))
            p.addLine(to:pt(0.10,0.96))
            p.addQuadCurve(to:pt(0.03,0.89),control:pt(0.03,0.96))
        case 2:
            p.move(to:pt(0.5,0)); p.addLine(to:pt(0.95,0.21)); p.addLine(to:pt(0.95,0.74))
            p.addLine(to:pt(0.5,1)); p.addLine(to:pt(0.05,0.74)); p.addLine(to:pt(0.05,0.21))
        case 3:
            p.move(to:pt(0.5,0.015)); p.addLine(to:pt(0.96,0.14)); p.addLine(to:pt(0.93,0.54))
            p.addCurve(to:pt(0.5,1),control1:pt(0.92,0.74),control2:pt(0.74,0.91))
            p.addCurve(to:pt(0.07,0.54),control1:pt(0.26,0.91),control2:pt(0.08,0.74))
            p.addLine(to:pt(0.04,0.14))
        default:
            for j in 0..<32 {
                let t = CGFloat(j)*CGFloat.pi/16, radius:CGFloat = j%2==0 ? 0.5:0.454
                let q = pt(0.5+sin(t)*radius,0.5-cos(t)*radius)
                if j==0 { p.move(to:q) } else { p.addLine(to:q) }
            }
        }
        p.closeSubpath()
        return p
    }
}

private struct RangerStamp: View {
    let id:String
    let number:Int
    var body: some View {
        let art = StampDesign(id)
        GeometryReader { proxy in
            let side = min(proxy.size.width,proxy.size.height)
            let badge = StampOutline(family:art.family)
            ZStack {
                badge.fill(art.ink)
                badge.stroke(bone,lineWidth:side*0.025)
                badge.stroke(bone.opacity(0.95),style:StrokeStyle(lineWidth:side*0.016,lineJoin:.round))
                    .scaleEffect(0.862)
                Image(systemName:art.symbol).font(.system(size:side*0.335,weight:.bold))
                    .symbolRenderingMode(.monochrome).foregroundStyle(bone)
                    .rotationEffect(.degrees(id=="west" ? -65:0)).offset(y:-side*0.062)
                HStack(spacing:side*0.04) {
                    Capsule().frame(width:side*0.085,height:side*0.021)
                    Text(String(format:"%02d",number)).font(type(side*0.14)).monospacedDigit()
                    Capsule().frame(width:side*0.085,height:side*0.021)
                }.foregroundStyle(wheat).offset(y:side*0.19)
            }.frame(width:side,height:side)
        }.accessibilityHidden(true)
    }
}

struct FreestyleToast: View {
    let state: Dashboard
    let score: FreestyleHUD
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var flying: Bool { score.airborne && score.airTime>0.14 }
    private var showingLine: Bool { score.score>0 || flying }
    private var announce: Bool { score.noticeLeft>0 && !score.notice.isEmpty }
    private var banking: Bool { score.bankLeft>0 && !score.bankNotice.isEmpty }
    private var trickIcon: String {
        let name = score.label
        if name.hasPrefix("Barrel") { return "arrow.triangle.2.circlepath" }
        if name.hasPrefix("Backflip") { return "arrow.uturn.backward" }
        if name.hasPrefix("Salute") { return "hand.raised.fill" }
        if name.hasPrefix("Drift") || name.hasPrefix("Slalom") { return "arrow.triangle.swap" }
        if name.hasPrefix("Boost") { return "bolt.fill" }
        if name.hasPrefix("Close") { return "scope" }
        return flying ? "bird.fill":"checkmark"
    }
    // The counters belong to the simulated frame. Scrubbing and an offline
    // capture show exactly the same pose of the UI as live play.
    private func ease(_ time: Double) -> CGFloat {
        let t = min(1,max(0,time))
        return CGFloat(t*t*(3-2*t))
    }
    private func pop(_ elapsed: Double) -> CGFloat {
        guard !reduceMotion, elapsed >= 0 && elapsed < 0.32 else { return 0 }
        return CGFloat(sin(Double.pi*elapsed/0.32)*(1-elapsed/0.32))
    }
    private var visible: Bool { score.showingFeedback }
    var body: some View {
        if visible {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let scale = min(1.28,max(0.61,min(w/1160,h/736)),max(0.1,(w-20)/358))
                let top = max(g.safeAreaInsets.top+8,24*scale)
                VStack(spacing:6) {
                    if showingLine { liveLine }
                    if announce { discovery }
                    if banking { banked }
                }.frame(width:358)
                    .fixedSize(horizontal:false,vertical:true)
                    .shadow(color:Color.black.opacity(0.25),radius:4,y:2)
                    .scaleEffect(scale,anchor:.top)
                    .frame(width:w,height:max(0,h-top),alignment:.top)
                    .padding(.top,top)
            }.allowsHitTesting(false)
        }
    }

    private var liveLine: some View {
        let land = score.landingLeft>0 && !flying
        let kick = land ? pop(Freestyle.landingDuration-score.landingLeft) : 0
        let percent = CGFloat(min(1,max(0,score.timeLeft/Freestyle.window)))
        let clean = score.label.hasSuffix(" · clean")
        let label = score.label.isEmpty ? "Airtime":score.label.replacingOccurrences(of:" · clean",with:"")
        return VStack(spacing:8) {
            HStack(spacing:11) {
                Image(systemName:trickIcon).font(.system(size:19,weight:.black))
                    .foregroundStyle(pine).frame(width:37,height:37)
                    .background(land ? wheat:mint,in:Circle())
                    .scaleEffect(1+kick*0.19)
                VStack(alignment:.leading,spacing:2) {
                    Text(label).font(outingItalic(25)).lineLimit(1).minimumScaleFactor(0.63)
                    if flying || (land && score.airTime>0) {
                        HStack(spacing:6) {
                            if land { Text(clean ? "CLEAN":"LANDED").foregroundStyle(wheat) }
                            Text(String(format:"%.1f m   ·   %.2f s",score.airDistance,score.airTime))
                        }.monospacedDigit().font(type(14)).foregroundStyle(mint)
                    } else {
                        Text(score.jumps>1 ? "\(score.jumps) jumps linked" : (state.pad ? "Combo":"K   Bank combo"))
                            .font(type(14)).foregroundStyle(mint)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).lineLimit(1).minimumScaleFactor(0.76)
                if score.score>0 {
                    VStack(alignment:.trailing,spacing:0) {
                        Text(score.score.formatted()).font(outingItalic(28)).foregroundStyle(wheat)
                            .lineLimit(1).minimumScaleFactor(0.62).monospacedDigit()
                        Text("×\(score.multiplier)  COMBO").font(type(13)).tracking(0.5).foregroundStyle(bone)
                    }.frame(minWidth:76,maxWidth:108,alignment:.trailing).scaleEffect(1+kick*0.08,anchor:.trailing)
                } else {
                    Image(systemName:"wind").font(.system(size:24,weight:.bold)).foregroundStyle(mint.opacity(0.67))
                }
            }.frame(height:46)
            if !flying || score.score>0 {
                Capsule().fill(bone.opacity(0.24)).frame(height:4)
                    .overlay(alignment:.leading) {
                        Capsule().fill(percent<0.22 ? Color(red:1,green:0.47,blue:0.24):wheat)
                            .frame(width:314*percent,height:4)
                    }
            }
        }.padding(.vertical,11).padding(.horizontal,15).frame(width:344)
            .foregroundStyle(bone)
            .background(pine.opacity(0.94),in:RoundedRectangle(cornerRadius:16,style:.continuous))
            .overlay { RoundedRectangle(cornerRadius:16,style:.continuous).strokeBorder(bone.opacity(0.20),lineWidth:1) }
            .offset(y:flying && !reduceMotion ? -5*(1-ease((score.airTime-0.14)/0.15)):0)
    }

    private var discovery: some View {
        let broken = score.notice == "Line broken"
        let id = score.noticeID ?? ""
        let goals = Freestyle.goals(for:state.exploreCode)
        let index = goals.firstIndex(where:{ $0.id==id })
        let age = (broken ? 1.4:Freestyle.stampDuration)-score.noticeLeft
        let kick = pop(age)
        return HStack(spacing:10) {
            if let index {
                RangerStamp(id:id,number:index+1).frame(width:50,height:50)
                    .rotationEffect(.degrees(-7-8*Double(kick))).scaleEffect(1+kick*0.15)
            } else {
                Image(systemName:broken ? "xmark.circle.fill":"seal.fill").font(.system(size:24,weight:.bold))
            }
            VStack(alignment:.leading,spacing:2) {
                if !broken {
                    Text("PASSPORT STAMP").tracking(1.1).font(type(11)).foregroundStyle(fern)
                }
                Text(score.notice).font(outingItalic(22)).lineLimit(1).minimumScaleFactor(0.71)
            }
            if score.extraStamps>0 {
                Text("+\(score.extraStamps)").font(type(15)).foregroundStyle(bone)
                    .padding(.horizontal,8).frame(height:26).background(fern,in:Capsule())
            }
        }.padding(.leading,9).padding(.trailing,16).padding(.vertical,broken ? 10:5)
            .frame(maxWidth:344).foregroundStyle(pine)
            .background(broken ? bone:wheat,in:RoundedRectangle(cornerRadius:15,style:.continuous))
            .scaleEffect(1+kick*0.037).opacity(ease(score.noticeLeft/0.22))
    }

    private var banked: some View {
        HStack(spacing:9) {
            Image(systemName:score.newBest ? "trophy.fill":"checkmark.circle.fill")
            Text(score.bankNotice).font(outingItalic(22)).lineLimit(1).minimumScaleFactor(0.8)
        }.padding(.horizontal,19).frame(height:44).foregroundStyle(score.newBest ? pine:bone)
            .background(score.newBest ? wheat:fern,in:Capsule())
            .scaleEffect(1+pop(Freestyle.bankDuration-score.bankLeft)*0.065)
            .opacity(ease(score.bankLeft/0.2))
    }
}

struct ReplayHUD: View {
    let state: Dashboard
    let outing: Outings
    private func hint(_ key:PadKey,_ text:String) -> String { state.pad ? state.buttonLabel(key):text }
    private var cameraHelp: String {
        if !outing.tip.isEmpty { return outing.tip }
        if state.compactPad {
            return outing.fixed ? "D-pad   Fly    ·    X + D-pad   Look    ·    Select + L / R   Height    ·    Select + B   Follow"
                                : "X + D-pad   Orbit    ·    ↑ ↓   Zoom    ·    Select + B   Free camera"
        }
        if outing.fixed {
            return state.pad ? "Left stick   Fly    ·    Triggers   Height    ·    R3   Follow":"WASD   Fly    ·    Q / E   Height    ·    C   Follow"
        }
        return (state.pad ? "Right stick   Orbit    ·    ↑ ↓   Zoom":"Drag   Orbit    ·    Scroll   Zoom")+"    ·    "+hint(.r3,"C")+"   Free camera"
    }
    var body: some View {
        let tape = outing.replay
        GeometryReader { g in
            VStack(spacing:0) {
                HStack {
                    Label(tape.playing ? "Replay":"Freeze frame",systemImage:tape.playing ? "play.fill":"pause.fill").font(outingItalic(26))
                    Text(String(format:"−%.2f s",tape.duration-tape.cursor)).monospacedDigit().foregroundStyle(wheat)
                    Spacer()
                    Text(cameraHelp)
                        .font(type(17)).foregroundStyle(mint)
                }.padding(19).background(pine.opacity(0.92),in:RoundedRectangle(cornerRadius:17))
                Spacer()
                VStack(spacing:12) {
                    if !state.message.isEmpty { Text(state.message).font(type(17)).foregroundStyle(wheat) }
                    HStack(spacing:14) {
                        Text("← →   Scrub").font(type(16))
                        Capsule().fill(bone.opacity(0.25)).frame(width:735,height:6)
                            .overlay(alignment:.leading) {
                                let delta = 735*max(0,min(1,tape.cursor/max(0.001,tape.duration)))
                                Capsule().fill(wheat).frame(width:delta,height:6)
                                Circle().fill(bone).frame(width:17,height:17).position(x:delta,y:3)
                            }
                        Text(hint(.north,"Space")+(tape.playing ? "   Pause":"   Play")).font(type(16))
                    }
                    HStack(spacing:24) {
                        Text(state.ok+"   Drive from here").foregroundStyle(wheat)
                        Text(hint(.rb,"M")+(tape.hasMark ? "   Replace mark":"   Mark start"))
                        Text(hint(.lb,"]")+"   Retry")
                        Text(hint(.west,"O")+"   Photo")
                        Text(state.back+"   Return live")
                    }.font(type(18))
                }.padding(20).frame(maxWidth:.infinity).background(pine.opacity(0.94),in:RoundedRectangle(cornerRadius:17))
            }.frame(width:1080,height:660).scaleEffect(min(g.size.width/1160,g.size.height/710))
                .position(x:g.size.width/2,y:g.size.height/2)
        }.foregroundStyle(bone).allowsHitTesting(false)
    }
}
