import Metal
import simd

/// A bounded record of rear tire contacts in Skull Rock metres. The mask
/// moves with the kart. The original contacts stay at their world positions.
@MainActor
final class Tracks {
    private typealias Point = SIMD2<Float>
    private struct Stamp {
        var ends = SIMD4<Float>.zero       // new xz, old xz
        var state = SIMD4<Float>.zero      // game seconds, phase, slip, half-width
    }
    private struct Block {
        var lower = Point(repeating: .infinity)
        var upper = Point(repeating: -.infinity)
        var lastTime: Float = 0
        var count = 0
    }
    private struct Snapshot {
        let ticks: UInt64
        let position, left, right: Point
        let grounded: Bool
        let distance: Double
    }

    // As in impressions.js, cap the history at 512 blocks × 96 stamps.
    // Each block fits setVertexBytes, which copies it into the command
    // buffer and avoids updating a buffer still read by a previous frame.
    private static let perBlock = 96, capacity = 512
    private var stamps = [Stamp](repeating: Stamp(), count: capacity * perBlock)
    private var blocks = [Block](repeating: Block(), count: capacity)
    private var newest = 0, used = 0
    private var active = SIMD2<Int>(repeating: -1)
    private var phase = Point.zero
    private var previous: Snapshot?
    private var lastDraw: UInt64?
    private var origin = Point.zero
    private let target: MTLTexture
    private let pipeline: MTLRenderPipelineState

    init(device: MTLDevice, library: MTLLibrary) throws {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1024, height: 1024, mipmapped: false)
        spec.usage = [.renderTarget, .shaderRead]
        spec.storageMode = .private
        guard let texture = device.makeTexture(descriptor: spec),
              let vertex = library.makeFunction(name: "trackVertex"),
              let fragment = library.makeFunction(name: "trackFragment")
        else { throw ParkContentError.invalid("Cannot create the wheel impression pass") }
        target = texture
        target.label = "Local tire impressions"
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.label = "Rear tire contact stamps"
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = spec.pixelFormat
        color.isBlendingEnabled = true
        color.rgbBlendOperation = .max
        color.alphaBlendOperation = .max
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .one
        color.sourceAlphaBlendFactor = .one
        color.destinationAlphaBlendFactor = .one
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    private func add(_ wheel: Int, from start: Point, to end: Point, time: Float, slip: Float) {
        let delta = end - start
        let distance = simd_length(delta)
        guard distance > 0.001, distance < 1.25 else {
            active[wheel] = -1
            return
        }
        // Avoid a new strip every frame on a straight. Never extend an old
        // strip across a jump, a change of direction, or a sharp turn.
        var index = active[wheel]
        if index >= 0 {
            let old = stamps[index].ends
            let axis = end - Point(old.z,old.w)
            let cross = axis.x * delta.y - axis.y * delta.x
            let length2 = simd_length_squared(axis)
            if length2 > 0.064 || simd_dot(axis,delta) <= 0 || cross*cross > length2 * 0.00023 {
                index = -1
            }
        }
        if index < 0 {
            if used == 0 || blocks[newest].count == Self.perBlock {
                newest = used == 0 ? 0 : (newest + 1) % Self.capacity
                used = min(Self.capacity, used + 1)
                blocks[newest] = Block()
            }
            index = newest * Self.perBlock + blocks[newest].count
            blocks[newest].count += 1
            stamps[index].ends = SIMD4(end.x,end.y,start.x,start.y)
            active[wheel] = index
        }
        let block = index / Self.perBlock
        blocks[block].lower = simd_min(blocks[block].lower,simd_min(start,end))
        blocks[block].upper = simd_max(blocks[block].upper,simd_max(start,end))
        blocks[block].lastTime = time
        phase[wheel] += distance * (1.62 / 0.282)
        phase[wheel] -= phase[wheel].rounded(.down)
        let band: Float = wheel == 0 ? 0.145249 : 0.137
        let width = (1.61 * 0.62 * band + 0.082 * slip) / 1.62
        stamps[index].ends.x = end.x
        stamps[index].ends.y = end.y
        stamps[index].state = SIMD4(time,phase[wheel],slip,width)
    }

