import Metal
import simd

/// Resident packed pages, with one visible resolution per formation. Static
/// placements are shared by the light pass and the camera pass.
@MainActor final class ExploreDraws {
    private struct Tile {
        let vb, ib: MTLBuffer
        let rows: [ExploreLandscape.Row]
        let bits, layer: Int
    }
    private let shaded, shadow, glass: MTLRenderPipelineState
    private let district, districtDepth: MTLRenderPipelineState?
    private let objects: MTLBuffer
    private let exposure: MTLBuffer?
    private let field, trail: MTLTexture?
    private let tiles: [Tile]
    private let zones: [ExploreLandscape.Zone]
    private let extent: V4
    private let walk: Bool
    private let finds: FindDraws?
    private let crowns: [[[Int]]]

    init(device: MTLDevice, library: MTLLibrary, landscape: ExploreLandscape) throws {
        func upload(_ data: Data) throws -> MTLBuffer {
            guard let buffer = data.withUnsafeBytes({ ptr in
                device.makeBuffer(bytes:ptr.baseAddress!,length:ptr.count,options:.storageModeShared)
            }) else { throw ParkContentError.invalid("Explore buffer allocation") }
            return buffer
        }
        func raster(_ bytes: Data, side: Int, components: Int) throws -> MTLTexture {
            let s = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:components == 1 ? .r8Unorm:.rgba8Unorm,
                width:side,height:side,mipmapped:false)
            s.usage = .shaderRead
            s.storageMode = .shared
            guard bytes.count == side*side*components, let t = device.makeTexture(descriptor:s)
            else { throw ParkContentError.invalid("Explore survey texture") }
            bytes.withUnsafeBytes { t.replace(region:MTLRegionMake2D(0,0,side,side),mipmapLevel:0,
                withBytes:$0.baseAddress!,bytesPerRow:side*components) }
            return t
        }
        func pipe(_ vertex: String, _ fragment: String, depthOnly: Bool = false, blend: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.label = vertex + " • " + fragment
            d.vertexFunction = library.makeFunction(name:vertex)
            d.fragmentFunction = library.makeFunction(name:fragment)
            d.depthAttachmentPixelFormat = .depth32Float
            if !depthOnly { d.colorAttachments[0].pixelFormat = .rgba16Float }
            if blend {
                let a = d.colorAttachments[0]!
                a.isBlendingEnabled = true
                a.sourceRGBBlendFactor = .sourceAlpha
                a.destinationRGBBlendFactor = .oneMinusSourceAlpha
                a.writeMask = [.red,.green,.blue]
            }
            return try device.makeRenderPipelineState(descriptor:d)
        }
        zones = landscape.zones
        walk = landscape.isWalk
        shaded = try walk ? pipe("raceVertex","visitFragment") : pipe("visitRock","parkFragment")
        district = try walk && landscape.index == 0 ? pipe("surveyWalk","visitFragment"):nil
        districtDepth = try walk && landscape.index == 0 ? pipe("surveyWalkDepth","raceCutout",depthOnly:true):nil
        shadow = try walk ? pipe("raceDepth","raceCutout",depthOnly:true) : pipe("visitDepth","canopyMask",depthOnly:true)
        glass = try pipe("visitRock","glassFragment",blend:true)
        objects = try upload(landscape.objects)
        exposure = try landscape.exposure.map(upload)
        field = try landscape.field.map { try raster($0,side:Int(landscape.extent.z)*2,components:4) }
        trail = try landscape.trail.map { try raster($0,side:2048,components:1) }
        extent = landscape.extent
        crowns = landscape.crowns
        tiles = try landscape.meshes.map { mesh in
            try Tile(vb:upload(mesh.vb),ib:upload(mesh.ib),rows:mesh.rows,bits:mesh.bits,layer:mesh.layer)
        }.sorted { $0.layer < $1.layer }
        if walk, let resident=tiles.first {
            finds=try FindDraws(device,library,vb:resident.vb,ib:resident.ib,rows:landscape.finder,samples:1)
        } else {finds=nil}
    }

    func draw(_ encoder: MTLRenderCommandEncoder, clip: Matrix, eye: V3, shadows: Bool,
              glass: Bool = false, explore: ExploreSession? = nil, country:RegionDraws? = nil) {
        if glass && walk {
            if let explore { props(encoder,explore,eye,accents:true) }
            return
        }
        if walk,let country,country.active,let district,let districtDepth {
            country.bindWalk(encoder)
            encoder.setRenderPipelineState(shadows ? districtDepth:district)
        } else {
            if walk && !shadows {
                var placeholder=(V4.zero,V4.zero,V4.zero)
                encoder.setFragmentBytes(&placeholder,length:48,index:8)
                encoder.setFragmentTexture(self.field,index:15)
            }
            encoder.setRenderPipelineState(shadows ? shadow : glass ? self.glass : shaded)
        }
        encoder.setCullMode(.none)
        encoder.setVertexBuffer(objects,offset:0,index:3)
        if let exposure, !shadows {
            var sizes = SIMD2(UInt32(objects.length/64),UInt32(exposure.length))
            var box = extent
            encoder.setVertexBuffer(exposure,offset:0,index:4)
            encoder.setVertexBytes(&sizes,length:8,index:5)
            encoder.setFragmentBytes(&box,length:16,index:6)
            encoder.setFragmentTexture(field,index:13)
            encoder.setFragmentTexture(trail,index:14)
        }
        let m = clip.transpose.columns
        let planes = [m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2]
        let absolute = planes.map { simd_abs($0) }
        let detail = zones.map { $0.detailed(at:eye) }
        var drawn = Set<Int>()
        for tile in tiles {
            if glass && tile.layer != 2 { continue }
            var bound = false
            for r in tile.rows {
                if walk && country != nil && r.kind==0 { continue }
                if walk && r.group >= 0 && detail[r.group] != (tile.layer != 2) { continue }
                if glass != (r.kind == 11) { continue }
                if shadows && (r.kind == 0 || r.kind >= 11) { continue }
                let distance = simd_distance_squared(eye,r.center)
                if r.kind == 2 && !walk {
                    if drawn.contains(r.group) || (tile.layer<2 && distance>r.far*r.far) { continue }
                } else if distance < r.near*r.near || (r.far>0 && distance>r.far*r.far) { continue }
                let limit: Float
                switch r.kind {
                case 0,13: limit = 10000
                case 1: limit = walk || country != nil ? .infinity:725
                case 2: limit = 485
                case 4: limit = 232
                case 7: limit = 40
                case 8: limit = 375
                case 9: limit = 92
                case 10: limit = 115
                default: limit = 260
                }
                let boundDistance = limit + r.extent.sum()
                if distance > boundDistance*boundDistance { continue }
                let point = V4(r.center,1), bounds = V4(r.extent+0.23,0)
                var visible = true
                for j in 0..<6 where dot(planes[j],point)+dot(absolute[j],bounds)<0 { visible = false; break }
                if !visible { continue }
                if !bound { encoder.setVertexBuffer(tile.vb,offset:0,index:0); bound = true }
                if !walk && r.kind == 2 && tile.layer<2 { drawn.insert(r.group) }
                var count = r.count, start = r.start, base = r.base
                if walk && crowns.indices.contains(r.crown) {
                    let levels = crowns[r.crown]
                    let d = sqrt(distance)-max(r.extent.x,r.extent.z)
                    let tier = d<22 && !shadows ? 0 : d<64 ? 1:2
                    if levels.indices.contains(tier) {
                        let lod = levels[tier]
                        count = lod[0]; start = lod[1]; base = lod[2]
                    }
                }
                encoder.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:tile.bits==16 ? .uint16:.uint32,
                    indexBuffer:tile.ib,indexBufferOffset:start*(tile.bits/8),instanceCount:r.instances,
                    baseVertex:base,baseInstance:r.first)
            }
        }
        if walk && !shadows, let explore { props(encoder,explore,eye,accents:false) }
    }

    func props(_ encoder: MTLRenderCommandEncoder, _ s: ExploreSession, _ eye: V3, accents: Bool) {
        finds?.props(encoder,s,eye,accents:accents)
    }
}

