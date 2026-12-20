import Foundation

/// Immutable park-space contact atlas from web/gpu/parks/formation.py.
/// The ground is sampled every 50 cm, rock crowns every 25 cm. Visible
/// boulders can change detail independently without changing wheel support.
struct SkullRockGround: Sendable {
    private struct Catalogue: Decodable {
        let version: Int
        let origin, bounds: [Double]
        let files: [String: ParkBlock]
    }

    // The route polylines are the third item of the original draw table.
    // Discard geometry here, as the renderer owns vertex and draw decoding.
    struct Routes: Decodable, Sendable {
        let road, loop, approach, walk: [[Double]]
        let camp, spurs: [[[Double]]]
    }

    private struct RouteTable: Decodable {
        let routes: Routes

        init(from decoder: any Decoder) throws {
            var table = try decoder.unkeyedContainer()
            _ = try table.nestedUnkeyedContainer()
            _ = try table.nestedUnkeyedContainer()
            routes = try table.decode(Routes.self)
            for line in [routes.road, routes.loop, routes.approach, routes.walk] + routes.camp + routes.spurs {
                guard line.allSatisfy({ $0.count == 2 && $0.allSatisfy { abs($0) < 10_000 } }) else {
                    throw ParkContentError.invalid("Invalid Skull Rock map coordinates")
                }
            }
        }
    }

    let routes: Routes?
    static let west = 9_264.0
    static let north = 1_480.0
    static let width = 1_344.0
    static let depth = 1_216.0
    private static let datum = 46.0
    private static let columns = 2_689, rows = 2_433
    private static let tilesAcross = 84, tilesDeep = 76
    private let bed, lookup, caps: [Int16]
    private let surfaces: Data

    init(content: ParkContent) throws {
        let meta = try JSONDecoder().decode(Catalogue.self, from: content.manifest("JOTR-skull"))
        guard meta.version == 2, meta.origin == [10_320, Self.datum, 1_800],
              meta.bounds == [-1_056, -320, Self.width, Self.depth] else {
            throw ParkContentError.invalid("Unknown Skull Rock version, origin or bounds")
        }

        func read(_ key: String, count: Int) throws -> Data {
            guard let block = meta.files[key], block.size == count else {
                throw ParkContentError.invalid("Missing or incorrectly sized Skull Rock \(key) atlas")
            }
            return try content.load(block)
        }
        func shorts(_ name: String, count: Int) throws -> [Int16] {
            let bytes = try read(name, count: count * 2)
            var values = [Int16](repeating: 0, count: count)
            _ = values.withUnsafeMutableBytes { bytes.copyBytes(to: $0) }
            #if _endian(big)
            for i in values.indices { values[i] = Int16(littleEndian: values[i]) }
            #endif
            return values
        }

        // ride.py writes one 64×64 tile per nonempty lookup cell, in order.
        let nodes = try shorts("lookup", count: Self.tilesAcross * Self.tilesDeep)
        var count = 0
        for node in nodes where node != -1 {
            guard node == count else { throw ParkContentError.invalid("Invalid Skull Rock tile index") }
            count += 1
        }
        lookup = nodes
        caps = try shorts("cap", count: count * 64 * 64)
        let size = Self.columns * Self.rows
        surfaces = try read("type", count: size)
        var heights = try shorts("bed", count: size)
        // In addition to block prediction, the baker differences each 16-bit
        // scanline in place. Its first sample is absolute, including after
        // a block boundary in the middle of the previous scanline.
        for start in stride(from: 0, to: size, by: Self.columns) {
            var height: Int16 = 0
            for i in start..<(start + Self.columns) {
                height &+= heights[i]
                heights[i] = height
            }
        }
        bed = heights
        if let draws = meta.files["draws"] {
            routes = try JSONDecoder().decode(RouteTable.self, from: content.load(draws)).routes
        } else {
            routes = nil
        }
    }

    func contains(x: Double, z: Double) -> Bool {
        x >= Self.west && x <= Self.west + Self.width &&
            z >= Self.north && z <= Self.north + Self.depth
    }

    private func pitch(x: Double, z: Double) -> (Double, Double) {
        (min((x - Self.west) * 2, Double(Self.columns) - 1.0001),
         min((z - Self.north) * 2, Double(Self.rows) - 1.0001))
    }