    private func record(_ now: Snapshot, pose: PBPose, seconds: Float, stage: Bool) -> Bool {
        defer { previous = now }
        guard let before = previous else { return true }
        let travel = simd_distance(before.position,now.position)
        let steps = now.ticks >= before.ticks ? now.ticks - before.ticks : 0
        if now.ticks < before.ticks || now.distance + 1e-5 < before.distance ||
            travel > min(2.5,0.04 + Float(steps)*(stage ? 0.42:0.2)) {
            newest = 0
            used = 0
            active = SIMD2(repeating: -1)
            phase = .zero
            return true
        }
        guard steps > 0 else { return false }
        guard before.grounded, now.grounded, steps < 60, travel > 0.001,
              abs(pose.speed) > 0.4, pose.blocked == 0 else {
            active = SIMD2(repeating: -1)
            return false
        }
        let slip = min(1,abs(Float(pose.steer))*1.4)
        add(0,from: before.left,to: now.left,time: seconds,slip: slip)
        add(1,from: before.right,to: now.right,time: seconds,slip: slip)
        return true
    }

    func encode(command: MTLCommandBuffer, pose: PBPose, hubs: [V3],
                kart: RaceKart? = nil, scale: Float = 1) throws -> MTLTexture {
        guard hubs.count >= 2 else { throw ParkContentError.invalid("Missing rear wheels") }
        let model = kart?.model ?? pose.model
        func hub(_ index: Int) -> Point {
            let p = model * SIMD4(hubs[index],1)
            return Point(p.x,p.z)/scale
        }
        let position = kart?.position ?? pose.position
        let center = Point(position.x,position.z)/scale
        let ticks = kart == nil ? pose.ticks : pose.ticks*2
        let snap = Snapshot(ticks:ticks, position:center, left:hub(0), right:hub(1),
                            grounded:pose.airborne==0 && pose.lift<0.01, distance:kart?.station ?? pose.distance)
        let seconds = Float(Double(ticks)/120)
        let changed = record(snap,pose:pose,seconds:seconds,stage:kart != nil)
        let anchor = (center * 32).rounded(.down) / 32
        // Game time stops on the map and while paused. A parked kart only
        // needs a refresh for gradual weathering, not once per display frame.
        if let lastDraw, !changed, anchor == origin, ticks >= lastDraw,
           used == 0 || ticks - lastDraw < 30 { return target }

        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = target
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,0)
        descriptor.colorAttachments[0].storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: descriptor) else {
            throw ParkContentError.invalid("Cannot encode the wheel impression pass")
        }
        encoder.label = "Tire history • 32 m square"
        encoder.setRenderPipelineState(pipeline)
        var view = SIMD4(anchor.x,anchor.y,seconds,0)
        encoder.setVertexBytes(&view,length: MemoryLayout<SIMD4<Float>>.stride,index: 1)
        let span = Point(repeating: 17)
        // Submit only overlapping groups. The draw reads at most 3 KiB per
        // group and clips individual out-of-window stamps in hardware.
        stamps.withUnsafeBufferPointer { records in
            guard let base = records.baseAddress else { return }
            for offset in 0..<used {
                let index = (newest + Self.capacity - offset) % Self.capacity
                let block = blocks[index]
                if seconds - block.lastTime > 1200 { break }
                guard (block.upper - anchor + span).min() >= 0,
                      (block.lower - anchor - span).max() <= 0 else { continue }
                encoder.setVertexBytes(base.advanced(by: index * Self.perBlock),
                                       length: block.count * MemoryLayout<Stamp>.stride, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: block.count)
            }
        }
        encoder.endEncoding()
        origin = anchor
        lastDraw = ticks
        return target
    }
}
