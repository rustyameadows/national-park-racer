import Foundation
import CoreText
import SwiftUI

/// Only compiled into the Guide’s separate TypeStudy executable. Fix one set
/// of fonts per process so cached SwiftUI fonts cannot leak between variants.
enum TypeStudy {
    struct Cut: Decodable {
        let family: String
        let axes: [String: Double]
        let scale: Double
    }

    static let edition = get("PARKBOUND_EDITION")
    static let cuts: [String: Cut] = {
        let url = URL(fileURLWithPath: get("PARKBOUND_RECIPE"))
        do { return try JSONDecoder().decode([String: Cut].self, from: Data(contentsOf: url)) }
        catch { fatalError("Type study: \(error)") }
    }()
    private static func get(_ variable: String) -> String {
        guard let s = ProcessInfo.processInfo.environment[variable], !s.isEmpty else {
            fatalError("Missing \(variable) in Guide capture")
        }
        return s
    }
    private static func name(_ family: String) -> String {
        family == "Italic" ? "ParkboundSerif-Italic" : "Parkbound" + family + "-Regular"
    }
    private static func axis(_ tag: String) -> NSNumber {
        precondition(tag.utf8.count == 4)
        return NSNumber(value: tag.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
    }
    static func register() {
        guard edition != "current" else { return }
        let root = URL(fileURLWithPath: get("PARKBOUND_FONTS"), isDirectory: true)
        for family in ["Trail", "Sans", "Serif", "Italic", "Postcard"] {
            let file = family == "Italic" ? "ParkboundSerif-Italic" : "Parkbound" + family
            let url = root.appendingPathComponent(file + ".ttf")
            let face = name(family)
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            let base = CTFontCreateWithName(face as CFString, 24, nil)
            guard CTFontCopyPostScriptName(base) as String == face,
                  let origin = CTFontCopyAttribute(base, kCTFontURLAttribute) as? URL,
                  origin.standardizedFileURL == url.standardizedFileURL,
                  let version = CTFontCopyName(base, kCTFontVersionNameKey) as String?,
                  version == "Version 0.218" else { fatalError("Expected \(face) 0.218 at \(url.path)") }
        }
        for (role, cut) in cuts.sorted(by: { $0.key < $1.key }) {
            let font = make(cut, 24)
            var coordinates = CTFontCopyVariation(font) as? [NSNumber: NSNumber] ?? [:]
            let axes = CTFontCopyVariationAxes(font) as? [[CFString: Any]] ?? []
            for a in axes {
                if let key = a[kCTFontVariationAxisIdentifierKey] as? NSNumber, coordinates[key] == nil {
                    coordinates[key] = a[kCTFontVariationAxisDefaultValueKey] as? NSNumber
                }
            }
            for (tag, value) in cut.axes {
                guard let applied = coordinates[axis(tag)], abs(applied.doubleValue - value) < 0.01 else {
                    fatalError("Axis \(role)/\(tag) is unavailable or clamped: \(coordinates)")
                }
            }
            print(edition, role, CTFontCopyPostScriptName(font), cut.axes)
        }
    }
    private static func make(_ cut: Cut, _ size: CGFloat) -> CTFont {
        let font = CTFontCreateWithName(name(cut.family) as CFString, size * cut.scale, nil)
        let axes = Dictionary(uniqueKeysWithValues: cut.axes.map { (axis($0.key), NSNumber(value: $0.value)) })
        let attributes = [kCTFontVariationAttribute: axes] as CFDictionary
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes)
        return CTFontCreateCopyWithAttributes(font, 0, nil, descriptor)
    }
    static func font(_ role: String, _ size: CGFloat, _ original: @autoclosure () -> Font) -> Font {
        if edition == "current" { return original() }
        guard let cut = cuts[role] else { fatalError("Missing type role \(role)") }
        return Font(make(cut, size))
    }
}
