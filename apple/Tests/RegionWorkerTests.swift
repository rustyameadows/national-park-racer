import CryptoKit
import Darwin
import Foundation

@main private enum RegionWorkerTests {
    struct Reference: Decodable {
        struct Row: Decodable {
            let x, z: Double
            let center, overview: [Double]
            let actors, colliders, blocks: Int
            let source: String
            let spans: [[Double]], courts, flares: Bool
            let hashes: [String:String]
        }
        let meshNames: [String]
        let rows: [Row]
    }

    static func check(_ pass: Bool, _ issue: String) throws {
        if !pass { throw ParkContentError.invalid(issue) }
    }

    static func run() async throws {
        let args = CommandLine.arguments
        try check(args.count == 4,"Run Tests/test-region-worker.sh")
        let root = URL(fileURLWithPath:args[1]), script = URL(fileURLWithPath:args[2])
        let data = try Data(contentsOf:URL(fileURLWithPath:args[3]))
        let refs = try JSONDecoder().decode([String:Reference].self,from:data)
        var changes = [String]()
        var checked = 0
        for (id,expected) in refs.sorted(by:{ $0.key < $1.key }) {
            let code = String(id.prefix(4)), stage = id.hasSuffix("-stage")
            let worker = RegionWorker(content:ParkContent(root:root),script:script,code:code,stage:stage)
            var times = [Int]()
            for row in expected.rows {
                let start = DispatchTime.now().uptimeNanoseconds
                let p = try await worker.prepare(x:row.x,z:row.z)
                let elapsed = Int((DispatchTime.now().uptimeNanoseconds-start)/1_000_000)
                let label = "\(id) (\(Int(p.x)),\(Int(p.z)))"
                times.append(elapsed)
                try check(p.meshNames == expected.meshNames, label+" actor catalogue order")
                try check([p.x,p.z] == row.center && p.overview == row.overview, label+" patch placement")
                try check(p.source(x:row.x,z:row.z) == row.source, label+" authored contact cutout")
                try check(p.actors.count == 40*row.actors && p.colliders.count == 20*row.colliders &&
                          p.blocks.count == row.blocks, label+" instance/terrain count")
                for floats in [p.actors,p.alt,p.colliders,p.blockers] {
                    try check(floats.withUnsafeBytes { $0.bindMemory(to:Float.self).allSatisfy(\.isFinite) },
                              label+" nonfinite geometry")
                }
                try check(p.stage == stage && p.spans == row.spans && p.courts == row.courts && p.flares == row.flares,
                          label+" road grades and bridge decks")
                if DesertDistrict.find(code) != nil {
                    guard let delta=p.mesaDelta else { throw ParkContentError.invalid(label+" missing survey blend") }
                    try check(delta.count==257*257*8 && delta.withUnsafeBytes {
                        $0.bindMemory(to:Float.self).allSatisfy(\.isFinite)
                    },label+" invalid survey blend")
                    try check(p.mesaRoots.count == row.actors && p.mesaRoots.allSatisfy {
                        $0.x.isFinite && (0...516).contains($0.y) && $0.z.isFinite && $0.w.isFinite
                    },label+" malformed render root")
                } else {
                    try check(p.mesaDelta==nil && p.mesaRoots.isEmpty,label+" unexpected desert render data")
                }
                var values = ["vb":p.vb, "alt":p.alt, "type":p.type, "mask":p.mask, "junctions":p.junctions,
                              "approach":p.approach, "inset":p.inset, "colliders":p.colliders, "actors":p.actors,
                              "horizon":p.horizon, "shadows":p.shadows, "blockers":p.blockers]
                values["valleyBed"] = p.valleyBed
                try check(Set(values.keys) == Set(row.hashes.keys),label+" channel list")
                var mismatch = [String]()
                for key in values.keys.sorted() {
                    let hash = SHA256.hash(data:values[key]!).map { String(format:"%02x",$0) }.joined()
                    if hash != row.hashes[key] { mismatch.append(key); changes.append(label+" "+key) }
                    checked += 1
                }
                print(label, "\(elapsed) ms, \(p.pages) pages (\(p.newPages) fresh), \(row.actors) placements",
                      mismatch.isEmpty ? "OK" : "differing "+mismatch.joined(separator:","))
            }
            if times.count > 1 {
                let warm = times.dropFirst().sorted()
                print(id, "cold",times[0],"ms, subsequent median",warm[warm.count/2],"ms")
            }
            do {
                _ = try worker.prepareSync(x:170_000,z:170_000)
                throw ParkContentError.invalid("Accepted missing terrain")
            } catch ParkContentError.invalid(let issue) where issue.contains("Outside regional") { }
        }
        var usage = rusage()
        _ = getrusage(RUSAGE_SELF,&usage)
        print("Peak resident memory",usage.ru_maxrss/1_048_576,"MiB")
        try check(changes.isEmpty,"Reference differences: "+changes.joined(separator:", "))
        print("PASS",checked,"buffers matched the shared terrain runtime")
    }
    static func main() async {
        do { try await run() }
        catch {
            FileHandle.standardError.write(Data("Region worker failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
