import SwiftUI
import simd

private let fir = Color(red:0.024,green:0.147,blue:0.14)
private let brush = Color(red:0.052,green:0.234,blue:0.206)
private let cream = Color(red:1,green:0.975,blue:0.873)
private let amber = Color(red:1,green:0.77,blue:0.191)
private let mint = Color(red:0.53,green:0.91,blue:0.75)
private let coral = Color(red:1,green:0.43,blue:0.25)
private func block(_ size: CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
private func racing(_ size: CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:size) }

private extension RaceHUD {
    var stageDistance:String {
        guard let metres=remainingMetres else { return "" }
        if finished || metres<=0 { return "FINISH" }
        if metres<160.9344 { return "\(max(1,Int((metres/0.3048).rounded()))) FT" }
        return String(format:"%.2f MI",metres/1609.344)
    }
}

/// In the live view the instruments follow the physical corners of the window.
/// The course and results sheets keep a fixed reading width on ultra-wide screens.
struct RaceOverlay: View {
    let state: Dashboard

    var body: some View {
        GeometryReader { g in
            let unit = max(0.01,min(g.size.width / 1180,g.size.height / 736))
            let center = CGPoint(x:g.size.width*0.5,y:g.size.height*0.5)
            if state.mode == .finish && state.victory {
                HStack(spacing:0) {
                    finishRibbon
                    if let guest = state.secondary { RaceOverlay(state:guest).finishRibbon }
                }.frame(width:g.size.width/unit,height:g.size.height/unit).scaleEffect(unit).position(center)
                    .contentShape(Rectangle()).onTapGesture { state.victory = false }
            } else if state.mode == .driving {
                if !state.hideHUD {
                    if let info = state.cameraInfo {
                        FlightHUD(state:state,info:info)
                            .frame(width:g.size.width/unit,height:g.size.height/unit)
                            .scaleEffect(unit).position(center).allowsHitTesting(false)
                    } else if let second = state.secondary {
                        let factor = max(0.01,min(g.size.width/1560,g.size.height/860))
                        HStack(spacing:0) {
                            panel(factor,g.size)
                            RaceOverlay(state:second).panel(factor,g.size)
                        }.overlay(Rectangle().fill(fir).frame(width:5)).allowsHitTesting(false)
                    } else {
                    live
                        .frame(width:g.size.width/unit,height:g.size.height/unit)
                        .scaleEffect(unit).position(center)
                        .allowsHitTesting(false)
                    }
                }
                if !state.message.isEmpty {
                    Text(state.message).font(block(18)).foregroundStyle(fir)
                        .padding(.horizontal,20).frame(height:42).background(amber,in:Capsule())
                        .scaleEffect(unit).position(x:center.x,y:state.outings.score.showingFeedback ? g.size.height-135*unit:138*unit)
                }
            } else if let race = state.race {
                fir.opacity(0.69)
                if state.mode == .map {
                    map(race).frame(width:1072,height:644).scaleEffect(unit).position(center)
                        .contentShape(Rectangle())
                        .onTapGesture { state.command(.resume) }
                        .accessibilityAction(named:"Return to race") { state.command(.resume) }
                } else if state.mode == .finish {
                    Group {
                        if let other = state.secondary, other.race != nil { splitResults(other) }
                        else { results(race) }
                    }.frame(width:1072,height:state.tripLeg(.launchRace) == nil ? 644:684).scaleEffect(unit).position(center)
                }
            }
        }.font(block(18)).foregroundStyle(cream)
    }

    private var live: some View {
        ZStack {
            VStack(spacing:0) {
                HStack(alignment:.top) {
                    if let race = state.race {
                        VStack(alignment:.leading,spacing:11) {
                            rank(race)
                            if race.rules == .full {
                                RaceItemReadout(state:state,race:race)
                            }
                        }
                        Spacer()
                        timer(race)
                    }
                }
                Spacer()
                HStack(alignment:.bottom) {
                    if state.race != nil {
                        CourseTrace(state:state,compact:true)
                            .frame(width:211,height:164)
                            .shadow(color:.black.opacity(0.42),radius:3,y:3)
                    }
                    Spacer()
                    if state.explore?.walking != true && state.explore?.touring != true { DashboardGauge(state:state) }
                }
            }
            if state.race == nil { ExploreHUD(state:state) }
            if let race = state.race, race.countdown > 0 || race.go {
                signal(race).offset(y:-142)
            }
            VStack {
                Spacer()
                hints
            }
        }.padding(.horizontal,27).padding(.vertical,24)
    }

