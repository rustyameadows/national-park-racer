import Metal
import simd

/// A single immutable set of meshes can serve two cameras at opposite ends of
/// a stage. Adaptive terrain is selected per view, including in the sun pass.
final class RidgeDraws {
    private typealias I4 = SIMD4<Int32>
    private struct Region {
        let bounds: I4
        let field: MTLBuffer
        let pitch: Int32
        let limits: [SIMD2<Float>]
        var columns: Int { Int(bounds.z-bounds.x)/1024 }
        func distance(_ eye: V3) -> Float {
            let b=V4(bounds)
            return min(min(eye.x-b.x,b.z-eye.x),min(eye.z-b.y,b.w-eye.z))
        }
    }
    private struct Range {
        let first, count, instance, quantity: Int
        let center, half: V3
        let mode: Int
        let near, far: Float
    }
    private struct Lake {
        let color,depth: MTLTexture
        let earth,models: MTLRenderPipelineState
    }
    private let lake: Lake?
    private let hill, hillDepth, surface, depth: MTLRenderPipelineState
    private let patch, vertices, indices, objects: MTLBuffer
    private let fabric: MTLTexture
    private let cells: [Range]
    private let areas: [Region]
    private let horizon: Region
    var instanceCount: Int { objects.length/64 }

    init(device: MTLDevice, library: MTLLibrary, content: ParkContent, ground: RidgeGround, samples: Int, fabric:MTLTexture) throws {
        self.fabric=fabric
        let m=ground.manifest
        let error=ParkContentError.invalid("Invalid mountain scene for "+m.code)
        func pipeline(_ vertex:String, shadow:Bool, mirror:Bool = false) throws -> MTLRenderPipelineState {
            let p=MTLRenderPipelineDescriptor()
            p.label=vertex
            p.vertexFunction=library.makeFunction(name:vertex)
            if !shadow {
                p.rasterSampleCount=mirror ? 1:samples
                p.colorAttachments[0].pixelFormat = .rgba16Float
                p.fragmentFunction=library.makeFunction(name:"ridgeColor")
            }
            p.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor:p)
        }
        if m.code == "ABBT" {
            func target(_ format:MTLPixelFormat) throws -> MTLTexture {
                let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:1280,height:720,mipmapped:false)
                spec.usage = format == .depth32Float ? [.renderTarget]:[.renderTarget,.shaderRead]
                spec.storageMode = .private
                guard let t=device.makeTexture(descriptor:spec) else { throw error }
                t.label="Abbott Lake reflection"
                return t
            }
            lake=try Lake(color:target(.rgba16Float),depth:target(.depth32Float),
                          earth:pipeline("ridgeHeight",shadow:false,mirror:true),
                          models:pipeline("ridgeModel",shadow:false,mirror:true))
        } else { lake=nil }
        hill=try pipeline("ridgeHeight",shadow:false)
        hillDepth=try pipeline("ridgeHeightDepth",shadow:true)
        surface=try pipeline("ridgeModel",shadow:false)
        depth=try pipeline("ridgeModelDepth",shadow:true)
        func upload(_ raw:UnsafeRawBufferPointer,_ label:String) throws -> MTLBuffer {
            guard raw.count>0, let buffer=device.makeBuffer(bytes:raw.baseAddress!,length:raw.count,options:.storageModeShared) else {throw error}
            buffer.label=m.code+" • "+label
            return buffer
        }
        func data(_ name:String,_ width:Int) throws -> Data {
            guard let block=m.geometry[name],block.size>0,block.size%width==0 else {throw error}
            return try content.load(block)
        }
        let v=try data("v",32),i=try data("i",4),o=try data("objects",64)
        vertices=try v.withUnsafeBytes { try upload($0,"vertices") }
        indices=try i.withUnsafeBytes {
            guard $0.bindMemory(to:UInt32.self).allSatisfy({ $0<v.count/32 }) else { throw error }
            return try upload($0,"triangles")
        }
        objects=try o.withUnsafeBytes { try upload($0,"instances") }
        cells=try data("rows",52).withUnsafeBytes {
            let a=$0.bindMemory(to:Float.self)
            guard a.allSatisfy({abs($0)<16777216}) else {throw error}
            var rows=[Range]()
            for j in stride(from:0,to:a.count,by:13) {
                let k=Int(a[j]),n=Int(a[j+1]),offset=Int(a[j+2]),amount=Int(a[j+3])
                guard k>=0,n>0,n%3==0,k+n<=i.count/4,offset>=0,amount>0,offset+amount<=o.count/64 else {throw error}
                rows.append(Range(first:k,count:n,instance:offset,quantity:amount,
                    center:V3(a[j+4],a[j+5],a[j+6]),half:V3(a[j+7],a[j+8],a[j+9]),
                    mode:Int(a[j+10]),near:a[j+11]*a[j+11],far:a[j+12]*a[j+12]))
            }
            return rows
        }
        var grid=[UInt16]()
        for z in 0..<32 {
            for x in 0..<32 {
                let a=UInt16(z*33+x)
                grid.append(contentsOf:[a,a+33,a+1,a+1,a+33,a+34])
            }
        }
        patch=try grid.withUnsafeBytes { try upload($0,"patch") }
        func region(_ bounds:I4,_ pitch:Int32,_ raw:UnsafeRawBufferPointer) throws -> Region {
            let step=1024/Int(pitch), cols=Int(bounds.z-bounds.x)/1024,rows=Int(bounds.w-bounds.y)/1024
            let stride=pitch==32 ? 1:2, length=(cols*step+1)*stride
            guard cols>0,rows>0,raw.count==length*(rows*step+1)*2 else {throw error}
            let h=raw.bindMemory(to:UInt16.self)
            var limits=[SIMD2<Float>]()
            for z in 0..<rows {
                for x in 0..<cols {
                    var lo=65535,hi=0
                    for j in 0...step {
                        let p=(z*step+j)*length+x*step*stride
                        for k in 0...step {
                            let y=Int(h[p+k*stride])
                            lo=min(lo,y)
                            hi=max(hi,y)
                        }
                    }
                    limits.append(SIMD2(Float(hi+lo-65536)/32,Float(hi-lo)/32+8))
                }
            }
            return try Region(bounds:bounds,field:upload(raw,"elevation"),pitch:pitch,limits:limits)
        }
        let x=Int32(m.horizon.x),z=Int32(m.horizon.z)
        horizon=try content.load(m.horizon.field).withUnsafeBytes { try region(I4(x,z,x+65536,z+65536),32,$0) }
        areas=try ground.areas.map { a in
            try a.pixels.withUnsafeBytes { try region(a.sheet.bounds,Int32(a.sheet.pitch),$0) }
        }
    }

    /// Mirror the current eye through the actual water plane. Both split
    /// views can reuse this target because each samples it before the next
    /// reflection is encoded on the same queue.
    func mirror(_ command:MTLCommandBuffer, clip:Matrix, eye:V3,
                encode:(MTLRenderCommandEncoder)->Void) throws -> MTLTexture? {
        guard let lake, eye.y > -0.49 else { return nil }
        let m=clip.transpose.columns
        for plane in [m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2] {
            if dot(plane,V4(24,-0.5,12,1))+dot(simd_abs(plane),V4(213,0.3,211,0))<0 { return nil }
        }
        let desc=MTLRenderPassDescriptor()
        desc.depthAttachment.texture=lake.depth
        desc.depthAttachment.loadAction = .clear
        desc.depthAttachment.storeAction = .dontCare
        desc.depthAttachment.clearDepth=0
        desc.colorAttachments[0].texture=lake.color
        desc.colorAttachments[0].loadAction = .clear
        desc.colorAttachments[0].storeAction = .store
        desc.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0)
        guard let pass=command.makeRenderCommandEncoder(descriptor:desc) else {
            throw ParkContentError.invalid("Abbott Lake reflection pass")
        }
        pass.label="Abbott Lake • reflected shore"
        encode(pass)
        pass.endEncoding()
        return lake.color
    }

    func draw(_ e:MTLRenderCommandEncoder, clip:Matrix, eye:V3, shadow:Bool, race:Bool, mirror:Bool = false) {
        e.setCullMode(.none)
        if !shadow {e.setFragmentTexture(fabric,index:12)}
        let m=clip.transpose.columns
        let planes=[m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2]
        let positive=planes.map { simd_abs($0) }
        func visible(_ p:V3,_ r:V3) -> Bool {
            let a=V4(p,1),b=V4(r,0)
            for i in 0..<6 where dot(planes[i],a)+dot(positive[i],b)<0 { return false }
            return true
        }

        let local=areas.max(by: { $0.distance(eye)<$1.distance(eye) })!
        e.setRenderPipelineState(mirror ? lake!.earth : shadow ? hillDepth:hill)
        // Adjacent 32×32 patches meet at the same parent triangle. The
        // far sheet shares the exact 1 km outer boundaries of the local one.
        func landscape(_ area:Region) {
            let b=area.bounds
            var tiles=[I4]()
            let far=area.pitch==32
            func add(_ x:Int32,_ z:Int32,_ pitch:Int32) {
                let r=Float(pitch*16)
                let d=max(abs(eye.x-Float(x)-r),abs(eye.z-Float(z)-r))-r
                if pitch>area.pitch && d<60*Float(pitch) {
                    let half=pitch/2,a=x+16*pitch,c=z+16*pitch
                    add(x,z,half);add(a,z,half);add(x,c,half);add(a,c,half)
                } else { tiles.append(I4(x,z,pitch,area.pitch)) }
            }
            if far {
                func skyline(_ x:Int32,_ z:Int32,_ pitch:Int32) {
                    let size=32*pitch, r=Float(size)/2
                    let a=local.bounds
                    if x>=a.x && z>=a.y && x+size<=a.z && z+size<=a.w {return}
                    let center=V3(Float(x)+r,0,Float(z)+r)
                    if !visible(center,V3(r+1,2049,r+1)) {return}
                    let dist=max(abs(center.x-eye.x),abs(center.z-eye.z))-r
                    let edge=x<=a.z && z<=a.w && x+size>=a.x && z+size>=a.y
                    if pitch>32 && (edge || dist<60*Float(pitch)) {
                        let step=size/2
                        skyline(x,z,pitch/2);skyline(x+step,z,pitch/2)
                        skyline(x,z+step,pitch/2);skyline(x+step,z+step,pitch/2)
                    } else {
                        let i=Int((x-b.x)/1024)+Int((z-b.y)/1024)*area.columns
                        let h=area.limits[i]
                        if pitch>32 || visible(V3(center.x,h.x,center.z),V3(r+1,h.y,r+1)) {
                            tiles.append(I4(x,z,pitch,32))
                        }
                    }
                }
                for z in stride(from:b.y,to:b.w,by:4096) {
                    for x in stride(from:b.x,to:b.z,by:4096) { skyline(x,z,128) }
                }
            } else {
                for (i,h) in area.limits.enumerated() {
                    let x=b.x+Int32(i%area.columns)*1024,z=b.y+Int32(i/area.columns)*1024
                    if visible(V3(Float(x+512),h.x,Float(z+512)),V3(513,h.y,513)) { add(x,z,32) }
                }
            }
            if tiles.isEmpty {return}
            var shape=I4(b.x,b.y,(b.z-b.x)/area.pitch+1,(b.w-b.y)/area.pitch+1)
            e.setVertexBuffer(area.field,offset:0,index:0)
            e.setVertexBytes(&shape,length:16,index:3)
            for j in stride(from:0,to:tiles.count,by:240) {
                let count=min(240,tiles.count-j)
                tiles.withUnsafeBufferPointer { e.setVertexBytes($0.baseAddress!+j,length:count*16,index:2) }
                e.drawIndexedPrimitives(type:.triangle,indexCount:6144,indexType:.uint16,indexBuffer:patch,indexBufferOffset:0,instanceCount:count)
            }
        }
        landscape(local)
        if !shadow || local.distance(eye)<128 { landscape(horizon) }
        e.setRenderPipelineState(mirror ? lake!.models : shadow ? depth:surface)
        e.setVertexBuffer(vertices,offset:0,index:0)
        e.setVertexBuffer(objects,offset:0,index:2)
        var start=0,count=0,base=0,instances=0
        func send() {
            if instances>0 {
                e.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:.uint32,indexBuffer:indices,
                    indexBufferOffset:start*4,instanceCount:instances,baseVertex:0,baseInstance:base)
            }
        }
        for item in cells {
            if (item.mode==1 && !race) || (item.mode==2 && race) { continue }
            if mirror && item.center.y+item.half.y < -0.5 { continue }
            let d=simd_distance_squared(item.center,eye)*(mirror && item.far>0 ? 1.9:1)
            if d<item.near || (item.far>0 && d>=item.far) || !visible(item.center,item.half) { continue }
            if item.first==start && count==item.count && item.instance==base+instances {
                instances+=item.quantity
            } else {
                send()
                start=item.first; count=item.count; base=item.instance; instances=item.quantity
            }
        }
        send()
    }
}
