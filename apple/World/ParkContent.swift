import CryptoKit
import Foundation
import zlib

/// Districts with no resident walking mesh. Keep the coordinate frame and the
/// independently pinned coverage together. A stage uses the same frame as its
/// Explore survey, with its own road grades, widths and placed objects.
struct DesertDistrict: Sendable {
    let code, name, park: String
    let utm: SIMD3<Double>
    let arrival: SIMD2<Double>
    let bearing: Double
    let cells, lines, stops, guides, samples, landmarks: Int
    var isRidge: Bool { Self.blueRidge.contains { $0.code == code } }
    var hasStage: Bool { !["VOGS","ABBT","SMKY"].contains(code) }
    // Positive park indices are reserved for the static race/walk meshes.
    var material: Float {
        switch code { case "AMBO": -2; case "KELS": -3; case "ARTD": -4
        case "SHEN": -5; case "ABBT": -6; case "LINN": -7; case "SMKY": -8; default: -1 }
    }
    var bounds: SIMD4<Double> {
        switch code {
        case "SHEN": [-8192,-6144,12288,16384]
        case "ABBT": [-2048,-6144,6144,10240]
        case "LINN": [-4096,-4096,10240,8192]
        case "SMKY": [-30720,-6144,40960,18432]
        default: hasStage ? [-81920,-73728,163840,147456] : [-90112,-65536,163840,147456]
        }
    }

    static let cedar = DesertDistrict(code:"VOGS",name:"Cedar Mesa",park:"Southern Utah",
        utm:[594000,4126000,1500],arrival:[208.5,377.1],bearing:0.705,
        cells:168,lines:11,stops:10,guides:10,samples:192_375,landmarks:5)
    static let amboy = DesertDistrict(code:"AMBO",name:"Amboy Crater",park:"Route 66",
        utm:[611000,3823000,200],arrival:[-16,-358],bearing:-2.94,
        cells:104,lines:13,stops:12,guides:4,samples:6_613,landmarks:4)
    static let kelso = DesertDistrict(code:"KELS",name:"Kelso Dunes",park:"Mojave National Preserve",
        utm:[617000,3864000,700],arrival:[102.5,917.5],bearing:0.887,
        cells:158,lines:5,stops:11,guides:3,samples:13_948,landmarks:3)
    static let artists = DesertDistrict(code:"ARTD",name:"Artists Drive",park:"Death Valley",
        utm:[516000,4024000,0],arrival:[1698,-285],bearing:1.142,
        cells:79,lines:9,stops:10,guides:8,samples:60_804,landmarks:3)
    static let all = [cedar,amboy,kelso,artists]
    static let blueRidge: [DesertDistrict] = [
        .init(code:"SHEN",name:"Skyline Drive",park:"Shenandoah",utm:[733000,4280000,800],
              arrival:[243.249,-2410.064],bearing:2.475174,cells:24,lines:7,stops:9,guides:3,samples:45284,landmarks:4),
        .init(code:"ABBT",name:"Peaks of Otter",park:"Blue Ridge Parkway",utm:[623400,4145300,760],
              arrival:[-156.408,-19.051],bearing:0.75325,cells:9,lines:6,stops:8,guides:2,samples:12619,landmarks:3),
        .init(code:"LINN",name:"Linn Cove",park:"Blue Ridge Parkway",utm:[427000,3995000,1250],
              arrival:[1139.879,24.603],bearing:-2.962408,cells:8,lines:8,stops:7,guides:2,samples:17200,landmarks:4),
        .init(code:"SMKY",name:"Great Smoky Mountains",park:"Tennessee",utm:[269920,3952080,459],
              arrival:[490.054,41.956],bearing:0.798035,cells:28,lines:16,stops:14,guides:5,samples:63646,landmarks:9)
    ]
    static let districts = all + blueRidge
    static func find(_ code: String) -> DesertDistrict? { districts.first { $0.code == code } }
}

/// A block in web/gpu/build/blocks.py. Metadata is checked before allocating
/// the destination. Chunk paths are derived from the compressed data digest.
struct ParkBlock: Decodable, Sendable {
    fileprivate struct Chunk: Decodable, Sendable {
        let path: String
        let offset, rows, width, packedSize: Int
        let digest: String

        init(from decoder: any Decoder) throws {
            var fields = try decoder.unkeyedContainer()
            let source = try fields.decode(String.self)
            path = source.hasPrefix("/") ? String(source.dropFirst()) : source
            offset = try fields.decode(Int.self)
            rows = try fields.decode(Int.self)
            width = try fields.decode(Int.self)
            packedSize = try fields.decode(Int.self)
            digest = try fields.decode(String.self)
            guard fields.isAtEnd, digest.utf8.count == 64,
                  digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  path == "pages/\(digest.prefix(24)).bin",
                  (1...4_194_304).contains(packedSize),
                  width > 0, rows > 0, rows <= 3_460_000 / width
            else { throw ParkContentError.invalid("Malformed GPU page record") }
        }
    }

    let size: Int
    fileprivate let chunks: [Chunk]
    fileprivate let steps: [UInt32]?