    private func rank(_ race: RaceHUD) -> some View {
        HStack(spacing:13) {
            if race.total > 1 {
                HStack(alignment:.top,spacing:2) {
                    Text(String(race.place)).font(racing(63)).tracking(-2)
                    Text(String(ordinal(race.place).suffix(2))).font(racing(22)).padding(.top,9)
                }.foregroundStyle(amber).frame(minWidth:70).frame(height:62)
                    .accessibilityLabel("Position " + String(race.place) + " of " + String(race.total))
            } else {
                Image(systemName:"stopwatch.fill").font(.system(size:38,weight:.bold)).foregroundStyle(amber)
            }
            VStack(alignment:.leading,spacing:6) {
                HStack(alignment:.firstTextBaseline,spacing:4) {
                    if race.isStage {
                        Text(race.stageDistance).font(racing(23)).monospacedDigit()
                        if !race.finished { Text("LEFT").font(block(13)).opacity(0.79) }
                    } else {
                        Text("LAP").font(block(15)).tracking(1)
                        Text(String(race.lap)).font(racing(27))
                        Text("/ 3").font(racing(18)).opacity(0.72)
                    }
                }
                Meter(value:race.progress,accent:amber).frame(width:race.isStage ? 128:93,height:5)
            }
        }
        .padding(.horizontal,17).frame(height:76)
        .background(fir.opacity(0.93),in:RoundedRectangle(cornerRadius:18))
        .shadow(color:.black.opacity(0.28),radius:4,y:3)
    }

    private func timer(_ race: RaceHUD) -> some View {
        VStack(alignment:.trailing,spacing:7) {
            HStack(spacing:10) {
                Image(systemName:"stopwatch.fill").font(.system(size:19,weight:.bold)).foregroundStyle(amber)
                Text(raceTime(race.elapsed)).font(racing(30)).monospacedDigit()
            }.padding(.horizontal,16).frame(height:51)
                .background(fir.opacity(0.92),in:RoundedRectangle(cornerRadius:15))
            if let section=race.section {
                Label(section,systemImage:"mappin.and.ellipse").font(block(16)).foregroundStyle(mint)
                    .padding(.horizontal,12).frame(height:32).background(fir.opacity(0.88),in:Capsule())
            } else if let lap = race.bestLap {
                HStack(spacing:8) {
                    Text("BEST LAP").font(block(12)).tracking(1).foregroundStyle(mint)
                    Text(raceTime(lap)).font(racing(18)).monospacedDigit()
                }.padding(.horizontal,12).frame(height:32).background(fir.opacity(0.88),in:Capsule())
            }
        }.shadow(color:.black.opacity(0.25),radius:4,y:3)
    }

    private func signal(_ race: RaceHUD) -> some View {
        VStack(spacing:7) {
            HStack(spacing:10) {
                ForEach(0..<3,id:\.self) { light in
                    Circle().fill(race.go ? mint : light < 4-race.countdown ? coral : cream.opacity(0.17))
                        .frame(width:15,height:15)
                }
            }.padding(.horizontal,16).padding(.vertical,8).background(fir,in:Capsule())
            Text(race.go ? "GO!" : String(race.countdown))
                .font(racing(108)).foregroundStyle(race.go ? mint : amber)
                .shadow(color:fir,radius:0,y:6)
                .shadow(color:.black.opacity(0.7),radius:6,y:3)
                .frame(height:104)
        }
    }

    private func key(_ key: String, _ action: String) -> some View {
        HStack(spacing:7) {
            Text(key).font(block(15)).foregroundStyle(fir).padding(.horizontal,8)
                .frame(minWidth:24,minHeight:25).background(cream,in:RoundedRectangle(cornerRadius:6))
            Text(action).font(block(16))
        }
    }

