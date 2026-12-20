import MetalKit
import simd

private struct Frame {
    var viewProjection: Matrix
    var inverseViewProjection: Matrix
    var sunView: Matrix
    var closeView: Matrix
    var model: Matrix
    var eye, sun, kart, motion: V4
    var leftRear, rightRear, leftFront, rightFront: V4
}

private struct GPUScene {
    let vertex, index: MTLBuffer
    let count: Int
    let patches: [MeshPatch]

    init(_ device: MTLDevice, _ mesh: SceneMesh, name: String) throws {
        guard !mesh.vertices.isEmpty, !mesh.indices.isEmpty,
              let vertex = mesh.vertices.withUnsafeBytes({ bytes in
                  device.makeBuffer(bytes: bytes.baseAddress!,length: bytes.count,options: .storageModeShared)
              }),
              let index = mesh.indices.withUnsafeBytes({ bytes in
                  device.makeBuffer(bytes: bytes.baseAddress!,length: bytes.count,options: .storageModeShared)
              }) else { throw ParkContentError.invalid("Could not upload \(name)") }
        vertex.label = name + " vertices"
        index.label = name + " indices"
        self.vertex = vertex
        self.index = index
        count = mesh.indices.count
        patches = mesh.patches
    }

    func draw(_ encoder: MTLRenderCommandEncoder, _ frame: inout Frame, clip: Matrix) {
        encoder.setVertexBuffer(vertex, offset: 0, index: 0)
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 1)
        func range(_ start: Int, _ length: Int) {
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: length, indexType: .uint32,
                                          indexBuffer: index, indexBufferOffset: start*4)
        }
        if patches.isEmpty { range(0,count); return }
        let m = clip.transpose.columns
        let planes = [m.3+m.0, m.3-m.0, m.3+m.1, m.3-m.1, m.2, m.3-m.2]
        var begin = 0, end = 0
        for patch in patches {
            let point = V4(patch.center,1)
            let bounds = V4(patch.extent+0.2,0)
            if planes.contains(where: { dot($0,point) + dot(simd_abs($0),bounds) < 0 }) { continue }
            if patch.start != end {
                if end > begin { range(begin, end-begin) }
                begin = patch.start
            }
            end = patch.start+patch.count
        }
        if end > begin { range(begin,end-begin) }
    }
}

@MainActor
final class Renderer {
    static let format = MTLPixelFormat.bgra8Unorm_srgb
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let shaded, sky, depthOnly: MTLRenderPipelineState
    private let shadowState, skyState, depthState: MTLDepthStencilState
    private let shadows, contact, stone, loom, leaves, signs: MTLTexture
    private let landscape, maple: GPUScene
    private let hubs: [V3]
    private let frames = DispatchSemaphore(value: 3)

