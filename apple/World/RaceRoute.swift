import Foundation
import simd

/// Closed race traces in the same coordinate system as the exported scenery.
/// Station is distance along the centerline. Lane is positive to the right.
struct RaceRoute: Sendable {
    static let codes = ["JOTR", "BRCA", "YOSE", "OLYM", "ROMO", "WHSA", "GRSM",
                        "YELL", "ACAD", "REDW", "MORA", "LAVO", "SUCR"]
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
        guard Self.codes.contains(code) else { throw CocoaError(.fileReadInvalidFileName) }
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
        // Six per-sample fields plus the loop length in word 6 of the first row.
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
                points.append(p)
                gps.append(Double(sample(j + 3)))
                turns.append(turn)
                curvatures.append(curvature)
                let k = max(0.001, abs(curvature))
                plan.append(min(40.5, sqrt(25.5 / k), 1.48 / k))
            }
            return Double(sample(6))
        }
        let step = length / Double(count)
        guard (0.4...0.6).contains(step) else { throw CocoaError(.fileReadCorruptFile) }
        var rotations = [SIMD4<Float>]()
        rotations.reserveCapacity(count)
        for i in 0..<count {
            let direction = points[(i + 8) % count] - points[(i + count - 8) % count]
            let side = simd_cross(direction, SIMD3<Float>(0, 1, 0))
            guard simd_length_squared(side) > 0.01,
                  (0.3...0.7).contains(simd_distance(points[i], points[(i + 1) % count])) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let right = simd_normalize(side)
            let back = -simd_normalize(direction)
            let up = simd_cross(back, right)
            let bank = simd_quatf(angle: -0.108 * Float(turns[i]), axis: SIMD3(0, 0, 1))
            rotations.append((simd_quatf(simd_float3x3(right, up, back)) * bank).vector)
        }
        // Two passes across the seam allow braking for a bend after the finish line.
        for i in (0..<(count * 2)).reversed() {
            let after = plan[(i + 1) % count]
            plan[i % count] = min(plan[i % count], sqrt(after * after + 54 * step))
        }
        for i in 0..<(count * 2) {
            let before = plan[(i + count - 1) % count]
            plan[i % count] = min(plan[i % count], sqrt(before * before + 36 * step))
        }
        self.code = code
        self.scale = code == "JOTR" ? 1.62 : code == "BRCA" ? 1.9 : 1.65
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

    func wrapped(_ station: Double) -> Double {
        station - floor(station / length) * length
    }

    /// Inverse of the authored GPS chainage for the Bryce sightlines.
    func chain(_ metres: Double) -> Double {
        var low = 1, high = gps.count - 1
        while low < high {
            let mid = (low + high) / 2
            if gps[mid] < metres { low = mid + 1 } else { high = mid }
        }
        let span = max(0.000001, gps[low] - gps[low-1])
        return step * (Double(low-1) + min(1, max(0, (metres - gps[low-1]) / span)))
    }

    private func indices(_ station: Double) -> (Int, Int, Double) {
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
