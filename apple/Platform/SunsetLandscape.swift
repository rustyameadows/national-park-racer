import SwiftUI

/// Reusable, resolution-independent landscape for headers, travel and Home.
/// The horizon and sun move with the available space, never with the menu text.
struct SunsetLandscape: View {
    enum Scene { case desert, forest, canyon, coast }
    var scene:Scene = .desert
    var sun:CGPoint = CGPoint(x:0.68,y:0.48)
    var horizon:CGFloat = 0.55
    var trees = true
    var body:some View {
        Canvas { ctx, size in
            let width=size.width, height=size.height
            guard width>0, height>0 else { return }
            let surface=CGRect(origin:.zero,size:size)
            let sky:[Color] = switch scene {
            case .desert: [Sunset.color(0xffcf7d),Sunset.color(0xd05744),Sunset.redwood]
            case .forest: [Sunset.color(0xff9c53),Sunset.color(0xd3483a),Sunset.mulberry]
            case .canyon: [Sunset.color(0xe45c3f),Sunset.color(0xff9952),Sunset.redwood]
            case .coast: [Sunset.color(0x3e8e91),Sunset.color(0xf7b76c),Sunset.mulberry]
            }
            ctx.fill(Path(surface),with:.linearGradient(Gradient(colors:sky),startPoint:.zero,endPoint:CGPoint(x:0,y:height*0.65)))
            let r=min(height*0.36,width*0.165)
            let center=CGPoint(x:sun.x*width,y:sun.y*height)
            let orb=Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r))
            ctx.drawLayer { layer in
                layer.clip(to:orb)
                let colors=[0xffd24a,0xffa136,0xff7832,0xe8502c]
                for (i,c) in colors.enumerated() {
                    let y = center.y-r+CGFloat(i)*r*0.5
                    layer.fill(Path(CGRect(x:center.x-r,y:y,width:r*2,height:r*0.5+1)),with:.color(Sunset.color(c)))
                }
            }
            func breeze(_ x:CGFloat,_ y:CGFloat,_ length:CGFloat) {
                for i in 0..<4 {
                    let n=CGFloat(i)
                    let pos=CGRect(x:x+length*n*0.17,y:y+r*0.042*n,width:length*(1-0.15*n),height:max(1,height*0.0022))
                    ctx.fill(Path(pos),with:.color(Sunset.birch.opacity(0.68)))
                }
            }
            breeze(width*0.04,height*0.05,width*0.087)
            breeze(width*0.84,height*0.13,width*0.078)
            breeze(center.x-r*1.25,center.y-r*0.22,r*0.92)
            func bird(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat) {
                var p=Path()
                p.move(to:CGPoint(x:x-a,y:y))
                p.addQuadCurve(to:CGPoint(x:x,y:y+a*0.23),control:CGPoint(x:x-a*0.45,y:y-a*0.055))
                p.addQuadCurve(to:CGPoint(x:x+a,y:y-a*0.06),control:CGPoint(x:x+a*0.41,y:y-a*0.12))
                p.addQuadCurve(to:CGPoint(x:x,y:y+a*0.47),control:CGPoint(x:x+a*0.41,y:y+a*0.07))
                p.addQuadCurve(to:CGPoint(x:x-a,y:y),control:CGPoint(x:x-a*0.44,y:y+a*0.09))
                ctx.fill(p,with:.color(Sunset.plum))
            }
            for (x,y,k) in [(0.14,0.12,1.0),(0.165,0.146,0.69),(0.112,0.146,0.75),(0.84,0.104,1.0),(0.87,0.08,0.73)] {
                bird(width*x,height*y,min(width*0.014,height*0.036)*k)
            }
            let ridges=[0xbc4941,0x903637,0x703142,0x4c2236,0x321c2a]
            for (i,hex) in ridges.enumerated() {
                let n=CGFloat(i)
                var ridge=Path()
                ridge.move(to:CGPoint(x:0,y:height))
                for j in 0...250 {
                    let t = CGFloat(j)/250
                    let notch = cos(t*13+n*1.2)*0.033 + sin(t*41+n*0.72)*0.012
                    let grain = sin(t*1123+n*4.1)*0.004+cos(t*739)*0.003
                    let slope = abs(t-0.5)*(0.33+n*0.042)
                    let y = height*(horizon+n*0.071+notch+grain-slope)
                    ridge.addLine(to:CGPoint(x:t*width,y:y))
                }
                ridge.addLine(to:CGPoint(x:width,y:height))
                ridge.closeSubpath()
                ctx.fill(ridge,with:.color(Sunset.color(hex)))
            }
            if trees {
                for mirror in [false,true] {
                    var local=ctx
                    if mirror { local.translateBy(x:width,y:0); local.scaleBy(x:-1,y:1) }
                    local.translateBy(x:width*0.022,y:height*(horizon+0.047))
                    let unit=min(height*0.0033,width*0.00245)
                    local.scaleBy(x:unit,y:unit)
                    if scene == .desert {
                        Self.yucca(&local)
                        local.translateBy(x:35,y:0); local.scaleBy(x:0.55,y:0.55)
                        Self.yucca(&local)
                    } else {
                        for j in [0,2,1,4,3,5,6] {
                            let h:CGFloat = CGFloat([93,71,92,74,42,67,38][j])
                            let x=CGFloat(j)*14
                            var pine=Path()
                            pine.move(to:CGPoint(x:x-26,y:20))
                            pine.addLine(to:CGPoint(x:x,y:-h))
                            pine.addLine(to:CGPoint(x:x+29,y:20))
                            local.fill(pine,with:.color(Sunset.plum))
                        }
                    }
                }
            }
            ctx.fill(Path(surface),with:.linearGradient(Gradient(colors:[.clear,Sunset.night]),startPoint:CGPoint(x:0,y:height*0.53),endPoint:CGPoint(x:0,y:height)))
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }

    private static func yucca(_ ctx:inout GraphicsContext) {
        var trunk=Path()
        let points:[(CGFloat,CGFloat)] = [(-10,12),(-4,-37),(-17,-52),(-21,-74),(-17,-75),(-12,-55),
            (-3,-49),(-1,-79),(-7,-102),(-2,-103),(5,-78),(4,-58),(13,-65),(18,-85),(22,-85),
            (17,-61),(3,-46),(2,-26),(24,-39),(28,-58),(32,-58),(29,-35),(4,-17),(8,12)]
        for (x,y) in points {
            if trunk.isEmpty { trunk.move(to:CGPoint(x:x,y:y)) }
            else { trunk.addLine(to:CGPoint(x:x,y:y)) }
        }
        trunk.closeSubpath()
        ctx.fill(trunk,with:.color(Sunset.plum))
        for (x,y) in [(-19,-74),(-4,-101),(20,-85),(30,-57)] {
            var p=Path()
            for i in 0..<26 {
                let a=CGFloat(i)*CGFloat.pi/13, r:CGFloat = i%2==0 ? 10.5:4.3
                let point=CGPoint(x:CGFloat(x)+r*cos(a),y:CGFloat(y)+r*sin(a)*0.78)
                if i==0 { p.move(to:point) } else { p.addLine(to:point) }
            }
            p.closeSubpath()
            ctx.fill(p,with:.color(Sunset.plum))
        }
    }
}
