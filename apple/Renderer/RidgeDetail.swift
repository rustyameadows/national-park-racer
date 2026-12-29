import simd

/// The atlas stores one transform span per cluster. Each level of detail
/// refers to that same span. Its centre can be tens of metres from a plant
/// at the edge, so a centre test alone can give a nearby shrub a distant mesh.
enum RidgeDetail {
    typealias Point = SIMD3<Float>
    enum Coverage { case none, whole, individual }

    /// A distant-only static insert can have a positive near distance too.
    /// Match the transform span of a corresponding close level before using
    /// the translations as the anchors. Static vertices are already in place.
    static func multilevel(_ rows: UnsafeBufferPointer<Float>) -> Set<Range<Int>> {
        var initial=Set<Range<Int>>(), further=Set<Range<Int>>()
        for i in stride(from:0,to:rows.count,by:13) {
            let offset=Int(rows[i+2]), amount=Int(rows[i+3])
            guard offset>=0, amount>0 else { continue }
            let span=offset..<(offset+amount)
            if rows[i+11]==0 { initial.insert(span) } else { further.insert(span) }
        }
        return initial.intersection(further)
    }

    /// Squared thresholds are half open. Both sides make the same decision
    /// at an exact boundary, including the shadow and second camera passes.
    static func contains(_ distanceSquared: Float, near: Float, far: Float) -> Bool {
        distanceSquared>=near && (far==0 || distanceSquared<far)
    }

    /// Compare the nearest and farthest points in the common enclosing box
    /// first. Most of the time we can keep or skip the whole draw in one go.
    static func coverage(_ delta: Point, half: Point, near: Float, far: Float, scale: Float) -> Coverage {
        let extent=simd_abs(delta)
        let minimum=simd_length_squared(simd_max(.zero,extent-half))*scale
        let maximum=simd_length_squared(extent+half)*scale
        if maximum<near || (far>0 && minimum>=far) { return .none }
        if minimum<near || (far>0 && maximum>=far) { return .individual }
        return .whole
    }

    static func anchor(_ poses: UnsafePointer<Float>, _ index: Int) -> Point {
        let p=poses+16*index
        return Point(p[3],p[7],p[11])
    }
}
