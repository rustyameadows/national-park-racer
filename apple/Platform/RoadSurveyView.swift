import SwiftUI

/// The terrain is drawn once for each view. The route, current position and
/// elevation profile remain vector overlays, including during a drag.
struct RoadSurveyView: View {
    let survey:RoadSurvey
    let state:Dashboard
    let back:() -> Void
    private var place:RoadStudy { survey.place }
    private var story:RoadStudy.Stop { place.stops[survey.stop] }
    private let width:CGFloat=1360, height:CGFloat=765

    var body:some View {
        GeometryReader { geo in
            let factor=min(geo.size.width/width,geo.size.height/height)
            ZStack {
                rtNight
                ZStack {
                    background
                    if let frame=survey.frame {
                        Image(decorative:frame.image,scale:1).resizable().interpolation(.high)
                        line(frame)
                    } else if !survey.failed {
                        ProgressView().controlSize(.large)
                    }
                    LinearGradient(stops:[
                        .init(color:rtNight.opacity(0.95),location:0),
                        .init(color:rtNight.opacity(0.6),location:0.105),
                        .init(color:.clear,location:0.22),
                        .init(color:.clear,location:0.67),
                        .init(color:rtNight.opacity(0.93),location:0.80),
                        .init(color:rtNight,location:0.92)
                    ],startPoint:.top,endPoint:.bottom).allowsHitTesting(false)
                    if let frame=survey.frame { compass(frame.north) }
                    VStack(spacing:0) {
                        header
                        Spacer()
                        HStack(alignment:.top,spacing:50) {
                            caption.frame(width:458,alignment:.leading)
                            elevation
                        }.frame(height:133,alignment:.top)
                    }.padding(.horizontal,48).padding(.top,30).padding(.bottom,26)
                    if survey.failed {
                        Text("Terrain unavailable").font(rtTitle(28)).foregroundStyle(rtCream)
                            .padding().background(rtNight,in:RoundedRectangle(cornerRadius:10))
                    }
                }.frame(width:width,height:height).clipped().scaleEffect(factor)
            }.frame(width:geo.size.width,height:geo.size.height)
        }.task(id:survey.lens) { await survey.load() }
    }

    private var background:some View {
        ZStack {
            RadialGradient(colors:[rtPine,rtNight],center:.center,startRadius:40,endRadius:820)
            Canvas { c,size in
                var grid=Path()
                for x in stride(from:0.0,through:size.width,by:56) {
                    grid.move(to:CGPoint(x:x,y:0)); grid.addLine(to:CGPoint(x:x,y:size.height))
                }
                for y in stride(from:0.0,through:size.height,by:56) {
                    grid.move(to:CGPoint(x:0,y:y)); grid.addLine(to:CGPoint(x:size.width,y:y))
                }
                c.stroke(grid,with:.color(rtMint.opacity(0.08)),lineWidth:1)
            }
        }
    }

