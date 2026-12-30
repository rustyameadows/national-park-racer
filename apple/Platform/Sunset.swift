import SwiftUI
import CoreText

/// Shared by the SwiftUI menus, maps and the in-game instruments. The driver,
/// lap clock and route data still belong to their respective game sessions.
enum Sunset {
    static let plum = color(0x321C2A), mulberry = color(0x492539), redwood = color(0x703444)
    static let marigold = color(0xFFD149), tangerine = color(0xFF8835), ember = color(0xED4C27)
    static let apricot = color(0xE9C0A2), birch = color(0xFFF3D4)
    static let night = color(0x241723), dark = color(0x1E121C)
    static func color(_ hex:Int) -> Color {
        Color(.sRGB,red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
    }
    static let panel = LinearGradient(colors:[mulberry,plum,night],startPoint:.topLeading,endPoint:.bottomTrailing)
    static let focus = LinearGradient(colors:[redwood,mulberry],startPoint:.leading,endPoint:.trailing)
    static let move = Animation.smooth(duration:0.19,extraBounce:0)

    enum Face: CaseIterable {
        case sans, action, clock, title, tile, trail, note
        var name:String {
            switch self {
            case .sans,.action,.clock: "ParkboundSans-Regular"
            case .title,.tile: "ParkboundPostcard-Regular"
            case .trail: "ParkboundTrail-Regular"
            case .note: "ParkboundSerif-Italic"
            }
        }
        /// Weight, width (optical size for Serif) and tracking in thousandths.
        var axes:(Int,Int,CGFloat) {
            switch self {
            case .sans: (580,100,0)
            case .action: (758,105,-3)
            case .clock: (735,102,4)
            case .title: (784,110,14)
            case .tile: (695,103,37)
            case .trail: (704,100,103)
            case .note: (535,23,0)
            }
        }
        func tracking(_ size:CGFloat) -> CGFloat { size*axes.2/1000 }
        func core(_ size:CGFloat) -> CTFont {
            let (weight,width,_) = axes
            let axes:[Int:Int] = [0x77676874:weight, self == .note ? 0x6F70737A:0x77647468 : width]
            let values:[CFString:Any] = [kCTFontNameAttribute:name,kCTFontVariationAttribute:axes]
            let desc=CTFontDescriptorCreateWithAttributes(values as CFDictionary)
            return CTFontCreateWithFontDescriptor(desc,size,nil)
        }
        func font(_ size:CGFloat) -> Font { Font(core(size)) }
    }
    static func sans(_ size:CGFloat) -> Font { Face.sans.font(size) }
    static func action(_ size:CGFloat) -> Font { Face.action.font(size) }
    static func title(_ size:CGFloat) -> Font { Face.title.font(size) }
    static func tile(_ size:CGFloat) -> Font { Face.tile.font(size) }
    static func trail(_ size:CGFloat) -> Font { Face.trail.font(size) }
    static func note(_ size:CGFloat) -> Font { Face.note.font(size) }
}

/// Uniformly fit the design surface. Leave the full window behind it for
/// scenery. Layout and the focus/mouse geometry always share one transform.
struct SunsetStage<Content:View>: View {
    var width: CGFloat = 1920
    var height: CGFloat = 1080
    @ViewBuilder var content: (CGFloat) -> Content
    var body: some View {
        GeometryReader { g in
            let scale = max(0.001,min(g.size.width/width,g.size.height/height))
            // The Mac window is taller than 16:9. Give that room to the
            // photograph or map without stretching type or changing hit tests.
            let fitted = min(height*1.22,max(height,g.size.height/scale))
            content(fitted).frame(width:width,height:fitted)
                .scaleEffect(scale).position(x:g.size.width/2,y:g.size.height/2)
        }
    }
}

struct SunsetSign: View {
    let width: CGFloat
    var body:some View {
        artwork("Sunset/Brand/Parkbound.png").resizable()
            .frame(width:width*1.07,height:width*1.07/3)
            .frame(width:width,height:width*0.255)
            .accessibilityLabel("Parkbound")
    }
}

/// The symbol key doubles as the fallback for a controller or new map feature
/// without a painted icon yet. The published atlas is keyed by use, not order.
struct SunsetIcon: View {
    let key:String
    let size:CGFloat
    let light:Bool
    let plain:Bool
    init(_ key:String,_ size:CGFloat,light:Bool = true,plain:Bool = false) {
        self.key=key; self.size=size; self.light=light; self.plain=plain
    }
    var body:some View {
        Group {
            if let file=DeskArt.icons[key] {
                let symbol=artwork(file)
                if plain { DeskArt.stencil(file).resizable() }
                else if light {
                    Canvas { ctx, bounds in
                        // Swap the printed plum and birch inks on dark paper.
                        // The orange details become gold. Preserve the alpha.
                        var m = ColorMatrix()
                        m.r1 = -0.16; m.r2 = -0.80; m.r3 = 0; m.r4 = 1.12
                        m.g1 = 0; m.g2 = -1; m.g3 = 0; m.g4 = 1.06
                        m.b1 = -0.50; m.b2 = -0.31; m.b3 = 0; m.b4 = 0.96
                        ctx.addFilter(.colorMatrix(m))
                        ctx.draw(symbol,in:CGRect(origin:.zero,size:bounds))
                    }
                } else { symbol.resizable() }
            } else {
                Image(systemName:key).resizable().scaledToFit().padding(size*0.13)
            }
        }.frame(width:size*1.32,height:size*1.32)
            .frame(width:size,height:size).accessibilityHidden(true)
    }
}

/// One ink for small inline signs. The glyph inherits the line's foreground
/// on dark menus, printed paper and the selected row of either.
struct SunsetCaption: View {
    let title:String
    let icon:String
    let size:CGFloat
    init(_ title:String, icon:String, size:CGFloat = 18) {
        self.title=title; self.icon=icon; self.size=size
    }
    var body: some View {
        HStack(spacing:size*0.42) {
            SunsetIcon(icon,size,plain:true)
            Text(title)
        }.accessibilityElement(children:.combine)
    }
}

struct SunsetTitle: View {
    let text:String
    let size:CGFloat
    var lines:Int = 1
    var alignment:TextAlignment = .leading
    var body:some View {
        let letters=Text(text.uppercased()).font(Sunset.title(size)).tracking(Sunset.Face.title.tracking(size))
            .lineSpacing(0).multilineTextAlignment(alignment).lineLimit(lines).minimumScaleFactor(0.44)
        ZStack {
            letters.foregroundStyle(Sunset.dark).offset(y:size*0.087)
            letters.foregroundStyle(Sunset.ember).offset(y:size*0.067)
            letters.foregroundStyle(Sunset.tangerine).offset(y:size*0.034)
            letters.foregroundStyle(Sunset.birch)
        }.compositingGroup().shadow(color:Sunset.dark.opacity(0.50),radius:size*0.033,y:size*0.048)
            .accessibilityElement(children:.ignore).accessibilityLabel(text)
    }
}

struct SunsetLabel: View {
    let text:String
    var size:CGFloat = 17
    var body:some View {
        Text(text.uppercased()).font(Sunset.action(size)).tracking(size*0.09)
            .lineLimit(1).minimumScaleFactor(0.66).foregroundStyle(Sunset.marigold)
    }
}

struct SunsetPress: ButtonStyle {
    var travel:CGFloat = 4
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.offset(y:configuration.isPressed && !reduce ? travel:0)
            .brightness(configuration.isPressed ? -0.06:0)
            .animation(reduce ? nil:.easeOut(duration:0.08),value:configuration.isPressed)
    }
}

