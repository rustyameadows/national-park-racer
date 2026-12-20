import Metal
import simd

@MainActor final class ForecastDraws {
    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    init(device:MTLDevice, library:MTLLibrary, samples:Int = 1) throws {
        let p = MTLRenderPipelineDescriptor()
        p.rasterSampleCount = samples
        p.vertexFunction = library.makeFunction(name:"weatherVertex")
        p.fragmentFunction = library.makeFunction(name:"weatherFragment")
        p.depthAttachmentPixelFormat = .depth32Float
        let color = p.colorAttachments[0]!
        color.pixelFormat = .rgba16Float
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .sourceAlpha
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.writeMask = [.red,.green,.blue]
        pipeline = try device.makeRenderPipelineState(descriptor:p)
        let d = MTLDepthStencilDescriptor()
        d.isDepthWriteEnabled = false
        d.depthCompareFunction = .greaterEqual
        guard let test = device.makeDepthStencilState(descriptor:d) else { throw ParkContentError.invalid("Weather depth") }
        depth = test
    }
    func draw(_ encoder:MTLRenderCommandEncoder,conditions:Conditions,race:RaceSession?,pose:PBPose) {
        let kind = conditions.phenomenon
        let count: Int
        switch kind {
        case 1: count = 12800
        case 2: count = 10500
        case 3,8,9: count = 5300
        case 5: count = 1100
        case 6: count = 7600
        default: count = 0
        }
        // The shader recycles a world-space volume as each camera travels.
        // Spray emitters use actual rear axles, including the other local kart.
        var sources = [V4]()
        if let race {
            for kart in race.karts where kart.visible && abs(kart.speed)>4 && kart.pose.airborne == 0 {
                let scale = V3(kart.model.columns.0.x,kart.model.columns.0.y,kart.model.columns.0.z)
                let back = V3(kart.model.columns.2.x,kart.model.columns.2.y,kart.model.columns.2.z)
                sources.append(V4(kart.position,Float(kart.speed)))
                sources.append(V4(normalize(scale),0))
                sources.append(V4(normalize(back),0))
            }
        } else if abs(pose.speed)>1 && pose.airborne == 0 {
            let a = Float(pose.heading)
            sources = [V4(pose.position,Float(abs(pose.speed))*2.6),V4(cos(a),0,sin(a),0),V4(-sin(a),0,cos(a),0)]
        }
        guard count > 0 else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setCullMode(.none)
        var first = UInt32(count)
        encoder.setVertexBytes(&first,length:4,index:2)
        let extra = kind == 5 ? 0 : sources.count/3*112
        if sources.isEmpty { sources.append(.zero) }
        sources.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!,length:$0.count,index:3) }
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:count+extra)
    }
}
