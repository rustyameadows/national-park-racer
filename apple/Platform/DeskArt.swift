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
        for file in ["Lato-Black.ttf","Lato-HeavyItalic.ttf"] {
            CTFontManagerRegisterFontsForURL(folder.appendingPathComponent(file) as CFURL,.process,nil)
        }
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
