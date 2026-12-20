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
                artwork((["YOSE","OLYM"].contains(state.exploreCode) ? state.exploreCode:"JOTR")+".jpg")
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
                        Text("JOSHUA TREE").tracking(1.7)
                        Spacer()
                        Text("\(outing.score.discovered) / \(outing.cards.count)").monospacedDigit()
                    }.font(type(16)).padding(.horizontal,14).foregroundStyle(fern)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:5),spacing:4) {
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
                    Text(card.unlocked ? "STAMPED   /   \(card.best.formatted()) PTS":"DISCOVERY   /   "+String(format:"%02d",outing.stamp+1))
                        .font(type(15)).tracking(1).foregroundStyle(wheat)
                    Text(visible ? card.title:"Uncharted").font(outingItalic(34)).minimumScaleFactor(0.76).lineLimit(2)
                    Text(visible ? card.detail:card.hint).font(type(19)).fixedSize(horizontal:false,vertical:true)
                    if visible && card.point != nil {
                        link(.locate,state.ok,"Pin on park map",primary:true)
                    } else if !visible {
                        Button { outing.input(.accept) } label: { Text(state.ok+"   Reveal challenge").font(type(17)).foregroundStyle(wheat) }
                    }
                } else {
                    Text("Free sessions").font(outingItalic(33))
                    Text("Bank a personal best on this drive. The first set of named challenges is in Joshua Tree.")
                }
                Spacer(minLength:0)
                Text("Steer on the second tap to roll. Try a charged boost jump for a flip. Land clean and keep the line going.")
                    .font(type(17)).foregroundStyle(mint).fixedSize(horizontal:false,vertical:true)
            }.padding(28).frame(maxWidth:.infinity).frame(height:468).background(fern,in:RoundedRectangle(cornerRadius:18))
        }
    }
    private func medallion(_ i:Int,_ card:FreestyleCard) -> some View {
        let selected = outing.stamp == i
        let icons = ["bolt.fill","mountain.2.fill","wind","sun.max.fill","bird.fill","flag.checkered","leaf.fill","sparkles"]
        return ZStack {
            Circle().strokeBorder(fern.opacity(card.unlocked ? 1:0.28),style:StrokeStyle(lineWidth:2.5,dash:card.unlocked ? []:[4,4])).padding(8)
            if card.unlocked {
                Image(systemName:icons[i%icons.count]).font(.system(size:29,weight:.black))
                    .rotationEffect(.degrees(Double(i%5)*5-12)).foregroundStyle(fern)
            } else { Text(String(format:"%02d",i+1)).font(outingItalic(24)).foregroundStyle(pine.opacity(selected ? 1:0.43)) }
        }.frame(width:94,height:94).background(selected ? wheat:.clear,in:RoundedRectangle(cornerRadius:16))
    }
}

struct FreestyleToast: View {
    let state: Dashboard
    let score: FreestyleHUD
    private var visible: Bool { score.active && (score.score > 0 || (score.airborne && score.airTime > 0.14) || score.noticeLeft > 0) }
    var body: some View {
        if visible {
            GeometryReader { g in
                VStack(spacing:6) {
                    if score.noticeLeft > 0 && !score.notice.isEmpty {
                        Label(score.notice,systemImage:score.notice == "Line broken" ? "xmark.circle.fill":"seal.fill")
                            .font(outingItalic(23)).lineLimit(1).minimumScaleFactor(0.8)
                            .padding(.horizontal,18).frame(height:40).foregroundStyle(pine).background(wheat,in:Capsule())
                            .transition(.scale(scale:0.84).combined(with:.opacity))
                    }
                    if score.airborne || score.score > 0 {
                        VStack(spacing:5) {
                            HStack(spacing:11) {
                                Text(score.label.isEmpty ? "Airtime":score.label).font(outingItalic(24))
                                if score.score>0 {
                                    Text(score.score.formatted()).monospacedDigit().foregroundStyle(wheat).font(outingItalic(26))
                                    if score.multiplier>1 { Text("×\(score.multiplier)").font(outingItalic(22)).foregroundStyle(mint) }
                                }
                            }
                            if score.airborne {
                                Text(String(format:"%.1f m     /     %.2f s",score.airDistance,score.airTime))
                                    .font(type(14)).monospacedDigit().foregroundStyle(mint)
                            } else {
                                Capsule().fill(bone.opacity(0.22)).overlay(alignment:.leading) {
                                    Capsule().fill(score.timeLeft<1 ? Color.orange:wheat).frame(width:208*min(1,max(0,score.timeLeft/Freestyle.window)))
                                }.frame(width:208,height:4)
                                Text(state.pad ? "Land another trick or let it bank":"K   Bank     ·     [   Rewind").font(type(13)).foregroundStyle(mint)
                            }
                        }.padding(.horizontal,18).padding(.vertical,10).foregroundStyle(bone).background(pine.opacity(0.92),in:RoundedRectangle(cornerRadius:15))
                    }
                }.frame(width:430).shadow(color:.black.opacity(0.22),radius:6,y:4)
                    .scaleEffect(min(1.15,g.size.width/1180,g.size.height/736),anchor:.top)
                    .frame(width:g.size.width,alignment:.center).padding(.top,g.size.height*0.049)
                    .animation(.easeOut(duration:0.16),value:score.notice)
            }.allowsHitTesting(false)
        }
    }
}

struct ReplayHUD: View {
    let state: Dashboard
    let outing: Outings
    private func hint(_ key:PadKey,_ text:String) -> String { state.pad ? state.buttonLabel(key):text }
    private var cameraHelp: String {
        if !outing.tip.isEmpty { return outing.tip }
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