/// Label inside the selected tile, route or form. The parent owns the
/// navigation action, so a click anywhere on that row does the same thing.
struct SunsetCTA: View {
    let title:String
    var height:CGFloat = 58
    var focused = false
    var body:some View {
        let shape=RoundedRectangle(cornerRadius:height/4,style:.continuous)
        HStack(spacing:height*0.15) {
            Text(title).font(Sunset.action(height*0.49)).tracking(-height*0.0015)
                .lineLimit(1).minimumScaleFactor(0.64)
            SunsetArrow().fill(Sunset.plum).frame(width:height*0.36,height:height*0.28)
        }.foregroundStyle(Sunset.plum).padding(.horizontal,height*0.59).frame(height:height)
            .background(Sunset.marigold,in:shape)
            .background(shape.fill(Sunset.ember).offset(y:height*0.047))
            .overlay {
                if focused {
                    shape.inset(by:-height*0.068).stroke(Sunset.plum,lineWidth:height*0.09)
                    shape.inset(by:-height*0.127).stroke(Sunset.birch,lineWidth:height*0.044)
                }
            }
    }
}

struct SunsetSurface: ViewModifier {
    var selected:Bool
    var radius:CGFloat
    var solid:Bool
    func body(content:Content) -> some View {
        let shape=RoundedRectangle(cornerRadius:radius,style:.continuous)
        content.foregroundStyle(selected && solid ? Sunset.plum:Sunset.birch)
            .background {
                if selected && solid { shape.fill(Sunset.marigold) }
                else if selected { shape.fill(Sunset.focus) }
                else { shape.fill(Sunset.birch.opacity(0.052)) }
            }
            .overlay(shape.strokeBorder(selected ? Sunset.marigold:Sunset.apricot.opacity(0.24),lineWidth:selected ? 2.1:1))
            .contentShape(shape)
    }
}