    private var header:some View {
        HStack(alignment:.top,spacing:13) {
            VStack(alignment:.leading,spacing:3) {
                Text(place.island ? "ISLAND TIME    /    TERRAIN MAP":place.ridge ? "BLUE RIDGE RUN    /    TERRAIN MAP":"MOJAVE MADNESS    /    TERRAIN MAP").font(rtFace(14)).tracking(1.9).foregroundStyle(rtGold)
                Text(place.title).font(rtTitle(53)).foregroundStyle(rtCream)
                Text(place.area).font(rtFace(18)).foregroundStyle(rtCream)
            }.shadow(color:.black.opacity(0.38),radius:4,y:2)
            Spacer()
            command(state.pad ? state.padKind.west:"X",survey.lens.wide ? "Route":"Region","map.fill") { survey.input(.west) }
            command(state.pad ? state.padKind.north:"Y","Rotate","rotate.right") { survey.input(.north) }
            command(state.back,"Itinerary","arrow.uturn.backward",bright:true,action:back)
        }
    }
    private func command(_ key:String,_ title:String,_ symbol:String,bright:Bool=false,action:@escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:8) {
                Image(systemName:symbol).font(.system(size:15,weight:.bold))
                Text(title).font(rtFace(17))
                Text(key).font(rtFace(13)).padding(.horizontal,6).padding(.vertical,3)
                    .background((bright ? rtNight:rtCream).opacity(0.14),in:RoundedRectangle(cornerRadius:5))
            }.padding(.horizontal,17).frame(height:45)
                .foregroundStyle(bright ? rtNight:rtCream)
                .background(bright ? rtGold:rtNight.opacity(0.92),in:Capsule())
        }
    }

    private func compass(_ bearing:Double) -> some View {
        VStack(spacing:1) {
            Text("N").font(rtFace(12)).foregroundStyle(rtCream).rotationEffect(.radians(-bearing))
            Image(systemName:"location.north.fill").font(.system(size:20,weight:.bold)).foregroundStyle(rtGold)
        }.frame(width:57,height:57).rotationEffect(.radians(bearing))
            .background(rtNight.opacity(0.81),in:Circle())
            .overlay(Circle().strokeBorder(rtCream.opacity(0.34),lineWidth:1))
            .position(x:width-79,y:height-224).allowsHitTesting(false)
    }

    private func line(_ frame:RoadTerrain.Frame) -> some View {
        let wide=survey.displayed?.wide ?? false, current=survey.index, marks=survey.marks
        return Canvas { c,size in
            func pos(_ i:Int) -> CGPoint {
                let p=frame.line[i]
                return CGPoint(x:p.x*size.width,y:p.y*size.height)
            }
            var route=Path(), travelled=Path()
            route.move(to:pos(0)); travelled.move(to:pos(0))
            for i in frame.line.indices.dropFirst() {
                let p=pos(i)
                route.addLine(to:p)
                if i<=current { travelled.addLine(to:p) }
            }
            let weight:CGFloat=wide ? 3.1:5.1
            c.stroke(route,with:.color(rtNight.opacity(0.88)),style:StrokeStyle(lineWidth:weight+4,lineCap:.round,lineJoin:.round))
            c.stroke(route,with:.color(rtCream),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
            c.stroke(travelled,with:.color(rtGold),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
            func dot(_ p:CGPoint,_ radius:CGFloat,_ color:Color) {
                c.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
            }
            if !wide {
                for i in marks where i != current {
                    dot(pos(i),8.5,rtNight)
                    dot(pos(i),5.3,i < current ? rtGold:rtCream)
                }
            }
            let active=pos(current)
            dot(active,25,rtGold.opacity(0.24))
            dot(active,17,rtNight); dot(active,13,rtGold); dot(active,5,rtNight)
        }.contentShape(Rectangle()).gesture(
            DragGesture(minimumDistance:0).onChanged { value in
                var nearest=CGFloat.infinity, index=0
                for (i,p) in frame.line.enumerated() {
                    let distance=hypot(p.x*width-value.location.x,p.y*height-value.location.y)
                    if distance<nearest { nearest=distance; index=i }
                }
                if nearest<42 { survey.select(index) }
            })
    }

    private var caption:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:11) {
                ForEach([ -1,1 ],id:\.self) { d in
                    Button { survey.step(d) } label: {
                        Image(systemName:d<0 ? "arrow.left":"arrow.right")
                            .font(.system(size:17,weight:.bold)).frame(width:36,height:32)
                            .background(rtPine,in:Capsule())
                    }.accessibilityLabel(d<0 ? "Previous landmark":"Next landmark")
                }
                Text(String(format:"%02d   /   %02d",survey.stop+1,survey.marks.count))
                    .font(rtFace(16)).tracking(1).foregroundStyle(rtMint)
            }
            Text(story.title).font(rtTitle(33)).foregroundStyle(rtGold).lineLimit(1).minimumScaleFactor(0.8)
            Text(story.note).font(rtFace(18)).foregroundStyle(rtCream)
                .lineSpacing(2).fixedSize(horizontal:false,vertical:true)
        }
    }
    private var elevation:some View {
        let route=survey.terrain.route, fraction=survey.fraction
        let low=route.map(\.y).min() ?? 0, high=route.map(\.y).max() ?? 1
        let total=survey.distance
        let marks=survey.marks
        return VStack(spacing:6) {
            HStack(alignment:.firstTextBaseline) {
                Text("ELEVATION").font(rtFace(14)).tracking(1.6).foregroundStyle(rtMint)
                Text(String(format:"%.0f ft",survey.point.y*3.28084)).font(rtTitle(25)).monospacedDigit()
                Spacer()
                Text(String(format:"%.2f  /  %.2f mi",survey.point.w/1609.344,total/1609.344))
                    .font(rtFace(20)).monospacedDigit()
            }
            GeometryReader { geo in
                Canvas { c,size in
                    func point(_ v:SIMD4<Float>)->CGPoint {
                        CGPoint(x:size.width*CGFloat(v.w/total),
                                y:size.height-10-(size.height-21)*CGFloat((v.y-low)/max(1,high-low)))
                    }
                    var path=Path()
                    for (i,v) in route.enumerated() {
                        if i==0 { path.move(to:point(v)) } else { path.addLine(to:point(v)) }
                    }
                    var fill=path
                    fill.addLine(to:CGPoint(x:size.width,y:size.height))
                    fill.addLine(to:CGPoint(x:0,y:size.height))
                    fill.closeSubpath()
                    let end=CGPoint(x:0,y:size.height)
                    c.fill(fill,with:.linearGradient(Gradient(colors:[rtMint.opacity(0.55),rtMint.opacity(0.06)]),startPoint:.zero,endPoint:end))
                    for i in marks {
                        let p=point(route[i])
                        var guide=Path()
                        guide.move(to:CGPoint(x:p.x,y:0))
                        guide.addLine(to:CGPoint(x:p.x,y:size.height))
                        c.stroke(guide,with:.color(rtMint.opacity(0.34)),style:StrokeStyle(lineWidth:1,dash:[3,4]))
                    }
                    c.stroke(path,with:.color(rtMint),lineWidth:2.5)
                    var active=c
                    active.clip(to:Path(CGRect(x:0,y:0,width:size.width*fraction,height:size.height)))
                    active.stroke(path,with:.color(rtGold),lineWidth:3)
                    let p=point(survey.point)
                    c.fill(Path(CGRect(x:p.x-1,y:0,width:2,height:size.height)),with:.color(rtGold))
                    c.fill(Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12)),with:.color(rtGold))
                }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { v in
                    survey.seek(v.location.x/max(1,geo.size.width))
                })
            }.frame(height:66)
            HStack {
                Text("Back to choose Race or Explore")
                Spacer()
                Text("USGS 3DEP   ·   Relief exaggerated")
            }.font(rtFace(14)).foregroundStyle(rtCream.opacity(0.76))
        }.accessibilityElement(children:.combine)
    }
}