    private enum CodingKeys: String, CodingKey { case size, chunks, steps }

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        size = try fields.decode(Int.self, forKey: .size)
        chunks = try fields.decode([Chunk].self, forKey: .chunks)
        steps = try fields.decodeIfPresent([UInt32].self, forKey: .steps)
        // This is a per-buffer limit, not a park residency budget.
        guard (0...268_435_456).contains(size), chunks.count <= 4096,
              steps == nil || steps?.count == chunks.count
        else { throw ParkContentError.invalid("Invalid GPU block size or step count") }

        var cursor = 0
        for (index, chunk) in chunks.enumerated() {
            let mask = steps?[index] ?? 0
            guard chunk.offset == cursor,
                  mask == 0 || (chunk.width <= 32 && mask >> chunk.width == 0)
            else { throw ParkContentError.invalid("Bad offset or byte-plane mask in \(chunk.path)") }
            cursor += chunk.rows * chunk.width
        }
        guard cursor == size else { throw ParkContentError.invalid("Incomplete GPU block") }
    }
}

enum ParkContentError: LocalizedError, Sendable {
    case invalid(String)
    case unreadable(String)
    case corrupt(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let reason): return reason
        case .unreadable(let name): return "Could not read \(name) from the selected GPU folder."
        case .corrupt(let name): return "The size, digest or gzip stream is invalid for \(name)."
        }
    }
}

/// Synchronous offline loader. Construct the immutable world off the render
/// thread. No file access or decompression is required for contact queries.
struct ParkContent: Sendable {
    let root: URL

    func manifest(_ name: String) throws -> Data {
        let file = name.hasSuffix(".json") ? name : name + ".json"
        guard !name.isEmpty, !file.contains("/"), !file.contains("\\"),
              !file.utf8.contains(0) else { throw ParkContentError.invalid("Invalid catalogue name") }
        return try read(file, limit: 32 * 1_048_576)
    }

    /// For the few mixed-type manifests read via JSONSerialization.
    func load(_ json: Any) throws -> Data {
        guard JSONSerialization.isValidJSONObject(json) else {
            throw ParkContentError.invalid("Expected a GPU block object")
        }
        let block = try JSONDecoder().decode(ParkBlock.self, from: JSONSerialization.data(withJSONObject: json))
        return try load(block)
    }

    func load(_ block: ParkBlock) throws -> Data {
        var result = Data(count: block.size)
        for (index, chunk) in block.chunks.enumerated() {
            try Task.checkCancellation()
            let packed = try read(chunk.path, limit: chunk.packedSize)
            guard packed.count == chunk.packedSize,
                  SHA256.hash(data: packed).map({ String(format: "%02x", $0) }).joined() == chunk.digest
            else { throw ParkContentError.corrupt(chunk.path) }
            let planes = try inflatePage(packed, chunk: chunk)
            let mask = block.steps?[index] ?? 0
            result.withUnsafeMutableBytes { destination in
                planes.withUnsafeBytes { source in
                    let src = source.bindMemory(to: UInt8.self)
                    let out = destination.bindMemory(to: UInt8.self)
                    for channel in 0..<chunk.width {
                        let delta = (mask >> channel) & 1 != 0
                        var value: UInt8 = 0
                        var p = chunk.offset + channel
                        for i in (channel * chunk.rows)..<((channel + 1) * chunk.rows) {
                            value = delta ? value &+ src[i] : src[i]
                            out[p] = value
                            p += chunk.width
                        }
                    }
                }
            }
        }
        return result
    }

    /// Read one byte beyond the limit to detect oversized files without
    /// mapping an arbitrarily large local file or trusting its metadata.
    private func read(_ name: String, limit: Int) throws -> Data {
        let url = root.appendingPathComponent(name)
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            throw ParkContentError.unreadable(name)
        }
        defer { try? handle.close() }
        var bytes = Data()
        while bytes.count <= limit {
            guard let part = try handle.read(upToCount: limit + 1 - bytes.count), !part.isEmpty else { break }
            bytes.append(part)
        }
        guard bytes.count <= limit else { throw ParkContentError.corrupt(name) }
        return bytes
    }

    private func inflatePage(_ input: Data, chunk: ParkBlock.Chunk) throws -> Data {
        var stream = z_stream()
        let status = inflateInit2_(&stream, MAX_WBITS + 16, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else { throw ParkContentError.invalid("Cannot initialize the gzip decoder") }
        defer { inflateEnd(&stream) }

        let count = chunk.rows * chunk.width
        var output = Data(count: count)
        // A single bounded destination is intentional. Reject truncated input,
        // excess output, trailing data, a second member or a bad gzip CRC.
        let result = output.withUnsafeMutableBytes { sink in
            input.withUnsafeBytes { bytes in
                stream.next_in = UnsafeMutablePointer(mutating: bytes.bindMemory(to: Bytef.self).baseAddress)
                stream.avail_in = uInt(bytes.count)
                stream.next_out = sink.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = uInt(sink.count)
                return inflate(&stream, Z_FINISH)
            }
        }
        guard result == Z_STREAM_END, stream.avail_in == 0, stream.total_out == count else {
            throw ParkContentError.corrupt(chunk.path)
        }
        return output
    }
}