    init(device: MTLDevice, assets: DriveAssets) throws {
        guard MemoryLayout<MeshVertex>.stride == 64, MemoryLayout<MeshVertex>.offset(of: \.uv) == 56,
              MemoryLayout<Frame>.stride == 448,
              let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary()
        else { throw ParkContentError.invalid("Metal library or buffer layout is invalid") }
        self.device = device
        self.queue = queue
        queue.label = "Parkbound"
        func pipeline(_ vertex: String, _ fragment: String? = nil) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.label = vertex
            p.vertexFunction = library.makeFunction(name:vertex)
            if let fragment {
                p.fragmentFunction = library.makeFunction(name:fragment)
                p.colorAttachments[0].pixelFormat = Renderer.format
            }
            p.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor:p)
        }
        func depth(_ compare: MTLCompareFunction, write: Bool = true) throws -> MTLDepthStencilState {
            let state = MTLDepthStencilDescriptor()
            state.isDepthWriteEnabled = write
            state.depthCompareFunction = compare
            guard let result = device.makeDepthStencilState(descriptor:state) else {
                throw ParkContentError.invalid("Could not configure depth testing")
            }
            return result
        }
        func map(_ size: Int, _ name: String) throws -> MTLTexture {
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:size,height:size,mipmapped:false)
            spec.usage = [.shaderRead,.renderTarget]
            spec.storageMode = .private
            guard let result = device.makeTexture(descriptor:spec) else { throw ParkContentError.invalid(name) }
            result.label = name
            return result
        }
        func pattern(_ data: Data, _ name: String) throws -> MTLTexture {
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:1024,height:1024,mipmapped:true)
            spec.usage = .shaderRead
            spec.storageMode = .shared
            guard let result = device.makeTexture(descriptor:spec), let command = queue.makeCommandBuffer(),
                  let blit = command.makeBlitCommandEncoder() else { throw ParkContentError.invalid(name) }
            result.label = name
            data.withUnsafeBytes {
                result.replace(region:MTLRegionMake2D(0,0,1024,1024),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:4096)
            }
            blit.generateMipmaps(for:result)
            blit.endEncoding()
            command.commit()
            return result
        }
        shaded = try pipeline("parkVertex","parkFragment")
        sky = try pipeline("skyVertex","skyFragment")
        depthOnly = try pipeline("shadowVertex")
        shadowState = try depth(.less)
        depthState = try depth(.greater)
        skyState = try depth(.greaterEqual,write:false)
        shadows = try map(2048,"Granite and sun")
        contact = try map(1024,"Kart contact")
        stone = try pattern(assets.stone,"Desert mineral")
        loom = try pattern(assets.loom,"Driver weave")
        leaves = try MTKTextureLoader(device:device).newTexture(data:assets.leaves,options:[.SRGB:false,.generateMipmaps:true])
        signs = try MTKTextureLoader(device:device).newTexture(data:assets.signs,options:[.SRGB:true,.generateMipmaps:true,.origin:MTKTextureLoader.Origin.topLeft])
        landscape = try GPUScene(device,assets.terrain,name:"Skull Rock")
        maple = try GPUScene(device,assets.maple,name:"Maple")
        hubs = assets.maple.hubs
    }

    private func uniforms(pose: PBPose, camera: Chase, ground: SkullRockGround, aspect: Float) -> Frame {
        let (eye,view) = camera.view(pose,ground:ground)
        let projection = perspective(aspect:aspect,fov:0.82+Float(abs(pose.speed))*0.0035)
        let clip = projection*view
        let sun = normalize(V3(-0.87751,0.43048,0.21134))
        let p = pose.position
        let model = pose.model
        func hub(_ i: Int, _ elevation: Double) -> V4 {
            let h = hubs[i]
            let rest = (model * V4(h.x,0,h.z,1)).y
            let movement = pose.airborne == 0 ? min(0.042,max(-0.05,Float(elevation-46)-rest)) : 0
            return V4(h,movement)
        }
        return Frame(viewProjection:clip, inverseViewProjection:clip.inverse,
                     sunView:sunlight(p,sun:sun,radius:35), closeView:sunlight(p,sun:sun,radius:2.4),
                     model:matrix_identity_float4x4, eye:V4(eye,1),sun:V4(sun,0),
                     kart:V4(p,1),motion:V4(Float(pose.spinDistance),Float(pose.steer),Float(pose.charge),0),
                     leftRear:hub(0,pose.wheelRL),rightRear:hub(1,pose.wheelRR),
                     leftFront:hub(2,pose.wheelFL),rightFront:hub(3,pose.wheelFR))
    }

    @discardableResult
    func render(pose: PBPose, camera: Chase, ground: SkullRockGround, descriptor: MTLRenderPassDescriptor,
                drawable: CAMetalDrawable? = nil) throws -> MTLCommandBuffer? {
        if drawable != nil && frames.wait(timeout:.now()) != .success { return nil }
        var committed = false
        defer { if drawable != nil && !committed { frames.signal() } }
        guard let color = descriptor.colorAttachments[0].texture,
              let command = queue.makeCommandBuffer() else { throw ParkContentError.invalid("Metal command buffer") }
        command.label = "Skull Rock drive"
        var f = uniforms(pose:pose,camera:camera,ground:ground,aspect:Float(color.width)/Float(color.height))
        var rider = f
        rider.model = pose.model
        for (index, target) in [shadows,contact].enumerated() {
            let pass = MTLRenderPassDescriptor()
            pass.depthAttachment.texture = target
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .store
            guard let encoder = command.makeRenderCommandEncoder(descriptor:pass) else {
                throw ParkContentError.invalid("Metal shadow encoder")
            }
            encoder.label = target.label
            encoder.setRenderPipelineState(depthOnly)
            encoder.setDepthStencilState(shadowState)
            encoder.setDepthBias(0.000005,slopeScale:1.25,clamp:0.001)
            var close = UInt32(index)
            encoder.setVertexBytes(&close,length:4,index:2)
            if index == 0 { landscape.draw(encoder,&f,clip:f.sunView) }
            maple.draw(encoder,&rider,clip:f.closeView)
            encoder.endEncoding()
        }
        descriptor.depthAttachment.clearDepth = 0
        descriptor.depthAttachment.loadAction = .clear
        descriptor.depthAttachment.storeAction = .dontCare
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        guard let pass = command.makeRenderCommandEncoder(descriptor:descriptor) else {
            throw ParkContentError.invalid("Metal scene encoder")
        }
        pass.label = "Afternoon • Skull Rock"
        pass.setFragmentBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
        for (i, texture) in [shadows,contact,stone,loom,leaves,signs].enumerated() {
            pass.setFragmentTexture(texture,index:i)
        }
        pass.setRenderPipelineState(shaded)
        pass.setDepthStencilState(depthState)
        landscape.draw(pass,&f,clip:f.viewProjection)
        maple.draw(pass,&rider,clip:f.viewProjection)
        pass.setDepthStencilState(skyState)
        pass.setRenderPipelineState(sky)
        pass.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        pass.endEncoding()
        if let drawable {
            command.present(drawable)
            command.addCompletedHandler { [frames] _ in frames.signal() }
        }
        command.commit()
        committed = true
        return command
    }
}