    @ViewBuilder private var hints: some View {
        if state.nearEdge && state.race == nil {
            Label("Edge of the drive area  ·  Turn back",systemImage:"arrow.uturn.left")
                .foregroundStyle(fir).padding(.horizontal,20).frame(height:45).background(amber,in:Capsule())
        } else if let visit = state.explore, state.trip.hints {
            HStack(spacing:17) {
                if visit.touring {
                    key(state.ok,"Take over")
                    key(state.pad ? "↓":"G","Guide")
                    if !visit.lookouts.isEmpty { key(state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder:"Q / E","Views") }
                    key(state.pad ? state.padKind.west:"O","Postcard")
                } else {
                    key(state.compactPad ? "D-pad" : state.pad ? (visit.walking ? "Left stick":state.ok):"WASD",visit.walking ? "Walk":"Drive")
                    key(state.pad ? state.buttonLabel(.l3):"V",visit.walking ? "Drive":"Step out")
                    key(state.compactPad ? "Select + hold X" : state.pad ? "Hold ↑":"Tab","Free camera")
                    if state.compactPad && visit.walking { key("X + D-pad","Look") }
                    else if visit.inDesert { key(state.compactPad ? "Select + Y" : state.pad ? "↓":"G","Guide") }
                    else { key(state.compactPad ? "Select + hold Y" : state.pad ? "Hold ↓":"L",visit.isWalk ? "Journal":"Sites") }
                }
                key(state.pad ? state.padKind.view:"M","Map")
                if !state.compactPad { key(state.pad ? state.padKind.start+" + "+state.padKind.north:"Y","Activities") }
                else { key("Start","Pause") }
            }.padding(.horizontal,16).frame(height:44).background(fir.opacity(0.9),in:RoundedRectangle(cornerRadius:14))
        } else if state.race?.watching == true {
            HStack(spacing:17) {
                Label("Watching " + state.name,systemImage:"eye.fill").foregroundStyle(amber)
                key(state.compactPad ? "Select + Y" : state.pad ? "↓":"G","Take over")
            }.padding(.horizontal,17).frame(height:46).background(fir.opacity(0.94),in:Capsule())
        } else if state.trip.hints && (state.race?.elapsed ?? 0) < 4 {
            HStack(spacing:19) {
                key(state.compactPad ? "D-pad" : state.pad ? state.padKind.confirm(swapped:state.trip.swap) : "WASD","Drive")
                key(state.pad ? state.padKind.shoulder : "Space",state.race == nil ? "Jump" : "Drift")
                if state.race?.rules != .driving {
                    key(state.pad ? state.padKind.north : "Shift","Boost")
                }
                if state.race?.rules == .full {
                    key(state.useItemKey,"Item")
                }
                key(state.pad ? state.padKind.view : "M","Map")
                key(state.pad ? state.padKind.start : "Esc","Pause")
            }.padding(.horizontal,15).frame(height:45).background(fir.opacity(0.89),in:RoundedRectangle(cornerRadius:14))
        }
    }

    private func map(_ race: RaceHUD) -> some View {
        VStack(spacing:18) {
            HStack(spacing:16) {
                Image(systemName:"map.fill").font(.system(size:31,weight:.heavy)).foregroundStyle(amber)
                Text(state.course.title).font(racing(44))
                Spacer()
                Text(race.isStage ? race.stageDistance+(race.finished ? "":" LEFT") : "LAP  " + String(race.lap) + " / 3").font(racing(24)).foregroundStyle(amber)
                Text(raceTime(race.elapsed)).font(racing(25)).monospacedDigit()
            }
            HStack(spacing:30) {
                CourseTrace(state:state,compact:false).padding(24)
                    .background(brush,in:RoundedRectangle(cornerRadius:20))
                VStack(alignment:.leading,spacing:16) {
                    artwork("face_" + String(state.trip.driver) + ".webp")
                        .resizable().scaledToFit().frame(width:98,height:98)
                    Text(state.name).font(racing(36))
                    if race.total > 1 {
                        Text(ordinal(race.place) + " of " + String(race.total)).font(racing(25)).foregroundStyle(amber)
                    }
                    Spacer()
                    mapKey(amber,state.secondary == nil ? "Your kart":"P1 · "+state.name)
                    if let guest = state.secondary { mapKey(mint,"P2 · "+guest.name) }
                    if race.total > 1 { mapKey(coral,"Other drivers") }
                    Label("Start / finish",systemImage:"flag.checkered").font(block(18))
                }.padding(.vertical,23).frame(width:223,alignment:.leading)
            }
            HStack {
                Text(state.course.trail).font(racing(23)).foregroundStyle(mint)
                Spacer()
                key(state.pad ? state.padKind.view : "M","Return to race")
            }
        }.padding(34).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(fir,in:RoundedRectangle(cornerRadius:29))
            .overlay(RoundedRectangle(cornerRadius:29).strokeBorder(cream.opacity(0.16),lineWidth:2))
            .compositingGroup().shadow(color:.black.opacity(0.34),radius:23,y:12)
    }

