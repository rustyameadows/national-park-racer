import SwiftUI

struct SunsetHome: View {
    let state:Dashboard
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var feedback:String?
    var body:some View {
        ZStack {
            SunsetLandscape(sun:CGPoint(x:0.5,y:0.875),horizon:0.445)
            SunsetStage { height in
                VStack(spacing:0) {
                    SunsetSign(width:1088).shadow(color:Sunset.dark.opacity(0.35),radius:7,y:11)
                        .padding(.top,38)
                    Spacer()
                    HStack(alignment:.bottom,spacing:23) {
                        ForEach(state.menu.indices,id:\.self) { i in
                            Choice(state,i) {
                                HomeCard(title:state.menu[i],icon:state.icons[i],index:i,selected:state.focus==i)
                            }.zIndex(state.focus==i ? 1:0)
                        }
                    }.animation(reduce ? nil:Sunset.move,value:state.focus)
                        .padding(.bottom,78)
                }.frame(width:1920,height:height)
                .overlay(alignment:.bottom) {
                    if let feedback {
                        Text(feedback).font(Sunset.action(30)).foregroundStyle(Sunset.birch)
                            .padding(.bottom,20).transition(.opacity)
                            .task(id:feedback) {
                                do { try await Task.sleep(for:.seconds(2)) } catch { return }
                                self.feedback = nil
                            }
                    }
                }
                .animation(reduce ? nil:Sunset.move,value:feedback)
            }
        }
        // Confirm quick changes briefly. Opening a card dismisses the message.
        .onChange(of:state.trip) { old, trip in
            if old.course != trip.course { feedback = state.course.title }
            else if old.driver != trip.driver { feedback = state.name }
            else if old.time != trip.time { feedback = Conditions.times[trip.time] }
            else if old.weather != trip.weather { feedback = state.conditions.title }
            else if old.level != trip.level { feedback = "Rivals  ·  "+state.levels[trip.level] }
            else if old.rules != trip.rules { feedback = state.rulesName }
            else if old.lastRow != trip.lastRow { feedback = trip.lastRow ? "Back row":"Midfield" }
        }
    }
}

private struct HomeCard: View {
    let title, icon:String
    let index:Int
    let selected:Bool
    var body:some View {
        let w:CGFloat=selected ? (index==0 ? 680:615) : 529
        let h:CGFloat=selected ? (index==0 ? 513:544):460
        let shape=RoundedRectangle(cornerRadius:42,style:.continuous)
        VStack(spacing:0) {
            Group {
                if DeskArt.illustrations.indices.contains(index) {
                    Image(nsImage:DeskArt.illustrations[index]).resizable()
                } else {
                    artwork("kart_\([0,6,11][index]).webp").resizable()
                }
            }.scaledToFill().frame(width:w,height:h).clipped().accessibilityHidden(true)
            HStack(spacing:21) {
                SunsetIcon(icon,75,light:!selected)
                Text(title).font(Sunset.action(77)).tracking(-0.23).lineLimit(1)
            }.frame(width:w,height:136)
                .foregroundStyle(selected ? Sunset.plum:Sunset.birch)
                .background(selected ? Sunset.marigold:Sunset.plum)
        }.clipShape(shape)
            .overlay(shape.strokeBorder(selected ? Sunset.marigold:Sunset.birch.opacity(0.42),lineWidth:selected ? 9:2))
            .overlay(shape.stroke(selected ? Sunset.night:.clear,lineWidth:5))
            .compositingGroup().shadow(color:Sunset.dark.opacity(0.55),radius:selected ? 19:10,y:selected ? 13:8)
            .offset(y:selected ? 0:-7)
    }
}


struct SunsetActionRow:View {
    let state:Dashboard
    let index:Int
    let title,icon:String
    var height:CGFloat=52
    var body:some View {
        let active=state.focus==index
        Choice(state,index) {
            HStack(spacing:height*0.29) {
                SunsetIcon(icon,height*0.45,light:!active)
                Text(title).font(Sunset.action(height*0.43)).lineLimit(1).minimumScaleFactor(0.68)
                Spacer(minLength:1)
                SunsetIcon("chevron.right",height*0.28,plain:true)
            }.padding(.horizontal,height*0.32).frame(height:height)
                .sunsetRow(active,radius:height*0.23,solid:true)
        }
    }
}

