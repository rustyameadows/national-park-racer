import AVFoundation
import Foundation
import CoreGraphics
import ImageIO

/// Compare the encoded picture with the exact Metal frame in the same color space.
@main struct Review {
    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = message }
    }

    static func compare(_ a: CGImage, _ b: CGImage, name: String) throws {
        let w = 3840, h = 2160
        func render(_ image: CGImage) throws -> CGContext {
            let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
            guard image.width == w, image.height == h,
                  let srgb = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                                      space:srgb,bitmapInfo:flags) else { throw Failure("Expected 3840 × 2160 • " + name) }
            ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
            return ctx
        }
        let raw = try render(a), decoded = try render(b)
        guard let p = raw.data?.assumingMemoryBound(to:UInt8.self),
              let q = decoded.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure("Missing pixels") }
        defer { withExtendedLifetime((raw,decoded)) {} }
        func y(_ buf:UnsafePointer<UInt8>,_ k:Int) -> Double {
            0.0722 * Double(buf[k]) + 0.7152 * Double(buf[k+1]) + 0.2126 * Double(buf[k+2])
        }
        var delta = 0.0, square = 0.0, rawEdges = 0.0, encodedEdges = 0.0
        for k in stride(from:0,to:w*h*4,by:4) {
            let x = y(p,k), z = y(q,k)
            delta += z-x
            square += (x-z)*(x-z)
            if k % (4*w) >= 8 {
                rawEdges += abs(x-y(p,k-8))
                encodedEdges += abs(z-y(q,k-8))
            }
        }
        let count = Double(w*h)
        let bias = delta/count
        let psnr = 10 * log10((255*255*count)/max(1,square))
        let detail = encodedEdges/max(1,rawEdges)
        print(String(format:"%@ • sRGB luma bias %+.2f of 255 • PSNR %.2f dB • contrast ratio %.3f",name,bias,psnr,detail))
        guard abs(bias) < 2, psnr >= 35, (0.70...1.30).contains(detail) else {
            throw Failure("Check the source frame, color tags and compression for " + name)
        }
    }

    static func main() async throws {
        guard CommandLine.arguments.count == 2 else { throw Failure("Pass the sample film directory") }
        let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let asset = AVURLAsset(url:dir.appendingPathComponent("Cedar-Mesa-Sample.mp4"))
        guard let track = try await asset.loadTracks(withMediaType:.video).first,
              let desc = try await track.load(.formatDescriptions).first,
              CMFormatDescriptionGetMediaSubType(desc) == kCMVideoCodecType_HEVC,
              try await track.load(.naturalSize) == CGSize(width:3840,height:2160),
              try await track.load(.nominalFrameRate) == 60,
              abs(try await asset.load(.duration).seconds - 11) < 0.001 else { throw Failure("Expected an 11-second 4K60 HEVC sample") }
        let mbps = try await track.load(.estimatedDataRate)/1e6
        guard mbps > 90 else { throw Failure("Unexpected bitrate for the UHD reference film") }
        let generator = AVAssetImageGenerator(asset:asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        for (second,name) in [(1,"Moki-Aerial"),(5,"00-Chase"),(9,"03-Chase")] {
            let frame = try await generator.image(at:CMTime(value:CMTimeValue(second),timescale:1))
            let url = dir.appendingPathComponent(name+".png")
            guard let input = CGImageSourceCreateWithURL(url as CFURL,nil),
                  let original = CGImageSourceCreateImageAtIndex(input,0,nil) else { throw Failure("Missing " + name) }
            try compare(original,frame.image,name:name)
        }
        let reader = try AVAssetReader(asset:asset)
        let output = AVAssetReaderTrackOutput(track:track,outputSettings:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw Failure("Cannot decode sample movie") }
        var n=0
        while let sample = output.copyNextSampleBuffer() {
            let pts = CMSampleBufferGetPresentationTimeStamp(sample)
            guard let pixels = CMSampleBufferGetImageBuffer(sample),
                  CVPixelBufferGetWidth(pixels) == 3840, CVPixelBufferGetHeight(pixels) == 2160,
                  abs(pts.seconds - Double(n)/60) < 0.0001 else { throw Failure("Missing or mistimed frame \(n)") }
            n += 1
        }
        guard n == 660, reader.status == .completed else { throw Failure("Incomplete film at frame \(n)") }
        print(String(format:"PASS • 660 native 4K frames at 60 Hz • %.1f Mbps HEVC",mbps))
    }
}
