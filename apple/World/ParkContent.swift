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
    // The atlas and the Fieldbook share one compact location line.
    // A district can be a garden, a coastline, a parkway or a park.
    var locationTitle: String {
        if park.hasPrefix(name+" ") { return park }
        let area=code=="COCR" ? "Hawaiʻi Island":park
        return name+"   /   "+area
    }
    var isArizona: Bool { Self.grandCanyon.contains { $0.code == code } }
    var isSierra: Bool { Self.highSierra.contains { $0.code == code } }
    var usesHighHorizon: Bool { isPassage || isSierra }
    var isPassage: Bool { Self.passage.contains { $0.code == code } }
    var isCalifornia: Bool { Self.california.contains { $0.code == code } }
    var isStaircase: Bool { Self.staircase.contains { $0.code == code } }
    var isCanyonCountry: Bool { Self.canyonCountry.contains { $0.code == code } }
    var isUtahPlateau: Bool { isStaircase || isCanyonCountry }
    var hasWalkingStarts: Bool { isArizona || isCalifornia || usesHighHorizon || isUtahPlateau }
    var usesSparseRelief: Bool { isArizona || isBend || isCalifornia || usesHighHorizon || isUtahPlateau }
    var courseCode: String {
        switch code {
        case "BONI": "SUCR"
        case "SMKY": "GRSM"
        case "AMPH": "BRCA"
        case "BALD": "REDW"
        default: code
        }
    }
    var isBend: Bool { Self.bigBend.contains { $0.code == code } }
    var isIsland: Bool { Self.islandTime.contains { $0.code == code } }
    /// All roads rendered from measured height sheets with a separate road mesh.
    var isRidge: Bool { usesSparseRelief || isIsland || Self.blueRidge.contains { $0.code == code } }
    var hasStage: Bool { !["VOGS","ABBT","SMKY","AKAK","HILO","BONI","BALD","MEND","AMPH","EBEY"].contains(code) }
    // Positive park indices are reserved for the static race/walk meshes.
    var material: Float {
        switch code { case "AMBO": -2; case "KELS": -3; case "ARTD": -4
        case "SHEN": -5; case "ABBT": -6; case "LINN": -7; case "SMKY": -8
        case "AKAK": -9; case "HILO": -10; case "HAVO": -11; case "COCR": -12
        case "BOQU","CHIS","ROSS","ELEN": -13
        case "WACA": -14
        case "BONI","WUPA": -15
        case "GRCA": -16
        case "BALD": -17
        case "MEND": -18
        case "PSUR": -19
        case "LEOC": -20
        case "AMPH": -21
        case "HOGB","LCYN","BURR": -22
        case "GOOS","VALL","MOKI","NABR": -23
        case "DIAB": -24
        case "DECP": -25
        case "EBEY": -26
        case "SEQU": -27
        case "KICA": -28
        case "TIOG": -29
        default: -1 }
    }
    var bounds: SIMD4<Double> {
        switch code {
        case "SHEN": [-8192,-6144,12288,16384]
        case "ABBT": [-2048,-6144,6144,10240]
        case "LINN": [-4096,-4096,10240,8192]
        case "SMKY": [-30720,-6144,40960,18432]
        case "AKAK": [-4096,-4096,10240,8192]
        case "HILO": [-2048,-2048,6144,4096]
        case "HAVO","COCR": [-12288,-12288,26624,24576]
        case "BOQU","CHIS","ROSS","ELEN": [-36864,-16384,73728,32768]
        case "WACA","BALD","LEOC","AMPH","DIAB","DECP","EBEY","SEQU","KICA","TIOG": [-8192,-8192,16384,16384]
        case "MEND": [-6144,-6144,12288,12288]
        case "HOGB","LCYN","BURR": [-28672,-16384,57344,32768]
        case "GOOS","VALL","MOKI","NABR": [-16384,-40960,32768,57344]
        case "PSUR": [-8192,-10240,16384,20480]
        case "BONI","WUPA": [-16384,-16384,32768,32768]
        case "GRCA": [-20480,-28672,40960,40960]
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
    static let islandTime: [DesertDistrict] = [
        .init(code:"AKAK",name:"ʻAkaka Falls",park:"Hāmākua Coast",utm:[275000,2197000,355],
              arrival:[-552.359,159.328],bearing:4.18879,cells:8,lines:8,stops:11,guides:3,samples:26161,landmarks:6),
        .init(code:"HILO",name:"Hilo Bay",park:"Waiākea Peninsula",utm:[283000,2182500,0],
              arrival:[172.286,-6.959],bearing:0.855211,cells:4,lines:7,stops:13,guides:4,samples:8309,landmarks:6),
        .init(code:"HAVO",name:"Hawaiʻi Volcanoes",park:"Hawaiʻi Volcanoes National Park",utm:[269000,2141000,640],
              arrival:[-4518.116,-7455.691],bearing:4.29351,cells:144,lines:23,stops:15,guides:5,samples:135661,landmarks:16),
        .init(code:"COCR",name:"Chain of Craters Road",park:"Hawaiʻi Volcanoes National Park",utm:[269000,2141000,640],
              arrival:[3821.802,3672.409],bearing:2.897247,cells:144,lines:23,stops:14,guides:4,samples:174190,landmarks:16)
    ]
    // Each entry has its own journal and guided drives on the same road network.
    static let bigBend: [DesertDistrict] = [
        .init(code:"BOQU",name:"Boquillas Canyon",park:"Big Bend National Park",utm:[668000,3236000,800],
              arrival:[29703.967,4679.889],bearing:1.430065,cells:0,lines:48,stops:15,guides:4,samples:353362,landmarks:9),
        .init(code:"CHIS",name:"Chisos Basin",park:"Big Bend National Park",utm:[668000,3236000,800],
              arrival:[633.247,-7118.658],bearing:-2.791549,cells:0,lines:48,stops:15,guides:4,samples:167743,landmarks:9),
        .init(code:"ROSS",name:"Ross Maxwell Scenic Drive",park:"Big Bend National Park",utm:[668000,3236000,800],
              arrival:[-10296.674,1860.168],bearing:2.996801,cells:0,lines:48,stops:15,guides:4,samples:133246,landmarks:9),
        .init(code:"ELEN",name:"Santa Elena Canyon",park:"Big Bend National Park",utm:[668000,3236000,800],
              arrival:[-27113.666,9653.165],bearing:-1.273234,cells:0,lines:48,stops:15,guides:4,samples:560569,landmarks:9)
    ]
    static let grandCanyon: [DesertDistrict] = [
        .init(code:"WACA",name:"Walnut Canyon",park:"Walnut Canyon National Monument",utm:[454000,3894000,2100],
              arrival:[-1048.91,-2075.458],bearing:2.932524,cells:0,lines:6,stops:15,guides:4,samples:30086,landmarks:5),
        .init(code:"BONI",name:"Sunset Crater Volcano",park:"Sunset Crater Volcano National Monument",utm:[458000,3926000,2100],
              arrival:[-9707.002,11530.39],bearing:1.640602,cells:0,lines:9,stops:15,guides:4,samples:169397,landmarks:8),
        .init(code:"WUPA",name:"Wupatki",park:"Wupatki National Monument",utm:[458000,3926000,2100],
              arrival:[9681.67,-3798.119],bearing:-0.698167,cells:0,lines:10,stops:15,guides:4,samples:180969,landmarks:8),
        .init(code:"GRCA",name:"Grand Canyon South Rim",park:"Grand Canyon National Park",utm:[413000,3987000,2100],
              arrival:[-8263.912,1410.889],bearing:2.017249,cells:0,lines:17,stops:15,guides:4,samples:133544,landmarks:5)
    ]
    static let california: [DesertDistrict] = [
        .init(code:"BALD",name:"Bald Hills and the Grove",park:"Redwood National and State Parks",utm:[415000,4572000,0],
              arrival:[-310.607,-974.651],bearing:0.549869,cells:0,lines:10,stops:15,guides:4,samples:43517,landmarks:5),
        .init(code:"MEND",name:"Heeser Drive",park:"Mendocino Headlands State Park",utm:[431000,4351000,0],
              arrival:[-288.476,-668.711],bearing:-1.81723,cells:0,lines:16,stops:15,guides:4,samples:23167,landmarks:6),
        .init(code:"PSUR",name:"Highway 1",park:"Point Sur State Historic Park",utm:[599000,4023000,0],
              arrival:[-388.66,-3850.131],bearing:-2.804352,cells:0,lines:10,stops:18,guides:4,samples:66302,landmarks:6),
        .init(code:"LEOC",name:"Mulholland to North Beach",park:"Leo Carrillo State Park",utm:[322000,3771000,0],
              arrival:[-400.97,1971.226],bearing:-1.295738,cells:0,lines:22,stops:18,guides:4,samples:46777,landmarks:7)
    ]
    static let staircase: [DesertDistrict] = [
        .init(code:"AMPH",name:"Bryce Amphitheater",park:"Bryce Canyon National Park",utm:[397100,4164500,2300],
              arrival:[-144.952,-169.694],bearing:1.698243,cells:0,lines:28,stops:17,guides:4,samples:28792,landmarks:6),
        .init(code:"HOGB",name:"The Hogback",park:"Grand Staircase–Escalante National Monument",utm:[480000,4192000,1850],
              arrival:[-16496.778,4887.296],bearing:-0.542909,cells:0,lines:30,stops:17,guides:4,samples:269831,landmarks:19),
        .init(code:"LCYN",name:"Long Canyon",park:"Grand Staircase–Escalante National Monument",utm:[480000,4192000,1850],
              arrival:[-6842.766,1648.255],bearing:0.887073,cells:0,lines:30,stops:17,guides:4,samples:109014,landmarks:19),
        .init(code:"BURR",name:"Burr Trail Switchbacks",park:"Capitol Reef National Park",utm:[480000,4192000,1850],
              arrival:[17764.624,3140.038],bearing:0.02556,cells:0,lines:30,stops:17,guides:4,samples:248626,landmarks:19)
    ]
    static let canyonCountry: [DesertDistrict] = [
        .init(code:"GOOS",name:"San Juan Rim",park:"Goosenecks State Park",utm:[594000,4126000,1500],
              arrival:[1260.548,11238.188],bearing:1.168047,cells:0,lines:32,stops:17,guides:4,samples:68811,landmarks:16),
        .init(code:"VALL",name:"Valley of the Gods",park:"Bears Ears National Monument",utm:[594000,4126000,1500],
              arrival:[7818.783,-4504.585],bearing:-0.888105,cells:0,lines:32,stops:17,guides:4,samples:71497,landmarks:16),
        .init(code:"MOKI",name:"Moki Dugway",park:"Cedar Mesa · UT 261",utm:[594000,4126000,1500],
              arrival:[199.49,234.067],bearing:0.370734,cells:0,lines:32,stops:17,guides:4,samples:70520,landmarks:16),
        .init(code:"NABR",name:"Bridge View Drive",park:"Natural Bridges National Monument",utm:[594000,4126000,1500],
              arrival:[-6929.896,-34253.772],bearing:2.316267,cells:0,lines:32,stops:17,guides:4,samples:69074,landmarks:16)
    ]
    // The fourth stop is the original Hall of Mosses circuit and Hoh Explore.
    static let passage: [DesertDistrict] = [
        .init(code:"DIAB",name:"Diablo Lake",park:"Ross Lake National Recreation Area",utm:[639000,5396500,640],
              arrival:[-1398.751,-479.604],bearing:2.475512,cells:0,lines:23,stops:17,guides:4,samples:50540,landmarks:12),
        .init(code:"DECP",name:"Deception Pass",park:"Deception Pass State Park",utm:[527000,5361000,0],
              arrival:[-1021.039,-1092.472],bearing:2.805986,cells:0,lines:23,stops:17,guides:4,samples:40959,landmarks:12),
        .init(code:"EBEY",name:"Ebey’s Landing",park:"Ebey’s Landing National Historical Reserve",utm:[523000,5339500,0],
              arrival:[321.117,842.866],bearing:-3.139593,cells:0,lines:13,stops:17,guides:4,samples:45574,landmarks:12)
    ]
    // Cook’s Meadow is the original circuit between the two pass approaches.
    static let highSierra: [DesertDistrict] = [
        .init(code:"SEQU",name:"Sequoia",park:"Sequoia National Park",utm:[342200,4047650,2050],
              arrival:[977.479,-2573.984],bearing:-2.783498,cells:0,lines:25,stops:17,guides:4,samples:77022,landmarks:12),
        .init(code:"KICA",name:"Kings Canyon",park:"Kings Canyon National Park",utm:[353750,4072900,1730],
              arrival:[4690.966,-288.061],bearing:-2.048424,cells:0,lines:20,stops:17,guides:4,samples:79509,landmarks:12),
        .init(code:"TIOG",name:"Tioga Pass",park:"Yosemite National Park",utm:[295700,4195700,3000],
              arrival:[-6774.621,325.028],bearing:1.826196,cells:0,lines:23,stops:17,guides:4,samples:88731,landmarks:16)
    ]
    static let trips = [blueRidge, islandTime, bigBend, grandCanyon, california, staircase, canyonCountry, passage, highSierra]
    // All verification paths should drive the same four local events.
    struct ReviewTrip {
        let id:String
        let visits:[DesertDistrict]
        // An original local circuit can be a full stop without using the
        // regional terrain format. Include it in every race and split run.
        var races:[String] {
            var list=visits.map(\.courseCode)
            if id=="pacific-passage" { list.append("OLYM") }
            if id=="high-sierra" { list.insert("YOSE",at:2) }
            return list
        }
        init(_ id:String,_ visits:[DesertDistrict]) { self.id=id; self.visits=visits }
    }
    static func reviewTrip(_ arguments:[String]) -> ReviewTrip? {
        for arg in arguments {
            switch arg {
            case "--high-sierra": return ReviewTrip("high-sierra",highSierra)
            case "--pacific-passage": return ReviewTrip("pacific-passage",passage)
            case "--canyon-country": return ReviewTrip("canyon-country",canyonCountry)
            case "--grand-staircase": return ReviewTrip("grand-staircase",staircase)
            case "--california": return ReviewTrip("california-dreamin",california)
            case "--grand-canyon": return ReviewTrip("grand-canyon-country",grandCanyon)
            case "--big-bend": return ReviewTrip("far-west-texas",bigBend)
            case "--island-time": return ReviewTrip("island-time",islandTime)
            case "--blue-ridge": return ReviewTrip("blue-ridge-run",blueRidge)
            default: continue
            }
        }
        return nil
    }
    static let districts = all + trips.flatMap { $0 }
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
        try decode(block,spanning:0..<block.size)
    }

    /// Decompress and authenticate just the pages that carry this mesh or
    /// run of instances. Restore delta predictors from the start of each
    /// page, even when a slice begins partway through a byte plane.
    func load(_ block: ParkBlock, bytes: Range<Int>) throws -> Data {
        guard !bytes.isEmpty, bytes.lowerBound >= 0, bytes.upperBound <= block.size,
              let first=block.chunks.last(where:{ $0.offset<=bytes.lowerBound }) else {
            throw ParkContentError.invalid("Regional mesh bounds")
        }
        let end=block.chunks.first(where:{ $0.offset>=bytes.upperBound })?.offset ?? block.size
        let full=try decode(block,spanning:first.offset..<end)
        return full[(bytes.lowerBound-first.offset)..<(bytes.upperBound-first.offset)]
    }

    private func decode(_ block:ParkBlock, spanning range:Range<Int>) throws -> Data {
        var result = Data(count: range.count)
        for (index, chunk) in block.chunks.enumerated() where range.contains(chunk.offset) {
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
                        var p = chunk.offset-range.lowerBound + channel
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

/// Crescent Meadow Road, in metres on the Sequoia district grid. The
/// opening, upper chord and grade match high_sierra/redwood.py. Only the
/// race route converts lane width and camera height to scaled race units.
enum TunnelLog {
    static let station = 6766.76
    static let center = SIMD2<Double>(159.5395,968.1491)
    static let direction = SIMD2<Double>(0.97083,-0.23974)
    static let right = SIMD2<Double>(0.23974,0.97083)
    static let half = 2.5908
    static func local(_ point: SIMD2<Double>) -> SIMD2<Double> {
        let d=point-center
        return [d.x*direction.x+d.y*direction.y,d.x*right.x+d.y*right.y]
    }
    static func roof(_ p: SIMD2<Double>) -> Double {
        let corner=max(0,(abs(p.y)-half+0.42)/0.42)
        return 2.4384-0.395*(1-sqrt(max(0,1-corner*corner)))
    }
    static func ease(_ x: Double, _ a:Double, _ b:Double) -> Double {
        let u=min(1,max(0,(x-a)/(b-a)))
        return u*u*(3-2*u)
    }
    static func permittedLift(_ point:SIMD2<Double>) -> Double {
        let p=local(point)
        // Keep the entire rider below the cut, including the swept length
        // of a kart. Return full jump travel beyond the approaches.
        guard abs(p.x)<13,abs(p.y)<6 else { return .infinity }
        let low=roof([p.x,abs(p.y)+0.47])-1.46
        let release=max(ease(abs(p.x),2.65,12.6),ease(abs(p.y),3.1,6))
        return low+release*8.5
    }
    // Fit the chase boom to the centre of the opening in either direction.
    // For the final 2.7 m on each side use the same surveyed grade as the
    // mesh. The transition depends on position and remains stable in replay.
    static func chase(_ eye: SIMD3<Double>, focus: SIMD3<Double>) -> SIMD3<Double> {
        let point=local([eye.x,eye.z])
        let rider=local([focus.x,focus.z])
        guard abs(rider.x)<16,abs(rider.y)<4.1,abs(point.x)<12 else { return eye }
        let weight=(1-ease(abs(point.x),2.74,11.2))*(1-ease(abs(rider.y),2.5,4.1))
        let across=min(1.97,max(-1.97,point.y))
        let q=right*((across-point.y)*weight)
        let level = -55.034 + 0.077*point.x + 0.004*point.x*point.x
        let height=min(eye.y,level+1.819)
        return [eye.x+q.x,eye.y+(height-eye.y)*weight,eye.z+q.y]
    }
}
