import Foundation
import simd
import zlib

/// Numeric order is racer_acting.gd's cue enum. The extra tracks come from
/// maple.gd's ride() with isolated physical inputs, including its wrist IK.
enum ActingCue: Int, CaseIterable {
    case grid, launch, check, pass, lose, drift, release, pick, use, block, tag, boost
    case brake, bump, air, land, splash, loose, rejoin, lap, lead, win, finish, draft
}

struct ActingTracks {
    struct Curve {
        let start, count: Int
        let duration, priority, cooldown: Double
    }

    let parts, weights: Int
    private let samples: [Float]
    private let curves: [Int: Curve]

    /// Blocks are independent so Explore only expands the selected driver.
    static func read(_ url: URL, drivers: Set<Int>) throws -> [Int: ActingTracks] {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let bad = ParkContentError.invalid("Invalid driver motion archive")
        return try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            guard bytes.count >= 12, bytes.uint32(0) == 0x43414250, bytes.uint32(4) == 1,
                  bytes.uint32(8) == ParkGeometry.driverNames.count else { throw bad }
            var result = [Int: ActingTracks]()
            var pos = 12
            for driver in ParkGeometry.driverNames.indices {
                guard pos <= bytes.count-20, bytes.uint32(pos) == driver else { throw bad }
                let parts = bytes.uint32(pos+4), weights = bytes.uint32(pos+8)
                let size = bytes.uint32(pos+12), packed = bytes.uint32(pos+16)
                pos += 20
                guard (1...64).contains(parts), (1...64).contains(weights),
                      (4...8_000_000).contains(size), size.isMultiple(of: 4),
                      packed > 0, packed <= bytes.count-pos else { throw bad }
                if drivers.contains(driver) {
                    var floats = [Float](repeating: 0, count: size/4)
                    var n = uLongf(size)
                    let status = floats.withUnsafeMutableBytes { raw in
                        uncompress(raw.baseAddress!.assumingMemoryBound(to: UInt8.self), &n,
                                   bytes.baseAddress!.advanced(by: pos).assumingMemoryBound(to: UInt8.self), uLong(packed))
                    }
                    guard status == Z_OK, n == size, floats.allSatisfy({ $0.isFinite && abs($0) < 1000 }) else { throw bad }
                    var curves = [Int: Curve]()
                    var index = 0
                    while index < floats.count {
                        guard index <= floats.count-5, let key = Int(exactly: floats[index]), curves[key] == nil,
                              let count = Int(exactly: floats[index+1]), (2...600).contains(count),
                              floats[index+2] > 0 else { throw bad }
                        curves[key] = Curve(start: index+5, count: count, duration: Double(floats[index+2]),
                                            priority: Double(floats[index+3]), cooldown: Double(floats[index+4]))
                        index += 5 + count * (parts*12 + weights)
                    }
                    guard index == floats.count, (0..<24).allSatisfy({ curves[$0] != nil }),
                          (50...56).allSatisfy({ curves[$0] != nil }) else { throw bad }
                    result[driver] = ActingTracks(parts: parts, weights: weights, samples: floats, curves: curves)
                }
                pos += packed
            }
            guard pos == bytes.count, result.count == drivers.count else { throw bad }
            return result
        }
    }

    func curve(_ key: Int) -> Curve { curves[key]! }
    func key(_ cue: ActingCue, side: Double) -> Int {
        let other = cue.rawValue + 24
        return side < 0 && curves[other] != nil ? other : cue.rawValue
    }

    func sample(_ key: Int, _ u: Double) -> [Float] {
        let track = curve(key)
        let stride = parts*12 + weights
        let index = max(0, min(1, u)) * Double(track.count-1)
        let i = min(track.count-2, Int(index))
        let a = track.start + stride * i, b = a + stride
        let blend = Float(index-Double(i))
        return Array(unsafeUninitializedCapacity: stride) { values, initialized in
            for k in 0..<stride {
                let p = samples[a+k]
                values[k] = p + (samples[b+k] - p) * blend
            }
            initialized = stride
        }
    }

    /// Blend the repeated take through an overlap instead of jumping from
    /// the last sample back to the first, preserving the rhythm of each rig.
    private func loop(_ key: Int, _ time: Double) -> [Float] {
        let duration = curve(key).duration, overlap = 0.5
        let t = time.truncatingRemainder(dividingBy: duration-overlap)
        let main = sample(key, (t+overlap)/duration)
        let u = (t-duration+2*overlap)/overlap
        guard u > 0 else { return main }
        return Self.blend(main, sample(key, u*overlap/duration), u*u*(3-2*u))
    }

    static func blend(_ lhs: [Float], _ rhs: [Float], _ alpha: Double) -> [Float] {
        if alpha <= 0 { return lhs }
        if alpha >= 1 { return rhs }
        var out = lhs
        let a = Float(alpha)
        for j in out.indices { out[j] += a * (rhs[j] - out[j]) }
        return out
    }

    func ride(time: Double, pace: Double, steer: Double, air: Double, load: Double,
              brake: Double, reaction: [Float]?) -> [Float] {
        var body = pace >= 1 ? loop(51, time) : loop(50, time)
        if pace > 0 && pace < 1 { body = Self.blend(body, loop(51, time), pace) }
        if let reaction { apply(reaction, to: &body) }
        if abs(steer) > 0.0001 { apply(sample(steer < 0 ? 52 : 53, abs(steer)), to: &body) }
        if air > 0.0001 { apply(sample(54, air), to: &body) }
        if load > 0.0001 { apply(sample(55, load), to: &body) }
        if brake > 0.0001 { apply(sample(56, brake), to: &body) }
        for i in (parts*12)..<body.count { body[i] = min(1, max(0, body[i])) }
        return body
    }

    /// Keep all translations in the authored kart coordinates. Read three
    /// row vectors as transposed columns to avoid decomposing the arm and
    /// linkage shear into rotations or accidentally losing mirrored parts.
    private func apply(_ delta: [Float], to pose: inout [Float]) {
        let end = parts * 12
        pose.withUnsafeMutableBytes { p in
            delta.withUnsafeBytes { d in
                for start in stride(from: 0, to: end*4, by: 48) {
                    let x = p.loadUnaligned(fromByteOffset: start, as: SIMD4<Float>.self)
                    let y = p.loadUnaligned(fromByteOffset: start+16, as: SIMD4<Float>.self)
                    let z = p.loadUnaligned(fromByteOffset: start+32, as: SIMD4<Float>.self)
                    let base = simd_float4x4(x, y, z, SIMD4(0,0,0,1))
                    for offset in stride(from: start, to: start+48, by: 16) {
                        let row = d.loadUnaligned(fromByteOffset: offset, as: SIMD4<Float>.self)
                        p.storeBytes(of: base * row, toByteOffset: offset, as: SIMD4<Float>.self)
                    }
                }
            }
        }
        for i in end..<pose.count { pose[i] += delta[i] }
    }
}
