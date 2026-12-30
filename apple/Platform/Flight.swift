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
    private let fir = Sunset.plum
    private let gold = Sunset.marigold
    private let ivory = Sunset.birch
    private func font(_ size:CGFloat) -> Font { Sunset.sans(size) }
    var body: some View {
        ZStack {
            VStack(spacing:9) {
                HStack(alignment:.top) {
                    HStack(spacing:13) {
                        SunsetIcon("binoculars.fill",31)
                        VStack(alignment:.leading,spacing:1) {
                            SunsetLabel(text:"Free camera",size:12)
                            Text(state.exploringStop.title).font(Sunset.action(25))
                        }
                    }.padding(.horizontal,18).frame(height:69).background(fir.opacity(0.92),in:RoundedRectangle(cornerRadius:16))
                    Spacer()
                    HStack(spacing:17) {
                        SunsetCaption("\(info.height) m",icon:"arrow.up.to.line")
                        Text(String(format:"%.1f×",Double(info.zoom)/10))
                        SunsetIcon("location.north.fill",19,plain:true).rotationEffect(.degrees(-Double(info.bearing))).foregroundStyle(gold)
                        Text(String(format:"%03d°",info.bearing))
                    }.font(font(18)).monospacedDigit().padding(.horizontal,18).frame(height:47)
                        .background(fir.opacity(0.9),in:Capsule())
                }
                Spacer()
                if state.trip.hints && info.ready {
                    SunsetPrompt(key:state.ok,title:info.walking ? "Walk here":"Drive here")
                        .padding(.horizontal,16).frame(height:46).background(fir.opacity(0.94),in:Capsule())
                }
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
