import Foundation
import simd

/// Race traces in the same coordinate system as the exported scenery.
/// Station is distance along the centerline. Lane is positive to the right.
struct RaceRoute: Sendable {
    static let codes = ["JOTR", "BRCA", "YOSE", "OLYM", "ROMO", "WHSA", "GRSM",
                        "YELL", "ACAD", "REDW", "MORA", "LAVO", "SUCR"]
    static let stages = DesertDistrict.districts.filter(\.hasStage).map(\.code)
    static let ridgeCircuits = DesertDistrict.districts.filter { $0.isRidge && !$0.hasStage && $0.courseCode == $0.code }.map(\.code)
    struct Stage: Decodable, Sendable {
        let name: String, stage: Bool
        let origin: SIMD2<Double>
        let length, length_gps, scale, step, datum: Double
        let count, apron, after: Int
        let sectors, rows: [Double]
        let titles: [String]
        let shoulders: [[Double]]

        func validate(_ district: DesertDistrict, samples: Int) throws {
            guard stage, !name.isEmpty, origin == SIMD2(district.utm.x,district.utm.y), datum == district.utm.z,
                  scale==1.62, (0.8...0.9).contains(step), (1...200_000).contains(count),
                  (40...300).contains(apron), (36...300).contains(after), samples==apron+count+1+after,
                  abs(step*Double(count)-length)<0.001, length_gps>0, abs(length/scale-length_gps)<length_gps*0.02,
                  !titles.isEmpty, titles.count==sectors.count, sectors.first==0, (sectors.last ?? length)<length,
                  zip(sectors,sectors.dropFirst()).allSatisfy(<),
                  !rows.isEmpty, rows.allSatisfy({ $0>0 && $0<1 }), zip(rows,rows.dropFirst()).allSatisfy(<),
                  shoulders.allSatisfy({ $0.count==4 && $0[1]>$0[0] && abs($0[2])==1 })
            else { throw ParkContentError.invalid("Invalid stage profile for "+district.code) }
        }
    }
    let stage: Stage?
    var isStage: Bool { stage != nil }
    var lapCount: Int { isStage ? 1:3 }
    private let roadCells: [SIMD2<Int>:[Int]]
    let code: String
    let points: [SIMD3<Float>]
    let length: Double
    let step: Double
    let scale: Double
    let gps: [Double]
    private let turns: [Double]
    private let curvatures: [Double]
    private let plan: [Double]
    private let rotations: [SIMD4<Float>]
    let branches: [RaceBranch]

