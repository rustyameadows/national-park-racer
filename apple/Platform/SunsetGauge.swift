import SwiftUI

/// One instrument for both drivers and Explore. The needle stops at the end of
/// the printed scale. The digital readout always shows the actual speed in MPH.
struct SunsetGauge:View {
    let state:Dashboard
    var powered:Bool { state.race?.rules != .driving }
    var lit:Bool { powered && (state.boosted || (state.race?.boost ?? 0)>0) }
    var body:some View {
        VStack(spacing:12) {
            feedback
            ZStack {
                Dial(speed:state.speed,lit:lit).position(x:146,y:126)
                if let race=state.race {
                    badge {
                        VStack(spacing:-3) {
                            Text("GEAR").font(Sunset.action(19))
                            Text(String(race.gear)).font(Sunset.action(43)).foregroundStyle(Sunset.marigold)
                        }
                    }.position(x:51,y:237)
                }
                if powered {
                    badge {
                        if let race=state.race {
                            BoostArc(bank:race.bank,lit:lit)
                        } else if state.charge>0 {
                            Circle().trim(from:0,to:min(1,max(0,state.charge)))
                                .stroke(Sunset.marigold,style:StrokeStyle(lineWidth:9,lineCap:.round))
                                .rotationEffect(.degrees(-90)).padding(12)
                            SunsetIcon("arrow.up",37,plain:true)
                        } else {
                            SunsetIcon("infinity",49,plain:true).foregroundStyle(lit ? Sunset.marigold:Sunset.birch)
                        }
                    }.position(x:241,y:237)
                }
            }.frame(width:292,height:288).compositingGroup()
                .shadow(color:.black.opacity(0.36),radius:6,y:7)
        }.foregroundStyle(Sunset.birch)
    }

    @ViewBuilder private var feedback:some View {
        if let race=state.race, race.stunned || race.drift>0.1 || race.drafting || lit {
            HStack(spacing:9) {
                if race.stunned { Text("HIT") }
                else if race.drift>0.1 {
                    Text("DRIFT")
                    if powered {
                        ForEach(0..<3,id:\.self) { i in
                            SunsetIcon("chevron.right",20,plain:true).opacity(i<race.driftLevel ? 1:0.28)
                        }
                    }
                } else {
                    SunsetIcon(lit ? "bolt.fill":"wind",26,plain:true)
                    Text(lit ? "BOOST":"DRAFT")
                }
            }.font(Sunset.action(26)).foregroundStyle(race.stunned ? Sunset.tangerine:Sunset.marigold)
                .padding(.horizontal,22).frame(height:50).background(Sunset.plum,in:Capsule())
        }
    }

    private func badge<Content:View>(@ViewBuilder _ content:()->Content) -> some View {
        ZStack {
            Circle().fill(Sunset.panel).overlay(Circle().strokeBorder(Sunset.marigold,lineWidth:4))
                .background(Circle().fill(Sunset.dark).padding(-4))
            content()
        }.frame(width:94,height:94)
    }
}

private struct Dial:View {
    let speed:Int
    let lit:Bool
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[Sunset.mulberry,Sunset.night],center:.top,startRadius:0,endRadius:245))
                .overlay(Circle().strokeBorder(Sunset.birch,lineWidth:4))
                .background(Circle().fill(Sunset.dark).padding(-5))
            marks
            VStack(spacing:-10) {
                Text(String(speed)).font(Sunset.action(83)).lineLimit(1).minimumScaleFactor(0.65)
                    .frame(width:146)
                Text("MPH").font(Sunset.action(24)).tracking(0.65).foregroundStyle(Sunset.marigold)
            }.offset(y:14)
        }.frame(width:244,height:244)
    }

    private var marks:some View {
        let face=Sunset.action(19)
        return Canvas { ctx,size in
            let center=CGPoint(x:122,y:122)
            func point(_ value:Double,_ r:CGFloat) -> CGPoint {
                let a=(160+220*value/80)*Double.pi/180
                return CGPoint(x:center.x+r*cos(a),y:center.y+r*sin(a))
            }
            func line(_ start:CGPoint,_ end:CGPoint,_ width:CGFloat,_ color:Color) {
                var p=Path(); p.move(to:start); p.addLine(to:end)
                ctx.stroke(p,with:.color(color),lineWidth:width)
            }
            var ring=Path()
            ring.addArc(center:center,radius:111,startAngle:.degrees(160),endAngle:.degrees(380),clockwise:false)
            ctx.stroke(ring,with:.color(Sunset.apricot),lineWidth:2)
            var red=Path()
            red.addArc(center:center,radius:111,startAngle:.degrees(338),endAngle:.degrees(380),clockwise:false)
            ctx.stroke(red,with:.color(Sunset.ember),lineWidth:4)
            for i in stride(from:0,through:80,by:2) {
                let full=i%20==0, mid=i%10==0
                let n=Double(i)
                line(point(n,105),point(n,full ? 90:mid ? 95:99),full ? 3.7:2,Sunset.birch)
                if full {
                    ctx.draw(Text(String(i)).font(face).foregroundColor(Sunset.birch),at:point(n,77))
                }
            }
            let value=min(80,max(0,Double(speed)))
            var marker=Path()
            marker.move(to:point(value,123))
            marker.addLine(to:point(value+1.65,102))
            marker.addLine(to:point(value,94))
            marker.addLine(to:point(value-1.65,102))
            marker.closeSubpath()
            ctx.stroke(marker,with:.color(Sunset.dark),style:StrokeStyle(lineWidth:6,lineJoin:.round))
            ctx.fill(marker,with:.color(lit ? Sunset.marigold:Sunset.ember))
            line(point(value,115),point(value,105),2.5,Sunset.birch)
        }
    }
}

private struct BoostArc:View {
    let bank:Double
    let lit:Bool
    var body:some View {
        ZStack {
            Canvas { ctx,size in
                for segment in 0..<3 {
                    let start=140+Double(segment)*88
                    func arc(_ amount:Double,_ ink:Color) {
                        var p=Path()
                        p.addArc(center:CGPoint(x:47,y:47),radius:33,startAngle:.degrees(start),
                                 endAngle:.degrees(start+80*amount),clockwise:false)
                        ctx.stroke(p,with:.color(ink),lineWidth:13)
                    }
                    arc(1,Sunset.color(0x92505a))
                    let amount=min(1,max(0,bank-Double(segment)))
                    if amount>0 { arc(amount,amount==1 ? Sunset.marigold:Sunset.tangerine) }
                }
            }
            SunsetIcon("Boost",37,plain:true).foregroundStyle(lit ? Sunset.marigold:Sunset.birch)
        }.accessibilityLabel("\(Int(bank)) boosts")
    }
}
