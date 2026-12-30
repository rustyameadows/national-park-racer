// Build with the Guide's icons.mjs. The private shapes below are included
// verbatim from the Mac views in this temporary target.
import AppKit
import SwiftUI
import CoreText

// GAME_DRAWING_CODE

private let cell = 64
private let scale = 4

@MainActor private func specimen(_ id: String) -> AnyView? {
    if id.hasPrefix("park."), let sign = ParkSign(rawValue:String(id.dropFirst(5))) {
        return AnyView(sign.fill(.black, style:FillStyle(eoFill:true)).frame(width:43,height:43))
    }
    if id.hasPrefix("U+"), let n = UInt32(id.dropFirst(2),radix:16), let scalar = UnicodeScalar(n) {
        return AnyView(Text(String(scalar)).font(.custom("Lato-Black",fixedSize:42)))
    }
    if id == "roadArt.shield" {
        return AnyView(RoadShield(number:1,selected:false,available:true,route:true)
            .frame(width:42,height:42).scaleEffect(1.25))
    }
    if id.hasPrefix("roadArt.") {
        return AnyView(Canvas { c, _ in
            switch id {
            case "roadArt.pine": pine(&c,P(x:32,y:54),43)
            case "roadArt.range": mountain(&c,P(x:30,y:47),26,false)
            case "roadArt.snow": mountain(&c,P(x:30,y:47),26,true)
            case "roadArt.butte": butte(&c,P(x:32,y:46),33)
            case "roadArt.cactus": cactus(&c,P(x:32,y:53),40)
            case "roadArt.boat": boat(&c,P(x:34,y:47),34)
            case "roadArt.compass":
                c.translateBy(x:32,y:38); c.scaleBy(x:0.76,y:0.76)
                compass(&c,.zero)
            case "roadArt.joshua":
                c.translateBy(x:11,y:-12); c.scaleBy(x:0.60,y:0.60)
                // GAME_JOSHUA_TREE
            case "roadArt.position":
                var draw = c
                draw.translateBy(x:32,y:35); draw.scaleBy(x:1.88,y:1.88)
                // GAME_POSITION
            default: fatalError("Unrecognized map mark \(id)")
            }
        })
    }
    guard NSImage(systemSymbolName:id,accessibilityDescription:nil) != nil else { return nil }
    return AnyView(Image(systemName:id).font(.system(size:32,weight:.bold))
        .symbolRenderingMode(.monochrome))
}

@main struct IconSheet {
    @MainActor static func main() throws {
        let args = CommandLine.arguments
        let input = try Data(contentsOf:URL(fileURLWithPath:args[1]))
        let ids = try JSONDecoder().decode([String].self,from:input)
        let columns = Int(args[2])!, rows = (ids.count+columns-1)/columns
        let size = cell*scale
        let dest = URL(fileURLWithPath:args[3])
        let font = URL(fileURLWithPath:args[4])
        _ = CTFontManagerRegisterFontsForURL(font as CFURL,.process,nil)
        let canvas = CGContext(data:nil,width:columns*size,height:rows*size,bitsPerComponent:8,
            bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,
            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        var unavailable = [String]()
        for (i,id) in ids.enumerated() {
            try autoreleasepool {
                guard let glyph = specimen(id) else { unavailable.append(id); return }
                let side = CGFloat(cell)
                let renderer = ImageRenderer(content:glyph.foregroundColor(.black)
                    .frame(width:side,height:side).environment(\.colorScheme,.light))
                renderer.scale = CGFloat(scale)
                guard let image = renderer.cgImage, image.width == size, image.height == size else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                canvas.draw(image,in:CGRect(x:(i%columns)*size,y:(rows-1-i/columns)*size,width:size,height:size))
            }
        }
        let sheet = NSBitmapImageRep(cgImage:canvas.makeImage()!)
        try sheet.representation(using:.png,properties:[:])!.write(to:dest,options:.atomic)
        try JSONEncoder().encode(unavailable).write(to:dest.appendingPathExtension("json"),options:.atomic)
    }
}