    func altitude(x: Double, z: Double) -> Double {
        guard contains(x: x, z: z) else { return .nan }
        let (u, v) = pitch(x: x, z: z)
        let column = Int(u), row = Int(v)
        let fx = u - Double(column), fz = v - Double(row)
        let a = row * Self.columns + column, b = a + Self.columns
        let near = Double(bed[a]) * (1 - fx) + Double(bed[a + 1]) * fx
        let far = Double(bed[b]) * (1 - fx) + Double(bed[b + 1]) * fx
        return (near * (1 - fz) + far * fz) / 128 + Self.datum
    }

    func surface(x: Double, z: Double) -> UInt8 {
        guard contains(x: x, z: z) else { return 0 }
        let (u, v) = pitch(x: x, z: z)
        return surfaces[Int(v.rounded()) * Self.columns + Int(u.rounded())]
    }

    private func high(_ i: Int, _ j: Int) -> Double? {
        guard i >= 0, j >= 0, i < Self.tilesAcross * 64, j < Self.tilesDeep * 64 else { return nil }
        let tile = Int(lookup[(j >> 6) * Self.tilesAcross + (i >> 6)])
        guard tile >= 0 else { return nil }
        let index = tile * 4096 + (j & 63) * 64 + (i & 63)
        return Double(caps[index]) / 128 + Self.datum
    }

    func top(x: Double, z: Double) -> Double? {
        guard contains(x: x, z: z) else { return nil }
        return high(Int(((x - Self.west) * 4).rounded()), Int(((z - Self.north) * 4).rounded()))
    }

    /// Same four-corner eligibility test as floorOn in stone-contacts.js.
    /// A crown outside reach contributes zero, preserving the underlying bed.
    func support(x: Double, z: Double, altitude: Double, cap: Double) -> Double {
        guard contains(x: x, z: z) else { return .nan }
        let u = (x - Self.west) * 4, v = (z - Self.north) * 4
        let i = Int(u), j = Int(v)
        var result = altitude
        for a in i...(i + 1) {
            for b in j...(j + 1) {
                guard let h = high(a, b), h >= altitude, h <= cap else { continue }
                result += (1 - abs(u - Double(a))) * (1 - abs(v - Double(b))) * (h - altitude)
            }
        }
        return result
    }

    /// The C++ sample hook checks the returned height against its climb
    /// limit. Give it the full obstacle so it can block an unreachable side.
    func floor(x: Double, z: Double) -> Double {
        support(x: x, z: z, altitude: altitude(x: x, z: z), cap: .infinity)
    }

    /// Resolve the horizontal overlap separately from the reachable floor.
    /// No depenetration occurs when the footprint clears a rock's crown.
    func contact(x: Double, z: Double, radius: Double, limit: Double, chip: Double) -> (x: Double, z: Double) {
        guard contains(x: x, z: z), radius >= 0, radius.isFinite else { return (x, z) }
        let u = (x - Self.west) * 4, v = (z - Self.north) * 4
        let s = (radius + 0.112) * 4
        let left = Int(max(0, (u - s).rounded(.up)))
        let right = Int(min(Double(Self.tilesAcross * 64 - 1), (u + s).rounded(.down)))
        let near = Int(max(0, (v - s).rounded(.up)))
        let far = Int(min(Double(Self.tilesDeep * 64 - 1), (v + s).rounded(.down)))
        guard left <= right, near <= far else { return (x, z) }
        var sx = 0.0, sz = 0.0, depth = 0.0, hx = 0.0, hz = 0.0
        for j in near...far {
            for i in left...right {
                guard let h = high(i, j), h > limit + chip else { continue }
                var dx = u - Double(i), dz = v - Double(j)
                let reach = h < limit + 0.28 ? s * 0.88 : s
                var distance = (dx * dx + dz * dz).squareRoot()
                guard distance < reach else { continue }
                let overlap = reach - distance
                if distance < 0.000001 { dx = 0.0995; dz = 0.995; distance = 1 }
                dx /= distance
                dz /= distance
                if overlap > depth { depth = overlap; hx = dx; hz = dz }
                sx += dx * overlap
                sz += dz * overlap
            }
        }
        guard depth >= 0.00003 else { return (x, z) }
        let length = max(1e-8, (sx * sx + sz * sz).squareRoot())
        sx /= length
        sz /= length
        if sx * hx + sz * hz < 0.33 { sx = hx; sz = hz }
        return (x + sx * depth * 0.2503, z + sz * depth * 0.2503)
    }
}
