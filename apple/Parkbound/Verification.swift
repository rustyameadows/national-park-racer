import AppKit
import MetalKit
import ImageIO
import UniformTypeIdentifiers

@MainActor
enum Verification {
    static func run(output: URL) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw ParkContentError.invalid("No Metal device") }
        let start = Date()
        let assets = try DriveAssets.load()
        let renderer = try Renderer(device:device,assets:assets)
        let drive = try Drive(ground:assets.ground)
        print("Metal: \(device.name). \(assets.maple.indices.count/3) Maple triangles. \(assets.terrain.indices.count/3) world triangles. Loaded in \(Date().timeIntervalSince(start)) s.")
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let width = 1440, height = 900
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.storageMode = .shared
        spec.usage = .renderTarget
        let depth = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:width,height:height,mipmapped:false)
        depth.storageMode = .private
        depth.usage = .renderTarget
        guard let texture = device.makeTexture(descriptor:spec), let depthTarget = device.makeTexture(descriptor:depth)
        else { throw ParkContentError.invalid("Offscreen texture") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.depthAttachment.texture = depthTarget
        var camera = Chase()
        func capture(_ name: String) throws {
            guard let command = try renderer.render(pose:drive.pose,camera:camera,ground:assets.ground,descriptor:pass) else {
                throw ParkContentError.invalid("Skipped offscreen frame")
            }
            command.waitUntilCompleted()
            if let error = command.error { throw error }
            var bytes = Data(count:width*height*4)
            bytes.withUnsafeMutableBytes { texture.getBytes($0.baseAddress!,bytesPerRow:width*4,
                                                            from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0) }
            let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            guard let space = CGColorSpace(name:CGColorSpace.sRGB),let source = CGDataProvider(data:bytes as CFData),
                  let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                                      space:space,bitmapInfo:CGBitmapInfo(rawValue:flags),provider:source,decode:nil,
                                      shouldInterpolate:false,intent:.defaultIntent),
                  let sink = CGImageDestinationCreateWithURL(output.appendingPathComponent(name+".png") as CFURL,
                                                              UTType.png.identifier as CFString,1,nil)
            else { throw ParkContentError.invalid("Frame capture") }
            CGImageDestinationAddImage(sink,image,nil)
            guard CGImageDestinationFinalize(sink) else { throw ParkContentError.invalid("Writing capture") }
            print("\(name) • tick \(drive.pose.ticks) • \(String(format:"%.2f",(command.gpuEndTime-command.gpuStartTime)*1000)) ms GPU")
        }
        try capture("Chase")
        var times: [Double] = []
        let record = CommandLine.arguments.contains("--profile")
        func recordFrame() throws {
            guard let command = try renderer.render(pose:drive.pose,camera:camera,ground:assets.ground,descriptor:pass)
            else { throw ParkContentError.invalid("Skipped a profile frame") }
            command.waitUntilCompleted()
            if let error = command.error { throw error }
            times.append((command.gpuEndTime-command.gpuStartTime)*1000)
        }
        camera.orbit = 2.55
        camera.distance = 2.03
        camera.elevation = 0.13
        try capture("Maple")
        camera = Chase()
        for frame in 0..<220 {
            var input = PBInput()
            input.throttle = 1
            input.jump = (78..<132).contains(frame) ? 1 : 0
            let pose = drive.step(1/60,input)
            camera.update(1/60,pose:pose)
            if record { try recordFrame() }
            if frame == 166 {
                guard pose.airborne != 0 else { throw ParkContentError.invalid("Expected an airborne kart") }
                try capture("Jump")
            }
        }
        try capture("Landing")
        if record {
            times.sort()
            let p = [50,95,99].map { times[(times.count-1)*$0/100] }
            print(String(format:"1440 × 900, %d sequential offscreen frames • GPU p50 %.2f, p95 %.2f, p99 %.2f ms",times.count,p[0],p[1],p[2]))
        }
        let final = drive.pose
        guard final.airborne == 0, final.distance > 20,
              final.floorY - assets.ground.altitude(x:final.x,z:final.z) > 1 else {
            throw ParkContentError.invalid("Expected a supported slab landing")
        }
        print("PASS • \(final.distance) m from the start, floor \(final.floorY) m.")
    }
}