struct SunsetAdjuster:View {
    let state:Dashboard
    let index:Int
    let name,value:String
    var height:CGFloat=48
    var body:some View {
        let active=state.focus==index
        HStack(spacing:0) {
            Choice(state,index) {
                Text(name).font(Sunset.sans(height*0.415)).padding(.leading,18)
                    .lineLimit(1).minimumScaleFactor(0.71)
                    .frame(maxWidth:.infinity,minHeight:height,alignment:.leading)
            }
            arrow(.left)
            Choice(state,index) {
                Text(value).font(Sunset.action(height*0.43))
                    .lineLimit(1).minimumScaleFactor(0.57).frame(width:height*4.4,height:height)
            }
            arrow(.right)
        }.sunsetRow(active,radius:height*0.22)
            .onHover { if $0 { state.hover(index) } }
    }
    private func arrow(_ key:PadKey) -> some View {
        Button { state.click(index,key) } label: {
            SunsetIcon(key == .left ? "chevron.left":"chevron.right",height*0.32,plain:true)
                .foregroundStyle(state.focus==index ? Sunset.marigold:Sunset.apricot)
                .frame(width:height*0.88,height:height).contentShape(Rectangle())
        }.buttonStyle(SunsetPress(travel:2)).focusable(false)
            .accessibilityLabel((key == .left ? "Previous ":"Next ")+name)
    }
}

