import AVFoundation
import Foundation

// Pass the H.264 frames through untouched. Give the writer the full PCM mix
// so AAC priming and the end trim are applied exactly once.
@main struct FinishTrailer {
    enum Failure: Error { case missingTrack, timing, arguments, writer, stalled }
    static func main() async throws {
        guard CommandLine.arguments.count == 4 else { throw Failure.arguments }
        let paths = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath:$0) }
        let output = paths[2]
        let temporary = output.deletingLastPathComponent().appendingPathComponent(UUID().uuidString+".mp4")
        let writer = try AVAssetWriter(outputURL:temporary,fileType:.mp4)
        writer.shouldOptimizeForNetworkUse = true
        let length = CMTime(value:2400,timescale:60)
        var sources = [(AVAssetReader,AVAssetReaderTrackOutput,AVAssetWriterInput)]()
        for (file,kind) in [(paths[0],AVMediaType.video),(paths[1],AVMediaType.audio)] {
            let asset = AVURLAsset(url:file)
            guard let track = try await asset.loadTracks(withMediaType:kind).first,
                  let format = try await track.load(.formatDescriptions).first else { throw Failure.missingTrack }
            let duration = try await asset.load(.duration)
            guard abs(duration.seconds-length.seconds) < 0.002 else { throw Failure.timing }
            let reader = try AVAssetReader(asset:asset)
            let original = AVAssetReaderTrackOutput(track:track,outputSettings:nil)
            original.alwaysCopiesSampleData = false
            let settings:[String:Any]? = kind == .audio ? [
                AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:48000,AVNumberOfChannelsKey:2,
                AVEncoderBitRateKey:256000
            ] : nil
            let lane = AVAssetWriterInput(mediaType:kind,outputSettings:settings,sourceFormatHint:format)
            guard reader.canAdd(original),writer.canAdd(lane) else { throw Failure.writer }
            reader.add(original)
            writer.add(lane)
            sources.append((reader,original,lane))
        }
        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime:.zero)
        for (reader,_,_) in sources {
            guard reader.startReading() else { throw reader.error ?? Failure.missingTrack }
        }
        var idle = 0
        while !sources.isEmpty {
            var advanced = false
            for i in sources.indices.reversed() {
                let (reader,track,lane) = sources[i]
                guard writer.status == .writing else { throw writer.error ?? Failure.writer }
                guard lane.isReadyForMoreMediaData else { continue }
                if let buffer = track.copyNextSampleBuffer() {
                    guard lane.append(buffer) else { throw writer.error ?? Failure.writer }
                } else {
                    guard reader.status == .completed else { throw reader.error ?? Failure.missingTrack }
                    lane.markAsFinished()
                    sources.remove(at:i)
                }
                advanced = true
            }
            if advanced { idle = 0 }
            else {
                idle += 1
                guard idle < 10000 else { throw Failure.stalled }
                try await Task.sleep(for:.milliseconds(1))
            }
        }
        writer.endSession(atSourceTime:length)
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure.writer }
        let result = AVURLAsset(url:temporary)
        guard let image = try await result.loadTracks(withMediaType:.video).first,
              let sound = try await result.loadTracks(withMediaType:.audio).first,
              try await image.load(.naturalSize) == CGSize(width:1920,height:1080),
              try await image.load(.nominalFrameRate) == 60,
              abs(try await image.load(.timeRange).duration.seconds-40)<0.002,
              abs(try await sound.load(.timeRange).duration.seconds-40)<0.002 else { throw Failure.timing }
        if FileManager.default.fileExists(atPath:output.path) {
            _ = try FileManager.default.replaceItemAt(output,withItemAt:temporary)
        } else { try FileManager.default.moveItem(at:temporary,to:output) }
        print("PASS • 40 s • 1920 × 1080 • 60 fps • H.264 and AAC")
    }
}