extension View {
    func sunsetRow(_ selected:Bool,radius:CGFloat = 13,solid:Bool = false) -> some View {
        modifier(SunsetSurface(selected:selected,radius:radius,solid:solid))
    }
}

/// A menu action always says what it does. Shortcuts stay available on
/// pointer hover and through accessibility, including after a pad swap.
struct SunsetCommand: View {
    let title:String
    var icon:String? = nil
    var shortcut = ""
    var primary = false
    var size:CGFloat = 18
    var expand = false
    let action:() -> Void
    var body:some View {
        Button(action:action) {
            HStack(spacing:size*0.52) {
                if let icon { SunsetIcon(icon,size*1.15,light:!primary) }
                Text(title).font(Sunset.action(size)).lineLimit(1).minimumScaleFactor(0.74)
            }
            .padding(.horizontal,size*0.85).frame(maxWidth:expand ? .infinity:nil).frame(height:size*2.22)
            .sunsetRow(primary,radius:size*0.62,solid:true)
        }.buttonStyle(SunsetPress(travel:2)).focusable(false)
            .help(shortcut.isEmpty ? title:title+"  ·  "+shortcut)
            .accessibilityHint(shortcut)
    }
}

/// A single contextual input on a live, click-through HUD. Keep it distinct
/// from buttons on a paused screen and respect the player's hints setting.
struct SunsetPrompt: View {
    let key:String
    let title:String
    var size:CGFloat = 18
    var body:some View {
        HStack(spacing:size*0.55) {
            Text(key).font(Sunset.action(size*0.88)).foregroundStyle(Sunset.plum)
                .padding(.horizontal,size*0.44).frame(minWidth:size*1.45,minHeight:size*1.39)
                .background(Sunset.marigold,in:RoundedRectangle(cornerRadius:size*0.32))
            Text(title).font(Sunset.action(size)).foregroundStyle(Sunset.birch)
        }.lineLimit(1).minimumScaleFactor(0.7).accessibilityElement(children:.combine)
    }
}

