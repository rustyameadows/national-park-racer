import SwiftUI
import Metal
import simd
import ImageIO
import UniformTypeIdentifiers

struct FlightReadout: Equatable {
    let height: Int
    let range: Int?
    let ready: Bool
    let zoom: Int
    let bearing: Int
    let walking: Bool
    init(_ rig:Overlook) {
        height = Int(rig.altitude.rounded())
        range = rig.target.map { Int(simd_distance(rig.parked,$0).rounded()) }
        ready = rig.landing != nil
        zoom = Int((rig.zoom*10).rounded())
        bearing = (Int((rig.yaw*180 / .pi).rounded())%360+360)%360
        walking = rig.walking
    }
}

struct FlightHUD: View {
    let state: Dashboard
    let info: FlightReadout
    private let fir = Color(red:0.024,green:0.147,blue:0.14)
    private let gold = Color(red:1,green:0.77,blue:0.191)
    private let ivory = Color(red:1,green:0.975,blue:0.873)
    private func font(_ size:CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
    private func key(_ label:String, _ title:String) -> some View {
        HStack(spacing:7) {
            Text(label).foregroundStyle(fir).padding(.horizontal,8).frame(minHeight:25)
                .background(ivory,in:RoundedRectangle(cornerRadius:6))
            Text(title)
        }.font(font(16))
    }
    var body: some View {
        ZStack {
            VStack(spacing:9) {
                HStack(alignment:.top) {
                    HStack(spacing:13) {
                        Image(systemName:"binoculars.fill").font(.system(size:24)).foregroundStyle(gold)
                        VStack(alignment:.leading,spacing:1) {
                            Text("FREE CAMERA").tracking(1.5).font(font(12)).foregroundStyle(gold)
                            Text(state.exploringStop.title).font(.custom("Lato-HeavyItalic",fixedSize:25))
                        }
                    }.padding(.horizontal,18).frame(height:69).background(fir.opacity(0.92),in:RoundedRectangle(cornerRadius:16))
                    Spacer()
                    HStack(spacing:17) {
                        Label("\(info.height) m",systemImage:"arrow.up.to.line")
                        Text(String(format:"%.1f×",Double(info.zoom)/10))
                        Image(systemName:"location.north.fill").rotationEffect(.degrees(-Double(info.bearing))).foregroundStyle(gold)
                        Text(String(format:"%03d°",info.bearing))
                    }.font(font(18)).monospacedDigit().padding(.horizontal,18).frame(height:47)
                        .background(fir.opacity(0.9),in:Capsule())
                }
                Spacer()
                if state.trip.hints {
                    HStack(spacing:20) {
                        key(state.compactPad ? "D-pad" : state.pad ? "Left stick":"WASD","Fly")
                        if state.compactPad { key("X + D-pad","Look") }
                        key(state.pad ? state.buttonLabel(.rb)+" / "+state.buttonLabel(.lb):"E / Q","Rise / descend")
                        key(state.compactPad ? "L + R" : state.pad ? state.padKind.triggers:"Shift","Faster")
                        key(state.compactPad ? "Select + X / Y" : state.pad ? "↑ ↓":"±","Zoom")
                        key(state.pad ? state.buttonLabel(.west):"O","Postcard")
                    }.padding(.horizontal,18).frame(height:44).background(fir.opacity(0.85),in:Capsule())
                }
                HStack(spacing:24) {
                    key(state.pad ? state.buttonLabel(.north):"Space","Pin").opacity(info.range == nil ? 0.5:1)
                    key(state.ok,info.walking ? "Walk here":"Drive here").foregroundStyle(gold).opacity(info.ready ? 1:0.52)
                    key(state.pad ? state.back:"Tab","Return")
                }.padding(.horizontal,20).frame(height:48).background(fir.opacity(0.96),in:Capsule())
            }.padding(26)
            ZStack {
                Circle().stroke(.black.opacity(0.48),lineWidth:5)
                Circle().stroke(ivory,lineWidth:2)
                if info.ready { Circle().fill(gold).frame(width:10,height:10).shadow(radius:2) }
            }.frame(width:30,height:30)
            Text(info.range.map { "\($0) m"+(info.ready ? "":"   ·   No landing") } ?? "Aim at the ground")
                .font(font(15)).monospacedDigit().padding(.horizontal,12).frame(height:29)
                .background(fir.opacity(0.87),in:Capsule()).offset(y:44)
        }.foregroundStyle(ivory)
    }
}

enum Postcard {
    static func texture(_ frame:MTLTexture) -> MTLTexture? {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:frame.pixelFormat,width:frame.width,
                                                           height:frame.height,mipmapped:false)
        spec.storageMode = .shared
        spec.usage = .shaderRead
        return frame.device.makeTexture(descriptor:spec)
    }

    static func image(_ frame:MTLTexture) throws -> CGImage {
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let space = CGColorSpace(name:CGColorSpace.sRGB),
              let context = CGContext(data:nil,width:frame.width,height:frame.height,bitsPerComponent:8,
                                      bytesPerRow:frame.width*4,space:space,bitmapInfo:flags),
              let data = context.data else { throw ParkContentError.invalid("Postcard pixels") }
        frame.getBytes(data,bytesPerRow:context.bytesPerRow,from:MTLRegionMake2D(0,0,frame.width,frame.height),mipmapLevel:0)
        guard let result = context.makeImage() else { throw ParkContentError.invalid("Postcard image") }
        return result
    }

    static var folder: URL {
        FileManager.default.urls(for:.picturesDirectory,in:.userDomainMask)[0].appendingPathComponent("PARKBOUND/Postcards")
    }
    static func save(_ image:CGImage, code:String, to folder:URL) throws -> URL {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let time = Date.now.ISO8601Format().replacingOccurrences(of:":",with:"-")
        let bytes = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(bytes,UTType.png.identifier as CFString,1,nil)
        else { throw ParkContentError.invalid("Postcard PNG") }
        CGImageDestinationAddImage(writer,image,nil)
        guard CGImageDestinationFinalize(writer) else { throw ParkContentError.invalid("Postcard export") }
        let url = folder.appendingPathComponent("\(code)-\(time)-\(UUID().uuidString.prefix(5)).png")
        try (bytes as Data).write(to:url,options:.withoutOverwriting)
        return url
    }
}