/// The twelve belongings, request rings and hand-in burst are shared
/// across all parks. Blue Ridge needs only the small subset of the walk
/// mesh containing these props. Keep the mountain draws multisampled.
@MainActor final class FindDraws {
    private struct Prop {
        var model: Matrix
        var info: V4
    }
    private let item,glow: MTLRenderPipelineState
    private let vb,ib: MTLBuffer
    private let finder: [[Int]]
    private let shelfLift: [Float]

    convenience init(_ device:MTLDevice,_ library:MTLLibrary,content:ParkContent,samples:Int) throws {
        struct Source:Decodable {
            let files:[String:ParkBlock],finder:[[Int]]
        }
        let error=ParkContentError.invalid("Lost & Found geometry")
        let items=try JSONDecoder().decode(Source.self,from:content.manifest("JOTR-walk"))
        guard items.finder.count==15,let vertices=items.files["vb"],let indices=items.files["ib"],
              vertices.size<=96*1024*1024,indices.size<=48*1024*1024 else { throw error }
        let source=try content.load(vertices), ids=try content.load(indices)
        var v=Data(), i=Data(),rows=[[Int]]()
        try ids.withUnsafeBytes { bytes in
            let all=bytes.bindMemory(to:UInt32.self)
            for row in items.finder {
                guard row.count==4,row[2]>=0,row[1]>0,row[2]<=all.count-row[1],
                      row[3]>=0,row[3]<source.count/32 else {throw error}
                let slice=all[row[2]..<row[2]+row[1]]
                let count=Int(slice.max() ?? 0)+1
                guard count<=source.count/32-row[3],v.count+count*32<16*1024*1024 else {throw error}
                rows.append([row[0],row[1],i.count/4,v.count/32])
                v.append(source[row[3]*32..<(row[3]+count)*32])
                i.append(ids[row[2]*4..<(row[2]+row[1])*4])
            }
        }
        func buffer(_ d:Data) throws -> MTLBuffer {
            guard let result=d.withUnsafeBytes({ device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared) }) else {throw error}
            return result
        }
        try self.init(device,library,vb:buffer(v),ib:buffer(i),rows:rows,samples:samples)
    }

    init(_ device:MTLDevice,_ library:MTLLibrary,vb:MTLBuffer,ib:MTLBuffer,rows:[[Int]],samples:Int) throws {
        self.vb=vb
        self.ib=ib
        finder=rows
        func pipeline(_ name:String,blend:Bool) throws -> MTLRenderPipelineState {
            let d=MTLRenderPipelineDescriptor()
            d.label="Find • "+name
            d.vertexFunction=library.makeFunction(name:"visitItem")
            d.fragmentFunction=library.makeFunction(name:name)
            d.rasterSampleCount=samples
            d.depthAttachmentPixelFormat = .depth32Float
            let a=d.colorAttachments[0]!
            a.pixelFormat = .rgba16Float
            if blend {
                a.isBlendingEnabled=true
                a.sourceRGBBlendFactor = .sourceAlpha
                a.destinationRGBBlendFactor = .oneMinusSourceAlpha
                a.writeMask = [.red,.green,.blue]
            }
            return try device.makeRenderPipelineState(descriptor:d)
        }
        item=try pipeline("visitTreasure",blend:false)
        glow=try pipeline("visitMarker",blend:true)
        let ids=ib.contents().assumingMemoryBound(to:UInt32.self)
        let vertices=vb.contents().assumingMemoryBound(to:Float.self)
        shelfLift=rows.prefix(12).map { row in
            var low:Float=0
            for i in row[2]..<(row[2]+row[1]) {
                low=min(low,vertices[(row[3]+Int(ids[i]))*8+1])
            }
            return -low*0.65
        }
    }

    func props(_ encoder: MTLRenderCommandEncoder, _ s: ExploreSession, _ eye: V3, accents: Bool) {
        guard s.localFinds, !s.touring, finder.count == 15 else { return }
        encoder.setRenderPipelineState(accents ? glow:item)
        encoder.setVertexBuffer(vb,offset:0,index:0)
        let time = Float(s.clock)
        func place(_ kind: Int, _ model: Matrix, _ info: V4 = .zero) {
            let row = finder[kind]
            var prop = Prop(model:model,info:info)
            encoder.setVertexBytes(&prop,length:MemoryLayout<Prop>.stride,index:6)
            encoder.drawIndexedPrimitives(type:.triangle,indexCount:row[1],indexType:.uint32,
                indexBuffer:ib,indexBufferOffset:row[2]*4,instanceCount:1,baseVertex:row[3],baseInstance:0)
        }
        func anchor(_ p: SIMD2<Double>) -> V3 { V3(Float(p.x),Float(s.height(p)),Float(p.y)) }
        func marker(_ id: Int, _ p: SIMD2<Double>, _ bonus: Bool) {
            let root = anchor(p)
            let dx = anchor(p+SIMD2(0.64,0))-anchor(p-SIMD2(0.64,0))
            let dz = anchor(p+SIMD2(0,0.64))-anchor(p-SIMD2(0,0.64))
            let up = normalize(cross(dz,dx)), right = normalize(dx)
            let model = Matrix(V4(right,0),V4(up,0),V4(cross(right,up),0),V4(root+V3(0,0.042,0),1))
            place(id,model,V4(time,bonus ? 1:0,0,id == 13 ? 1.42:0.78))
        }
        let up = V3(0,1,0)
        for i in s.nearby {
            let p = s.point(i), k = s.kind(i)
            if accents { marker(12,p,k==s.request && !s.requested); continue }
            var root = anchor(p)
            root.y += 0.652+0.075*sin(time*2.84+Float(i))
            let yaw = atan2(eye.x-root.x,eye.z-root.z)+0.31*sin(time*1.7+Float(i))
            var model = translation(root)*rotation(yaw,up)
            model *= rotation(0.08*sin(time*2.2),V3(1,0,0))
            model *= rotation(0.075*cos(time*1.9),V3(0,0,1))
            place(k,model)
        }
        if accents {
            if (s.book.bag > 0 || s.target == ExploreSession.desk) && simd_distance(s.window,s.position)<75 {
                marker(13,s.window,true)
            }
            if s.eventAge < 0.86, !s.notice.hasPrefix("Reached"), !s.notice.hasPrefix("Trail") {
                place(14,translation(anchor(s.eventPoint)+V3(0,0.7,0)),V4(Float(s.eventAge),1,1,1))
            }
            return
        }
        if let k = s.lastFind, s.eventAge < 0.41 {
            let u = Float(s.eventAge/0.41)
            let start = anchor(s.eventPoint)+V3(0,0.66,0), end = anchor(s.position)+V3(0,0.85,0)
            let p = start+(end-start)*u+V3(0,sin(.pi*u)*0.48,0)
            let size = max(0.01,1-u*u)
            place(k,translation(p)*rotation(3.5*u,up)*Matrix(diagonal:V4(size,size,size,1)))
        }
        if simd_distance(s.post,s.position)<55 && !s.book.shelf.isEmpty {
            let face = s.outward, side = SIMD2(face.y,-face.x)
            var base = s.ground.ridge?.manifest.outpost.shelf ?? s.height(s.post)
            for a in [-1.0,0,1] where s.ground.ridge == nil {
                for b in [-1.0,0,1] { base = max(base,s.height(s.post+side*(2.1*a)+face*(1.48*b))) }
            }
            for (slot,k) in s.book.shelf.enumerated() {
                let x = Double(slot-1), p = s.post+side*(0.773*x)+face*0.955
                let origin = V3(Float(p.x),Float(base+1.477)+shelfLift[k],Float(p.y))
                let yaw = Float(atan2(face.x,face.y)-0.24*x)
                place(k,translation(origin)*rotation(yaw,up)*Matrix(diagonal:V4(0.65,0.65,0.65,1)))
            }
        }
    }
}
