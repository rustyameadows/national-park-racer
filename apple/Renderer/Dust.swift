import Metal
import simd

/// A short history of actual rear tire contacts. As in particles.js, the
/// simulation clock determines when each sample is born, even on a 120 Hz display.
@MainActor
final class Dust {
    private struct Contact {
        var origin: V4   // local park metres, low 16 bits of birth tick
        var drift: V4    // velocity xz, signed wheel intensity, launch or impact
    }
    private var previous: PBPose?
    private var contacts: [Contact] = []
    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState

    init(device: MTLDevice, library: MTLLibrary, samples:Int = 1) throws {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.rasterSampleCount = samples
        descriptor.label = "Skull Rock • suspended sand and grit"
        descriptor.vertexFunction = library.makeFunction(name: "dustVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "dustFragment")
        descriptor.depthAttachmentPixelFormat = .depth32Float
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = .rgba16Float
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.sourceAlphaBlendFactor = .one
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        let test = MTLDepthStencilDescriptor()
        test.depthCompareFunction = .greater
        test.isDepthWriteEnabled = false
        guard let depth = device.makeDepthStencilState(descriptor: test) else {
            throw ParkContentError.invalid("Cannot create the wheel dust depth test")
        }
        self.depth = depth
        contacts.reserveCapacity(120)
    }

    private func record(_ pose: PBPose, hubs: [V3], ground: SkullRockGround) {
        defer { previous = pose }
        guard let old = previous, hubs.count >= 2, pose.ticks >= old.ticks,
              pose.ticks - old.ticks <= 30, pose.distance >= old.distance,
              simd_distance(pose.position, old.position) <= 0.06 + 0.24 * Float(pose.ticks - old.ticks)
        else {
            contacts.removeAll(keepingCapacity: true)
            return
        }
        guard pose.ticks > old.ticks else { return }
        let now = UInt16(truncatingIfNeeded: pose.ticks)
        contacts.removeAll { now &- UInt16($0.origin.w) >= 120 }
        guard pose.airborne == 0, pose.lift < 0.01 else { return }

        let dt = Double(pose.ticks - old.ticks) / 120
        let speed = abs(pose.speed)
        let acceleration = (speed - abs(old.speed)) / dt
        let launch = min(1, max(0, acceleration / 8)) * max(0, 1 - speed / 5) * min(1, speed / 1.1)
        let spin = min(20, abs(pose.spinDistance - old.spinDistance) / dt)
        let pace = min(1, max(0, (spin - 0.7) / 16))
        let skid = min(1, abs(pose.steer) * speed * 0.12)
        let kick = max(launch, pose.landing)
        let strength = min(1, pace + kick * 0.78 + skid * 0.18)
        guard strength > 0.025 else { return }

        // Each rear wheel emits at most once per two physics ticks. Even at
        // maximum density the full one-second history fits in setVertexBytes.
        let start = old.airborne == 0 ? old.ticks + 1 : pose.ticks
        let deltaYaw = remainder(pose.heading - old.heading, 2 * Double.pi)
        for tick in start...pose.ticks where tick.isMultiple(of: 2) {
            let t = Double(tick - old.ticks) / Double(pose.ticks - old.ticks)
            let x = old.x + (pose.x - old.x) * t, z = old.z + (pose.z - old.z) * t
            let yaw = old.heading + deltaYaw * t
            let s = sin(yaw), c = cos(yaw)
            let velocity = (pose.speed < 0 ? -1.0 : 1.0) * max(0.1, speed)
            for wheel in 0...1 {
                let hub = hubs[wheel]
                let px = x + c * Double(hub.x) - s * Double(hub.z)
                let pz = z + s * Double(hub.x) + c * Double(hub.z)
                let last = wheel == 0 ? old.wheelRL : old.wheelRR
                let current = wheel == 0 ? pose.wheelRL : pose.wheelRR
                let height = last + (current - last) * t
                let bed = ground.altitude(x: px, z: pz)
                guard bed.isFinite else { continue }
                let amount: Double
                switch ground.surface(x: px, z: pz) {
                case 2, 3, 5: amount = 0.045 * skid
                case 4: continue
                case 6: amount = 0.76
                default: amount = 1
                }
                // The material atlas describes the bed below a rock crown.
                let loose = height > bed + 0.07 ? 0.10 + 0.50 * pose.landing : 1
                let energy = strength * amount * loose
                var bits = UInt32(truncatingIfNeeded: tick) &* 0x9e3779b9 &+ UInt32(wheel) &* 0x1b873593
                bits = (bits ^ (bits >> 16)) &* 0x7feb352d
                let chance = Double(bits >> 8) / 16_777_216
                guard energy > 0.01, chance < energy * 1.12 else { continue }
                let side = (hub.x < 0) == (velocity > 0) ? -1.0 : 1.0
                let origin = V4(Float(px - 10320),Float(height - 46),Float(pz - 1800),Float(tick & 65535))
                let drift = V4(Float(s * velocity),Float(-c * velocity),Float(side * energy),Float(kick))
                contacts.append(Contact(origin: origin, drift: drift))
            }
        }
    }

    func draw(_ encoder: MTLRenderCommandEncoder, pose: PBPose, hubs: [V3], ground: SkullRockGround) {
        record(pose, hubs: hubs, ground: ground)
        guard !contacts.isEmpty else { return }
        var now = UInt32(truncatingIfNeeded: pose.ticks)
        encoder.pushDebugGroup("Wheel dust")
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setCullMode(.none)
        contacts.withUnsafeBytes {
            encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 0)
        }
        encoder.setVertexBytes(&now, length: MemoryLayout<UInt32>.size, index: 2)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 18, instanceCount: contacts.count)
        encoder.popDebugGroup()
    }
}