struct SunsetSetup:View {
    let state:Dashboard
    var body:some View {
        let course=state.course
        let split=state.splitSetup
        let action=split ? "Choose players":["Start race","Watch race","Start time trial"][state.trip.format]
        ZStack {
            Sunset.panel
            SunsetStage(width:1280,height:720) { height in
                HStack(spacing:0) {
                    ZStack(alignment:.bottomLeading) {
                        artwork(course.photo).resizable().scaledToFill().frame(width:660,height:height).clipped()
                        LinearGradient(stops:[.init(color:.clear,location:0.35),.init(color:Sunset.plum.opacity(0.85),location:0.65),
                                              .init(color:Sunset.night,location:0.95)],startPoint:.top,endPoint:.bottom)
                        Button { state.click(1) } label: {
                            Color.clear.frame(width:660,height:height).contentShape(Rectangle())
                        }.buttonStyle(.plain).focusable(false).accessibilityLabel("Choose a course")
                        VStack(alignment:.leading,spacing:10) {
                            SunsetBack(action:state.goBack)
                            Spacer()
                            HStack(spacing:10) {
                                SunsetLabel(text:course.region)
                                Text("·  "+(course.isStage ? "Point to point":"Three laps")).font(Sunset.action(18))
                            }
                            SunsetTitle(text:placeLines(course.title,limit:14),size:58,lines:2)
                            Text(course.trail).lineLimit(1).minimumScaleFactor(0.72).font(Sunset.sans(21))
                            Rectangle().fill(Sunset.apricot.opacity(0.32)).frame(height:1).padding(.top,12)
                            HStack(spacing:8) {
                                driver(state.trip.driver)
                                if split {
                                    Spacer()
                                    driver(state.trip.secondDriver)
                                } else if let record=state.trip.best[course.code] {
                                    Spacer()
                                    VStack(alignment:.trailing) {
                                        SunsetLabel(text:course.isStage ? "Best time":"Best lap",size:14)
                                        Text(raceTime(record)).font(Sunset.action(28))
                                    }
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading).frame(height:108).contentShape(Rectangle())
                                .onTapGesture { state.click(split ? 0:2) }
                                .accessibilityAction(named:split ? "Choose players":"Choose a driver") { state.click(split ? 0:2) }
                        }.padding(.horizontal,34).padding(.vertical,28)
                    }.frame(width:660,height:height)
                    Rectangle().fill(Sunset.marigold).frame(width:3)
                    VStack(alignment:.leading,spacing:8) {
                        HStack(spacing:16) {
                            SunsetIcon(split ? "Split screen":"Race",42)
                            Text(split ? "Split screen":"Race setup").font(Sunset.action(42))
                        }.padding(.bottom,7)
                        let options=state.setup
                        ForEach(options.indices,id:\.self) { i in
                            SunsetAdjuster(state:state,index:i+1,name:options[i].0,value:options[i].1,height:options.count>7 ? 46:50)
                        }
                        Spacer(minLength:2)
                        HStack(spacing:12) {
                            SunsetActionRow(state:state,index:state.tripsRow,title:"Road trips",icon:"Road trips",height:47)
                            SunsetActionRow(state:state,index:state.playersRow,title:split ? "Play solo":"Split screen",
                                            icon:split ? "Race":"Split screen",height:47)
                        }
                        Text(detail).font(Sunset.sans(17)).foregroundStyle(Sunset.apricot)
                            .lineLimit(2).minimumScaleFactor(0.84).frame(height:45,alignment:.leading)
                        Choice(state,0) {
                            SunsetCTA(title:action,height:56,focused:state.focus==0)
                        }
                    }.padding(.horizontal,39).padding(.top,26).padding(.bottom,32)
                }.frame(width:1280,height:height)
            }
        }
    }
    private var detail:String {
        if state.splitSetup { return "Each player chooses a driver and a controller before the start." }
        if state.trip.format==2 { return "Set a personal best against the clock." }
        if state.trip.format==1 { return "Watch the field race. Take the wheel at any time." }
        return ["Collect Mystery Pins to get items during the race.",
                "Drift and draft to earn boosts. Item pickups are off.",
                "Use slipstreams and cornering to get ahead."][state.trip.rules]
    }
    private func driver(_ i:Int) -> some View {
        HStack(spacing:8) {
            artwork("kart_\(i).webp").resizable().scaledToFit().frame(width:118,height:110)
            VStack(alignment:.leading,spacing:1) {
                Text(ParkGeometry.driverNames[i]).font(Sunset.action(30))
                Text(Dashboard.species[i]).font(Sunset.sans(17)).foregroundStyle(Sunset.apricot).lineLimit(1)
            }
        }
    }
}

struct SunsetSettings:View {
    let state:Dashboard
    private var detail:String {
        let copy=["Accelerate automatically when you release the brake. You still steer and drift.",
                  "Engine, race cues and menu sounds.","Show brief tips when a new action is available.",
                  state.renderingHint,"Feel boosts, landings and race starts on supported controllers.",
                  "Accelerate automatically for Player 2. The brake always takes priority."]
        guard state.focus != state.settings.count, copy.indices.contains(state.focus) else {
            return "See the controls, match the buttons on your controller or look up a race item."
        }
        return copy[state.focus]
    }
    var body:some View {
        let options=state.settings
        HStack(spacing:58) {
            VStack(alignment:.leading,spacing:19) {
                SunsetBack(action:state.goBack)
                Spacer()
                SunsetIcon("Settings",75)
                Text("Settings").font(Sunset.action(55))
                Text(detail).font(Sunset.sans(21)).lineSpacing(5).foregroundStyle(Sunset.apricot)
                    .frame(maxWidth:.infinity,minHeight:165,alignment:.topLeading)
                Spacer()
            }.frame(width:368,alignment:.leading)
            VStack(spacing:11) {
                ForEach(options.indices,id:\.self) { i in
                    SunsetAdjuster(state:state,index:i,name:options[i].0,value:options[i].1,height:55)
                }
                SunsetActionRow(state:state,index:options.count,title:"Controls",icon:"Controls",height:58)
                    .padding(.top,16)
            }.frame(width:624)
        }.padding(.vertical,52)
    }
}

struct SunsetPause:View {
    let state:Dashboard
    var body:some View {
        let rows=state.pauseRows
        VStack(alignment:.leading,spacing:8) {
            SunsetLabel(text:subtitle,size:16)
            Text(state.race == nil ? "Visit paused":"Race paused").font(Sunset.action(43)).padding(.bottom,9)
            ForEach(rows.indices,id:\.self) { i in
                let row=rows[i]
                if row == .weather || row == .light {
                    SunsetAdjuster(state:state,index:i,name:row == .light ? "Light":"Weather",
                                   value:row == .light ? Conditions.times[state.trip.time]:state.conditions.title,height:46)
                } else {
                    SunsetActionRow(state:state,index:i,title:state.pauseTitle(row),icon:row.icon,height:46)
                }
            }
        }.frame(width:448).padding(31).background(Sunset.panel,in:RoundedRectangle(cornerRadius:29))
            .overlay(RoundedRectangle(cornerRadius:29).strokeBorder(Sunset.apricot.opacity(0.33),lineWidth:1.5))
            .compositingGroup().shadow(color:Sunset.dark.opacity(0.44),radius:24,y:11)
    }
    private var subtitle:String {
        if state.disconnected {
            return state.missing.isEmpty ? "Controller disconnected" : "Reconnect " + state.missing.sorted().map { "P\($0+1)" }.joined(separator:" + ")
        }
        return state.race == nil ? state.exploringStop.title:state.course.title
    }
}