    init(code: String, routes: URL? = nil) throws {
        let code = code.uppercased()
        guard Self.codes.contains(code) || Self.stages.contains(code) || Self.ridgeCircuits.contains(code) else { throw CocoaError(.fileReadInvalidFileName) }
        let root = routes ?? (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("routes")
        let staged = root.appendingPathComponent("\(code).dat")
        let original = switch code {
        case "JOTR": "trace.dat"
        case "BRCA": "bryce/trace.dat"
        default: "atlas/\(code)/line.dat"
        }
        let source = FileManager.default.fileExists(atPath: staged.path) ? staged : root.appendingPathComponent(original)
        let data = try Data(contentsOf: source, options: .mappedIfSafe)
        let stride = 7 * MemoryLayout<Float>.stride
        let count = data.count / stride
        guard (32...200_000).contains(count), data.count % stride == 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let profile: Stage?
        if let district = DesertDistrict.find(code), district.hasStage {
            let data = try Data(contentsOf:root.appendingPathComponent(code+".json"),options:.mappedIfSafe)
            let spec = try JSONDecoder().decode(Stage.self,from:data)
            try spec.validate(district,samples:count)
            profile = spec
        } else { profile = nil }
        stage = profile
        var banks = [Float]()
        if DesertDistrict.find(code)?.isRidge == true {
            let raw = try Data(contentsOf:root.appendingPathComponent(code+"-bank.dat"))
            banks = raw.withUnsafeBytes { Array($0.bindMemory(to:Float.self)) }
            guard banks.count == count,banks.allSatisfy({ abs($0)<0.2 }) else {
                throw ParkContentError.invalid("Unmatched road bank in "+code)
            }
        }
        var points = [SIMD3<Float>]()
        var gps = [Double]()
        var turns = [Double]()
        var curvatures = [Double]()
        var plan = [Double]()
        points.reserveCapacity(count)
        gps.reserveCapacity(count)
        turns.reserveCapacity(count)
        curvatures.reserveCapacity(count)
        plan.reserveCapacity(count)
        // Word 6 holds the circuit length or the signed open-stage station.
        let length = try data.withUnsafeBytes { bytes -> Double in
            func sample(_ index: Int) -> Float {
                Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: index * 4, as: UInt32.self)))
            }
            for i in 0..<count {
                let j = i * 7
                let p = SIMD3(sample(j), sample(j + 1), sample(j + 2))
                let turn = Double(sample(j + 4))
                let curvature = Double(sample(j + 5))
                guard p.x.isFinite, p.y.isFinite, p.z.isFinite, sample(j + 3).isFinite,
                      abs(turn) <= 1, abs(curvature) < 2 else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                if let profile {
                    guard simd_abs(p).max()<200_000, Double(sample(j+3))>(gps.last ?? -.infinity),
                          abs(Double(sample(j+6))-Double(i-profile.apron)*profile.step)<0.003
                    else { throw ParkContentError.invalid("Stage trace at row \(i)") }
                }
                points.append(p)
                gps.append(Double(sample(j + 3)))
                turns.append(turn)
                curvatures.append(curvature)
                let k = max(0.001, abs(curvature))
                plan.append(min(40.5, sqrt(25.5 / k), 1.48 / k))
            }
            return profile?.length ?? Double(sample(6))
        }
        let step = profile?.step ?? length / Double(count)
        guard profile != nil || (0.4...0.6).contains(step) else { throw CocoaError(.fileReadCorruptFile) }
        if let profile {
            guard abs(gps[profile.apron])<0.001,
                  abs(gps[profile.apron+profile.count]-profile.length_gps)<0.002 else {
                throw ParkContentError.invalid("Unmatched stage distance")
            }
        }
        var cells = [SIMD2<Int>:[Int]]()
        var rotations = [SIMD4<Float>]()
        rotations.reserveCapacity(count)
        for i in 0..<count {
            let direction = profile == nil ? points[(i + 8) % count] - points[(i + count - 8) % count]
                : points[min(count-1,i+4)]-points[max(0,i-4)]
            let side = simd_cross(direction, SIMD3<Float>(0, 1, 0))
            let distance = simd_distance(points[i],points[(i+1) % count])
            guard simd_length_squared(side) > 0.01, profile == nil ? (0.3...0.7).contains(distance)
                    : i == count-1 || abs(distance-Float(step))<0.025 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let right = simd_normalize(side)
            let back = -simd_normalize(direction)
            let up = simd_cross(back, right)
            var rotation = simd_quatf(simd_float3x3(right, up, back))
            if !banks.isEmpty {
                rotation *= simd_quatf(angle:atan(banks[i]),axis:[0,0,1])
            }
            if profile != nil {
                rotations.append(rotation.vector)
                if i>0 {
                    let a = simd_min(points[i-1],points[i])-8, b = simd_max(points[i-1],points[i])+8
                    for z in Int(floor(a.z/9))...Int(floor(b.z/9)) {
                        for x in Int(floor(a.x/9))...Int(floor(b.x/9)) {
                            cells[[x,z],default:[]].append(i-1)
                        }
                    }
                }
            } else {
                let bank = simd_quatf(angle: banks.isEmpty ? -0.108 * Float(turns[i]):0, axis: SIMD3(0, 0, 1))
                rotations.append((rotation * bank).vector)
            }
        }
        roadCells = cells
        // Only circuits have a seam. Stages brake toward the exit and
        // accelerate from the surveyed grid before the timing line.
        let last = profile == nil ? count*2:count-1
        for i in (0..<last).reversed() {
            let after = plan[(i + 1) % count]
            plan[i % count] = min(plan[i % count], sqrt(after * after + 54 * step))
        }
        for i in (profile == nil ? 0:1)..<(profile == nil ? count*2:count) {
            let before = plan[(i + count - 1) % count]
            plan[i % count] = min(plan[i % count], sqrt(before * before + 36 * step))
        }
        self.code = code
        self.scale = profile?.scale ?? (code == "JOTR" || Self.ridgeCircuits.contains(code) ? 1.62 : code == "BRCA" ? 1.9 : 1.65)
        self.length = length
        self.step = step
        self.points = points
        self.gps = gps
        self.rotations = rotations
        self.turns = turns
        self.curvatures = curvatures
        self.plan = plan
        if code == "JOTR" && FileManager.default.fileExists(atPath: root.appendingPathComponent("sand.dat").path) {
            self.branches = try ["sand.dat", "jump.dat"].map {
                try RaceBranch(url: root.appendingPathComponent($0), step: step, length: length)
            }
        } else {
            self.branches = []
        }
    }

    /// Only the timed route belongs on the HUD. The grid and run-out
    /// contain extra points before the start and beyond the finish.
    var mapTrace: [SIMD2<Float>] {
        let start=stage?.apron ?? 0
        let end=stage.map { $0.apron+$0.count } ?? points.count
        var line=stride(from:start,to:end,by:4).map { SIMD2(points[$0].x,points[$0].z) }
        if isStage { line.append(SIMD2(points[end].x,points[end].z)) }
        return line
    }

    func wrapped(_ station: Double) -> Double {
        isStage ? station : station - floor(station / length) * length
    }

    func gap(_ delta: Double) -> Double {
        isStage ? delta : delta - (delta / length).rounded() * length
    }

    func ahead(_ delta: Double) -> Double {
        isStage && delta<0 ? .infinity : wrapped(delta)
    }

    /// Distance along the original survey. Stage row zero is behind the
    /// grid, so use the same apron offset and interpolation as point(_:).
    func surveyMetres(at station: Double, continuous: Bool = true) -> Double {
        let (i,j,t) = indices(station)
        // Circuit camera cues can request the original whole-row sample.
        // Never interpolate across the wrap back to zero.
        guard j != 0, continuous || isStage else { return gps[i] }
        return gps[i]+(gps[j]-gps[i])*t
    }

    func remaining(_ station: Double) -> Double {
        guard let stage else { return (length-wrapped(station))/scale }
        if station>=length { return 0 }
        return min(stage.length_gps,max(0,stage.length_gps-surveyMetres(at:station)))
    }

    func sector(_ station: Double) -> String? {
        guard let stage else { return nil }
        return stage.titles[stage.sectors.lastIndex(where:{ $0<=station }) ?? 0]
    }

    /// The streamed course has no resident tread triangles. Resolve the
    /// closest point on the measured centerline as in stage_route.gd.
    func stageHeight(_ p: SIMD3<Float>) -> Float? {
        guard isStage, p.x.isFinite, p.z.isFinite, max(abs(p.x),abs(p.z))<200_000,
              let segments = roadCells[[Int(floor(p.x/9)),Int(floor(p.z/9))]] else { return nil }
        var best:Float = 64
        var level:Float?
        for i in segments {
            let a = points[i], d = points[i+1]-a
            let s = SIMD2(d.x,d.z), q = SIMD2(p.x-a.x,p.z-a.z)
            let f = min(1,max(0,dot(s,q)/simd_length_squared(s)))
            let dist = simd_length_squared(q-s*f)
            if dist<best { best=dist; level=a.y+d.y*f }
        }
        return level
    }

    /// Convert metres along the survey to a race station.
    func chain(_ metres: Double) -> Double {
        var low = 1, high = gps.count - 1
        while low < high {
            let mid = (low + high) / 2
            if gps[mid] < metres { low = mid + 1 } else { high = mid }
        }
        let span = max(0.000001, gps[low] - gps[low-1])
        return step * (Double(low-1-(stage?.apron ?? 0)) + min(1, max(0, (metres - gps[low-1]) / span)))
    }

    private func indices(_ station: Double) -> (Int, Int, Double) {
        if let stage {
            let t = min(Double(points.count-1),max(0,Double(stage.apron)+station/step))
            let i = min(Int(t),points.count-2)
            return (i,i+1,t-Double(i))
        }
        let t = wrapped(station) / step
        let i = Int(t) % points.count
        return (i, (i + 1) % points.count, t - floor(t))
    }

    func frame(_ station: Double) -> simd_float3x3 {
        let (i, j, weight) = indices(station)
        let a = rotations[i], b = rotations[j]
        let delta = (simd_dot(a, b) > 0 ? b : -b) - a
        return simd_float3x3(simd_quatf(vector: simd_normalize(a + delta * Float(weight))))
    }

    func point(_ station: Double, lane: Double = 0, y: Double = 0) -> SIMD3<Float> {
        let (i, j, weight) = indices(station)
        let center = points[i] + (points[j] - points[i]) * Float(weight)
        guard lane != 0 || y != 0 else { return center }
        return center + frame(station) * SIMD3<Float>(Float(lane), Float(y), 0)
    }

    func curve(_ station: Double) -> Double {
        let (i, j, weight) = indices(station)
        return turns[i] + (turns[j] - turns[i]) * weight
    }

    func limit(_ station: Double) -> Double {
        plan[indices(station).0]
    }

    func ratio(_ station: Double, lane: Double) -> Double {
        min(1.33, max(0.65, 1 - lane * curvatures[indices(station).0]))
    }

    func branch(_ station: Double, path: Int) -> SIMD8<Float>? {
        guard path > 0, path <= branches.count else { return nil }
        return branches[path - 1].sample(wrapped(station))
    }

    func axis(_ station: Double, path: Int) -> SIMD3<Float> {
        guard let sample = branch(station, path: path) else { return point(station) }
        return SIMD3(sample[1], sample[2], sample[3])
    }

    func facing(_ station: Double, path: Int) -> simd_float3x3 {
        guard branch(station, path: path) != nil else { return frame(station) }
        let back = simd_normalize(axis(station - 2.2, path: path) - axis(station + 2.2, path: path))
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), back))
        let basis = simd_float3x3(right, simd_cross(back, right), back)
        let side = branches[path - 1], d = wrapped(station)
        let blend = Float(min(1, max(0, min(d - side.start, side.end - d) / 16)))
        if blend == 1 { return basis }
        return simd_float3x3(simd_slerp(simd_quatf(frame(station)), simd_quatf(basis), blend * blend * (3 - 2 * blend)))
    }

    func bend(_ station: Double, path: Int) -> Double {
        guard let sample = branch(station, path: path) else { return curve(station) }
        return tanh(21 * Double(sample[6]))
    }
}

