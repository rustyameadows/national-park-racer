import SwiftUI
import CoreText

/// Font outlines allow solid strokes over every course, without flattening
/// display text into images. Compose the changing clock with fixed digit cells.
private struct DigitSet {
    struct Glyph { let path:Path; let advance:CGFloat }
    let glyphs:[Character:Glyph]
    let cap,digit:CGFloat
    init(_ face:Sunset.Face) {
        let ct=face.core(256)
        cap=CTFontGetCapHeight(ct)
        var result=[Character:Glyph]()
        for s in "0123456789GO!:.stndrh" {
            var ch=String(s).utf16.first!,g=CGGlyph()
            guard CTFontGetGlyphsForCharacters(ct,&ch,&g,1),
                  let path=CTFontCreatePathForGlyph(ct,g,nil) else { continue }
            var advance=CGSize.zero
            CTFontGetAdvancesForGlyphs(ct,.horizontal,&g,&advance,1)
            result[s]=Glyph(path:Path(path),advance:advance.width)
        }
        glyphs=result
        digit="0123456789".compactMap { result[$0]?.advance }.max() ?? 0
    }
    func shape(_ label:String,height:CGFloat,fixed:Bool) -> (Path,CGFloat) {
        var result=Path()
        let scale=height/cap
        var pen:CGFloat=0
        for c in label {
            guard let glyph=glyphs[c] else { continue }
            let width = fixed && c.isNumber ? digit:glyph.advance
            let left=pen+(width-glyph.advance)/2
            let transform=CGAffineTransform(a:scale,b:0,c:0,d:-scale,tx:left*scale,ty:height)
            result.addPath(glyph.path,transform:transform)
            pen+=width+(fixed ? 1.024:-3.5)
        }
        return (result,pen*scale)
    }
}

struct SunsetNumber:View {
    enum Kind { case clock, place, suffix, light }
    let label:String
    let height:CGFloat
    let kind:Kind
    var light:Color=Sunset.marigold
    private static let numerals=DigitSet(.clock)
    private static let signs=DigitSet(.title)
    var body:some View {
        let set = kind == .light ? Self.signs:Self.numerals
        let (path,width)=set.shape(label,height:height,fixed:kind == .clock)
        let line = max(3,height * (kind == .light ? 0.04:0.078))
        let illuminated = kind == .light
        let edge = StrokeStyle(lineWidth:line*2,lineJoin:.round)
        ZStack {
            path.stroke(Sunset.dark,style:edge).offset(y:line*0.82)
            path.stroke(Sunset.dark,style:edge)
            if kind == .place || illuminated {
                path.fill(illuminated ? light:Sunset.ember).offset(y:line*0.9)
                path.fill(Sunset.tangerine).offset(y:line*0.46)
            }
            if illuminated {
                path.fill(LinearGradient(stops:[
                    .init(color:Sunset.birch,location:0),.init(color:light,location:0.63),
                    .init(color:light,location:0.78),.init(color:light.opacity(0.82),location:0.79),
                    .init(color:light,location:0.89),.init(color:Sunset.tangerine,location:0.90)
                ],startPoint:.top,endPoint:.bottom))
                path.stroke(Sunset.birch,lineWidth:2)
            } else {
                path.fill(kind == .suffix ? Sunset.marigold:Sunset.birch)
            }
        }.frame(width:width,height:height)
            .compositingGroup().shadow(color:.black.opacity(0.47),radius:height*0.036,y:height*0.036)
            .accessibilityLabel(label)
    }
}

struct SunsetCountdown:View {
    let race:RaceHUD
    private var step:Int { race.go ? 2:race.countdown == 3 ? 0:1 }
    private let inks=[Sunset.ember,Sunset.marigold,Sunset.color(0x60e987)]
    var body:some View {
        VStack(spacing:33) {
            HStack(spacing:15) {
                ForEach(0..<3,id:\.self) { i in
                    let lit=step==i
                    Circle().fill(LinearGradient(colors:[lit ? Sunset.birch:inks[i].opacity(0.28),
                                                         lit ? inks[i]:Sunset.night],startPoint:.top,endPoint:.bottom))
                        .frame(width:49,height:49)
                        .overlay(Circle().strokeBorder(lit ? Sunset.marigold:Sunset.dark,lineWidth:4))
                        .overlay {
                            if lit {
                                VStack(spacing:4) {
                                    ForEach(0..<3,id:\.self) { _ in Rectangle().fill(Sunset.birch.opacity(0.71)).frame(width:34,height:2) }
                                }
                            }
                        }.shadow(color:lit ? inks[i].opacity(0.77):.clear,radius:14)
                }
            }.padding(.horizontal,22).padding(.vertical,10).background(Sunset.plum,in:Capsule())
                .overlay(Capsule().strokeBorder(Sunset.marigold,lineWidth:2))
                .background(Capsule().fill(Sunset.dark).padding(-5))
            SunsetNumber(label:race.go ? "GO":String(race.countdown),height:race.go ? 194:227,
                         kind:.light,light:inks[step])
        }
    }
}
