import SwiftUI
import simd

/// A seat's physical bounds, including the split divider, are its safe area.
/// Use exactly the same views for a solo race, a replay and either player.
struct SunsetRace:View {
    let state:Dashboard
    let race:RaceHUD
    var split=false
    var body:some View {
        GeometryReader { proxy in
            let size=proxy.size
            let unit=max(0.01,min(size.width/(split ? 1270:1920),size.height/1080))
            let width=size.width/unit, height=size.height/unit
            ZStack {
                VStack(spacing:0) {
                    HStack(alignment:.top,spacing:0) {
                        VStack(alignment:.leading,spacing:29) {
                            position
                            if race.rules == .full {
                                RaceItemReadout(state:state,race:race)
                                    .scaleEffect(1.64,anchor:.topLeading)
                            }
                        }
                        Spacer(minLength:0)
                        clock
                    }.padding(.leading,50).padding(.trailing,61).padding(.top,43)
                    Spacer(minLength:0)
                    HStack(alignment:.bottom,spacing:0) {
                        CourseTrace(state:state,compact:true).frame(width:350,height:292)
                        Spacer()
                        SunsetGauge(state:state)
                    }.padding(.leading,24).padding(.trailing,53).padding(.bottom,46)
                }
                if race.countdown>0 || race.go {
                    SunsetCountdown(race:race).offset(y:-height*0.105)
                }
                if split && race.finished {
                    Text(ordinal(race.place)+" place   ·   Waiting for Player \(2-state.seat)")
                        .font(Sunset.action(32)).foregroundStyle(Sunset.plum)
                        .padding(.horizontal,26).frame(height:64)
                        .background(Sunset.marigold,in:Capsule()).offset(y:height*0.18)
                } else if race.watching {
                    HStack(spacing:14) {
                        SunsetIcon("Watch",30)
                        Text("Watching "+state.name)
                        if state.trip.hints && race.elapsed<6 && !race.go && race.countdown==0 {
                            Text((state.compactPad ? "Select + Y":state.pad ? "↓":"G")+"  Take over")
                                .foregroundStyle(Sunset.marigold)
                        }
                    }.font(Sunset.action(27)).padding(.horizontal,24).frame(height:58)
                        .background(Sunset.plum,in:Capsule()).offset(y:height/2-82)
                }
            }.frame(width:width,height:height)
                .scaleEffect(unit).position(x:size.width/2,y:size.height/2)
        }.clipped().allowsHitTesting(false)
    }
    private var position:some View {
        HStack(alignment:.top,spacing:9) {
            if race.total>1 {
                SunsetNumber(label:String(race.place),height:race.place>=10 ? 107:123,kind:.place)
                    .accessibilityLabel("Position \(race.place) of \(race.total)")
            }
            VStack(alignment:.leading,spacing:9) {
                if race.total>1 {
                    SunsetNumber(label:String(ordinal(race.place).suffix(2)),height:26,kind:.suffix)
                }
                HStack(alignment:.firstTextBaseline,spacing:13) {
                    if race.isStage {
                        Text(race.stageDistance).font(Sunset.action(39)).monospacedDigit()
                        if !race.finished { Text("LEFT").font(Sunset.action(25)) }
                    } else {
                        Text("LAP").font(Sunset.action(29))
                        Text(String(race.lap)).font(Sunset.action(50))
                        Text("/ 3").font(Sunset.action(39))
                    }
                }.padding(.horizontal,20).frame(height:67).foregroundStyle(Sunset.dark)
                    .background(LinearGradient(colors:[Sunset.color(0xffad43),Sunset.tangerine],startPoint:.top,endPoint:.bottom),
                                in:RoundedRectangle(cornerRadius:18))
                    .overlay(RoundedRectangle(cornerRadius:18).stroke(Sunset.dark,lineWidth:4))
                    // Keep depth on the rim only. A shadow on the stack
                    // duplicates the dark text inside this orange plate.
                    .background(RoundedRectangle(cornerRadius:18).inset(by:-2)
                        .fill(Sunset.dark).offset(y:3))
                    .padding(.leading,race.total>1 ? 13:0)
            }.padding(.top,4)
        }.frame(height:131,alignment:.topLeading)
    }
    private var clock:some View {
        VStack(alignment:.trailing,spacing:21) {
            SunsetNumber(label:raceTime(race.elapsed),height:59,kind:.clock)
            if split {
                Text("P\(state.seat+1)    "+state.name).font(Sunset.action(28))
                    .foregroundStyle(Sunset.plum).padding(.horizontal,20).frame(height:48)
                    .background(state.seat==0 ? Sunset.marigold:Sunset.apricot,in:Capsule())
            }
            if let section=race.section { clockDetail(section) }
            else if let lap=race.bestLap { clockDetail("Best lap   "+raceTime(lap)) }
        }.padding(.top,8)
    }
    private func clockDetail(_ text:String)->some View {
        Text(text).font(Sunset.action(25)).lineLimit(1).minimumScaleFactor(0.72)
            .foregroundStyle(Sunset.birch).padding(.horizontal,19).frame(height:44)
            .background(Sunset.plum.opacity(0.92),in:Capsule()).frame(maxWidth:450,alignment:.trailing)
    }
}

