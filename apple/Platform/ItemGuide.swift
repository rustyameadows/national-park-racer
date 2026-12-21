import SwiftUI

private let evergreen = Color(red:0.024,green:0.147,blue:0.14)
private let fern = Color(red:0.052,green:0.234,blue:0.206)
private let parchment = Color(red:1,green:0.975,blue:0.873)
private let honey = Color(red:1,green:0.77,blue:0.191)
private func badgeType(_ size: CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
private func badgeTitle(_ size: CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:size) }

extension Dashboard {
    var useItemKey: String {
        guard pad else { return seat == 1 ? "/" : "E" }
        if padKind.isPS { return "L1" }
        return padKind == .nintendo ? "L" : "LB"
    }
}

private extension RaceItem {
    var summary: String {
        switch self {
        case .canopy: "Block the next hit and soften bumps."
        case .firefly: "Speed up and leave a fast trail behind you."
        case .gust: "Surge forward and push rivals out of your way."
        case .stone: "Throw a skipping stone to spin out a kart ahead."
        case .weed: "Drop a trap in the path of a kart behind you."
        case .aurora: "Catch up under protection when you’re in 7th–12th."
        case .sun: "Refill up to two boost charges. Spend one first if full."
        }
    }

    var actionLabel: String {
        switch self {
        case .canopy: "Raise shield"
        case .firefly: "Boost trail"
        case .gust: "Push ahead"
        case .stone: "Throw ahead"
        case .weed: "Drop behind"
        case .aurora: "Catch up"
        case .sun: "Refill boost"
        }
    }

    var activeLabel: String {
        switch self {
        case .canopy: "Shielded"
        case .firefly: "Trail active"
        case .gust: "Gust sent"
        case .stone: "Skipping"
        case .weed: "Trap set"
        case .aurora: "Aurora active"
        case .sun: "Boost refilled"
        }
    }

    // Authored trim colors from trail_badges.gd, in the release atlas order.
    var trim: Color {
        let hex = [0x63e396,0xffdc55,0x78dcff,0xff7551,0xeda05a,0xae85ff,0xffae34][rawValue]
        return Color(red:Double(hex >> 16)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255)
    }
}

/// The WebGPU release packs the seven badges and the question mark in one row.
/// Crop in layout space so every presentation reuses the same cached texture.
private struct TrailBadge: View {
    let item: RaceItem?
    let side: CGFloat

    var body: some View {
        artwork("icons.png").resizable().interpolation(.high)
            .frame(width:side*8,height:side)
            .offset(x:-CGFloat(item?.rawValue ?? 7)*side)
            .frame(width:side,height:side,alignment:.leading).clipped()
            .accessibilityHidden(true)
    }
}

struct ItemGuide: View {
    let state: Dashboard
    @State private var hovered = false

    var body: some View {
        VStack(spacing:21) {
            HStack(spacing:16) {
                Image(systemName:"flag.checkered.2.crossed").font(.system(size:32,weight:.heavy)).foregroundStyle(honey)
                Text("Trail items").font(badgeTitle(49))
                Spacer()
                Button { state.input(.back) } label: {
                    HStack(spacing:10) {
                        Text(state.back).font(badgeType(16)).foregroundStyle(evergreen)
                            .padding(.horizontal,10).frame(minWidth:31,minHeight:28)
                            .background(hovered ? honey : parchment,in:RoundedRectangle(cornerRadius:7))
                        Text("Back").font(badgeType(19))
                    }.padding(.horizontal,15).frame(height:48)
                        .background(fern,in:RoundedRectangle(cornerRadius:13))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).focusable(false).onHover { hovered = $0 }
            }.frame(height:70)
            HStack(spacing:0) {
                instructions.frame(width:341)
                VStack(spacing:0) {
                    ForEach(RaceItem.allCases,id:\.rawValue) { item in
                        HStack(spacing:17) {
                            TrailBadge(item:item,side:64)
                            VStack(alignment:.leading,spacing:3) {
                                Text(item.name).font(badgeTitle(24)).foregroundStyle(evergreen)
                                Text(item.summary).font(badgeType(17)).foregroundStyle(fern)
                                    .lineLimit(1).minimumScaleFactor(0.88)
                            }
                            Spacer(minLength:0)
                        }.frame(maxHeight:.infinity)
                        if item != .sun { Rectangle().fill(evergreen.opacity(0.15)).frame(height:1) }
                    }
                }.padding(.horizontal,30).padding(.vertical,14)
                    .frame(maxWidth:.infinity,maxHeight:.infinity).background(parchment)
            }
            .clipShape(RoundedRectangle(cornerRadius:25))
            .overlay(RoundedRectangle(cornerRadius:25).strokeBorder(parchment.opacity(0.24),lineWidth:2))
            .compositingGroup().shadow(color:.black.opacity(0.22),radius:15,y:8)
        }.foregroundStyle(parchment).padding(.horizontal,58).padding(.vertical,39)
            .frame(width:1180,height:736)
    }

