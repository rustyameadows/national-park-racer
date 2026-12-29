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
        let portals: I4?
        let limits: [SIMD2<Float>]
        var columns: Int { Int(bounds.z-bounds.x)/1024 }
        func distance(_ eye: V3) -> Float {
            let b=V4(bounds)
            return min(min(eye.x-b.x,b.z-eye.x),min(eye.z-b.y,b.w-eye.z))
        }
    }
    // Values 2, 3, 6 and 41 match the ground meshes from canyon_country/travel.py.
    // Zero leaves the material selection to the normal per-triangle shader.
    private enum Road: UInt32, CaseIterable {
        case none = 0, pavement = 2, gravel = 3, shoulder = 6, marked = 41
    }
    private struct Range {
        let first, count, instance, quantity: Int
        let center, half: V3
        let mode: Int
        let soft, perObject: Bool
        let road: Road
        let near, far: Float
    }
    private struct Lake {
        let color,depth: MTLTexture
        let earth,models: MTLRenderPipelineState
    }
    // One optional moving object. Its vertices stay in boat space in
    // the immutable district buffer. Bind the same pose in all passes.
    private let ship: Range?
    let sailing: FerryPath?
    var vesselPose: simd_float4x4?
    private let lake: Lake?
    private let basins:[(V3,V3)]
    private let waterLevel: Float
    private let mountainHeight: Float
    private let volcanicRelief: Bool
    private let southRim: Bool
    private let canyonCountry, passage: Bool
    private let detail:RidgeGround.Relief?
    private let offsets:MTLBuffer?
    private let paving: [Road: MTLRenderPipelineState]
    private let hill, portal, hillDepth, surface, screened, depth: MTLRenderPipelineState
    private let patch, vertices, indices, objects: MTLBuffer
    private let fabric, habitat, basalt, strata, summit, flanks, canopy: MTLTexture
    private let cells: [Range]
    private struct Window {
        let rows: Swift.Range<Int>
        let lower, upper: V3
    }
    private let windows: [Window]

    /// Preserve atlas order so a culled window cannot reorder overlapping
    /// meshes or break instance coalescing. Each interval bounds all eye
    /// positions that could pass a member's existing far-distance test.
    private static func windows(for cells: [Range], enabled: Bool) -> [Window] {
        let inf = V3(repeating: .infinity)
        if !enabled { return [Window(rows: cells.indices, lower: -inf, upper: inf)] }
        var out = [Window]()
        var first = 0
        while first < cells.count {
            let src = cells[first]
            let infinite = src.far == 0
            var low = inf, high = -inf, last = first
            while last < cells.count && last-first < 256 {
                let row = cells[last]
                guard (row.far == 0) == infinite else { break }
                if !infinite {
                    if simd_abs(row.center-src.center).max() > 3800 { break }
                    // A plant can still be inside the draw distance after the
                    // group centre has crossed it. Keep the full box in play.
                    let radius = (row.perObject ? row.half : .zero) + (row.far.squareRoot()+0.25)
                    low = simd_min(low,row.center-radius)
                    high = simd_max(high,row.center+radius)
                }
                last += 1
            }
            out.append(Window(rows: first..<last, lower: infinite ? -inf:low, upper: infinite ? inf:high))
            first = last
        }
        return out
    }
    private let areas: [Region]
    private let horizon: Region
    var instanceCount: Int { objects.length/64 }

    init(device: MTLDevice, library: MTLLibrary, content: ParkContent, ground: RidgeGround,
         samples: Int, fabric: MTLTexture, habitat: MTLTexture, basalt: MTLTexture, strata: MTLTexture,
         summit: MTLTexture, flanks: MTLTexture, canopy: MTLTexture,
         makeShade: (Data) throws -> MTLTexture) throws {
        self.canopy = canopy
        self.flanks = flanks
        self.strata = strata
        self.basalt = basalt
        self.habitat = habitat
        self.fabric=fabric
        let m=ground.manifest
        southRim = m.code == "GRCA"
        volcanicRelief = m.code == "HAVO" || m.code == "COCR"
        let error=ParkContentError.invalid("Invalid mountain scene for "+m.code)
        guard let district=DesertDistrict.find(m.code) else { throw error }
        canyonCountry=district.isCanyonCountry
        passage=district.isPassage
        func pipeline(_ vertex:String, shadow:Bool, mirror:Bool = false, trim:Bool = false,
                      road:Road = .none) throws -> MTLRenderPipelineState {
            let p=MTLRenderPipelineDescriptor()
            p.label=vertex
            p.vertexFunction=library.makeFunction(name:vertex)
            if !shadow {
                p.rasterSampleCount=mirror ? 1:samples
                p.colorAttachments[0].pixelFormat = .rgba16Float
                let constants=MTLFunctionConstantValues()
                var terrain=vertex=="ridgeHeight", cut=trim, reflection=mirror
                constants.setConstantValue(&terrain,type:.bool,index:1)
                constants.setConstantValue(&cut,type:.bool,index:2)
                constants.setConstantValue(&reflection,type:.bool,index:3)
                var material=road.rawValue
                constants.setConstantValue(&material,type:.uint,index:6)
                var style=district.material
                constants.setConstantValue(&style,type:.float,index:5)
                p.fragmentFunction=try library.makeFunction(name:"ridgeColor",constantValues:constants)
            }
            p.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor:p)
        }
        waterLevel=passage ? (m.code == "DIAB" ? -271.7 : 1.38) : m.code == "HILO" ? 0.125 : -0.5
        mountainHeight=m.horizon.unit*32768+1
        if m.code == "ABBT" || m.code == "HILO" || district.isBend || passage || m.code=="TIOG" {
            func target(_ format:MTLPixelFormat) throws -> MTLTexture {
                let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:1280,height:720,mipmapped:false)
                spec.usage = format == .depth32Float ? [.renderTarget]:[.renderTarget,.shaderRead]
                spec.storageMode = .private
                guard let t=device.makeTexture(descriptor:spec) else { throw error }
                t.label=m.code+" water reflection"
                return t
            }
            lake=try Lake(color:target(.rgba16Float),depth:target(.depth32Float),
                          earth:pipeline("ridgeHeight",shadow:false,mirror:true),
                          models:pipeline("ridgeModel",shadow:false,mirror:true))
        } else { lake=nil }
        // Both cameras share these. Keeping the unrelated rock, water and
        // tree paths out of the road shader helps at crowded starting grids.
        var roads=[Road:MTLRenderPipelineState]()
        if canyonCountry || district.usesHighHorizon {
            for road in Road.allCases where road != .none {
                roads[road]=try pipeline("ridgeModel",shadow:false,road:road)
            }
        }
        paving=roads
        hill=try pipeline("ridgeHeight",shadow:false)
        hillDepth=try pipeline("ridgeHeightDepth",shadow:true)
        surface=try pipeline("ridgeModel",shadow:false)
        screened=try pipeline("ridgeModel",shadow:false,trim:true)
        depth=try pipeline("ridgeModelDepth",shadow:true)
        func upload(_ raw:UnsafeRawBufferPointer,_ label:String) throws -> MTLBuffer {
            guard raw.count>0, let buffer=device.makeBuffer(bytes:raw.baseAddress!,length:raw.count,options:.storageModeShared) else {throw error}
            buffer.label=m.code+" • "+label
            return buffer
        }
        detail=ground.areas.first?.detail
        offsets=try ground.areas.first?.detail?.pixels.withUnsafeBytes {
            try upload($0,"Metre-scale landforms")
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
        let face=indices.contents().assumingMemoryBound(to:UInt32.self)
        let vertex=vertices.contents().assumingMemoryBound(to:UInt16.self)
        // The high basin contains several separate lakes. Keep the exact
        // elevation of each mesh. Clustering by height here avoids baking a
        // second list of hard-coded lake levels into the game.
        var pools=[Float:(V3,V3)]()
        if m.code=="TIOG" {
            let xyz=vertices.contents().assumingMemoryBound(to:Float.self)
            for span in m.banks ?? [] where span.z==7 {
                guard span.x>=0,span.y>0,span.y<=i.count/4,span.x<=i.count/4-span.y else { throw error }
                for j in span.x..<(span.x+span.y) {
                    let k=Int(face[j])*8
                    let pt=V3(xyz[k],xyz[k+1],xyz[k+2])
                    guard pt.x.isFinite && pt.y.isFinite && pt.z.isFinite else { throw error }
                    let (low,high)=pools[pt.y] ?? (pt,pt)
                    pools[pt.y]=(simd_min(pt,low),simd_max(pt,high))
                }
            }
        }
        basins=pools.keys.sorted().map {
            let (lo,hi)=pools[$0]!
            return ((lo+hi)*0.5,(hi-lo)*0.5+V3(repeating:0.25))
        }
        let batches=try data("rows",52)
        // The 16-bit material is at byte 28. Only a range where all the
        // references agree can use a single road shader. A mixed range
        // may still have leaves that need the chase camera opening.
        typealias Materials = (soft: Bool, road: Road)
        func classify(_ span: Swift.Range<Int>) -> Materials {
            let first=UInt32(vertex[Int(face[span.lowerBound])*16+14])
            var road: Road = (district.isCanyonCountry || district.usesHighHorizon) ? (Road(rawValue:first) ?? .none):.none
            for index in span {
                let value=vertex[Int(face[index])*16+14]
                if value==0 || value==12 || value==19 { return (true,.none) }
                if UInt32(value) != first { road = .none }
            }
            return (false,road)
        }
        var vessel:Range?
        cells=try batches.withUnsafeBytes {
            let a=$0.bindMemory(to:Float.self)
            guard a.allSatisfy({abs($0)<16777216}) else {throw error}
            let graded=(district.isCanyonCountry || district.usesHighHorizon) ? RidgeDetail.multilevel(a) : []
            var rows=[Range](), materials=[Swift.Range<Int>:Materials]()
            for j in stride(from:0,to:a.count,by:13) {
                let k=Int(a[j]),n=Int(a[j+1]),offset=Int(a[j+2]),amount=Int(a[j+3])
                guard k>=0,n>0,n%3==0,k+n<=i.count/4,offset>=0,amount>0,offset+amount<=o.count/64 else {throw error}
                // All instances of a mesh share an index range.
                let span=k..<(k+n)
                let kind=materials[span] ?? classify(span)
                materials[span]=kind
                let row=Range(first:k,count:n,instance:offset,quantity:amount,
                    center:V3(a[j+4],a[j+5],a[j+6]),half:V3(a[j+7],a[j+8],a[j+9]),
                    mode:Int(a[j+10]),soft:kind.soft,
                    perObject:graded.contains(offset..<(offset+amount)),road:kind.road,near:a[j+11]*a[j+11],far:a[j+12]*a[j+12])
                if row.mode==3 {
                    guard m.code=="EBEY", vessel==nil, row.quantity==1 else { throw error }
                    vessel=row
                } else { rows.append(row) }
            }
            return rows
        }
        ship=vessel
        sailing=m.crossing.flatMap(FerryPath.init)
        guard (m.code=="EBEY")==(sailing != nil), (vessel != nil)==(sailing != nil) else { throw error }
        // The island summit texture slot is available on Loop Road.
        // Use the instances already in memory, including distant stands.
        if m.code == "BONI" || m.code == "WUPA" {
            self.summit = try makeShade(CinderShade.field(o,batches))
        } else {
            self.summit = summit
        }
        windows = Self.windows(for: cells, enabled: district.usesSparseRelief)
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
            let origin=SIMD2(bounds.x,bounds.y)
            var low=SIMD2(bounds.z,bounds.w),high=origin
            for z in 0..<rows {
                for x in 0..<cols {
                    var lo=65535,hi=0
                    for j in 0...step {
                        let p=(z*step+j)*length+x*step*stride
                        for k in 0...step {
                            let y=Int(h[p+k*stride])
                            lo=min(lo,y)
                            hi=max(hi,y)
                            // Keep the extent inclusive. Adjacent patches share
                            // a row of posts, including portal edges (tag 70).
                            if stride==2 && h[p+k*stride+1]>>8==70 {
                                let point=origin &+ SIMD2(Int32(x*step+k),Int32(z*step+j)) &* pitch
                                low=simd_min(low,point)
                                high=simd_max(high,point)
                            }
                        }
                    }
                    let factor:Float=pitch==32 ? m.horizon.unit*0.5:0.03125
                    limits.append(SIMD2(Float(hi+lo-65536)*factor,Float(hi-lo)*factor+(pitch==16 ? 130:8)))
                }
            }
            let portals=low.x<=high.x ? I4(low.x,low.y,high.x,high.y):nil
            return try Region(bounds:bounds,field:upload(raw,"elevation"),pitch:pitch,portals:portals,limits:limits)
        }
        let x=Int32(m.horizon.x),z=Int32(m.horizon.z)
        let width=Int32(m.horizon.width-1)*32, depth=Int32(m.horizon.depth-1)*32
        horizon=try content.load(m.horizon.field).withUnsafeBytes { try region(I4(x,z,x+width,z+depth),32,$0) }
        areas=try ground.areas.map { a in
            try a.pixels.withUnsafeBytes { try region(a.sheet.bounds,Int32(a.sheet.pitch),$0) }
        }
        if areas.contains(where:{ $0.portals != nil }) {
            portal=try pipeline("ridgeHeight",shadow:false,trim:true)
        } else { portal=hill }
    }

    /// The Rio Grande descends across the map. Fit one local reflecting
    /// plane to the closest wet posts for this eye. The weight goes to
    /// zero at the edge of the search, so moving the window is continuous.
    private func riverPlane(_ eye: V3, _ area: Region) -> SIMD2<Float>? {
        let b=area.bounds
        let columns=Int((b.z-b.x)/16)+1, rows=Int((b.w-b.y)/16)+1
        let u=(eye.x-Float(b.x))/16, v=(eye.z-Float(b.y))/16
        let x=Int(u), z=Int(v)
        guard x >= -16, x < columns+16, z >= -16, z < rows+16 else { return nil }
        let h=area.field.contents().assumingMemoryBound(to:UInt32.self)
        var weight: Float=0, sum: Float=0, nearest: Float=256
        for j in max(0,z-16)...min(rows-1,z+16) {
            for i in max(0,x-16)...min(columns-1,x+16) {
                let pixel=h[j*columns+i]
                if pixel>>24 != 80 { continue }
                let delta=SIMD2(Float(i)-u,Float(j)-v)
                let d=simd_length_squared(delta)
                if d>=256 { continue }
                nearest=min(nearest,d)
                let a=(1-d/256)/(1+d*0.25)
                sum+=Float(Int(pixel&65535)-32768)*a*a
                weight+=a*a
            }
        }
        guard weight>0 else { return nil }
        let level=sum/(16*weight)
        let fade=min(1,(256-nearest)/105)*min(1,max(0,(240-(eye.y-level))/80))
        guard fade>0,eye.y>level+0.01 else { return nil }
        return SIMD2(level,fade)
    }

    /// Mirror the current eye through the actual water plane. Both split
    /// views can reuse this target because each samples it before the next
    /// reflection is encoded on the same queue.
    func mirror(_ command:MTLCommandBuffer, clip:Matrix, eye:V3,
                encode:(MTLRenderCommandEncoder,Float,Float)->Void) throws -> MTLTexture? {
        guard let lake else { return nil }
        var level=waterLevel, gain: Float=1
        if passage {
            guard eye.y > waterLevel+0.01 else { return nil }
            // At Diablo mirror the reservoir only. Ross and Gorge are
            // separate basins at distinct levels beyond their dams.
            if waterLevel<0 {
                let m=clip.transpose.columns
                let center=V4(162,waterLevel,271,1)
                let extent=V4(2419,0.25,2501,0)
                for plane in [m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2] {
                    if dot(plane,center)+dot(simd_abs(plane),extent)<0 { return nil }
                }
            }
        } else if !basins.isEmpty {
            // Each viewport can reflect its own shore. Only the nearest
            // visible lake uses the planar pass. The others sample the sky.
            let m=clip.transpose.columns
            let planes=[m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2]
            var best:Float=3600
            for (center,half) in basins where eye.y>center.y+0.01 {
                let delta=simd_max(simd_abs(eye-center)-half,V3.zero)
                let distance=simd_length(delta)
                guard distance<best else { continue }
                if planes.contains(where:{ dot($0,V4(center,1))+dot(simd_abs($0),V4(half,0))<0 }) { continue }
                best=distance
                level=center.y
            }
            guard best<3600 else { return nil }
            gain=min(1,(3600-best)/1370)
        } else if let area=areas.first, area.pitch==16 {
            guard let plane=riverPlane(eye,area) else { return nil }
            level=plane.x
            gain=plane.y
        } else {
            guard eye.y > waterLevel+0.01 else { return nil }
            let extent=waterLevel>0 ? V4(2200,0.3,1580,0):V4(213,0.3,211,0)
            let m=clip.transpose.columns
            for plane in [m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2] {
                if dot(plane,V4(24,waterLevel,12,1))+dot(simd_abs(plane),extent)<0 { return nil }
            }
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
            throw ParkContentError.invalid("Water reflection pass")
        }
        pass.label="Water • reflected shore"
        encode(pass,level,gain)
        pass.endEncoding()
        return lake.color
    }

    func draw(_ e:MTLRenderCommandEncoder, clip:Matrix, eye:V3, shadow:Bool, race:Bool, mirror:Bool = false, plane:Float = 0) {
        e.setCullMode(.none)
        if !shadow {
            e.setFragmentTexture(fabric, index: 12)
            e.setFragmentTexture(habitat, index: 14)
            e.setFragmentTexture(basalt, index: 15)
            e.setFragmentTexture(strata, index: 16)
            e.setFragmentTexture(summit, index: 17)
            e.setFragmentTexture(flanks, index: 18)
            e.setFragmentTexture(canopy, index: 19)
        }
        let m=clip.transpose.columns
        let planes=[m.3+m.0,m.3-m.0,m.3+m.1,m.3-m.1,m.2,m.3-m.2]
        let positive=planes.map { simd_abs($0) }
        func visible(_ p:V3,_ r:V3) -> Bool {
            let a=V4(p,1),b=V4(r,0)
            for i in 0..<6 where dot(planes[i],a)+dot(positive[i],b)<0 { return false }
            return true
        }

        let local=areas.max(by: { $0.distance(eye)<$1.distance(eye) })!
        e.setVertexBuffer(offsets ?? local.field,offset:0,index:5)
        var join=local.bounds
        e.setVertexBytes(&join,length:MemoryLayout<I4>.stride,index:6)
        var attributeOffset=Int32(detail?.tags ?? 0)
        e.setVertexBytes(&attributeOffset,length:4,index:7)
        let earth=mirror ? lake!.earth : shadow ? hillDepth:hill
        e.setRenderPipelineState(earth)
        // Adjacent 32×32 patches meet at the same parent triangle. The
        // far sheet shares the exact 1 km outer boundaries of the local one.
        func landscape(_ area:Region) {
            let b=area.bounds
            var tiles=[I4](),openings=[I4]()
            let cut=shadow || mirror ? nil:area.portals
            let far=area.pitch==32
            // Keep the opposite walls of the craters in relief. The same
            // continuous distance in ridgeDistance() collapses outer vertices
            // onto the parent even as the camera crosses a window boundary.
            func feature(_ x:Float,_ z:Float, _ distance:Float)->Float {
                let cone=max(abs(x+5360)-687,abs(z+7080)-364)
                let pit=max(abs(x+5181)-138,abs(z+4873)-117)
                let rim=max(abs(x+8220)-1400,abs(z+6660)-1200)
                let shore=max(abs(x-9470)-1177,abs(z-6870)-710)
                return min(distance,max(distance*0.302,min(cone,pit)),max(distance*0.512,min(rim,shore)))
            }
            // See surveyDistance in BlueRidge.h. Only extend close detail
            // across the river bends and White Canyon. Keep depth and
            // colour on the same continuous distance curve.
            let gorge=min(1,max(0,max(eye.z-8600,-eye.z-31400)*0.0007))
            let gain:Float=canyonCountry ? 0.169+0.149*gorge:0
            func add(_ x:Int32,_ z:Int32,_ pitch:Int32,_ h:SIMD2<Float>) {
                let r=Float(pitch*16)
                if pitch<32 && !visible(V3(Float(x)+r,h.x,Float(z)+r),V3(r+1,h.y,r+1)) {return}
                let d=max(abs(eye.x-Float(x)-r),abs(eye.z-Float(z)-r))-r
                let dist=volcanicRelief ? feature(Float(x)+r, Float(z)+r, d+r)-r:area.pitch==16 ? d*0.54-gain*min(d,1290):d
                // Only descend below the regional 4 m grid in a populated
                // 128 m cell. The shader uses the same page for both passes.
                // A river bend can occupy just two of the 32 m cells. The
                // conservative tile minimum includes 130 m of insert relief.
                // Split once at the same height as riverDetail in BlueRidge.h.
                let bank=southRim && pitch==32 && h.x-h.y+130 < -1175
                if pitch>1 && (dist<60*Float(pitch) || bank) &&
                    (pitch>area.pitch || (area.pitch==4 && detail?.active(x,z)==true) ||
                     (area.pitch==16 && pitch>2 && (pitch>4 || detail?.active(x,z)==true))) {
                    let half=pitch/2,a=x+16*pitch,c=z+16*pitch
                    add(x,z,half,h);add(a,z,half,h);add(x,c,half,h);add(a,c,half,h)
                } else if let cut, x<=cut.z,z<=cut.w,x+32*pitch>=cut.x,z+32*pitch>=cut.y {
                    openings.append(I4(x,z,pitch,area.pitch))
                } else { tiles.append(I4(x,z,pitch,area.pitch)) }
            }
            if far {
                func skyline(_ x:Int32,_ z:Int32,_ pitch:Int32) {
                    if x>=b.z || z>=b.w { return }
                    let size=32*pitch, r=Float(size)/2
                    let a=local.bounds
                    if x>=a.x && z>=a.y && x+size<=a.z && z+size<=a.w {return}
                    let center=V3(Float(x)+r,0,Float(z)+r)
                    if !visible(center,V3(r+1,mountainHeight,r+1)) {return}
                    let dist=max(abs(center.x-eye.x),abs(center.z-eye.z))-r
                    // Refine around the whole local sheet as well as the eye.
                    // The GPU uses the matching point-to-sheet distance.
                    // An isolated ring of 32 m tiles can meet a 128 m edge,
                    // and must never morph away from a shared 32 m post.
                    let seam=max(max(a.x-x-size,x-a.z),max(a.y-z-size,z-a.w))
                    // Split partial outer tiles before indexing their limits.
                    // A 64-post tail is a full 2,048 m tile at pitch 64.
                    if pitch>32 && (x+size>b.z || z+size>b.w || min(Float(seam),dist)<60*Float(pitch)) {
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
                    if visible(V3(Float(x+512),h.x,Float(z+512)),V3(513,h.y,513)) { add(x,z,32,h) }
                }
            }
            if tiles.isEmpty && openings.isEmpty {return}
            var shape=I4(b.x,b.y,(b.z-b.x)/area.pitch+1,(b.w-b.y)/area.pitch+1)
            e.setVertexBuffer(area.field,offset:0,index:0)
            e.setVertexBytes(&shape,length:16,index:3)
            func drawPatches(_ batch:[I4]) {
                for j in stride(from:0,to:batch.count,by:240) {
                    let count=min(240,batch.count-j)
                    batch.withUnsafeBufferPointer { e.setVertexBytes($0.baseAddress!+j,length:count*16,index:2) }
                    e.drawIndexedPrimitives(type:.triangle,indexCount:6144,indexType:.uint16,indexBuffer:patch,indexBufferOffset:0,instanceCount:count)
                }
            }
            drawPatches(tiles)
            if !openings.isEmpty {
                e.setRenderPipelineState(portal)
                drawPatches(openings)
                e.setRenderPipelineState(earth)
            }
        }
        landscape(local)
        if !shadow || local.distance(eye)<128 { landscape(horizon) }
        e.setRenderPipelineState(mirror ? lake!.models : shadow ? depth:surface)
        e.setVertexBuffer(vertices,offset:0,index:0)
        e.setVertexBuffer(objects,offset:0,index:2)
        // The volcanic flow meshes use the same triangle-height interpolation
        // as the ground. The shadow pass must sample the same local sheet.
        let b = local.bounds
        var field = I4(b.x,b.y,(b.z-b.x)/local.pitch+1,(b.w-b.y)/local.pitch+1)
        e.setVertexBuffer(local.field,offset:0,index:3)
        e.setVertexBytes(&field,length:16,index:4)
        var start=0,count=0,base=0,instances=0,cut=false
        var pavingMode=Road.none
        func send() {
            if instances>0 {
                e.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:.uint32,indexBuffer:indices,
                    indexBufferOffset:start*4,instanceCount:instances,baseVertex:0,baseInstance:base)
            }
        }
        let poses=objects.contents().assumingMemoryBound(to:Float.self)
        func append(_ item:Range,_ trim:Bool,_ offset:Int,_ amount:Int) {
            let road:Road = shadow || mirror ? .none:item.road
            if trim==cut && road==pavingMode && item.first==start && count==item.count && offset==base+instances {
                instances+=amount
            } else {
                send()
                if trim != cut || road != pavingMode {
                    e.setRenderPipelineState(trim ? screened:(paving[road] ?? surface))
                    cut=trim
                    pavingMode=road
                }
                start=item.first; count=item.count; base=offset; instances=amount
            }
        }
        for window in windows {
            if (window.lower-eye).max()>0 || (eye-window.upper).max()>0 { continue }
            for index in window.rows {
                let item=cells[index]
                if (item.mode==1 && !race) || (item.mode==2 && race) { continue }
                if mirror && item.center.y+item.half.y < plane { continue }
                let scale:Float = mirror && item.far>0 ? 1.9:1
                let coverage:RidgeDetail.Coverage
                if item.perObject {
                    coverage=RidgeDetail.coverage(item.center-eye,half:item.half,
                                                  near:item.near,far:item.far,scale:scale)
                    if coverage == .none { continue }
                } else {
                    let d=simd_distance_squared(item.center,eye)*scale
                    if !RidgeDetail.contains(d,near:item.near,far:item.far) { continue }
                    coverage = .whole
                }
                if !visible(item.center,item.half) { continue }
                let trim = !shadow && !mirror && item.soft &&
                    (simd_abs(item.center-eye)-item.half).max()<5.1
                if coverage == .individual {
                    // Rejoin neighbouring instances of the same mesh. Keep
                    // the original transform order and the per-eye selection.
                    for index in item.instance..<(item.instance+item.quantity) {
                        let d=simd_distance_squared(eye,RidgeDetail.anchor(poses,index))*scale
                        if RidgeDetail.contains(d,near:item.near,far:item.far) {
                            append(item,trim,index,1)
                        }
                    }
                } else { append(item,trim,item.instance,item.quantity) }
            }
        }
        send()
        if let ship, let vesselPose {
            var pose=vesselPose.transpose
            pose.columns.3=V4(1,1,1,0)
            e.setRenderPipelineState(mirror ? lake!.models : shadow ? depth:surface)
            e.setVertexBytes(&pose,length:MemoryLayout<simd_float4x4>.stride,index:2)
            e.drawIndexedPrimitives(type:.triangle,indexCount:ship.count,indexType:.uint32,
                                    indexBuffer:indices,indexBufferOffset:ship.first*4)
        }
    }
}