/// A cut is indexed by main-line station. Its XYZ, GPS chainage, distance
/// ratio, curvature and ramp height remain in the repository's 8-float format.
struct RaceBranch: Sendable {
    let start, end, step: Double
    private let rows: [SIMD8<Float>]

    init(url: URL, step: Double, length: Double) throws {
        let data = try Data(contentsOf: url)
        guard data.count.isMultiple(of: 32), (32...20_000).contains(data.count / 32) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let rows = try data.withUnsafeBytes { bytes -> [SIMD8<Float>] in
            var rows = [SIMD8<Float>]()
            for index in 0..<(data.count / 32) {
                let row = bytes.loadUnaligned(fromByteOffset: index * 32, as: SIMD8<Float>.self)
                guard (0..<8).allSatisfy({ row[$0].isFinite }), row[5] > 0,
                      index == 0 || abs(Double(row[0] - rows[index - 1][0]) - step) < 0.002 else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                rows.append(row)
            }
            return rows
        }
        self.start = Double(rows[0][0])
        self.end = Double(rows[rows.count - 1][0])
        guard start >= 0, end < length else { throw CocoaError(.fileReadCorruptFile) }
        self.step = step
        self.rows = rows
    }

    func sample(_ station: Double) -> SIMD8<Float>? {
        guard station >= start, station <= end else { return nil }
        let t = min(Double(rows.count - 1), (station - start) / step)
        let i = min(Int(t), rows.count - 2)
        return rows[i] + (rows[i + 1] - rows[i]) * Float(t - Double(i))
    }
}

extension TunnelLog {
    static func lane(_ route:RaceRoute, _ d:Double, _ normal:Double) -> Double {
        guard route.code=="SEQU" else { return normal }
        let offset=abs(route.surveyMetres(at:d)-station)
        let limit=(half-0.842)*route.scale
        return limit+(normal-limit)*ease(offset,4.1,36)
    }
}
