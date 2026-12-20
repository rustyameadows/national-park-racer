import Foundation
import Metal

/// Maple's release groom. The current drive has one recorded expression, so
/// both the stationary roots and the morph-following fibres are expanded once
/// on the render queue. Their ribbons still follow the driver and wind live.
@MainActor
final class Coat {
    private struct Actor: Decodable {
        struct Files: Decodable { let vb, ib, roots, nap, morph: ParkBlock }
        let name: String
        let guides, moving, parts, start, opaque: Int
        let files: Files
    }
    private struct Cast: Decodable {
        enum Keys: CodingKey { case drivers }
        let maple: Actor

        init(from decoder: Decoder) throws {
            let cast = try decoder.container(keyedBy: Keys.self)
            var drivers = try cast.nestedUnkeyedContainer(forKey: .drivers)
            // Other drivers may omit the groom altogether.
            maple = try drivers.decode(Actor.self)
        }
    }
    private struct Pose: Decodable {
        let driver, version: Int
        let poses: [[Float]]
        let weights: [Float]
    }

    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private let roots, transforms: MTLBuffer
    private let guides, moving: Int

    init(device: MTLDevice, library: MTLLibrary, queue: MTLCommandQueue,
         content: ParkContent, pose: URL) throws {
        let decoder = JSONDecoder()
        let frame = try decoder.decode(Pose.self, from: Data(contentsOf: pose))
        let actor = try decoder.decode(Cast.self, from: content.manifest("cast")).maple
        guard actor.name == "Maple", actor.start == 0,
              frame.driver == 0, frame.version == 1, frame.poses.count == actor.parts,
              (1...4096).contains(actor.parts), (1...4096).contains(frame.weights.count),
              frame.poses.allSatisfy({ $0.count == 12 && $0.allSatisfy(\.isFinite) }),
              frame.weights.allSatisfy(\.isFinite),
              (1...1_000_000).contains(actor.guides), (1...1_000_000).contains(actor.moving),
              actor.files.roots.size >= 36, actor.files.roots.size.isMultiple(of: 12),
              actor.files.nap.size == actor.moving * 8,
              actor.files.vb.size.isMultiple(of: 32), actor.files.morph.size.isMultiple(of: 32),
              actor.opaque >= 3, actor.opaque <= actor.files.ib.size / 4
        else { throw ParkContentError.invalid("Maple's fur data does not match the recorded rig") }
        guides = actor.guides
        moving = actor.moving

        func upload(_ data: Data, _ label: String) throws -> MTLBuffer {
            let result = data.withUnsafeBytes { bytes -> MTLBuffer? in
                guard let base = bytes.baseAddress, !bytes.isEmpty else { return nil }
                return device.makeBuffer(bytes: base, length: bytes.count, options: .storageModeShared)
            }
            guard let result else { throw ParkContentError.invalid("Could not upload " + label) }
            result.label = label
            return result
        }
        transforms = try upload(frame.poses.flatMap { $0 }.withUnsafeBytes { Data($0) }, "Maple pose rows")
        let table = try content.load(actor.files.roots)
        let valid = table.withUnsafeBytes { (data: UnsafeRawBufferPointer) in
            let words = data.bindMemory(to: UInt32.self)
            guard words[0] == actor.guides, words[1] == 0, words[2] == 0,
                  words[3] > 0, UInt64(words[3]) * UInt64(actor.guides) <= UInt32.max,
                  words[4] == 1_000_000, words[6] == 0 else { return false }
            for i in stride(from: 6, to: words.count, by: 3) {
                guard words[i] < actor.guides, i == 6 || words[i] > words[i-3],
                      words[i+1] <= actor.opaque - 3, words[i+1].isMultiple(of: 3) else { return false }
            }
            return true
        }
        guard valid else { throw ParkContentError.invalid("Invalid Maple fur assignment table") }
        let inputs = [
            try upload(content.load(actor.files.vb), "Maple part-local vertices"),
            try upload(content.load(actor.files.ib), "Maple opaque triangles"),
            try upload(table, "Maple surface assignments"),
            try upload(content.load(actor.files.nap), "Maple cheek and finger assignments"),
            try upload(content.load(actor.files.morph), "Maple morph deltas"),
            try upload(frame.weights.withUnsafeBytes { Data($0) }, "Maple expression")
        ]
        guard let output = device.makeBuffer(length: (guides + moving) * 16, options: .storageModePrivate),
              let grow = library.makeFunction(name: "growMapleCoat"),
              let vertex = library.makeFunction(name: "mapleCoatVertex"),
              let fragment = library.makeFunction(name: "mapleCoatFragment")
        else { throw ParkContentError.invalid("Could not create the coat buffers or shaders") }
        roots = output
        roots.label = "Maple • body, cheek and finger fibres"

        let spec = MTLRenderPipelineDescriptor()
        spec.label = "Maple • groomed fur"
        spec.vertexFunction = vertex
        spec.fragmentFunction = fragment
        spec.colorAttachments[0].pixelFormat = .rgba16Float
        spec.depthAttachmentPixelFormat = .depth32Float
        pipeline = try device.makeRenderPipelineState(descriptor: spec)
        let state = MTLDepthStencilDescriptor()
        state.depthCompareFunction = .greater
        state.isDepthWriteEnabled = true
        guard let depth = device.makeDepthStencilState(descriptor: state) else {
            throw ParkContentError.invalid("Could not set up fur depth testing")
        }
        self.depth = depth

        let growth = try device.makeComputePipelineState(function: grow)
        guard let command = queue.makeCommandBuffer(), let pass = command.makeComputeCommandEncoder() else {
            throw ParkContentError.invalid("Could not encode coat growth")
        }
        command.label = "Maple • grow the recorded groom"
        pass.label = "Place fibres on painted triangles"
        pass.setComputePipelineState(growth)
        for (index, buffer) in inputs.enumerated() { pass.setBuffer(buffer, offset: 0, index: index) }
        pass.setBuffer(roots, offset: 0, index: 6)
        let counts = [guides, moving, table.count / 12, actor.parts, actor.files.vb.size / 32,
                      actor.opaque, actor.files.morph.size / 32, frame.weights.count].map(UInt32.init)
        counts.withUnsafeBytes { pass.setBytes($0.baseAddress!, length: $0.count, index: 7) }
        pass.dispatchThreads(MTLSize(width: guides + moving, height: 1, depth: 1),
                             threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        pass.endEncoding()
        // The same queue submits the scene after this command. No CPU wait or readback.
        command.commit()
    }

    /// Call after drawing Maple while the rider's Frame is still at vertex
    /// index 1, and the two depth maps are bound at fragment texture 0 and 1.
    func draw(_ encoder: MTLRenderCommandEncoder, distance: Float, speed: Float, time: Float) {
        let d = distance * 1.62 // WebGPU's scene units, used for the LOD thresholds.
        guard d.isFinite, d <= 21 else { return }
        let close = d < 2.5
        let d2 = max(0.1, d * d)
        let bodyCount = Int(ceil(Float(guides) * min(1, 11 / d2)))
        let detailCount = d > 12 ? 0 : Int(ceil(Float(moving) * min(1, 8 / d2)))
        var motion = SIMD4<Float>(speed, time, close ? 1 : 0, 0)
        encoder.pushDebugGroup("Maple • coat")
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setCullMode(.none)
        encoder.setVertexBuffer(roots, offset: 0, index: 0)
        encoder.setVertexBuffer(transforms, offset: 0, index: 2)
        encoder.setVertexBytes(&motion, length: MemoryLayout<SIMD4<Float>>.stride, index: 3)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: close ? 9 : 3, instanceCount: bodyCount)
        if detailCount > 0 {
            encoder.setVertexBufferOffset(guides * 16, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: close ? 9 : 3, instanceCount: detailCount)
        }
        encoder.popDebugGroup()
    }
}
