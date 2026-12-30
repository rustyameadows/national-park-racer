import SwiftUI

enum OutingAction: Equatable {
    case roads, activities, passport, album, cases, guide, roam, toggle, close, sunrise
    case replay, retry, mark, bank, locate, clear, rejoin, undo
}

@MainActor @Observable final class Outings {
    enum Panel { case roads, activities, passport, book }
    let trips = RoadTrips()
    var panel: Panel?
    var score = FreestyleHUD()
    var replay = FreestyleReplay()
    var cards: [FreestyleCard] = [] {
        didSet {
            if !cards.indices.contains(stamp) { stamp=0; revealed=false }
        }
    }
    var index = 0
    var atCamp:Bool { camp != nil }
    var camp:RidgeGround.Camp? {
        didSet { if camp == nil && index==list.count { index=0 } }
    }
    var campSelected:Bool { atCamp && index==list.count }
    var stamp = 0
    var stampColumns: Int {
        switch cards.count {
        case 6: 3
        case 11...18: 6
        case 19: 7
        default: 5
        }
    }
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
            case .up: index = campSelected ? 3:atCamp && index<3 ? list.count:(index+3)%6
            case .down: index = campSelected ? 0:atCamp && index>=3 ? list.count:(index+3)%6
            case .right,.rb: index = campSelected ? 0:(index+1)%6
            case .left,.lb: index = campSelected ? 5:(index+5)%6
            case .accept: act(campSelected ? .sunrise:list[index].action)
            case .west: act(.mark)
            case .north: act(.retry)
            case .map: act(.roam)
            case .l3: act(.rejoin)
            case .r3: act(.undo)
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
                if key == .up || key == .down {
                    // Wrap within this column, including a partial last row.
                    let col=stamp%stampColumns
                    let last=col+((cards.count-1-col)/stampColumns)*stampColumns
                    if key == .up { stamp=stamp==col ? last:stamp-stampColumns }
                    else { stamp=stamp==last ? col:stamp+stampColumns }
                } else {
                    stamp=(stamp+cards.count+(key == .right ? 1:-1))%cards.count
                }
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
                        } else if let s=state.explore, !s.touring && state.cameraInfo==nil {
                            link(.rejoin,state.pad ? state.buttonLabel(.l3):"T",s.rejoinLabel)
                            if s.previous != nil {
                                link(.undo,state.pad ? state.buttonLabel(.r3):"U","Undo travel")
                            }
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
                        if let camp=outing.camp {
                            Text(camp.title).font(type(19))
                        } else {
                            Text("Take a detour. Find a jump. Stop for a photo.").font(type(19))
                        }
                    }
                    Spacer()
                    if outing.atCamp {
                        Button { outing.act(.sunrise) } label: {
                            Label("Wake for sunrise",systemImage:"sunrise.fill").font(outingItalic(24))
                                .padding(.horizontal,22).frame(height:56)
                                .foregroundStyle(outing.campSelected ? pine:bone)
                                .background(outing.campSelected ? wheat:fern,in:RoundedRectangle(cornerRadius:15))
                        }.onHover { if $0 { outing.index=outing.list.count } }
                    } else {
                        link(.roam,state.pad ? state.buttonLabel(.map):"Space","Keep exploring",primary:true)
                    }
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
    // A terrain jump is independent of the stop order. Use the landscape
    // nearest the approach, and the actual park for a local trail survey.
    private var stampLandscape: (image:String, title:String, region:String)? {
        if let district=state.district, let atlas=state.parkAtlas, outing.cards.indices.contains(outing.stamp) {
            let i=atlas.stops.indices.contains(outing.stamp) ? outing.stamp :
                outing.cards[outing.stamp].point.map { atlas.nearestStop($0) } ?? 0
            let stop=atlas.stops[i]
            return ("\(district.code)-\(stop.i).webp",stop.name,district.name)
        }
        if state.exploreCode=="OLYM" || state.exploreCode=="YOSE" {
            return (state.exploreArt,state.exploringStop.title,state.exploringStop.park)
        }
        return nil
    }
    private var stamps: some View {
        HStack(spacing:23) {
            if !outing.cards.isEmpty {
                let compact=outing.stampColumns>=6 && outing.cards.count>12
                let banner:CGFloat=compact ? 132:173
                VStack(alignment:.leading,spacing:7) {
                    HStack {
                        Text((state.district?.park ?? state.exploringStop.park).uppercased()).tracking(1.7)
                        Spacer()
                        Text("\(outing.score.discovered) / \(outing.cards.count)").monospacedDigit()
                    }.font(type(16)).lineLimit(1).minimumScaleFactor(0.73).padding(.horizontal,10).foregroundStyle(fern)
                    if let landscape=stampLandscape {
                        ZStack(alignment:.bottomLeading) {
                            artwork(landscape.image).resizable().scaledToFill()
                                .frame(width:527,height:banner).clipped()
                            LinearGradient(colors:[pine.opacity(0.06),pine.opacity(0.88)],startPoint:.center,endPoint:.bottom)
                            HStack(alignment:.lastTextBaseline) {
                                Text(landscape.title).font(outingItalic(29)).lineLimit(2).minimumScaleFactor(0.73)
                                Spacer()
                                Text(landscape.region.uppercased()).font(type(13)).tracking(1.4).foregroundStyle(wheat).lineLimit(2).multilineTextAlignment(.trailing)
                            }.padding(16)
                        }.frame(width:527,height:banner).clipShape(RoundedRectangle(cornerRadius:14))
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:outing.stampColumns),spacing:4) {
                        ForEach(outing.cards.indices,id:\.self) { i in
                            let card = outing.cards[i]
                            Button {
                                if outing.stamp == i { outing.input(.accept) }
                                else { outing.stamp = i; outing.revealed = false; outing.tip = "" }
                            } label: { medallion(i,card,compact:compact) }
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
                        link(.locate,state.ok,card.heading == nil ? "Pin on park map":"Pin the run-up",primary:true)
                    } else if !visible {
                        Button { outing.input(.accept) } label: { Text(state.ok+"   Reveal challenge").font(type(17)).foregroundStyle(wheat) }
                    }
                } else {
                    Text("Free sessions").font(outingItalic(33))
                    Text("Link jumps and drifts to bank a personal best here.")
                }
                Spacer(minLength:0)
                Text("Steer on the second tap to roll. Boost into a charged jump for a flip. Link clean jumps off-road for a bonus.")
                    .font(type(17)).foregroundStyle(mint).fixedSize(horizontal:false,vertical:true)
            }.padding(28).frame(maxWidth:.infinity).frame(height:468).background(fern,in:RoundedRectangle(cornerRadius:18))
        }
    }
    private func medallion(_ i:Int,_ card:FreestyleCard,compact:Bool) -> some View {
        let diameter:CGFloat=compact ? 70:82
        let selected = outing.stamp == i
        return ZStack {
            if card.unlocked {
                RangerStamp(id:card.id,number:i+1)
                    .frame(width:diameter,height:diameter)
                    .rotationEffect(.degrees(Double((i*11)%15)-7))
            } else {
                StampOutline(family:StampDesign(card.id).family)
                    .stroke(fern.opacity(selected ? 0.66:0.26),style:StrokeStyle(lineWidth:2,dash:[4.5,3.6]))
                    .frame(width:diameter-10,height:diameter-10)
                Text(String(format:"%02d",i+1)).font(outingItalic(23)).foregroundStyle(pine.opacity(selected ? 1:0.52))
            }
        }.frame(maxWidth:.infinity).frame(height:compact ? 79:94)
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
    var sign: ParkSign? { symbol.hasPrefix("park.") ? ParkSign(rawValue:String(symbol.dropFirst(5))):nil }
    init(_ id:String) {
        let rust = Color(red:0.66,green:0.235,blue:0.114)
        let blue = Color(red:0.115,green:0.32,blue:0.45)
        let plum = Color(red:0.42,green:0.235,blue:0.33)
        let cedar = Color(red:0.38,green:0.30,blue:0.115)
        switch id {
        case "olym-gap":              (symbol,family,ink) = ("leaf.fill",2,fern)
        case "yose-gap":              (symbol,family,ink) = ("bird.fill",0,plum)
        case "vogs-gap":              (symbol,family,ink) = ("sun.max.fill",3,cedar)
        case "ambo-gap":              (symbol,family,ink) = ("moon.fill",1,rust)
        case "kels-gap":              (symbol,family,ink) = ("wind",4,blue)
        case "artd-gap":              (symbol,family,ink) = ("paintpalette.fill",2,fern)
        case "shen-gap":              (symbol,family,ink) = ("leaf.fill",0,plum)
        case "abbt-gap":              (symbol,family,ink) = ("water.waves",3,blue)
        case "linn-gap":              (symbol,family,ink) = ("tree.fill",1,rust)
        case "smky-gap":              (symbol,family,ink) = ("sun.max.fill",4,blue)
        case "akak-gap":              (symbol,family,ink) = ("water.waves",2,blue)
        case "hilo-gap":              (symbol,family,ink) = ("leaf.fill",0,plum)
        case "havo-gap":              (symbol,family,ink) = ("mountain.2.fill",3,cedar)
        case "cocr-gap":              (symbol,family,ink) = ("bird.fill",1,rust)
        case "boqu-gap":              (symbol,family,ink) = ("water.waves",4,blue)
        case "chis-gap":              (symbol,family,ink) = ("mountain.2.fill",2,fern)
        case "ross-gap":              (symbol,family,ink) = ("sun.max.fill",0,plum)
        case "elen-gap":              (symbol,family,ink) = ("water.waves",3,blue)
        case "waca-gap":              (symbol,family,ink) = ("tree.fill",1,rust)
        case "boni-gap":              (symbol,family,ink) = ("mountain.2.fill",4,blue)
        case "wupa-gap":              (symbol,family,ink) = ("sun.horizon.fill",2,fern)
        case "grca-gap":              (symbol,family,ink) = ("sun.max.fill",0,plum)
        case "bald-gap":              (symbol,family,ink) = ("leaf.fill",3,cedar)
        case "mend-gap":              (symbol,family,ink) = ("water.waves",1,blue)
        case "psur-gap":              (symbol,family,ink) = ("wind",4,blue)
        case "leoc-gap":              (symbol,family,ink) = ("sun.horizon.fill",2,fern)
        case "amph-gap":              (symbol,family,ink) = ("tree.fill",0,plum)
        case "hogb-gap":              (symbol,family,ink) = ("mountain.2.fill",3,cedar)
        case "lcyn-gap":              (symbol,family,ink) = ("sun.max.fill",1,rust)
        case "burr-gap":              (symbol,family,ink) = ("mountain.2.fill",4,blue)
        case "goos-gap":              (symbol,family,ink) = ("water.waves",2,blue)
        case "vall-gap":              (symbol,family,ink) = ("mountain.2.fill",0,plum)
        case "moki-gap":              (symbol,family,ink) = ("bird.fill",3,cedar)
        case "nabr-gap":              (symbol,family,ink) = ("sun.horizon.fill",1,rust)
        case "diab-gap":              (symbol,family,ink) = ("water.waves",4,blue)
        case "decp-gap":              (symbol,family,ink) = ("wind",2,fern)
        case "ebey-gap":              (symbol,family,ink) = ("leaf.fill",0,plum)
        case "sequ-gap":              (symbol,family,ink) = ("mountain.2.fill",3,cedar)
        case "kica-gap":              (symbol,family,ink) = ("water.waves",1,blue)
        case "tiog-gap":              (symbol,family,ink) = ("mountain.2.fill",4,blue)
        case "olym-hello":            (symbol,family,ink) = ("hand.raised.fill",2,fern)
        case "olym-camp":             (symbol,family,ink) = ("tent.fill",0,plum)
        case "olym-river":            (symbol,family,ink) = ("water.waves",3,blue)
        case "olym-spruce":           (symbol,family,ink) = ("tree.fill",1,rust)
        case "olym-loop":             (symbol,family,ink) = ("arrow.up.right",4,blue)
        case "yose-sentinel":         (symbol,family,ink) = ("hand.raised.fill",2,fern)
        case "yose-bank":             (symbol,family,ink) = ("water.waves",0,blue)
        case "yose-south":            (symbol,family,ink) = ("arrow.triangle.2.circlepath",3,cedar)
        case "yose-falls":            (symbol,family,ink) = ("wind",1,rust)
        case "yose-gold":             (symbol,family,ink) = ("leaf.fill",4,blue)
        case "sequ-grove-hello":          (symbol,family,ink) = ("hand.raised.fill",1,cedar)
        case "sequ-treetops":             (symbol,family,ink) = ("park.sherman",4,rust)
        case "sequ-understory":           (symbol,family,ink) = ("leaf.fill",2,blue)
        case "sequ-meadow-roll":          (symbol,family,ink) = ("park.meadow",0,fern)
        case "sequ-side-door":            (symbol,family,ink) = ("building.columns.fill",3,plum)
        case "sequ-above-the-bends":      (symbol,family,ink) = ("park.turns",1,cedar)
        case "sequ-low-gear":             (symbol,family,ink) = ("arrow.up.forward",4,plum)
        case "sequ-stone-salute":         (symbol,family,ink) = ("park.steps",2,rust)
        case "sequ-wood-grain":           (symbol,family,ink) = ("circle.hexagongrid.fill",0,blue)
        case "sequ-thread-the-needle":    (symbol,family,ink) = ("park.log",3,fern)
        case "sequ-around-the-outside":   (symbol,family,ink) = ("arrow.triangle.2.circlepath",1,blue)
        case "sequ-clearing":             (symbol,family,ink) = ("sun.max.fill",4,cedar)
        case "sequ-cabin-call":           (symbol,family,ink) = ("house.fill",2,plum)
        case "sequ-redwood-rhythm":       (symbol,family,ink) = ("tree.fill",0,fern)
        case "sequ-hairpin-link":         (symbol,family,ink) = ("link",3,rust)
        case "sequ-sun-shaft":            (symbol,family,ink) = ("park.firstLight",1,plum)
        case "sequ-last-light":           (symbol,family,ink) = ("sunset.fill",4,blue)
        case "kica-end-of-the-road":      (symbol,family,ink) = ("flag.fill",3,fern)
        case "kica-water-skipper":        (symbol,family,ink) = ("water.waves",1,plum)
        case "kica-dome-roll":            (symbol,family,ink) = ("park.dome",4,cedar)
        case "kica-over-the-fence":       (symbol,family,ink) = ("park.meadow",2,plum)
        case "kica-creek-skip":           (symbol,family,ink) = ("drop.fill",0,rust)
        case "kica-sentinel-watch":       (symbol,family,ink) = ("binoculars.fill",3,blue)
        case "kica-whitewater":           (symbol,family,ink) = ("park.falls",1,fern)
        case "kica-moraine-turn":         (symbol,family,ink) = ("park.turns",4,blue)
        case "kica-into-the-grove":       (symbol,family,ink) = ("tree.fill",2,cedar)
        case "kica-south-fork-turn":      (symbol,family,ink) = ("park.meander",0,plum)
        case "kica-tent-poles":           (symbol,family,ink) = ("park.tent",3,fern)
        case "kica-bank-to-bank":         (symbol,family,ink) = ("park.viaduct",1,rust)
        case "kica-river-run":            (symbol,family,ink) = ("bolt.fill",4,plum)
        case "kica-canyon-echo":          (symbol,family,ink) = ("waveform",2,blue)
        case "kica-below-the-wall":       (symbol,family,ink) = ("park.wall",0,cedar)
        case "kica-north-bank":           (symbol,family,ink) = ("arrow.turn.up.right",3,rust)
        case "kica-southbound":           (symbol,family,ink) = ("arrow.down.right",1,blue)
        case "tiog-dome-hello":           (symbol,family,ink) = ("park.dome",0,plum)
        case "tiog-golden-mile":          (symbol,family,ink) = ("park.meadow",3,rust)
        case "tiog-old-road-roll":        (symbol,family,ink) = ("park.lodge",1,blue)
        case "tiog-springboard":          (symbol,family,ink) = ("drop.fill",4,fern)
        case "tiog-river-air":            (symbol,family,ink) = ("park.viaduct",2,blue)
        case "tiog-granite-slide":        (symbol,family,ink) = ("mountain.2.fill",0,cedar)
        case "tiog-trail-mix":            (symbol,family,ink) = ("leaf.fill",3,plum)
        case "tiog-coast-to-crest":       (symbol,family,ink) = ("park.ridge",1,fern)
        case "tiog-fork-shift":           (symbol,family,ink) = ("park.meander",4,rust)
        case "tiog-sky-flip":             (symbol,family,ink) = ("bird.fill",2,plum)
        case "tiog-high-saddle":          (symbol,family,ink) = ("park.mount",0,blue)
        case "tiog-the-divide":           (symbol,family,ink) = ("park.gate",3,cedar)
        case "tiog-last-lake":            (symbol,family,ink) = ("water.waves",1,rust)
        case "tiog-mountain-double":      (symbol,family,ink) = ("link",4,blue)
        case "tiog-thin-air":             (symbol,family,ink) = ("wind",2,fern)
        case "tiog-over-the-top":         (symbol,family,ink) = ("chevron.up.2",0,plum)
        case "tiog-westward":             (symbol,family,ink) = ("sunset.fill",3,cedar)
        case "diab-lake-hello":           (symbol,family,ink) = ("hand.raised.fill",0,blue)
        case "diab-spillway":             (symbol,family,ink) = ("park.spillway",3,cedar)
        case "diab-pyramid-roll":         (symbol,family,ink) = ("park.mount",4,rust)
        case "diab-head-start":           (symbol,family,ink) = ("tree.fill",1,plum)
        case "diab-last-campsite":        (symbol,family,ink) = ("park.tent",2,cedar)
        case "diab-launch-day":           (symbol,family,ink) = ("sailboat.fill",0,rust)
        case "diab-thunder-air":          (symbol,family,ink) = ("bolt.fill",3,plum)
        case "diab-other-shore":          (symbol,family,ink) = ("water.waves",4,fern)
        case "diab-fir-ladder":           (symbol,family,ink) = ("chevron.up.2",1,rust)
        case "diab-window-seat":          (symbol,family,ink) = ("binoculars.fill",2,plum)
        case "diab-high-water":           (symbol,family,ink) = ("park.firstLight",0,fern)
        case "diab-count-me-in":          (symbol,family,ink) = ("link",3,blue)
        case "diab-creek-crossing":       (symbol,family,ink) = ("park.falls",4,plum)
        case "diab-cascade-flip":         (symbol,family,ink) = ("arrow.triangle.2.circlepath",1,fern)
        case "diab-water-wings":          (symbol,family,ink) = ("bird.fill",2,blue)
        case "diab-drop-in":              (symbol,family,ink) = ("arrow.down.right",0,cedar)
        case "diab-goodbye-gorge":        (symbol,family,ink) = ("mountain.2.fill",3,fern)
        case "decp-island-wave":          (symbol,family,ink) = ("park.islets",1,blue)
        case "decp-fly-line":             (symbol,family,ink) = ("waveform.path",2,cedar)
        case "decp-launch-ramp":          (symbol,family,ink) = ("arrow.up.forward",0,rust)
        case "decp-headland":             (symbol,family,ink) = ("sunset.fill",3,blue)
        case "decp-beacon":               (symbol,family,ink) = ("park.beacon",4,cedar)
        case "decp-short-span":           (symbol,family,ink) = ("park.viaduct",1,rust)
        case "decp-between-bridges":      (symbol,family,ink) = ("link",2,plum)
        case "decp-green-steel":          (symbol,family,ink) = ("road.lanes",0,cedar)
        case "decp-goose-roll":           (symbol,family,ink) = ("bird.fill",3,rust)
        case "decp-salt-spray":           (symbol,family,ink) = ("water.waves",4,plum)
        case "decp-berry-picking":        (symbol,family,ink) = ("leaf.fill",1,fern)
        case "decp-beach-break":          (symbol,family,ink) = ("sun.max.fill",2,rust)
        case "decp-return-ticket":        (symbol,family,ink) = ("arrow.2.squarepath",0,plum)
        case "decp-two-islands":          (symbol,family,ink) = ("tree.fill",3,fern)
        case "decp-into-the-pass":        (symbol,family,ink) = ("bolt.fill",4,blue)
        case "decp-cove-approach":        (symbol,family,ink) = ("arrow.turn.up.right",1,plum)
        case "decp-over-the-tide":        (symbol,family,ink) = ("wind",2,fern)
        case "ebey-prairie-hello":        (symbol,family,ink) = ("hand.raised.fill",3,blue)
        case "ebey-south-fork":           (symbol,family,ink) = ("arrow.turn.down.left",4,cedar)
        case "ebey-hay-bale":             (symbol,family,ink) = ("park.bale",1,fern)
        case "ebey-down-to-the-sea":      (symbol,family,ink) = ("water.waves",2,blue)
        case "ebey-first-landing":        (symbol,family,ink) = ("flag.fill",0,cedar)
        case "ebey-low-tide":             (symbol,family,ink) = ("sunset.fill",3,rust)
        case "ebey-switchback":           (symbol,family,ink) = ("park.turns",4,blue)
        case "ebey-up-the-bank":          (symbol,family,ink) = ("chevron.up.2",1,cedar)
        case "ebey-farm-lane":            (symbol,family,ink) = ("park.barn",2,rust)
        case "ebey-terry-double":         (symbol,family,ink) = ("link",0,plum)
        case "ebey-town-line":            (symbol,family,ink) = ("building.2.fill",3,cedar)
        case "ebey-keepers-wave":         (symbol,family,ink) = ("park.beacon",4,rust)
        case "ebey-last-boat":            (symbol,family,ink) = ("park.boat",1,plum)
        case "ebey-full-circle":          (symbol,family,ink) = ("arrow.triangle.2.circlepath",2,fern)
        case "ebey-ferry-fare":           (symbol,family,ink) = ("key.fill",0,rust)
        case "ebey-on-the-rise":          (symbol,family,ink) = ("bird.fill",3,plum)
        case "ebey-bluff-run":            (symbol,family,ink) = ("park.ridge",4,fern)
        case "goos-two-bends":           (symbol,family,ink) = ("park.meander",0,rust)
        case "goos-rim-runner":          (symbol,family,ink) = ("waveform.path",3,blue)
        case "goos-point-of-return":     (symbol,family,ink) = ("arrow.uturn.backward",1,fern)
        case "goos-off-the-highway":     (symbol,family,ink) = ("bolt.fill",4,cedar)
        case "goos-heat-shimmer":        (symbol,family,ink) = ("sun.max.fill",2,rust)
        case "goos-road-to-the-rim":     (symbol,family,ink) = ("flag.fill",0,blue)
        case "goos-elbow-room":          (symbol,family,ink) = ("arrow.turn.down.left",3,fern)
        case "goos-ship-in-sight":       (symbol,family,ink) = ("sailboat.fill",1,cedar)
        case "goos-over-the-rise":       (symbol,family,ink) = ("arrow.up.forward",4,rust)
        case "goos-tent-flap":           (symbol,family,ink) = ("park.tent",2,blue)
        case "goos-red-steps":           (symbol,family,ink) = ("square.stack.3d.up.fill",0,fern)
        case "goos-roadside-combo":      (symbol,family,ink) = ("link",3,cedar)
        case "goos-hat-trick":           (symbol,family,ink) = ("park.hat",1,rust)
        case "goos-along-the-edge":      (symbol,family,ink) = ("park.meander",4,blue)
        case "goos-desert-wind":         (symbol,family,ink) = ("wind",2,fern)
        case "goos-roll-up-camp":        (symbol,family,ink) = ("park.tent",0,cedar)
        case "goos-leaving-the-rim":     (symbol,family,ink) = ("location.north.fill",3,rust)
        case "vall-castle-guard":        (symbol,family,ink) = ("park.castle",3,fern)
        case "vall-first-dust":          (symbol,family,ink) = ("wind",1,cedar)
        case "vall-all-aboard":          (symbol,family,ink) = ("sailboat.fill",4,plum)
        case "vall-rooster-tail":        (symbol,family,ink) = ("bird.fill",2,rust)
        case "vall-the-gate":            (symbol,family,ink) = ("park.gate",0,fern)
        case "vall-overboard":           (symbol,family,ink) = ("water.waves",3,cedar)
        case "vall-pinch-point":         (symbol,family,ink) = ("point.topleft.down.to.point.bottomright.curvepath.fill",1,plum)
        case "vall-double-wall":         (symbol,family,ink) = ("square.stack.3d.up.fill",4,rust)
        case "vall-lone-spire":          (symbol,family,ink) = ("park.needle",2,fern)
        case "vall-bottoms-up":          (symbol,family,ink) = ("arrow.triangle.2.circlepath",0,cedar)
        case "vall-flat-out":            (symbol,family,ink) = ("hare.fill",3,plum)
        case "vall-two-gears":           (symbol,family,ink) = ("gearshape.fill",1,rust)
        case "vall-westward":            (symbol,family,ink) = ("arrow.turn.up.right",4,fern)
        case "vall-eastbound-sail":      (symbol,family,ink) = ("sailboat.fill",2,cedar)
        case "vall-under-the-crown":     (symbol,family,ink) = ("crown.fill",0,plum)
        case "vall-low-road":            (symbol,family,ink) = ("arrow.uturn.right",3,rust)
        case "vall-cliff-hanger":        (symbol,family,ink) = ("park.turns",1,fern)
        case "moki-across-the-valley":   (symbol,family,ink) = ("binoculars.fill",1,plum)
        case "moki-base-camp":           (symbol,family,ink) = ("bolt.fill",4,rust)
        case "moki-pavement-ends":       (symbol,family,ink) = ("road.lanes",2,blue)
        case "moki-round-one":           (symbol,family,ink) = ("park.turns",0,fern)
        case "moki-cliff-roll":          (symbol,family,ink) = ("arrow.triangle.2.circlepath",3,plum)
        case "moki-in-the-trough":       (symbol,family,ink) = ("waveform.path",1,rust)
        case "moki-red-air":             (symbol,family,ink) = ("park.castle",4,blue)
        case "moki-round-two":           (symbol,family,ink) = ("arrow.uturn.left",2,fern)
        case "moki-cap-flip":            (symbol,family,ink) = ("park.hat",0,plum)
        case "moki-above-the-grade":     (symbol,family,ink) = ("square.stack.3d.up.fill",3,rust)
        case "moki-mesa-run":            (symbol,family,ink) = ("gearshape.fill",1,blue)
        case "moki-high-five":           (symbol,family,ink) = ("hand.raised.fill",4,fern)
        case "moki-cedar-line":          (symbol,family,ink) = ("tree.fill",2,plum)
        case "moki-going-up":            (symbol,family,ink) = ("arrow.up.forward",0,rust)
        case "moki-downshift":           (symbol,family,ink) = ("arrow.down.right",3,blue)
        case "moki-muley-leap":          (symbol,family,ink) = ("park.meander",1,fern)
        case "moki-long-way-north":      (symbol,family,ink) = ("location.north.fill",4,plum)
        case "nabr-stone-ribbon":        (symbol,family,ink) = ("park.thin",4,blue)
        case "nabr-front-desk":          (symbol,family,ink) = ("building.2.fill",2,fern)
        case "nabr-sun-powered":         (symbol,family,ink) = ("sun.max.fill",0,cedar)
        case "nabr-night-shift":         (symbol,family,ink) = ("park.tent",3,plum)
        case "nabr-one-way":             (symbol,family,ink) = ("road.lanes",1,blue)
        case "nabr-canyon-air":          (symbol,family,ink) = ("park.bridge",4,fern)
        case "nabr-high-arch":           (symbol,family,ink) = ("arrow.triangle.2.circlepath",2,cedar)
        case "nabr-white-water":         (symbol,family,ink) = ("water.waves",0,plum)
        case "nabr-second-span":         (symbol,family,ink) = ("park.span",3,blue)
        case "nabr-mesa-hop":            (symbol,family,ink) = ("arrow.up.forward",1,fern)
        case "nabr-armstrong-weave":     (symbol,family,ink) = ("waveform.path",4,cedar)
        case "nabr-below-the-span":      (symbol,family,ink) = ("park.thin",2,plum)
        case "nabr-juniper-rush":        (symbol,family,ink) = ("tree.fill",0,blue)
        case "nabr-pair-of-windows":     (symbol,family,ink) = ("rectangle.split.2x2",3,fern)
        case "nabr-light-foot":          (symbol,family,ink) = ("park.firstLight",1,cedar)
        case "nabr-into-the-loop":       (symbol,family,ink) = ("arrow.2.squarepath",4,plum)
        case "nabr-last-approach":       (symbol,family,ink) = ("bird.fill",2,blue)
        case "amph-curtain-call":           (symbol,family,ink) = ("hands.clap.fill",0,rust)
        case "amph-tap-the-hammer":         (symbol,family,ink) = ("park.hammer",3,cedar)
        case "amph-between-the-fins":       (symbol,family,ink) = ("bolt.fill",1,plum)
        case "amph-two-for-two":            (symbol,family,ink) = ("arrow.2.squarepath",3,fern)
        case "amph-east-of-dawn":           (symbol,family,ink) = ("sunrise.fill",1,blue)
        case "amph-queens-spin":            (symbol,family,ink) = ("crown.fill",4,rust)
        case "amph-pink-slip":              (symbol,family,ink) = ("wind",1,rust)
        case "amph-point-to-point":         (symbol,family,ink) = ("location.north.fill",4,cedar)
        case "amph-open-window":            (symbol,family,ink) = ("rectangle.split.2x2",2,plum)
        case "amph-peekaboo":               (symbol,family,ink) = ("eye.fill",4,fern)
        case "amph-pine-needle":            (symbol,family,ink) = ("tree.fill",2,blue)
        case "amph-fairy-dust":             (symbol,family,ink) = ("sparkles",0,rust)
        case "amph-rim-shot":               (symbol,family,ink) = ("mountain.2.fill",2,rust)
        case "amph-southern-exposure":      (symbol,family,ink) = ("sun.max.fill",0,cedar)
        case "amph-fairy-ring":             (symbol,family,ink) = ("circle.hexagongrid.fill",3,plum)
        case "amph-lodge-keys":             (symbol,family,ink) = ("key.fill",0,fern)
        case "amph-end-to-end":             (symbol,family,ink) = ("arrow.left.and.right",3,blue)
        case "hogb-knife-edge":             (symbol,family,ink) = ("park.ridge",2,rust)
        case "hogb-river-runner":           (symbol,family,ink) = ("water.waves",4,cedar)
        case "hogb-red-bank":               (symbol,family,ink) = ("arrow.uturn.backward",2,plum)
        case "hogb-through-the-arch":       (symbol,family,ink) = ("park.bridge",0,fern)
        case "hogb-gold-rush":              (symbol,family,ink) = ("leaf.fill",2,blue)
        case "hogb-swing-shift":            (symbol,family,ink) = ("arrow.left.arrow.right",0,rust)
        case "hogb-plunge-pool":            (symbol,family,ink) = ("park.falls",3,rust)
        case "hogb-high-gear":              (symbol,family,ink) = ("gearshape.fill",0,cedar)
        case "hogb-white-caps":             (symbol,family,ink) = ("cloud.fill",3,plum)
        case "hogb-no-shoulder":            (symbol,family,ink) = ("point.topleft.down.to.point.bottomright.curvepath.fill",1,fern)
        case "hogb-saddle-up":              (symbol,family,ink) = ("arrow.up.forward",3,blue)
        case "hogb-high-dive":              (symbol,family,ink) = ("arrow.down.right",1,rust)
        case "hogb-boulder-dash":           (symbol,family,ink) = ("hare.fill",4,rust)
        case "hogb-crest-to-crest":         (symbol,family,ink) = ("mountain.2.fill",1,cedar)
        case "hogb-back-to-earth":          (symbol,family,ink) = ("arrow.down.to.line",4,plum)
        case "hogb-around-the-bend":        (symbol,family,ink) = ("arrow.uturn.right",2,fern)
        case "hogb-cross-country":          (symbol,family,ink) = ("map.fill",4,blue)
        case "lcyn-red-ribbon":             (symbol,family,ink) = ("flag.fill",3,rust)
        case "lcyn-deer-crossing":          (symbol,family,ink) = ("pawprint.fill",1,cedar)
        case "lcyn-round-the-gulch":        (symbol,family,ink) = ("arrow.triangle.2.circlepath",3,plum)
        case "lcyn-call-and-response":      (symbol,family,ink) = ("waveform",1,fern)
        case "lcyn-under-cover":            (symbol,family,ink) = ("umbrella.fill",4,blue)
        case "lcyn-wall-to-wall":           (symbol,family,ink) = ("arrow.left.and.right",1,rust)
        case "lcyn-twin-towers":            (symbol,family,ink) = ("pause.fill",4,rust)
        case "lcyn-daylight":               (symbol,family,ink) = ("sun.max.fill",2,cedar)
        case "lcyn-rise-and-shine":         (symbol,family,ink) = ("park.firstLight",4,plum)
        case "lcyn-wolverine":              (symbol,family,ink) = ("hare.fill",2,fern)
        case "lcyn-wash-out":               (symbol,family,ink) = ("water.waves",0,blue)
        case "lcyn-painted-circle":         (symbol,family,ink) = ("paintpalette.fill",2,rust)
        case "lcyn-high-five":              (symbol,family,ink) = ("hand.raised.fill",0,rust)
        case "lcyn-sound-barrier":          (symbol,family,ink) = ("bolt.fill",3,cedar)
        case "lcyn-deer-leap":              (symbol,family,ink) = ("leaf.fill",0,plum)
        case "lcyn-bed-roll":               (symbol,family,ink) = ("park.tent",3,fern)
        case "lcyn-wide-open":              (symbol,family,ink) = ("bird.fill",1,blue)
        case "burr-over-the-fold":          (symbol,family,ink) = ("square.stack.3d.up.fill",4,rust)
        case "burr-big-sky":                (symbol,family,ink) = ("cloud.sun.fill",2,cedar)
        case "burr-hoofprint":              (symbol,family,ink) = ("pawprint.fill",0,plum)
        case "burr-muley-twist":            (symbol,family,ink) = ("arrow.triangle.swap",2,fern)
        case "burr-strike-a-pose":          (symbol,family,ink) = ("camera.fill",0,blue)
        case "burr-first-return":           (symbol,family,ink) = ("arrow.uturn.right",3,rust)
        case "burr-double-back":            (symbol,family,ink) = ("park.turns",0,rust)
        case "burr-low-gear":               (symbol,family,ink) = ("gearshape.fill",3,cedar)
        case "burr-thread-the-needle":      (symbol,family,ink) = ("scope",1,plum)
        case "burr-northbound-dust":        (symbol,family,ink) = ("location.north.fill",3,fern)
        case "burr-surprise-landing":       (symbol,family,ink) = ("sparkles",1,blue)
        case "burr-ranger-slide":           (symbol,family,ink) = ("shield.fill",4,rust)
        case "burr-postage-paid":           (symbol,family,ink) = ("envelope.fill",1,rust)
        case "burr-down-payment":           (symbol,family,ink) = ("arrow.down.to.line",4,cedar)
        case "burr-hill-climber":           (symbol,family,ink) = ("chevron.up.2",2,plum)
        case "burr-valley-floor":           (symbol,family,ink) = ("mountain.2.fill",4,fern)
        case "burr-last-look":              (symbol,family,ink) = ("binoculars.fill",2,blue)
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

// Single-color marks stay legible on both the 50 pt live toast and the
// full-size passport. The number, ink, and border come from RangerStamp.
private enum ParkSign:String,Shape {
    case hammer, ridge, bridge, falls, firstLight, tent, turns
    case sherman, log, steps, meadow, dome, lodge, wall
    case spillway, viaduct, beacon, boat, barn, bale, mount, islets
    case meander, hat, castle, gate, needle, thin, span
    func path(in rect:CGRect) -> Path {
        var p=Path()
        func v(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
        func edge(_ points:[CGPoint]) {
            p.addLines(points)
            p.closeSubpath()
        }
        switch self {
        case .sherman:
            edge([v(5,31),v(11,27),v(13,19),v(7,17),v(4,12),v(7,13),v(6,7),v(10,9),
                  v(10,4),v(13,5),v(16,0),v(21,4),v(22,9),v(25,6),v(25,12),v(28,11),
                  v(25,17),v(19,19),v(21,27),v(27,31),v(18,30),v(16,24),v(14,30)])
        case .log:
            edge([v(0,6),v(7,10),v(10,6),v(10,10),v(32,14),v(31,23),v(23,23),
                  v(23,18),v(21,16),v(13,16),v(10,18),v(10,23),v(5,21),v(1,24),
                  v(2,18),v(0,16),v(3,14)])
            edge([v(7,30),v(14,20),v(19,20),v(25,30)])
        case .steps:
            edge([v(2,28),v(9,28),v(9,22),v(14,22),v(14,16),v(19,16),v(19,10),v(24,10),
                  v(24,4),v(30,4),v(30,30),v(2,30)])
            edge([v(1,22),v(19,0),v(21,2),v(3,24)])
        case .dome:
            p.move(to:v(0,26))
            p.addCurve(to:v(25,7),control1:v(17,18),control2:v(14,5))
            p.addQuadCurve(to:v(32,26),control:v(31,5))
            p.closeSubpath()
            edge([v(20,24),v(25,11),v(24,24)])
        case .meadow:
            p.addEllipse(in:CGRect(x:12,y:1,width:9,height:9))
            edge([v(1,27),v(1,12),v(7,17),v(9,25),v(10,15),v(15,24),v(21,13),
                  v(20,24),v(25,17),v(31,13),v(28,24),v(31,21),v(31,29),v(1,29)])
        case .lodge:
            edge([v(1,11),v(15,4),v(23,7),v(23,2),v(27,2),v(27,9),v(31,11),v(31,14),
                  v(28,14),v(28,28),v(20,28),v(20,20),v(18,17),v(14,17),v(12,20),
                  v(12,28),v(4,28),v(4,14),v(1,14)])
            for x:CGFloat in [6,22] { p.addRect(CGRect(x:x,y:16,width:4,height:6)) }
        case .wall:
            edge([v(1,27),v(5,5),v(12,2),v(17,7),v(17,18),v(21,20),
                  v(24,11),v(28,9),v(31,28),v(20,25),v(9,29)])
            edge([v(8,23),v(10,8),v(12,13),v(11,22)])
        case .spillway:
            edge([v(0,4),v(16,7),v(32,4),v(29,24),v(3,24)])
            for x:CGFloat in [6,12,18,24] { p.addRect(CGRect(x:x,y:10,width:3,height:12)) }
            edge([v(2,27),v(7,26),v(12,27),v(17,26),v(22,27),v(27,26),v(31,27),v(30,30),v(2,30)])
        case .viaduct:
            p.move(to:v(0,5)); p.addLine(to:v(32,5)); p.addLine(to:v(32,25)); p.addLine(to:v(28,25))
            p.addCurve(to:v(4,25),control1:v(25,8),control2:v(7,8))
            p.addLine(to:v(0,25)); p.closeSubpath()
            edge([v(3,9),v(9,9),v(3,15)])
            edge([v(23,9),v(29,9),v(29,15)])
            p.addRect(CGRect(x:5,y:27,width:22,height:3))
        case .beacon:
            edge([v(7,31),v(11,15),v(8,12),v(8,9),v(10,9),v(10,5),v(16,1),
                  v(22,5),v(22,9),v(24,9),v(24,12),v(21,15),v(25,31)])
            p.addRect(CGRect(x:13,y:6,width:6,height:4))
            edge([v(12,20),v(19,16),v(20,20),v(11,25)])
            for x:CGFloat in [0,26] { p.addRect(CGRect(x:x,y:6,width:6,height:3)) }
        case .boat:
            edge([v(0,21),v(4,21),v(4,12),v(7,12),v(7,6),v(11,6),v(11,12),
                  v(14,12),v(14,3),v(18,3),v(18,12),v(21,12),v(21,6),v(25,6),
                  v(25,12),v(28,12),v(28,21),v(32,21),v(27,28),v(5,28)])
            for x:CGFloat in [7,14,21] { p.addRect(CGRect(x:x,y:15,width:4,height:4)) }
        case .barn:
            edge([v(0,16),v(5,7),v(16,2),v(27,7),v(32,16),v(29,16),v(29,30),
                  v(20,30),v(20,19),v(12,19),v(12,30),v(3,30),v(3,16)])
            p.addRect(CGRect(x:13,y:8,width:6,height:6))
        case .bale:
            p.addEllipse(in:CGRect(x:0,y:9,width:21,height:21))
            p.addEllipse(in:CGRect(x:5,y:14,width:11,height:11))
            p.addEllipse(in:CGRect(x:9,y:18,width:3,height:3))
            p.move(to:v(10,6)); p.addLine(to:v(19,2))
            p.addCurve(to:v(29,21),control1:v(28,-1),control2:v(37,16))
            p.addLine(to:v(24,25))
            p.addQuadCurve(to:v(10,6),control:v(26,7)); p.closeSubpath()
        case .mount:
            edge([v(0,27),v(13,3),v(21,17),v(25,11),v(32,27)])
            edge([v(7,24),v(13,11),v(17,19),v(12,18)])
        case .islets:
            edge([v(0,19),v(6,14),v(7,9),v(10,3),v(12,12),v(16,18),v(16,20),v(0,22)])
            edge([v(18,20),v(21,15),v(25,9),v(30,16),v(32,21)])
            p.addRect(CGRect(x:4,y:25,width:24,height:3))
        case .meander:
            p.move(to:v(1,24))
            p.addCurve(to:v(11,10),control1:v(4,30),control2:v(2,3))
            p.addCurve(to:v(21,22),control1:v(15,14),control2:v(14,30))
            p.addCurve(to:v(31,8),control1:v(25,16),control2:v(24,1))
            p=p.strokedPath(.init(lineWidth:4.3,lineCap:.round,lineJoin:.round))
        case .hat:
            edge([v(1,19),v(10,15),v(12,7),v(20,7),v(22,15),v(31,19),v(31,22),
                  v(19,23),v(21,30),v(10,30),v(13,23),v(1,22)])
        case .castle:
            edge([v(0,30),v(8,21),v(9,7),v(11,4),v(15,4),v(15,8),v(18,8),v(18,5),
                  v(23,5),v(23,18),v(26,24),v(32,30)])
            p.addRect(CGRect(x:13,y:12,width:2.6,height:8))
        case .gate:
            edge([v(0,29),v(4,20),v(5,5),v(11,3),v(12,21),v(14,29)])
            edge([v(18,29),v(21,18),v(22,6),v(28,8),v(28,22),v(32,29)])
        case .needle:
            edge([v(1,31),v(11,18),v(13,8),v(11,6),v(13,2),v(20,2),v(19,9),
                  v(20,18),v(24,23),v(31,31)])
        case .thin:
            p.move(to:v(1,27)); p.addLine(to:v(1,10))
            p.addQuadCurve(to:v(31,6),control:v(17,10))
            p.addLine(to:v(31,27)); p.addLine(to:v(26,27))
            p.addCurve(to:v(7,27),control1:v(25,6),control2:v(9,10))
            p.closeSubpath()
        case .span:
            p.move(to:v(1,28)); p.addLine(to:v(1,5))
            p.addQuadCurve(to:v(31,5),control:v(14,9))
            p.addLine(to:v(31,28)); p.addLine(to:v(24,28))
            p.addCurve(to:v(9,28),control1:v(23,12),control2:v(8,13))
            p.closeSubpath()
            edge([v(4,9),v(27,11),v(27,13),v(4,12)])
        case .hammer:
            edge([v(6,31),v(10,27),v(11,21),v(14,16),v(13,11),v(9,10),v(7,5),v(9,2),
                  v(21,1),v(24,4),v(23,9),v(18,11),v(17,17),v(20,23),v(21,27),v(26,31)])
        case .ridge:
            edge([v(2,30),v(12,11),v(15,6),v(14,2),v(18,2),v(20,7),v(19,11),v(30,30)])
            edge([v(14,28),v(18,28),v(17,21),v(15,21)])
            edge([v(15,18),v(17,18),v(16.5,13),v(15.5,13)])
        case .bridge:
            p.move(to:v(1,29)); p.addLine(to:v(4,13))
            p.addQuadCurve(to:v(26,6),control:v(14,4))
            p.addLine(to:v(31,29)); p.addLine(to:v(24,29))
            p.addCurve(to:v(8,29),control1:v(25,8),control2:v(9,11))
            p.closeSubpath()
        case .falls:
            edge([v(4,2),v(19,2),v(22,6),v(22,22),v(26,24),v(7,24),v(12,20),v(12,10),v(9,7),v(4,7)])
            p.addRect(CGRect(x:15,y:9,width:2.5,height:12))
            p.addRoundedRect(in:CGRect(x:2,y:27,width:28,height:3),cornerSize:CGSize(width:1.5,height:1.5))
        case .firstLight:
            for i in -2...2 {
                let a=CGFloat(i)*0.58
                p.move(to:v(16+cos(a)*10,16+sin(a)*10))
                p.addLine(to:v(16+cos(a)*14,16+sin(a)*14))
            }
            p=p.strokedPath(.init(lineWidth:2.5,lineCap:.round)).applying(CGAffineTransform(a:0,b:-1,c:1,d:0,tx:0,ty:32))
            p.move(to:v(8,17)); p.addCurve(to:v(24,17),control1:v(8,6),control2:v(24,6)); p.closeSubpath()
            p.addRect(CGRect(x:1,y:20,width:30,height:3))
            p.addRect(CGRect(x:9,y:26,width:14,height:3))
        case .tent:
            edge([v(0,29),v(15,5),v(18,5),v(32,29),v(22,29),v(16,13),v(10,29)])
        case .turns:
            p.move(to:v(5,30)); p.addLine(to:v(24,22))
            p.addCurve(to:v(23,16),control1:v(31,19),control2:v(29,15))
            p.addLine(to:v(8,19))
            p.addCurve(to:v(7,12),control1:v(2,20),control2:v(0,15))
            p.addLine(to:v(26,3))
            p=p.strokedPath(.init(lineWidth:4.5,lineCap:.round,lineJoin:.round))
        }
        return p.applying(CGAffineTransform(translationX:rect.minX,y:rect.minY).scaledBy(x:rect.width/32,y:rect.height/32))
    }
}

struct RangerStamp: View {
    static func hasArtwork(_ id:String) -> Bool {
        let art=StampDesign(id)
        return art.sign != nil || NSImage(systemSymbolName:art.symbol,accessibilityDescription:nil) != nil
    }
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
                if let sign=art.sign {
                    sign.fill(bone,style:FillStyle(eoFill:true))
                        .frame(width:side*0.4,height:side*0.4).offset(y:-side*0.074)
                } else {
                    Image(systemName:art.symbol).font(.system(size:side*0.335,weight:.bold))
                        .symbolRenderingMode(.monochrome).foregroundStyle(bone)
                        .rotationEffect(.degrees(id=="west" ? -65:0)).offset(y:-side*0.062)
                }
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
                            if land && score.offRoadBonus>0 {
                                Text("OFF-ROAD +\(score.offRoadBonus)").foregroundStyle(wheat)
                                Text(String(format:"%.1f m",score.airDistance))
                            } else {
                                if land { Text(clean ? "CLEAN":"LANDED").foregroundStyle(wheat) }
                                Text(String(format:"%.1f m   ·   %.2f s",score.airDistance,score.airTime))
                            }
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
