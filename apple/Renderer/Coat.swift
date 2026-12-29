import Foundation
import Metal

/// Place the body guides once. The much smaller cheek and finger sets
/// follow the same facial morphs as the driver at every animated frame.
@MainActor
final class Coat {
    private let groom: Groom?
    let driver: Int

    init(device: MTLDevice, library: MTLLibrary, queue: MTLCommandQueue,
         content: ParkContent, pose: URL, driver: Int = 0, samples:Int = 1) throws {
        self.driver = driver
        let rig = try ParkGeometry.DriverRig(id: driver, content: content, pose: pose)
        if driver == 8, rig.actor.guides == 0, rig.actor.moving == 0 {
            groom = nil
        } else {
            groom = try Groom(device: device, library: library, queue: queue, content: content, rig: rig,samples:samples)
        }
    }

    func follow(_ encoder: MTLComputeCommandEncoder, frame: [Float]) {
        groom?.follow(encoder, frame: frame)
    }

    func draw(_ encoder: MTLRenderCommandEncoder, distance: Float, speed: Float, time: Float) {
        groom?.draw(encoder, distance: distance, speed: speed, time: time)
    }
}

@MainActor
private final class Groom {
    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private let roots: MTLBuffer
    private var transforms: [Float]
    private let inputs: [MTLBuffer]
    private let growth: MTLComputePipelineState
    private var counts: [UInt32]
    private let rows: Int
    private let guides, moving, driver: Int

    init(device: MTLDevice, library: MTLLibrary, queue: MTLCommandQueue,
         content: ParkContent, rig: ParkGeometry.DriverRig,samples:Int) throws {
        let actor = rig.actor, frame = rig.frame
        let name = actor.name
        guard (1...1_000_000).contains(actor.guides), (1...1_000_000).contains(actor.moving),
              let rootsBlock = actor.files.roots, let nap = actor.files.nap,
              rootsBlock.size >= 36, rootsBlock.size.isMultiple(of: 12),
              nap.size == actor.moving * 8
        else { throw ParkContentError.invalid("Missing fur data for " + name) }
        driver = frame.driver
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
        rows = actor.parts * 12
        guard rows * 4 <= 4096 else { throw ParkContentError.invalid("Coat rig exceeds the Metal constant limit") }
        transforms = frame.poses.flatMap { $0 }
        let table = try content.load(rootsBlock)
        let valid = table.withUnsafeBytes { (data: UnsafeRawBufferPointer) in
            let words = data.bindMemory(to: UInt32.self)
            guard words[0] == actor.guides, words[1] == actor.start, words[2] == frame.driver,
                  words[3] > 0, UInt64(words[3]) * UInt64(actor.guides) <= UInt32.max,
                  (1...2_000_000).contains(words[4]), words[6] == 0 else { return false }
            for i in stride(from: 6, to: words.count, by: 3) {
                guard words[i] < actor.guides, i == 6 || words[i] > words[i-3],
                      words[i+1] <= actor.opaque - 3, words[i+1].isMultiple(of: 3) else { return false }
            }
            return true
        }
        guard valid else { throw ParkContentError.invalid("Invalid fur assignment table") }
        inputs = [
            try upload(content.load(actor.files.vb), name + " part-local vertices"),
            try upload(content.load(actor.files.ib), name + " opaque triangles"),
            try upload(table, name + " surface assignments"),
            try upload(content.load(nap), name + " cheek and finger assignments"),
            try upload(content.load(rig.morph), name + " morph deltas"),
            try upload(frame.weights.withUnsafeBytes { Data($0) }, name + " expression")
        ]
        guard let output = device.makeBuffer(length: (guides + moving) * 16, options: .storageModePrivate),
              let grow = library.makeFunction(name: "growDriverCoat"),
              let vertex = library.makeFunction(name: "driverCoatVertex"),
              let fragment = library.makeFunction(name: "driverCoatFragment")
        else { throw ParkContentError.invalid("Could not create the coat buffers or shaders") }
        roots = output
        roots.label = name + " • body, cheek and finger fibres"

        let spec = MTLRenderPipelineDescriptor()
        spec.label = name + " • groomed fur"
        spec.vertexFunction = vertex
        spec.fragmentFunction = fragment
        spec.rasterSampleCount = samples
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

        growth = try device.makeComputePipelineState(function: grow)
        guard let command = queue.makeCommandBuffer(), let pass = command.makeComputeCommandEncoder() else {
            throw ParkContentError.invalid("Could not encode coat growth")
        }
        command.label = name + " • grow the recorded groom"
        pass.label = "Place fibres on painted triangles"
        pass.setComputePipelineState(growth)
        for (index, buffer) in inputs.enumerated() { pass.setBuffer(buffer, offset: 0, index: index) }
        pass.setBuffer(roots, offset: 0, index: 6)
        counts = [guides, moving, table.count / 12, actor.parts, actor.files.vb.size / 32,
                      actor.opaque, rig.morph.size / 32, frame.weights.count, rig.weightStart, 0].map(UInt32.init)
        counts.withUnsafeBytes { pass.setBytes($0.baseAddress!, length: $0.count, index: 7) }
        pass.dispatchThreads(MTLSize(width: guides + moving, height: 1, depth: 1),
                             threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        pass.endEncoding()
        // The same queue submits the scene after this command. No CPU wait or readback.
        command.commit()
        counts[9] = UInt32(guides)
    }

    func follow(_ pass: MTLComputeCommandEncoder, frame: [Float]) {
        // setBytes copies into the command buffer, keeping in-flight frames
        // independent. The private strand buffer is ordered on the same queue.
        transforms = frame
        pass.setComputePipelineState(growth)
        for index in 0..<5 { pass.setBuffer(inputs[index], offset: 0, index: index) }
        frame.withUnsafeBytes {
            pass.setBytes($0.baseAddress!.advanced(by: rows * 4), length: $0.count - rows * 4, index: 5)
        }
        pass.setBuffer(roots, offset: 0, index: 6)
        counts.withUnsafeBytes { pass.setBytes($0.baseAddress!, length: $0.count, index: 7) }
        pass.dispatchThreads(MTLSize(width: moving, height: 1, depth: 1),
                             threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
    }

    /// Call after drawing the driver while the rider's Frame is still at vertex
    /// index 1, and the two depth maps are bound at fragment texture 0 and 1.
    func draw(_ encoder: MTLRenderCommandEncoder, distance: Float, speed: Float, time: Float) {
        let d = distance * 1.62 // WebGPU's scene units, used for the LOD thresholds.
        guard d.isFinite, d <= 21 else { return }
        let close = d < 2.5
        let d2 = max(0.1, d * d)
        let bodyCount = Int(ceil(Float(guides) * min(1, 11 / d2)))
        let detailCount = d > 12 ? 0 : Int(ceil(Float(moving) * min(1, 8 / d2)))
        var motion = SIMD4<Float>(speed, time, close ? 1 : 0, Float(driver))
        encoder.pushDebugGroup("Driver coat")
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setCullMode(.none)
        encoder.setVertexBuffer(roots, offset: 0, index: 0)
        transforms.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: rows * 4, index: 2) }
        encoder.setVertexBytes(&motion, length: MemoryLayout<SIMD4<Float>>.stride, index: 3)
        // Emit consecutive triangles in the original strand order. One long
        // vertex stream lets a GPU thread group cover several short strands.
        let verticesPerStrand = close ? 9 : 3
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: verticesPerStrand * bodyCount)
        if detailCount > 0 {
            encoder.setVertexBufferOffset(guides * 16, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: verticesPerStrand * detailCount)
        }
        encoder.popDebugGroup()
    }
}
