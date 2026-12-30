import SwiftUI
import CoreText

@MainActor enum DeskArt {
    // A 4K stop photograph expands to about 32 MiB. Keep the seven most
    // recently used full-size pictures, while retaining the small icons.
    static var images: [String:NSImage] = [:]
    static var recent: [String] = []
    static func remember(_ file:String) {
        guard file.hasSuffix(".webp"), file.count>=9,
              let d=DesertDistrict.find(String(file.prefix(4))),d.isRidge else { return }
        recent.removeAll { $0==file }
        recent.append(file)
        if recent.count>7 { images.removeValue(forKey:recent.removeFirst()) }
    }
    static var folder: URL { Bundle.main.resourceURL!.appendingPathComponent("Desk") }
    static func register() {
        for face in ["Sans","Postcard","Trail","Serif","Serif-Italic"] {
            let file = "Sunset/Fonts/Parkbound\(face).ttf"
            CTFontManagerRegisterFontsForURL(folder.appendingPathComponent(file) as CFURL,.process,nil)
        }
    }

    /// Illustrations only. Text, selection, hit testing and the sign are native.
    /// Keep the original art sheet intact so re-exporting layers is optional.
    static let illustrations: [NSImage] = {
        guard let sheet = NSImage(contentsOf:folder.appendingPathComponent("Sunset/Menu.webp")),
              let bitmap = sheet.cgImage(forProposedRect:nil,context:nil,hints:nil) else { return [] }
        return [CGRect(x:167,y:720,width:1316,height:996),
                CGRect(x:1548,y:807,width:1025,height:909),
                CGRect(x:2641,y:807,width:1025,height:909)].compactMap { rect in
            bitmap.cropping(to:rect).map { NSImage(cgImage:$0,size:rect.size) }
        }
    }()

    struct Icon: Decodable {
        let name, file, source, reference: String
    }
    static let icons: [String:String] = {
        let url=folder.appendingPathComponent("Sunset/Icons.json")
        guard let data=try? Data(contentsOf:url),
              let icons=try? JSONDecoder().decode([Icon].self,from:data) else { return [:] }
        var result=[String:String]()
        for icon in icons {
            let file = "Sunset/"+icon.file
            result[icon.name] = file
            result[icon.reference] = file
        }
        return result
    }()

    /// A few original signs have birch infill (for example, +/- and the
    /// camera lens). A raw template would make those a solid square or disk.
    /// Separate the two inks once, retaining the antialiased alpha at the edge.
    private static var stencils = [String:NSImage]()
    static func stencil(_ file:String) -> Image {
        if let stored=stencils[file] { return Image(nsImage:stored).renderingMode(.template) }
        let fallback=artwork(file)
        guard let original=images[file]?.cgImage(forProposedRect:nil,context:nil,hints:nil),
              let space=CGColorSpace(name:CGColorSpace.sRGB),
              let buffer=CGContext(data:nil,width:original.width,height:original.height,bitsPerComponent:8,
                  bytesPerRow:original.width*4,space:space,
                  bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue),
              let data=buffer.data?.assumingMemoryBound(to:UInt8.self) else { return fallback.renderingMode(.template) }
        buffer.draw(original,in:CGRect(x:0,y:0,width:original.width,height:original.height))
        for i in stride(from:0,to:buffer.bytesPerRow*buffer.height,by:4) {
            // RGB is already premultiplied. A 1:2 weighting gives the
            // orange detail a middle value between plum and light paper.
            let a=Int(data[i+3]), tint=Int(data[i])+2*Int(data[i+1])
            let opacity=(740*a-255*tint+317)/634
            data[i]=0; data[i+1]=0; data[i+2]=0
            data[i+3]=UInt8(clamping:min(a,opacity))
        }
        guard let ink=buffer.makeImage() else { return fallback.renderingMode(.template) }
        let image=NSImage(cgImage:ink,size:.zero)
        stencils[file]=image
        return Image(nsImage:image).renderingMode(.template)
    }

    /// The maps draw into a Canvas rather than a view hierarchy. Use the
    /// same silhouettes and scale as the inline view at each map location.
    static func drawIcon(_ key:String, at p:CGPoint, size:CGFloat, ink:Color, in ctx:inout GraphicsContext) {
        let asset = icons[key].map(stencil) ?? Image(systemName:key)
        var image = ctx.resolve(asset.renderingMode(.template))
        image.shading = .color(ink)
        let side = size*1.32
        ctx.draw(image,in:CGRect(x:p.x-side/2,y:p.y-side/2,width:side,height:side))
    }
}

@MainActor func artwork(_ file: String) -> Image {
    DeskArt.remember(file)
    if let image = DeskArt.images[file] { return Image(nsImage:image) }
    guard let image = NSImage(contentsOf:DeskArt.folder.appendingPathComponent(file)) else {
        return Image(systemName:"photo")
    }
    DeskArt.images[file] = image
    return Image(nsImage:image)
}
