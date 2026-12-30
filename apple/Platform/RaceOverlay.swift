import SwiftUI
import simd

private let fir=Sunset.plum
private let brush=Sunset.mulberry
private let cream=Sunset.birch
private let amber=Sunset.marigold
private let mint=Sunset.apricot
private let coral=Sunset.color(0xff5926)
private func block(_ size:CGFloat) -> Font { Sunset.sans(size) }
private func racing(_ size:CGFloat) -> Font { Sunset.action(size) }

extension RaceHUD {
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
                    } else if let race=state.race {
                        if let second=state.secondary,let other=second.race {
                            HStack(spacing:0) {
                                SunsetRace(state:state,race:race,split:true)
                                SunsetRace(state:second,race:other,split:true)
                            }.overlay(Rectangle().fill(fir).frame(width:4))
                        } else { SunsetRace(state:state,race:race) }
                    } else {
                        visit.frame(width:g.size.width/unit,height:g.size.height/unit)
                            .scaleEffect(unit).position(center).allowsHitTesting(false)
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

    private var visit:some View {
        ZStack(alignment:.bottomTrailing) {
            ExploreHUD(state:state)
            if state.explore?.walking != true && state.explore?.touring != true {
                SunsetGauge(state:state).scaleEffect(0.67,anchor:.bottomTrailing)
            }
            if state.nearEdge {
                HStack(spacing:12) {
                    SunsetIcon("Turn back",24,light:false)
                    Text("Edge of the drive area  ·  Turn back")
                }.font(Sunset.action(18)).foregroundStyle(fir)
                    .padding(.horizontal,20).frame(height:45).background(amber,in:Capsule())
                    .frame(maxWidth:.infinity)
            }
        }.padding(.horizontal,30).padding(.vertical,28)
    }

    private func map(_ race: RaceHUD) -> some View {
        VStack(spacing:18) {
            HStack(spacing:16) {
                SunsetIcon("map.fill",41)
                Text(state.course.title).font(racing(44)).lineLimit(1).minimumScaleFactor(0.51)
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
                    SunsetCaption(race.isStage ? "Finish":"Start / finish",icon:"flag.checkered",size:19).font(block(18))
                }.padding(.vertical,23).frame(width:223,alignment:.leading)
            }
            HStack {
                Text(state.course.trail).font(racing(23)).foregroundStyle(mint)
                Spacer()
                SunsetCTA(title:"Return to race",height:45)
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
                SunsetIcon("Race",42)
                Text(solo ? "Time trial" : "Race results").font(racing(44))
                Spacer()
                Text(state.course.title).font(racing(30)).lineLimit(1).minimumScaleFactor(0.63).foregroundStyle(amber)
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
                            SunsetCaption("PERSONAL BEST",icon:"star.fill",size:21)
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
                                if lap == race.bestLap { SunsetIcon("star.fill",18,plain:true).foregroundStyle(brush) }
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
                    SunsetIcon(full ? "flag.checkered":(["far-west-texas","mojave-madness","canyon-country"].contains(leg.trip.id) ? "sun.horizon.fill":leg.trip.id=="island-time" ? "water.waves":"leaf.fill"),28,plain:true).foregroundStyle(amber)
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
        return Choice(state,index) {
            HStack(spacing:9) {
                SunsetIcon(icon,21,light:!selected)
                Text(title).font(racing(state.count>3 ? 20:24)).lineLimit(1).minimumScaleFactor(0.65)
            }.padding(.horizontal,9).frame(maxWidth:.infinity,maxHeight:.infinity)
                .sunsetRow(selected,radius:15,solid:true)
        }
    }
}

private extension RaceOverlay {
    var finishRibbon: some View {
        VStack {
            Spacer()
            HStack(spacing:15) {
                SunsetIcon("flag.checkered.2.crossed",30,plain:true)
                Text(state.name+"   ·   "+ordinal(state.race?.place ?? 1)+" place").font(racing(28))
                Text(raceTime(state.race?.elapsed ?? 0)).font(racing(23)).monospacedDigit()
            }.padding(.horizontal,23).frame(height:63).foregroundStyle(fir)
                .background(state.seat == 0 ? amber:mint,in:Capsule()).compositingGroup().shadow(color:.black.opacity(0.3),radius:6,y:5)
                .padding(.bottom,44)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func splitResults(_ guest:Dashboard) -> some View {
        VStack(spacing:20) {
            HStack {
                SunsetCaption("Race results",icon:"flag.checkered.2.crossed",size:46).font(racing(43))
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
