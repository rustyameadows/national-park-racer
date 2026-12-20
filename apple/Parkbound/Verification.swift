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
        let drive = try Drive(ground:assets.ground,defaults:nil)
        print("Metal: \(device.name). \(assets.maple.indices.count/3) Maple triangles. \(assets.explore?.triangleCount ?? assets.terrain.indices.count/3) world triangles. Loaded in \(Date().timeIntervalSince(start)) s.")
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let retina = CommandLine.arguments.contains("--retina")
        let width = retina ? 2048 : 1440, height = retina ? 1280 : 900
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.storageMode = .shared
        spec.usage = .renderTarget
        guard let texture = device.makeTexture(descriptor:spec)
        else { throw ParkContentError.invalid("Offscreen texture") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        var camera = Chase()
        let record = CommandLine.arguments.contains("--profile")
        let movie = try CommandLine.arguments.contains("--movie")
            ? ReplayMovie(url:output.appendingPathComponent("Skull Rock.mp4"),width:width,height:height,fps:60)
            : nil
        var times: [Double] = []
        var elapsed = 0.0
        func render(measure: Bool = false, film: Bool = false) throws {
            try autoreleasepool {
                guard let command = try renderer.render(pose:drive.pose,camera:camera,ground:assets.ground,descriptor:pass,explore:drive.explore)
                else { throw ParkContentError.invalid("Skipped offscreen frame") }
                command.waitUntilCompleted()
                if let error = command.error { throw error }
                elapsed = (command.gpuEndTime-command.gpuStartTime)*1000
                if measure { times.append(elapsed) }
                if film { try movie?.append(texture) }
            }
        }
        func capture(_ name: String, settle: Bool = true) throws {
            // The parked camera accumulates the same eight subpixel positions
            // as the live game. In motion, read the current replay frame once.
            if settle { for _ in 0..<8 { try render() } }
            var bytes = Data(count:width*height*4)
            bytes.withUnsafeMutableBytes { texture.getBytes($0.baseAddress!,bytesPerRow:width*4,
                                                            from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0) }
            // Detect blank, uninitialized and fully clipped output in the verified
            // views. Visual comparisons still use the saved PNGs and live replay.
            var lows = 0, midtones = 0, highlights = 0
            bytes.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
                for index in stride(from:0,to:pixels.count,by:4*37) {
                    let y = (Int(pixels[index])*2+Int(pixels[index+1])*7+Int(pixels[index+2])*3)/12
                    if y < 74 { lows += 1 }
                    if (86...166).contains(y) { midtones += 1 }
                    if y > 181 { highlights += 1 }
                }
            }
            guard min(lows,midtones,highlights)>width*height/37/1500 else {
                throw ParkContentError.invalid("Missing tonal range in " + name)
            }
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
            print("\(name) • tick \(drive.pose.ticks) • \(String(format:"%.2f",elapsed)) ms GPU")
        }
        try capture("Chase")
        camera.orbit = 2.55
        camera.distance = 2.03
        camera.elevation = 0.13
        try capture("Maple")
        camera.orbit = -2.57
        camera.distance = 1.42
        camera.elevation = 0.04
        try capture("Portrait")
        camera.orbit = -2.65
        camera.distance = 1.93
        camera.elevation = -0.045
        try capture("Camp Pack")
        if movie != nil {
            for frame in 0..<246 {
                let t = min(1,max(0,(Float(frame)-23)/199))
                let ease = t*t*t*(10+t*(-15+t*6))
                camera.orbit = -2.65+2.358*ease
                camera.distance = 1.93+1.12*ease
                camera.elevation = -0.045+0.219*ease
                try render(film:true)
            }
        }
        camera = Chase()
        for frame in 0..<220 {
            var input = PBInput()
            input.throttle = 1
            input.jump = (78..<132).contains(frame) ? 1 : 0
            let pose = drive.step(1/60,input)
            camera.update(1/60,pose:pose)
            if record || movie != nil || frame == 69 || frame == 166 || frame == 219 {
                try render(measure:record,film:true)
            }
            if frame == 69 { try capture("Trail",settle:false) }
            if frame == 166 {
                guard pose.airborne != 0 else { throw ParkContentError.invalid("Expected an airborne kart") }
                try capture("Jump",settle:false)
            }
        }
        try capture("Landing",settle:false)
        if record {
            times.sort()
            let p = [50,95,99].map { times[(times.count-1)*$0/100] }
            print(String(format:"\(width) × \(height), %d sequential offscreen frames • GPU p50 %.2f, p95 %.2f, p99 %.2f ms",times.count,p[0],p[1],p[2]))
        }
        let final = drive.pose
        guard final.airborne == 0, final.distance > 20,
              final.floorY - assets.ground.altitude(x:final.x,z:final.z) > 1 else {
            throw ParkContentError.invalid("Expected a supported slab landing")
        }
        print("PASS • \(final.distance) m from the start, floor \(final.floorY) m.")
        if movie != nil || CommandLine.arguments.contains("--road") {
            guard drive.reset() else { throw ParkContentError.invalid("Road replay reset") }
            camera = Chase()
            for frame in 0..<395 {
                var input = PBInput()
                input.throttle = 1
                input.steer = frame < 54 ? -1 : 0
                let pose = drive.step(1/60,input)
                camera.update(1/60,pose:pose)
                try render(film:true)
                if frame == 96 { try capture("Bend",settle:false) }
                if frame == 259 { try capture("Boulevard",settle:false) }
            }
            guard drive.pose.distance>40 else { throw ParkContentError.invalid("Road replay was obstructed") }
            print("PASS • Park Boulevard • \(drive.pose.distance) m")
        }
        try movie?.finish()
    }
}
