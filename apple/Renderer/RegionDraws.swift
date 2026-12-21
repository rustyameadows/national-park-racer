import MetalKit
import ImageIO
import simd

/// A resident plant library plus one moving set of terrain rings. Buffers are
/// replaced atomically, so commands already on the GPU retain their old inputs.
@MainActor final class RegionDraws {
    struct Space {
        var origin, center, panorama: V4
    }
    private struct Kit: Decodable {
        struct Detail: Decodable {
            let meshes: [String:[[Int]]]
            let files: [String:ParkBlock]
        }
        let files: [String:ParkBlock]
        let meshes: [String:[[Int]]]
        let focus: Detail?
        let towers: [RegionTowers.Entry]?
        let plates: [[Float]]?
    }
    private struct Instance {
        let a,b,c,ink: V4
    }
    private struct Part {
        let count, start, base: Int
        let range: Float
        let detail: Bool
        let box:Box
    }
    private struct Box {
        let center,half:V3
        // Evaluate each row of the affine instance transform. The last
        // root component can slide between the tyre and horizon surveys.
        func placed(_ t:Instance,origin:V3) -> Box {
            let p=V4(center,1),h=V4(half,0),dy=t.ink.w*0.5
            return Box(center:V3(dot(t.a,p),dot(t.b,p)+dy,dot(t.c,p))-origin,
                       half:V3(dot(simd_abs(t.a),h),dot(simd_abs(t.b),h)+abs(dy),dot(simd_abs(t.c),h))+0.02)
        }
    }
    private struct Group {
        let part: Part
        var instances = [Instance]()
        var bounds = [Box]()
        var low = V3(repeating: .infinity)
        var high = V3(repeating: -.infinity)
        var first = 0
    }
    private struct Species {
        let first, end: Int
        let granite, prone: Bool
    }
    private var unsupportedGravel = Set<Int>()