struct CourseTrace:View {
    let state:Dashboard
    let compact:Bool
    var body:some View {
        let line=state.circuit, racers=state.racers
        let stage=state.course.isStage
        let split=state.secondary != nil || state.seat==1
        let seat=state.seat, heading=state.heading
        let flag=artwork("Sunset/Race/Finish.png")
        let arrow=artwork("Sunset/Race/Player-arrow.png")
        let rival=artwork("Sunset/Race/Rival.png")
        return Canvas { ctx,size in
            guard let first=line.first,line.count>=3 else { return }
            var lo=first,hi=first
            for p in line { lo=simd_min(lo,p); hi=simd_max(hi,p) }
            let center=(lo+hi)*0.5, extent=simd_max(hi-lo,SIMD2<Float>(repeating:0.01))
            // Reserve space for the pole only on a northbound finish.
            // Near the southern edge its footprint lies inside the trace.
            let margin:CGFloat = compact ? 32:40
            let endpoint=stage ? (line.last ?? first):first
            let north=CGFloat((endpoint.y-lo.y)/extent.y)
            let flagHeight:CGFloat = compact ? 60:78
            let headroom=max(0,flagHeight-margin-north*(size.height-margin-flagHeight))
            let scale=min((size.width-2*margin)/CGFloat(extent.x),(size.height-2*margin-headroom)/CGFloat(extent.y))
            func point(_ p:SIMD2<Float>) -> CGPoint {
                CGPoint(x:size.width*0.5+CGFloat(p.x-center.x)*scale,
                        y:(size.height+headroom)*0.5+CGFloat(p.y-center.y)*scale)
            }
            let finish=point(endpoint)
            var path=Path()
            path.move(to:point(first))
            for i in stride(from:1,to:line.count,by:max(1,line.count/(compact ? 640:1500))) {
                path.addLine(to:point(line[i]))
            }
            if stage { path.addLine(to:finish) } else { path.closeSubpath() }
            func stroke(_ width:CGFloat,_ color:Color) {
                ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
            stroke(17,Sunset.color(0x001514))
            stroke(9.2,Sunset.color(0xFFF9E2))
            let dot:CGFloat = compact ? 20:27
            for i in racers.indices.reversed() where i != seat {
                let p=point(racers[i])
                if split && i<2 {
                    let partner=Path(ellipseIn:CGRect(x:p.x-10,y:p.y-10,width:20,height:20))
                    ctx.stroke(partner,with:.color(Sunset.dark),lineWidth:6)
                    ctx.fill(partner,with:.color(Sunset.apricot))
                } else {
                    ctx.draw(rival,in:CGRect(x:p.x-dot/2,y:p.y-dot/2,width:dot,height:dot))
                }
            }
            // The foot of the pole is (152,312) in the supplied 192 x 352 art.
            // Flip the cloth away from an edge, keeping the pole on the route.
            ctx.drawLayer { layer in
                layer.translateBy(x:finish.x,y:finish.y)
                let k:CGFloat = compact ? 0.205:0.26
                layer.scaleBy(x:finish.x<55 ? -k:k,y:k)
                layer.draw(flag,in:CGRect(x:-152,y:-312,width:192,height:352))
            }
            if racers.indices.contains(seat) {
                let p=point(racers[seat]), d:CGFloat=compact ? 76:99
                ctx.translateBy(x:p.x,y:p.y)
                ctx.rotate(by:.radians(heading-Double.pi/2))
                ctx.draw(arrow,in:CGRect(x:-d/2,y:-d/2,width:d,height:d))
            }
        }.accessibilityLabel("Course map for "+state.course.title)
    }
}
