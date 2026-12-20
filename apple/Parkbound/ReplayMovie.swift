import AVFoundation
import Metal

/// Offline capture only. The caller waits for the Metal command buffer before
/// appending. Presentation time follows the replay clock, never encoder speed.
@MainActor
final class ReplayMovie {
    private struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = message }
    }

    private let url: URL
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let width, height: Int
    private let fps: CMTimeScale
    private var frames: Int64 = 0
    private var time: CMTime { CMTime(value: frames, timescale: fps) }

    init(url: URL, width: Int, height: Int, fps: Int, bitRate: Int = 18_000_000) throws {
        guard url.isFileURL, width > 0, height > 0, width.isMultiple(of: 2),
              height.isMultiple(of: 2), (1...240).contains(fps) else {
            throw Failure("Expected a file URL, even video dimensions and a valid frame rate")
        }
        self.url = url
        self.width = width
        self.height = height
        self.fps = CMTimeScale(fps)
        // Publish the file only after the encoder has written the final index.
        let temporary = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).mp4")
        writer = try AVAssetWriter(outputURL: temporary, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitRate, AVVideoExpectedSourceFrameRateKey: fps,
                AVVideoMaxKeyFrameIntervalKey: fps * 2, AVVideoAllowFrameReorderingKey: false,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
            throw Failure("This Mac cannot encode the requested H.264 format")
        }
        input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
        ])
        guard writer.canAdd(input) else { throw Failure("Cannot add the replay video track") }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Failure("Cannot start replay capture") }
        writer.startSession(atSourceTime: .zero)
    }

    func append(_ texture: MTLTexture, composite: (@MainActor (CGContext) throws -> Void)? = nil) throws {
        guard texture.width == width, texture.height == height, texture.textureType == .type2D,
              texture.storageMode == .shared, texture.pixelFormat == .bgra8Unorm_srgb else {
            throw Failure("Replay capture expects a matching shared BGRA8 sRGB texture")
        }
        try autoreleasepool {
            guard writer.status == .writing, let pool = adaptor.pixelBufferPool else {
                throw writer.error ?? Failure("Replay writer not available at frame \(frames)")
            }
            var pixel: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixel) == kCVReturnSuccess,
                  let pixel else { throw Failure("Could not allocate frame \(frames)") }
            guard CVPixelBufferLockBaseAddress(pixel, []) == kCVReturnSuccess else {
                throw Failure("Could not lock frame \(frames)")
            }
            do {
                defer { CVPixelBufferUnlockBaseAddress(pixel, []) }
                guard let bytes = CVPixelBufferGetBaseAddress(pixel) else { throw Failure("No writable pixels") }
                let stride = CVPixelBufferGetBytesPerRow(pixel)
                texture.getBytes(bytes, bytesPerRow: stride,
                                 from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
                // Composite into the encoder's buffer while it is still locked.
                // Metal BGRA and little-endian premultiplied ARGB share a layout.
                if let composite {
                    let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                          let context = CGContext(data: bytes, width: width, height: height, bitsPerComponent: 8,
                                                  bytesPerRow: stride, space: space, bitmapInfo: flags) else {
                        throw Failure("Could not composite replay frame \(frames)")
                    }
                    try composite(context)
                    context.flush()
                }
            }
            CVBufferSetAttachment(pixel, kCVImageBufferColorPrimariesKey,
                                  kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
            CVBufferSetAttachment(pixel, kCVImageBufferTransferFunctionKey,
                                  kCVImageBufferTransferFunction_sRGB, .shouldPropagate)
            let deadline = ContinuousClock.now + .seconds(10)
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing, ContinuousClock.now < deadline else {
                    throw writer.error ?? Failure("Replay encoder stalled at frame \(frames)")
                }
                Thread.sleep(forTimeInterval: 0.002)
            }
            guard adaptor.append(pixel, withPresentationTime: time) else {
                throw writer.error ?? Failure("Could not encode frame \(frames)")
            }
            frames += 1
        }
    }

    func finish() throws {
        guard frames > 0, writer.status == .writing else {
            throw writer.error ?? Failure("No active replay frames to finish")
        }
        writer.endSession(atSourceTime: time)
        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        guard done.wait(timeout: .now() + 30) == .success, writer.status == .completed else {
            throw writer.error ?? Failure("Could not finalize the replay movie within 30 seconds")
        }
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: writer.outputURL)
        } else {
            try FileManager.default.moveItem(at: writer.outputURL, to: url)
        }
    }
}