    private var instructions: some View {
        VStack(spacing:0) {
            Text("FULL RACE").font(badgeType(16)).tracking(2.5).foregroundStyle(honey)
            Spacer()
            ZStack {
                ForEach(0..<3,id:\.self) { i in
                    let width = CGFloat(180+i*28)
                    Circle().strokeBorder(parchment.opacity(0.26-Double(i)*0.08),
                                          style:StrokeStyle(lineWidth:i == 0 ? 2 : 1.5,dash:i == 1 ? [5,6] : []))
                        .frame(width:width,height:width)
                }
                TrailBadge(item:nil,side:178).shadow(color:.black.opacity(0.33),radius:9,y:10)
            }
            Spacer()
            Text("Mystery pins").font(badgeTitle(34))
            Text("Drive through a pin to pick up a random item. You can carry one at a time.")
                .font(badgeType(18)).multilineTextAlignment(.center).lineSpacing(3)
                .frame(width:265).padding(.top,10)
            Spacer()
            HStack(spacing:12) {
                Text(state.useItemKey).font(badgeType(20)).padding(.horizontal,11).frame(minWidth:37,minHeight:35)
                    .background(evergreen,in:RoundedRectangle(cornerRadius:9)).foregroundStyle(parchment)
                Text("Use item").font(badgeTitle(23))
            }.padding(.horizontal,20).frame(height:56)
                .foregroundStyle(evergreen).background(honey,in:RoundedRectangle(cornerRadius:16))
        }.padding(.vertical,32).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[fern,evergreen],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

/// Keep activation and target feedback anchored to the same badge. The ring
/// reads the race clock, so it freezes with the kart during a pause or replay.
struct RaceItemReadout: View {
    let state: Dashboard
    let race: RaceHUD

    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            if let item = race.item {
                strip(item,held:true)
            }
            if let effect = race.effect, race.effectLeft > 0 {
                strip(effect,held:false)
            }
            if race.item == nil && race.effect == nil && state.trip.hints && !race.watching && race.elapsed < 4 {
                HStack(spacing:7) {
                    TrailBadge(item:nil,side:38)
                    Text("Collect a mystery pin").font(badgeType(15))
                }.padding(.leading,4).padding(.trailing,14).frame(height:46)
                    .background(evergreen.opacity(0.90),in:Capsule())
            }
        }
    }

    private func strip(_ item: RaceItem, held: Bool) -> some View {
        let saved = held && item == .sun && race.bank >= 3
        let disabled = saved || race.stunned || (race.effect == .aurora && race.effectLeft > 0)
        let accent = item.trim
        let fraction = min(1,max(0,race.effectLeft / max(0.001,race.effectDuration)))
        return HStack(spacing:10) {
            ZStack {
                TrailBadge(item:item,side:held ? 65 : 57)
                if !held {
                    Circle().trim(from:0,to:fraction)
                        .stroke(accent,style:StrokeStyle(lineWidth:4,lineCap:.round))
                        .rotationEffect(.degrees(-90)).frame(width:59,height:59)
                }
            }
            VStack(alignment:.leading,spacing:4) {
                Text(item.name).font(badgeTitle(21)).lineLimit(1)
                HStack(spacing:7) {
                    if held && !disabled && !race.watching {
                        Text(state.useItemKey).font(badgeType(14)).foregroundStyle(evergreen)
                            .padding(.horizontal,6).frame(minWidth:23,minHeight:21)
                            .background(accent,in:RoundedRectangle(cornerRadius:5))
                    }
                    Text(detail(item,held:held,saved:saved))
                        .font(badgeType(15)).lineLimit(1).foregroundStyle(accent)
                }
            }.frame(minWidth:132,alignment:.leading)
        }.padding(.leading,6).padding(.trailing,16).frame(height:held ? 76 : 70)
            .foregroundStyle(parchment).background(evergreen.opacity(0.94),in:RoundedRectangle(cornerRadius:20))
            .compositingGroup().shadow(color:.black.opacity(0.24),radius:3,y:3)
    }

    private func detail(_ item: RaceItem, held: Bool, saved: Bool) -> String {
        if !held { return item.activeLabel }
        if saved { return "Saved for later" }
        if race.stunned || (race.effect == .aurora && race.effectLeft > 0) { return "On hold" }
        if item == .stone, let target = race.target, ParkGeometry.driverNames.indices.contains(target) {
            return "Aim at " + ParkGeometry.driverNames[target]
        }
        return item.actionLabel
    }
}