    private func mapKey(_ color: Color, _ label: String) -> some View {
        HStack(spacing:12) {
            Circle().fill(color).frame(width:17,height:17).overlay(Circle().strokeBorder(cream,lineWidth:2))
            Text(label)
        }.font(block(18))
    }

    private func results(_ race: RaceHUD) -> some View {
        let solo = race.total == 1
        return VStack(spacing:19) {
            HStack(spacing:14) {
                Image(systemName:"flag.checkered.2.crossed").font(.system(size:30,weight:.black)).foregroundStyle(amber)
                Text(solo ? "Time trial" : "Race results").font(racing(44))
                Spacer()
                Text(state.course.title).font(racing(30)).foregroundStyle(amber)
            }
            HStack(spacing:24) {
                ZStack(alignment:.topLeading) {
                    RoundedRectangle(cornerRadius:23).fill(brush)
                    Circle().fill(amber.opacity(0.93)).frame(width:296,height:296).offset(x:155,y:85)
                    artwork("kart_" + String(state.trip.driver) + ".webp")
                        .resizable().scaledToFit().frame(width:360,height:343)
                        .shadow(color:.black.opacity(0.35),radius:14,y:12)
                        .offset(x:107,y:58)
                    VStack(alignment:.leading,spacing:2) {
                        Text(state.name).font(racing(33))
                        Text(solo ? "Finish" : ordinal(race.place)).font(racing(solo ? 53 : 73))
                            .foregroundStyle(amber)
                        Spacer()
                        if state.best {
                            Label("PERSONAL BEST",systemImage:"star.fill")
                                .font(block(14)).tracking(1.1).foregroundStyle(fir)
                                .padding(.horizontal,13).frame(height:34).background(amber,in:Capsule())
                        }
                    }.padding(24)
                }.frame(width:470)
                VStack(alignment:.leading,spacing:17) {
                    HStack(alignment:.firstTextBaseline) {
                        Text("RACE TIME").font(block(16)).tracking(1.4)
                        Spacer()
                        Text(raceTime(race.elapsed)).font(racing(43)).monospacedDigit()
                    }
                    if solo {
                        Spacer()
                        ForEach(Array(race.laps.enumerated()),id:\.offset) { index, lap in
                            HStack {
                                Text(race.isStage ? state.course.trail:"Lap " + String(index+1)).font(racing(27))
                                if lap == race.bestLap { Image(systemName:"star.fill").foregroundStyle(brush) }
                                Spacer()
                                Text(raceTime(lap)).font(racing(27)).monospacedDigit()
                            }.padding(.horizontal,17).frame(height:68)
                                .background(lap == race.bestLap ? amber : fir.opacity(0.08),in:RoundedRectangle(cornerRadius:13))
                        }
                        Spacer()
                    } else {
                        if !race.isStage,let best = race.bestLap {
                            HStack {
                                Text("BEST LAP").tracking(1)
                                Spacer()
                                Text(raceTime(best)).font(racing(22)).monospacedDigit()
                            }.font(block(15)).foregroundStyle(brush)
                        }
                        Rectangle().fill(fir.opacity(0.18)).frame(height:2)
                        standings
                    }
                }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                    .foregroundStyle(fir).background(cream,in:RoundedRectangle(cornerRadius:23))
            }
            finishButtons
        }.padding(31).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(fir,in:RoundedRectangle(cornerRadius:29))
            .overlay(RoundedRectangle(cornerRadius:29).strokeBorder(cream.opacity(0.16),lineWidth:2))
            .compositingGroup().shadow(color:.black.opacity(0.34),radius:23,y:12)
    }