    /// Utah's tyre sheet continues under the sculpted switchbacks. The visible
    /// grid is cut away there. Test each decorative shingle against the actual
    /// render triangles once per patch, without changing contact or driving.
    private func checkGravel(_ p: RegionPatch) {
        unsupportedGravel.removeAll(keepingCapacity:true)
        guard p.code == "VOGS" else { return }
        let loose = Set(p.meshNames.indices.filter { p.meshNames[$0].hasPrefix("shingle") })
        let scale = Float(p.scale)
        var tiles = [Int](repeating:-1,count:64)
        for b in p.blocks where b[1] == 0 {
            let x = Int(((b[2]/p.scale - p.x + 112)/32).rounded())
            let z = Int(((b[4]/p.scale - p.z + 112)/32).rounded())
            if (0..<8).contains(x), (0..<8).contains(z) { tiles[z*8+x] = Int(b[0]) }
        }
        p.vb.withUnsafeBytes { raw in
            let v = raw.bindMemory(to:Float.self)
            p.actors.withUnsafeBytes { bytes in
                let a = bytes.bindMemory(to:Float.self)
                for i in stride(from:0,to:a.count,by:10) where loose.contains(Int(a[i])) {
                    let u = a[i+1]-Float(p.x)+128, w = a[i+3]-Float(p.z)+128
                    guard u >= 0, w >= 0, u < 256, w < 256 else { continue }
                    let x = Int(u), z = Int(w), tile = tiles[(z/32)*8+x/32]
                    guard tile >= 0 else { continue }
                    let k = tile + (z%32)*33 + x%32
                    let s = u-Float(x), t = w-Float(z)
                    func y(_ n: Int) -> Float { v[(k+n)*8+1]/scale }
                    let support = s+t <= 1 ? y(0)*(1-s-t) + y(1)*s + y(33)*t :
                        y(34)*(s+t-1) + y(33)*(1-s) + y(1)*(1-t)
                    if a[i+2] > support + 0.05 { unsupportedGravel.insert(i) }
                }
            }
        }
    }
    private struct Mesh {
        let vb,ib: MTLBuffer
        init(_ device:MTLDevice,_ store:ParkContent,_ files:[String:ParkBlock]) throws {
            guard let v=files["vb"], let i=files["ib"], v.size%32 == 0, i.size%4 == 0 else {
                throw ParkContentError.invalid("Regional mesh layout")
            }
            vb = try RegionDraws.buffer(device,store.load(v))
            ib = try RegionDraws.buffer(device,store.load(i))
        }
        func bounds(_ d:[Int]) throws -> Box {
            // The 32-byte RaceVertex starts with three packed floats.
            // Read the actual indexed vertices, including distant meshes.
            let xyz=vb.contents().assumingMemoryBound(to:Float.self)
            let indices=ib.contents().assumingMemoryBound(to:UInt32.self)
            var lo=V3(repeating:.infinity),hi=V3(repeating:-.infinity)
            for i in d[1]..<(d[1]+d[0]) {
                let vertex=d[2]+Int(indices[i])
                guard vertex<vb.length/32 else { throw ParkContentError.invalid("Regional mesh index") }
                let k=vertex*8
                let p=V3(xyz[k],xyz[k+1],xyz[k+2])
                lo=simd_min(lo,p)
                hi=simd_max(hi,p)
            }
            // Include the full travel of flags, branches and tall grass
            // before any scale, rotation or ground inclination is applied.
            return Box(center:(lo+hi)*0.5,half:(hi-lo)*0.5+0.38)
        }
    }
    private let device: MTLDevice
    private let code: String
    private let towers: RegionTowers?
    var towerCount: Int { towers?.count ?? 0 }
    var detailedTowers: Int { towers?.closeCount ?? 0 }
    func prepareSkyline() async throws { try await towers?.prepare() }
    func prepareCapture() throws { try towers?.prepareCapture() }
    private let grid: MTLBuffer
    private let kit: Kit
    private let limits: [String:[Float]]
    private let mesh, detail: Mesh
    private let field, canopy, soilDepth, foliageDepth: MTLRenderPipelineState
    private let fading:MTLRenderPipelineState?
    private let crown, ink, board, grit: MTLTexture
    private let paving: MTLTexture?
    private let gates: [Float]
    private let origin: V3
    private var groups = [Group]()
    private var species = [Species]()
    private var eyeAt = SIMD2<Float>(repeating: .infinity)
    private var poses: MTLBuffer?
    private var surface: Surface?
    private(set) var instanceCount = 0
    var active: Bool { surface != nil }
    var showsWalk: Bool { surface?.space.center.z == 1 }
    var showsSkull: Bool { surface?.space.center.w == 1 }
    var center: SIMD2<Double>? { surface.map { [$0.patch.x,$0.patch.z] } }
    private struct Surface {
        let patch: RegionPatch
        let vb: MTLBuffer
        let road,junctions,overview,ao,bed,wide: MTLTexture
        let light:Data
        let space: Space
        let paint: [Float]
    }
    nonisolated static func buffer(_ device:MTLDevice,_ data:Data) throws -> MTLBuffer {
        guard !data.isEmpty, let b=data.withUnsafeBytes({ device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared) }) else {
            throw ParkContentError.invalid("Regional Metal buffer")
        }
        return b
    }
    init(device:MTLDevice,library:MTLLibrary,store:ParkContent,origin:SIMD3<Double>,code:String = "JOTR",samples:Int = 1) throws {
        self.device=device
        self.origin=V3(origin)
        self.code=code
        let district=DesertDistrict.find(code)
        let mesa=district != nil, mojave=district?.hasStage == true
        let kit=try JSONDecoder().decode(Kit.self,from:store.manifest(code+"-kit"))
        self.kit=kit
        towers=mesa ? try RegionTowers(kit.towers ?? [],store:store,device:device):nil
        limits=try JSONDecoder().decode([String:[Float]].self,from:store.manifest(code+"-lod"))
        mesh=try Mesh(device,store,kit.files)
        detail=try kit.focus.map { try Mesh(device,store,$0.files) } ?? mesh
        func texture(_ name:String,_ srgb:Bool = false) throws -> MTLTexture {
            guard let page=kit.files[name] else { throw ParkContentError.invalid("Missing "+name) }
            let bytes=try store.load(page)
            if name != "waysides",name != "landform",
               let loaded=try? MTKTextureLoader(device:device).newTexture(data:bytes,options:[.SRGB:srgb,.generateMipmaps:true]) {
                return loaded
            }
            // The wayfinding JPEG and the landform WebP decode to RGB.
            // Expand to a known layout, preserving the latter's data channels.
            guard let source=CGImageSourceCreateWithData(bytes as CFData,nil),
                  let image=CGImageSourceCreateImageAtIndex(source,0,nil),
                  (1...8192).contains(image.width), (1...8192).contains(image.height),
                  let space=CGColorSpace(name:CGColorSpace.sRGB),
                  let context=CGContext(data:nil,width:image.width,height:image.height,bitsPerComponent:8,
                    bytesPerRow:image.width*4,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw ParkContentError.invalid("Regional image "+name) }
            context.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
            let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:srgb ? .rgba8Unorm_srgb:.rgba8Unorm,width:image.width,height:image.height,mipmapped:true)
            spec.storageMode = .shared
            spec.usage = .shaderRead
            guard let tex=device.makeTexture(descriptor:spec),let pixels=context.data,
                  let queue=device.makeCommandQueue(),let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder()
            else { throw ParkContentError.invalid("Regional texture "+name) }
            tex.replace(region:MTLRegionMake2D(0,0,image.width,image.height),mipmapLevel:0,withBytes:pixels,bytesPerRow:context.bytesPerRow)
            blit.generateMipmaps(for:tex)
            blit.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            if let error=command.error { throw error }
            return tex
        }
        crown=try texture("leaves")
        ink=try texture("inscriptions")
        board=try texture(mesa ? "fractures":"waysides",!mesa)
        grit=try texture(mesa ? "landform":"scree")
        if mojave {
            struct Survey: Decodable { let gates:[Float] }
            let entry=try JSONDecoder().decode(Survey.self,from:store.manifest(code+"-region"))
            guard let plates=kit.plates, !plates.isEmpty, entry.gates.count==8,
                  plates.allSatisfy({ $0.count==8 && $0[2]>0 && $0[3]>0 }) else {
                throw ParkContentError.invalid("Incomplete paving or finish lines for "+code)
            }
            gates=entry.gates
            paving=try texture("paving")
        } else { gates=[]; paving=nil }
        var indices=[UInt16]()
        for z in 0..<32 {
            for x in 0..<32 {
                let i=UInt16(z*33+x)
                indices += [i,i+33,i+1,i+1,i+33,i+34]
            }
        }
        grid=try Self.buffer(device,indices.withUnsafeBytes { Data($0) })
        func pipe(_ vs:String,_ fs:String,fade:Bool=false) throws -> MTLRenderPipelineState {
            let d=MTLRenderPipelineDescriptor()
            d.label=vs
            d.vertexFunction=library.makeFunction(name:vs)
            if let district,district.hasStage,fs=="mojaveGround" || fs=="mojaveFragment" {
                let constants=MTLFunctionConstantValues()
                var material=district.material
                constants.setConstantValue(&material,type:.float,index:0)
                d.fragmentFunction=try library.makeFunction(name:fs,constantValues:constants)
            } else {
                d.fragmentFunction=library.makeFunction(name:fs)
            }
            d.depthAttachmentPixelFormat = .depth32Float
            if fs != "countryCut" {
                d.colorAttachments[0].pixelFormat = .rgba16Float
                d.rasterSampleCount = samples
                if fade {
                    d.colorAttachments[0].isBlendingEnabled=true
                    d.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
                    d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
                } else {
                    d.isAlphaToCoverageEnabled = samples > 1 && (fs == "mesaStandFragment" || (fs == "mojaveFragment" && vs == "standVertex"))
                }
            }
            return try device.makeRenderPipelineState(descriptor:d)
        }
        field=try pipe("countryVertex",mojave ? "mojaveGround":mesa ? "mesaFragment":"countryFragment")
        canopy=try pipe("standVertex",mojave ? "mojaveFragment":mesa ? "mesaStandFragment":"standFragment")
        fading=mesa ? try pipe("standVertex",mojave ? "mojaveFragment":"mesaStandFragment",fade:true):nil
        soilDepth=try pipe("countryDepth","countryCut")
        foliageDepth=try pipe("standDepth","countryCut")
    }
    private func texture(_ bytes:Data,_ side:Int,format:MTLPixelFormat = .rgba8Unorm) throws -> MTLTexture {
        let row=side*(format == .rg32Float ? 8:4)
        guard (1...4096).contains(side),bytes.count==side*row else { throw ParkContentError.invalid("Invalid regional raster \(side)², \(bytes.count) bytes") }
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:side,height:side,mipmapped:false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let t=device.makeTexture(descriptor:d) else { throw ParkContentError.invalid("Terrain raster allocation") }
        bytes.withUnsafeBytes { t.replace(region:MTLRegionMake2D(0,0,side,side),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:row) }
        return t
    }
    /// Reconstruct the three parent grids under each finer ring, including
    /// the recessed bed beneath the authored ledges. Coincident samples in
    /// the children fill the missing middle. A one-cell rim supplies normals.
    /// Rows 0…64 hold the 4 m parent, 65…193 the 8 m parent and
    /// 194…322 the 16 m parent used near the far shoulder of a canyon.
    private func mesaParent(_ patch:RegionPatch) throws -> MTLTexture {
        let width=129, rows=65+129*2, scale=Float(patch.scale)
        var grid=[V4](repeating:.zero,count:width*rows)
        for (level, pitch, radius, offset) in [(1,4,32,0),(2,8,64,65),(3,16,64,194)] {
            let middle=radius+1, stride=middle*2+1
            var height=[Float](repeating:.nan,count:stride*stride)
            patch.vb.withUnsafeBytes { raw in
                let vertices=raw.bindMemory(to:Float.self)
                for block in patch.blocks where block[1] <= Double(level) {
                    let step=[1,4,8,16][Int(block[1])]
                    let jump=pitch/step
                    let x0=middle + Int(((block[2]-block[5])/patch.scale-patch.x).rounded())/pitch
                    let z0=middle + Int(((block[4]-block[7])/patch.scale-patch.z).rounded())/pitch
                    let left=max(x0,0), right=min(x0+32/jump,stride-1)
                    let top=max(z0,0), bottom=min(z0+32/jump,stride-1)
                    guard left<=right,top<=bottom else { continue }
                    for z in top...bottom {
                        let row=Int(block[0])+(z-z0)*jump*33
                        for x in left...right {
                            height[z*stride+x]=vertices[(row+(x-x0)*jump)*8+1]/scale
                        }
                    }
                }
            }
            guard height.allSatisfy(\.isFinite) else { throw ParkContentError.invalid("Incomplete Mesa detail border") }
            for z in 1..<(stride-1) {
                for x in 1..<(stride-1) {
                    let k=z*stride+x
                    let n=simd_normalize(V3(height[k-1]-height[k+1],Float(pitch*2),height[k-stride]-height[k+stride]))
                    grid[(offset+z-1)*width+x-1]=V4(n,height[k])
                }
            }
        }
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba32Float,width:width,height:rows,mipmapped:false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let map=device.makeTexture(descriptor:d) else { throw ParkContentError.invalid("Mesa detail border") }
        grid.withUnsafeBytes { map.replace(region:MTLRegionMake2D(0,0,width,rows),mipmapLevel:0,
                                         withBytes:$0.baseAddress!,bytesPerRow:width*MemoryLayout<V4>.stride) }
        return map
    }
    private func register(_ names:[String]) throws {
        guard groups.isEmpty else { return }
        var catalogue=[Group](), kinds=[Species]()
        for name in names {
            guard var descriptors=kit.meshes[name],let ranges=limits[name] else { throw ParkContentError.invalid("Regional object "+name) }
            if let haze=kit.meshes["haze"+name]?.first { descriptors.append(haze) }
            let close=kit.focus?.meshes[name] ?? []
            let first=catalogue.count
            for (i,d) in (close+descriptors).enumerated() {
                guard d.count==3,d[0]>0,d[1]>=0,d[2]>=0,d[0]+d[1]<=(i<close.count ? detail:mesh).ib.length/4,
                      d[2]<(i<close.count ? detail:mesh).vb.length/32 else { throw ParkContentError.invalid("Invalid region LOD "+name) }
                let distance = ranges.indices.contains(i) ? ranges[i]:0
                let box = try (i<close.count ? detail:mesh).bounds(d)
                catalogue.append(Group(part:Part(count:d[0],start:d[1],base:d[2],range:distance,detail:i<close.count,box:box)))
            }
            kinds.append(Species(first:first,end:catalogue.count,granite:name.hasPrefix("rock"),prone:name.hasPrefix("crossing") || name=="groveRail" || (name.hasPrefix("log") && name != "log0" && name != "log1")))
        }
        groups=catalogue
        species=kinds
    }
    func install(_ p:RegionPatch,roadPaint:Data) throws {
        guard p.code==code,p.vb.count==p.blocks.count*1089*32,p.blocks.allSatisfy({ $0.count==8 && $0[0]>=0 && Int($0[0])+1089<=p.vb.count/32 }),
              p.scale>0,p.overview.count>=3,p.actors.count%40==0,p.horizon.count%8==0 else { throw ParkContentError.invalid("Malformed terrain patch") }
        try register(p.meshNames)
        checkGravel(p)
        let walk=p.gapToWalk(x:p.x,z:p.z) > -1950
        let skull=p.hasSkullRim && p.gapToSkull(x:p.x,z:p.z) > -816
        let space=Space(origin:V4(origin,Float(1/p.scale)),center:V4(Float(p.x),Float(p.z),walk ? 1:0,skull ? 1:0),
                        panorama:V4(Float(p.overview[0]),Float(p.overview[1]),Float(p.overview[2]),
                                    DesertDistrict.find(code)?.material ?? (p.valleyBed == nil ? 0:1)))
        // Select apron images independently for each viewport. The last two
        // vectors are the timing lines and must remain clear in Explore.
        var paint=[Float]()
        if let plates=kit.plates {
            let x=Float(p.x), z=Float(p.z)
            for b in plates where x>=b[0]-307 && x<=b[0]+b[2]+307 && z>=b[1]-307 && z<=b[1]+b[3]+307 {
                paint.append(contentsOf:b)
                if paint.count==32 { break }
            }
            paint.append(contentsOf:repeatElement(0,count:32-paint.count))
            paint.append(contentsOf:p.stage ? gates : [Float](repeating:0,count:8))
        }
        let light:Data, overview:MTLTexture
        if let old=surface, p.overview==old.patch.overview, p.approach==old.patch.approach {
            light=old.light
            overview=old.overview
        } else {
            if towers != nil, let old=surface {
                light=SurveyLight.carry(p.approach,from:old.light,
                    east:Int(p.overview[0]-old.patch.overview[0]),south:Int(p.overview[1]-old.patch.overview[1]))
            } else { light=p.approach }
            overview=try texture(light,Int(p.overview[2]))
        }
        let next=try Surface(patch:p,vb:Self.buffer(device,p.vb),road:texture(roadPaint,1024),junctions:texture(p.junctions,512),
                             overview:overview,ao:texture(p.shadows,512),bed:texture(p.mesaDelta ?? p.alt,257,format:p.mesaDelta == nil ? .r32Float:.rg32Float),
                             wide:towers != nil ? mesaParent(p):texture(p.valleyBed ?? p.alt,257,format:.r32Float),
                             light:light,space:space,paint:paint)
        surface=next
        eyeAt=SIMD2(repeating:.infinity)
    }
    /// Keep model transforms in per-species, per-LOD buckets as the original
    /// actor list is shared with contact. Re-bin only after 4.2 m of motion.
    private func update(_ p:RegionPatch,_ eye:V3) {
        let at=SIMD2(eye.x+origin.x,eye.z+origin.z)
        if simd_distance_squared(eyeAt,at)<4.2*4.2 { return }
        eyeAt=at
        for i in groups.indices {
            groups[i].instances.removeAll(keepingCapacity:true)
            groups[i].bounds.removeAll(keepingCapacity:true)
            groups[i].low = V3(repeating:.infinity)
            groups[i].high = V3(repeating:-.infinity)
        }
        p.actors.withUnsafeBytes { bytes in
            p.horizon.withUnsafeBytes { raw in
                let a=bytes.bindMemory(to:Float.self),horizon=raw.bindMemory(to:UInt32.self)
                var j=0
                for i in stride(from:0,to:a.count,by:10) {
                    var far:Float=0
                    if j+1<horizon.count,Int(horizon[j])==i { far=Float(horizon[j+1]); j+=2 }
                    if !unsupportedGravel.isEmpty && unsupportedGravel.contains(i) { continue }
                    let id=Int(a[i])
                    guard species.indices.contains(id) else { continue }
                    let k=species[id],x=a[i+1],y=a[i+2],z=a[i+3],w=a[i+4],h=a[i+5],l=a[i+6]
                    let r=k.granite ? max(1,min(3.86,max(w,h,l)*0.218)) : 1
                    let d=simd_distance_squared(SIMD2(x,z),at)
                    let root=p.mesaRoots.isEmpty ? V4.zero:p.mesaRoots[i/10]
                    // Only one transition can be in view in each band. Bake
                    // completed offsets into this render transform and pass
                    // the active slope to the vertex shader for both passes.
                    let radius=code=="VOGS" ? max(abs(x-Float(p.x)),abs(z-Float(p.z))) : 0
                    let base=y+(radius>=128 ? root.x:0)+(radius>=300 ? root.z:0)
                    let slide=radius<128 ? root.x : radius<300 ? root.z:root.w
                    var start:Float = 0
                    for slot in k.first..<k.end {
                        let range=groups[slot].part.range*r
                        // Utah supplies the generation radius of short-range
                        // debris. Joshua Tree extends selected distant crowns.
                        let end = root.y>0 ? min(range,root.y) : max(range,slot == k.end-1 ? far:0)
                        guard end > start else { continue }
                        // Include both shapes over the blend, plus 4.2 m of
                        // travel until the next bin update. See mesaCoverage.
                        let band:Float = towers == nil ? 0:4.2+min(10,max(1.5,end*0.14))
                        if d >= (end+band)*(end+band) { start=end; continue }
                        let c=cos(a[i+7]),s=sin(a[i+7]),m=a[i+8]
                        let v=k.prone ? sin(a[i+9]):0,t=k.prone ? cos(a[i+9]):1
                        let transform=Instance(a:V4(w*c*t,-h*v*c,-l*s,x),b:V4(w*v,h*t,0,base),c:V4(w*s*t,-h*v*s,l*c,z),
                                               ink:towers == nil ? V4(m,0.22+m*0.78,0.28+m*0.72,a[i+9]):V4(m,start,end,slide))
                        let position=V3(x,base,z)-origin
                        groups[slot].instances.append(transform)
                        if towers != nil {
                            let bound=groups[slot].part.box.placed(transform,origin:origin)
                            groups[slot].bounds.append(bound)
                        }
                        groups[slot].low=simd_min(groups[slot].low,position)
                        groups[slot].high=simd_max(groups[slot].high,position)
                        if d < (end-band)*(end-band) { break }
                        start=end
                    }
                }
            }
        }
        let count=groups.reduce(0) { $0+$1.instances.count }
        guard count>0,let buffer=device.makeBuffer(length:count*64,options:.storageModeShared) else { poses=nil; instanceCount=0; return }
        var offset=0
        for i in groups.indices where !groups[i].instances.isEmpty {
            groups[i].first=offset
            groups[i].instances.withUnsafeBytes { buffer.contents().advanced(by:offset*64).copyMemory(from:$0.baseAddress!,byteCount:$0.count) }
            offset+=groups[i].instances.count
        }
        poses=buffer
        instanceCount=count
    }
    func bindWalk(_ encoder:MTLRenderCommandEncoder) {
        guard let surface else { return }
        var data=surface.space
        encoder.setVertexBytes(&data,length:MemoryLayout<Space>.stride,index:8)
        encoder.setFragmentBytes(&data,length:MemoryLayout<Space>.stride,index:8)
        encoder.setVertexTexture(surface.bed,index:0)
        encoder.setVertexTexture(surface.wide,index:1)
        encoder.setFragmentTexture(surface.road,index:15)
    }
    func draw(_ e:MTLRenderCommandEncoder,clip:Matrix,eye:V3,shadows:Bool) {
        guard let fieldData=surface else { return }
        let p=fieldData.patch
        update(p,eye)
        bindWalk(e)
        e.setCullMode(.none)
        let m=clip.transpose.columns
        let planes=[m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2]
        let absolute=planes.map { simd_abs($0) }
        func visible(_ center:V3,_ half:V3)->Bool {
            let a=V4(center,1),b=V4(half,0)
            for j in 0..<6 where dot(planes[j],a)+dot(absolute[j],b)<0 { return false }
            return true
        }
        if shadows { e.setFragmentTexture(crown,index:0) }
        else {
            e.setFragmentTexture(fieldData.junctions,index:16)
            e.setFragmentTexture(fieldData.overview,index:17)
            e.setFragmentTexture(fieldData.ao,index:18)
            e.setFragmentTexture(grit,index:19)
            if towers != nil { e.setFragmentTexture(board,index:20) }
            if let paving {
                e.setFragmentTexture(paving,index:21)
                e.setFragmentTexture(ink,index:5)
                fieldData.paint.withUnsafeBytes { bytes in
                    if let data=bytes.baseAddress { e.setFragmentBytes(data,length:bytes.count,index:9) }
                }
            }
        }
        e.setRenderPipelineState(shadows ? soilDepth:field)
        e.setVertexBuffer(fieldData.vb,offset:0,index:0)
        let inv=Float(1/p.scale)
        for row in p.blocks {
            if shadows && row[1]>1 { continue }
            let center=V3(Float(row[2]),Float(row[3]),Float(row[4]))*inv-origin
            let level = towers != nil && row[1]<=3 ? Int(row[1])+1 : 0
            var half=V3(Float(row[5]),Float(row[6]),Float(row[7]))*inv+0.42
            if level != 0 { half.y += level==4 ? 64:28 }
            if !visible(center,half) { continue }
            e.drawIndexedPrimitives(type:.triangle,indexCount:6144,indexType:.uint16,indexBuffer:grid,indexBufferOffset:0,
                                    instanceCount:1,baseVertex:Int(row[0]),baseInstance:level)
        }
        towers?.draw(e,datum:Float(p.datum),inverseScale:inv,origin:origin,shadows:shadows,visible:visible)
        guard let poses else { return }
        e.setRenderPipelineState(shadows ? foliageDepth:canopy)
        if !shadows {
            e.setFragmentTexture(crown,index:4)
            e.setFragmentTexture(ink,index:5)
            if towers == nil { e.setFragmentTexture(board,index:16) }
        }
        // Species are spread across the entire cell. Compact the visible
        // transforms for this eye, keeping their authored order and both
        // LODs in the transition band. Shadows keep the original set,
        // including occluders outside the current camera frustum.
        let subset = !shadows && towers != nil ? device.makeBuffer(length:poses.length,options:.storageModeShared):nil
        let output=subset?.contents().assumingMemoryBound(to:Instance.self)
        e.setVertexBuffer(subset ?? poses,offset:0,index:3)
        var written=0
        // Put the few instances changing detail at the other end of the
        // same buffer. Keep the opaque pass and leaf coverage intact, then
        // blend just the transitions over the fully shaded landscape.
        var end=poses.length/MemoryLayout<Instance>.stride
        var fades=[(Part,Int,Int)]()
        let at=SIMD2(eye.x,eye.z)
        var prior:Bool?
        func send(_ part:Part,_ first:Int,_ count:Int) {
            let source=part.detail ? detail:mesh
            if prior != part.detail { e.setVertexBuffer(source.vb,offset:0,index:0); prior=part.detail }
            e.drawIndexedPrimitives(type:.triangle,indexCount:part.count,indexType:.uint32,indexBuffer:source.ib,
                                    indexBufferOffset:part.start*4,instanceCount:count,baseVertex:part.base,baseInstance:first)
        }
        if !shadows && output==nil,let fading { e.setRenderPipelineState(fading) }
        for g in groups where !g.instances.isEmpty {
            let part=g.part
            if shadows && part.range>135 && part.count<400 { continue }
            guard visible((g.low+g.high)*0.5,(g.high-g.low)*0.5+V3(32,55,32)) else { continue }
            var first=g.first,count=g.instances.count
            if let output {
                first=written
                let before=end
                for i in g.bounds.indices {
                    let box=g.bounds[i]
                    if visible(box.center,box.half) {
                        let pose=g.instances[i]
                        let d=simd_distance(SIMD2(pose.a.w-origin.x,pose.c.w-origin.z),at)
                        let a=pose.ink.y,b=pose.ink.z
                        let lo=min(10,max(1.5,0.14*a)),hi=min(10,max(1.5,0.14*b))
                        if (a>0 && d<a-lo-0.01) || d>b+hi+0.01 { continue }
                        if (a>0 && d<a+lo+0.01) || d>b-hi-0.01 {
                            end-=1
                            output[end]=pose
                        } else {
                            output[written]=pose
                            written+=1
                        }
                    }
                }
                if before>end { fades.append((part,end,before-end)) }
                count=written-first
                if count==0 { continue }
            }
            send(part,first,count)
        }
        if !fades.isEmpty,let fading {
            e.setRenderPipelineState(fading)
            for (part,first,count) in fades.reversed() { send(part,first,count) }
        }
    }
}