struct SunsetBack: View {
    var title = "Back"
    var size:CGFloat = 20
    let action:() -> Void
    var body:some View {
        Button(action:action) {
            HStack(spacing:size*0.36) {
                SunsetArrow().fill(Sunset.birch).frame(width:size*0.88,height:size*0.68).rotationEffect(.degrees(180))
                Text(title).font(Sunset.action(size))
            }.padding(.horizontal,size*0.75).frame(height:size*2.04)
                .foregroundStyle(Sunset.birch).background(Sunset.plum.opacity(0.94),in:RoundedRectangle(cornerRadius:size*0.65))
                .overlay(RoundedRectangle(cornerRadius:size*0.65).strokeBorder(Sunset.apricot.opacity(0.35)))
        }.buttonStyle(SunsetPress(travel:2)).focusable(false)
    }
}

private struct SunsetArrow:Shape {
    func path(in r:CGRect) -> Path {
        var p=Path()
        p.move(to:CGPoint(x:0,y:r.height*0.38))
        for (x,y) in [(0.55,0.38),(0.26,0),(0.61,0),(1,0.5),(0.61,1),(0.26,1),(0.55,0.62),(0,0.62)] {
            p.addLine(to:CGPoint(x:x*r.width,y:y*r.height))
        }
        p.closeSubpath()
        return p
    }
}

/// A final page can repeat some entries to avoid a nearly empty row. Keep
/// that page steady while a pointer or a controller moves within the overlap.
struct SelectionPage: Equatable {
    let count, capacity:Int
    private(set) var number=0
    init(count:Int,capacity:Int) {
        self.count=count; self.capacity=capacity
    }
    var range:Range<Int> {
        let end=min(count,(number+1)*capacity)
        return max(0,end-capacity)..<end
    }
    var label:String { "\(range.lowerBound+1)–\(range.upperBound)  /  \(count)" }
    mutating func reveal(_ index:Int) {
        if (0..<count).contains(index), !range.contains(index) { number=index/capacity }
    }
    mutating func turn(_ delta:Int, from index:Int) -> Int {
        guard count>0 else { return 0 }
        let pages=(count+capacity-1)/capacity
        let offset=max(0,index-range.lowerBound)
        number=(number+delta+pages)%pages
        return min(range.upperBound-1,range.lowerBound+offset)
    }
}

struct SunsetPager:View {
    let page:SelectionPage
    let size:CGFloat
    let change:(Int)->Void
    var body:some View {
        HStack(spacing:size*0.25) {
            arrow(-1)
            Text(page.label).font(Sunset.action(size)).monospacedDigit().foregroundStyle(Sunset.birch)
            arrow(1)
        }.lineLimit(1).fixedSize()
    }
    private func arrow(_ delta:Int) -> some View {
        Button { change(delta) } label: {
            SunsetIcon(delta<0 ? "chevron.left":"chevron.right",size*0.94,plain:true)
                .foregroundStyle(Sunset.marigold).frame(width:size*1.55,height:size*1.60)
                .contentShape(Rectangle())
        }.buttonStyle(SunsetPress()).accessibilityLabel(delta<0 ? "Previous page":"Next page")
    }
}

struct SunsetIndex:View {
    let number:Int
    let selected:Bool
    var body:some View {
        Text(String(format:"%02d",number)).font(Sunset.action(27)).monospacedDigit()
            .foregroundStyle(selected ? Sunset.plum:Sunset.birch)
            .frame(width:58,height:41)
            .background(selected ? Sunset.marigold:Sunset.plum,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(selected ? Sunset.marigold:Sunset.apricot,lineWidth:1.5))
    }
}


struct TrailLines: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0...39 {
                var p = Path()
                for j in 0...200 {
                    let a = .pi * Double(j)/100
                    let band = Double(i)*22 + 45
                    let r = band + 17*cos(5*a) + 44*sin(3*a+Double(i)*0.065)
                    let x = size.width*0.76 + 1.32*r*cos(a)
                    let y = size.height*0.70 + r*sin(a)
                    if j == 0 { p.move(to:CGPoint(x:x,y:y)) }
                    else { p.addLine(to:CGPoint(x:x,y:y)) }
                }
                ctx.stroke(p,with:.color(Sunset.birch.opacity(0.037)),lineWidth:i%5 == 0 ? 2.2 : 1.05)
            }
        }.allowsHitTesting(false)
    }
}