    private var standings: some View {
        HStack(alignment:.top,spacing:18) {
            ForEach(0..<2,id:\.self) { column in
                VStack(spacing:6) {
                    ForEach(0..<6,id:\.self) { row in
                        let i = column*6+row
                        if state.order.indices.contains(i), ParkGeometry.driverNames.indices.contains(state.order[i]) {
                            let driver = state.order[i]
                            HStack(spacing:10) {
                                Text(String(i+1)).font(racing(21)).frame(width:30,alignment:.trailing)
                                artwork("face_" + String(driver) + ".webp")
                                    .resizable().scaledToFit().frame(width:33,height:33)
                                Text(ParkGeometry.driverNames[driver]).font(block(18))
                                Spacer(minLength:0)
                            }.padding(.horizontal,7).frame(height:41)
                                .background(driver == state.trip.driver ? amber : (driver == state.secondary?.trip.driver ? mint:.clear),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }.frame(maxWidth:.infinity)
            }
        }
    }

    private var finishButtons: some View {
        let actions=state.finishActions
        return VStack(spacing:7) {
            if let leg=state.tripLeg(.launchRace) {
                HStack(spacing:12) {
                    let clock=state.tripTimes
                    let full=clock?.races==leg.trip.stops.count
                    Image(systemName:full ? "flag.checkered":(["far-west-texas","mojave-madness","canyon-country"].contains(leg.trip.id) ? "sun.horizon.fill":leg.trip.id=="island-time" ? "water.waves":"leaf.fill")).foregroundStyle(amber)
                    Text(leg.trip.name.uppercased()).tracking(1.3)
                    if let seat=state.tripBestSeat,full {
                        Text(state.splitSetup ? "P\(seat+1) trip best":"New trip best").foregroundStyle(mint)
                    } else {
                        Text(full ? "Complete":leg.label).foregroundStyle(mint)
                    }
                    Spacer()
                    if let clock,clock.races>1 {
                        Text(String(clock.races)+" races"+(clock.watched && state.tripBestSeat==nil ? " · Watch":""))
                        Text((clock.second == nil ? "":"P1  ")+raceTime(clock.first))
                            .font(racing(20)).monospacedDigit().foregroundStyle(amber)
                        if let second=clock.second {
                            Text("P2  "+raceTime(second)).font(racing(20)).monospacedDigit().foregroundStyle(mint)
                        }
                        Spacer()
                    }
                    Text(state.pad ? state.buttonLabel(.lb)+" / "+state.buttonLabel(.rb)+"   Choose" : "←  →   Choose")
                    Text(state.ok+"   Select").padding(.leading,8)
                }.font(block(15)).foregroundStyle(cream.opacity(0.91)).lineLimit(1).minimumScaleFactor(0.82)
                    .frame(height:26)
            }
            HStack(spacing:actions.count>3 ? 9:16) {
                ForEach(actions.indices,id:\.self) { index in
                    switch actions[index] {
                    case .replay: action(index,"Race again","arrow.clockwise")
                    case .setup: action(index,"Race setup","flag.checkered")
                    case .desk: action(index,"Return to desk","house.fill")
                    case .advance(let next):
                        let c=Course.all[next]
                        let short = ["GRSM":"Smokies","HAVO":"Volcanoes","COCR":"Chain of Craters",
                                     "ROSS":"Ross Maxwell","ELEN":"Santa Elena",
                                     "SUCR":"Sunset Crater","GRCA":"South Rim",
                                     "MEND":"Mendocino","PSUR":"Point Sur","LEOC":"Leo Carrillo",
                                  "HOGB":"The Hogback","LCYN":"Long Canyon","BURR":"Burr Trail",
                                  "GOOS":"San Juan Rim","VALL":"Valley of the Gods","MOKI":"Moki Dugway","NABR":"Bridge View Drive",
                                  "DIAB":"Diablo Lake","DECP":"Deception Pass","EBEY":"Ebey’s Landing"]
                        let destination=short[c.code] ?? c.title
                        // Leave the entire stop name visible in the five-button solo row.
                        let sail=state.isCrossing(to:next)
                        action(index,(sail ? "Ferry · ":"Next · ")+destination,sail ? "ferry.fill":"arrow.right")
                            .frame(minWidth:actions.count>4 && destination.count>12 ? 254:0)
                    case .explore: action(index,"Explore here","map.fill")
                    }
                }
            }.frame(height:61)
        }
    }
    private func action(_ index: Int, _ title: String, _ icon: String) -> some View {
        let selected = state.focus == index
        return Button { state.click(index) } label: {
            HStack(spacing:11) {
                Image(systemName:icon).font(.system(size:20,weight:.bold))
                Text(title).font(racing(state.count>3 ? 21:24)).lineLimit(1).minimumScaleFactor(0.72)
            }.padding(.horizontal,9).frame(maxWidth:.infinity,maxHeight:.infinity)
                .foregroundStyle(selected ? fir : cream)
                .background(selected ? amber : brush,in:RoundedRectangle(cornerRadius:15))
                .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(cream.opacity(selected ? 0.96 : 0.16),lineWidth:2))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).focusable(false)
            .onHover { if $0 { state.hover(index) } }
    }
}

private struct Meter: View {
    let value: Double
    let accent: Color
    var body: some View {
        GeometryReader { g in
            Capsule().fill(cream.opacity(0.19))
                .overlay(alignment:.leading) {
                    Capsule().fill(accent).frame(width:g.size.width * min(1,max(0,value)))
                }
        }
    }
}

private struct DashboardGauge: View {
    let state: Dashboard

    private var hasBoost: Bool { state.race?.rules != .driving }
    private var lit: Bool { hasBoost && (state.boosted || (state.race?.boost ?? 0) > 0) }

    var body: some View {
        VStack(alignment:.trailing,spacing:7) {
            if state.race?.stunned == true {
                Label("HIT",systemImage:"exclamationmark.triangle.fill").font(racing(17)).foregroundStyle(fir)
                    .padding(.horizontal,12).frame(height:31).background(coral,in:Capsule())
            } else if let race = state.race, race.drift > 0.1 || race.drafting || lit {
                let drift = race.drift > 0.1
                HStack(spacing:8) {
                    if drift {
                        Text("DRIFT")
                        if hasBoost {
                            ForEach(0..<3,id:\.self) { index in
                                Image(systemName:"chevron.right").font(.system(size:13,weight:.black))
                                    .opacity(index < race.driftLevel ? 1 : 0.25)
                            }
                        }
                    } else {
                        Label(lit ? "BOOST" : "DRAFT",systemImage:lit ? "bolt.fill" : "wind")
                    }
                }.font(racing(17)).foregroundStyle(lit ? amber : mint)
                    .padding(.horizontal,12).frame(height:31).background(fir,in:Capsule())
            }
            ZStack(alignment:.bottom) {
                ZStack {
                    Circle().fill(fir.opacity(0.92))
                    ticks
                    VStack(spacing:-2) {
                        if let race = state.race {
                            Text("G" + String(race.gear)).font(block(14)).foregroundStyle(mint)
                        }
                        Text(String(state.speed)).font(racing(54)).tracking(-2).monospacedDigit()
                        Text("mph").font(block(15)).opacity(0.82)
                    }.offset(y:-4)
                }.frame(width:149,height:149)
                if hasBoost {
                    HStack(spacing:6) {
                        if let race = state.race {
                            Image(systemName:"bolt.fill").font(.system(size:17,weight:.black)).foregroundStyle(amber)
                            ForEach(0..<3,id:\.self) { slot in
                                Meter(value:race.bank-Double(slot),accent:race.boosts > slot ? amber : mint)
                                    .frame(width:31,height:11)
                            }
                        } else if state.charge > 0 {
                            Image(systemName:"arrow.up").font(.system(size:16,weight:.black))
                            Meter(value:state.charge,accent:amber).frame(width:93,height:9)
                        } else {
                            Image(systemName:"bolt.fill").font(.system(size:16,weight:.black))
                            Text("BOOST").font(block(15)).tracking(0.7)
                            Image(systemName:"infinity").font(.system(size:18,weight:.bold))
                        }
                    }.frame(width:151,height:36)
                        .foregroundStyle(lit && state.race == nil ? fir : cream)
                        .background(lit && state.race == nil ? amber : brush,in:Capsule())
                        .overlay(Capsule().strokeBorder(cream.opacity(0.24),lineWidth:1.4))
                        .offset(y:7)
                }
            }.padding(.bottom,hasBoost ? 7 : 0)
        }.shadow(color:.black.opacity(0.28),radius:4,y:3)
    }

    private var ticks: some View {
        let speed = Double(state.speed) / (state.race == nil ? 41 : 84)
        return Canvas { context, size in
            let half = size.width/2
            for i in 0..<30 {
                let angle = (144 + 252*Double(i)/29) * Double.pi/180
                let active = Double(i)/30 < speed
                let tint: Color = active ? (i >= 25 ? coral : lit ? mint : amber) : cream.opacity(0.22)
                let length: CGFloat = i.isMultiple(of:5) ? 12 : 8
                var path = Path()
                for r in [half-7-length,half-7] {
                    let point = CGPoint(x:half + r*cos(angle),y:half + r*sin(angle))
                    if path.isEmpty { path.move(to:point) } else { path.addLine(to:point) }
                }
                context.stroke(path,with:.color(tint),style:StrokeStyle(lineWidth:4.5,lineCap:.round))
            }
        }
    }
}

private struct CourseTrace: View {
    let state: Dashboard
    let compact: Bool

    var body: some View {
        let line = state.circuit, racers = state.racers, stage = state.course.isStage
        let split = state.secondary != nil || state.seat == 1
        let seat = state.seat
        return Canvas { context, size in
            guard let first = line.first, line.count >= 3 else { return }
            var lo = first, hi = first
            for p in line { lo = simd_min(lo,p); hi = simd_max(hi,p) }
            let center = (lo+hi)*0.5, extent = simd_max(hi-lo,SIMD2<Float>(repeating:0.01))
            let border: CGFloat = compact ? 15 : 28
            let scale = min((size.width-2*border)/CGFloat(extent.x),(size.height-2*border)/CGFloat(extent.y))
            func point(_ p: SIMD2<Float>) -> CGPoint {
                CGPoint(x:size.width*0.5+CGFloat(p.x-center.x)*scale,y:size.height*0.5+CGFloat(p.y-center.y)*scale)
            }
            let start = point(first)
            var trace = Path()
            trace.move(to:start)
            for i in stride(from:1,to:line.count,by:max(1,line.count/(compact ? 260 : 1200))) {
                trace.addLine(to:point(line[i]))
            }
            let finish=point(stage ? (line.last ?? first):first)
            if stage { trace.addLine(to:finish) } else { trace.closeSubpath() }
            let road: CGFloat = compact ? 5 : 10
            context.stroke(trace,with:.color(fir.opacity(0.93)),style:StrokeStyle(lineWidth:road+6,lineJoin:.round))
            context.stroke(trace,with:.color(cream),style:StrokeStyle(lineWidth:road,lineJoin:.round))
            if !compact {
                context.stroke(trace,with:.color(fir.opacity(0.42)),style:StrokeStyle(lineWidth:2,dash:[5,7]))
            }
            let flag = Image(systemName:"flag.checkered")
            let size: CGFloat = compact ? 16 : 27
            let badge = CGRect(x:finish.x-size*0.7,y:finish.y-size*1.5,width:size*1.4,height:size*1.4)
            context.fill(Path(ellipseIn:badge),with:.color(fir))
            var icon = context.resolve(flag)
            icon.shading = .color(cream)
            context.draw(icon,in:badge.insetBy(dx:size*0.24,dy:size*0.24))
            for id in racers.indices.reversed() {
                let p = point(racers[id])
                let human = id == 0 || (id == 1 && split)
                let r: CGFloat = human ? (compact ? 8 : 13) : (compact ? 3.8 : 7)
                let disk = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                context.stroke(disk,with:.color(fir),lineWidth:human ? 5 : 3)
                context.fill(disk,with:.color(id == 0 ? amber : (human ? mint:coral)))
                if id == seat {
                    context.stroke(disk,with:.color(cream),lineWidth:compact ? 1.7 : 2.5)
                }
            }
        }.accessibilityLabel("Course map for " + state.course.title)
    }
}

private extension RaceOverlay {
    var finishRibbon: some View {
        VStack {
            Spacer()
            HStack(spacing:15) {
                Image(systemName:"flag.checkered.2.crossed")
                Text(state.name+"   ·   "+ordinal(state.race?.place ?? 1)+" place").font(racing(28))
                Text(raceTime(state.race?.elapsed ?? 0)).font(racing(23)).monospacedDigit()
            }.padding(.horizontal,23).frame(height:63).foregroundStyle(fir)
                .background(state.seat == 0 ? amber:mint,in:Capsule()).shadow(color:.black.opacity(0.3),radius:6,y:5)
                .padding(.bottom,44)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func panel(_ unit: CGFloat,_ size: CGSize) -> some View {
        let accent = state.seat == 0 ? amber : mint
        return ZStack {
            if let race = state.race {
                VStack(spacing:12) {
                    HStack(alignment:.top) {
                        VStack(alignment:.leading,spacing:10) {
                            rank(race)
                            if race.rules == .full { RaceItemReadout(state:state,race:race) }
                        }
                        Spacer()
                        VStack(alignment:.trailing,spacing:9) {
                            Text("P\(state.seat+1)    "+state.name).font(racing(24))
                                .padding(.horizontal,17).frame(height:40).foregroundStyle(fir)
                                .background(accent,in:Capsule())
                            timer(race)
                        }
                    }
                    Spacer()
                    HStack(alignment:.bottom) {
                        CourseTrace(state:state,compact:true).frame(width:194,height:153)
                            .shadow(color:.black.opacity(0.4),radius:3,y:3)
                        Spacer()
                        DashboardGauge(state:state)
                    }
                }.padding(23)
                if race.countdown > 0 || race.go { signal(race).offset(y:-143) }
                if race.finished {
                    VStack {
                        Spacer()
                        Text(ordinal(race.place)+" place   ·   Waiting for Player \(2-state.seat)").font(racing(22))
                            .padding(.horizontal,18).frame(height:49).foregroundStyle(fir)
                            .background(accent,in:Capsule()).padding(.bottom,187)
                    }
                }
            }
        }.frame(width:size.width/2/unit,height:size.height/unit)
            .scaleEffect(unit).frame(width:size.width/2,height:size.height).clipped()
    }
    func splitResults(_ guest:Dashboard) -> some View {
        VStack(spacing:20) {
            HStack {
                Label("Race results",systemImage:"flag.checkered.2.crossed").font(racing(43))
                Spacer()
                Text(state.course.title).font(racing(31)).foregroundStyle(amber)
            }
            HStack(spacing:20) {
                VStack(spacing:16) {
                    finishCard(state,amber)
                    finishCard(guest,mint)
                }.frame(width:480)
                VStack(alignment:.leading,spacing:20) {
                    Text("STANDINGS").font(block(18)).tracking(2)
                    standings
                }.padding(20).frame(maxHeight:.infinity).foregroundStyle(fir)
                    .background(cream,in:RoundedRectangle(cornerRadius:22))
            }
            finishButtons
        }.padding(31).background(fir,in:RoundedRectangle(cornerRadius:29))
    }
    func finishCard(_ player:Dashboard,_ accent:Color) -> some View {
        HStack(spacing:16) {
            artwork("kart_\(player.trip.driver).webp").resizable().scaledToFit().frame(width:171,height:160)
            if let race = player.race {
                VStack(alignment:.leading,spacing:5) {
                    Text("P\(player.seat+1)   "+player.name).font(racing(26))
                    Text(ordinal(race.place)+" place").font(racing(40)).foregroundStyle(accent)
                    Text(raceTime(race.elapsed)).font(racing(28))
                    if !race.isStage,let lap = race.bestLap { Text("Best lap   "+raceTime(lap)).font(block(17)).foregroundStyle(mint) }
                }
            }
            Spacer()
        }.padding(.horizontal,20).frame(maxHeight:.infinity).background(brush,in:RoundedRectangle(cornerRadius:21))
    }
}
