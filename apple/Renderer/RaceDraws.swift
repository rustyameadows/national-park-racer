import Metal
import simd

/// Retain the authored meshes and draw their transforms directly. Expanding
/// every tree, boulder and sagebrush would cost millions of extra vertices.
@MainActor
final class RaceDraws {
    private struct Tile {
        let vertices, indices: MTLBuffer
        let draws: [RaceBatch]
    }
    private let shaded, opaque, shadow: MTLRenderPipelineState
    private let objects, exposure: MTLBuffer?
    private let tiles: [Tile]
    private let olympic: Bool
    private let items: RaceItems
    private let horizon: LavaHorizon?

    // One Smokies or Lava Flow batch can reach across the entire view.
    // Test each placement without changing its object or light atlas index.
    private struct Plant {
        let center,extent:SIMD3<Float>
    }
    private struct Basalt {
        let color: MTLRenderPipelineState
        let indices: MTLBuffer
        let starts: [SIMD3<Int>:Int]
    }
    private struct Grove {
        let trees,shrubs,shadow:MTLRenderPipelineState
        let volcanic:MTLRenderPipelineState?
        let facets: Basalt?
        let bounds:[Plant]
        let solid:[Int:MTLRenderPipelineState]
    }
    private let grove:Grove?

    private static func bounds(_ tile:Tile, _ objects:MTLBuffer, volcanic:Bool) throws -> [Plant] {
        let pos=tile.vertices.contents().assumingMemoryBound(to:Float.self)
        let idx=tile.indices.contents().assumingMemoryBound(to:UInt32.self)
        let matrix=objects.contents().assumingMemoryBound(to:SIMD4<Float>.self)
        let kinds=tile.vertices.contents().assumingMemoryBound(to:UInt16.self)
        var plants=[Plant](repeating:Plant(center:.zero,extent:.zero),count:objects.length/64)
        var source=[SIMD3<Int>:Plant]()
        for row in tile.draws where row.kind==8 || row.kind==9 || (volcanic && row.kind==5 && row.instances>1) {
            let key=SIMD3(row.start,row.count,row.base)
            if source[key]==nil {
                // racePosition can pull branches toward their trunk and
                // scale ground cover by up to 1.02. Include the local origin.
                var lo=SIMD3<Float>.zero,hi=lo
                for k in row.start..<row.start+row.count {
                    let j=row.base+Int(idx[k])
                    guard kinds[j*16+14]==row.kind else {throw ParkContentError.invalid("Mixed placement materials")}
                    let v=SIMD3(pos[j*8],pos[j*8+1],pos[j*8+2])
                    lo=simd_min(lo,v);hi=simd_max(hi,v)
                }
                let scale:Float=row.kind==9 ? 0.51:0.5
                source[key]=Plant(center:(hi+lo)*scale,extent:(hi-lo)*scale)
            }
            let shape=source[key]!,p=SIMD4(shape.center,1),r=SIMD4(shape.extent,0)
            for i in row.first..<row.first+row.instances {
                let a=matrix[i*4],b=matrix[i*4+1],c=matrix[i*4+2]
                if row.kind==5 {
                    // A steeply tilted basalt cluster is much narrower than
                    // a rotated box. Bound its actual static positions once.
                    var lo=SIMD3<Float>(repeating:.infinity), hi = -lo
                    for t in row.start..<row.start+row.count {
                        let j=(row.base+Int(idx[t]))*8
                        let v=SIMD4(pos[j],pos[j+1],pos[j+2],1)
                        let w=SIMD3(dot(a,v),dot(b,v),dot(c,v))
                        lo=simd_min(lo,w)
                        hi=simd_max(hi,w)
                    }
                    plants[i]=Plant(center:(lo+hi)*0.5,extent:(hi-lo)*0.5+0.025)
                    continue
                }
                let center=SIMD3(dot(a,p),dot(b,p),dot(c,p))
                let size=SIMD3(dot(simd_abs(a),r),dot(simd_abs(b),r),dot(simd_abs(c),r))
                plants[i]=Plant(center:center,extent:size+0.25)
            }
        }
        return plants
    }

    // Specialize the opaque race materials only when every indexed
    // vertex carries its batch kind. A future mixed batch falls back to the
    // original per-vertex path, including for any fine terrain insets.
    private static func solidKinds(_ tiles:[Tile]) -> [Int] {
        var kinds:Set<Int>=[1,2,3,5,6]
        for tile in tiles {
            let ids=tile.indices.contents().assumingMemoryBound(to:UInt32.self)
            let words=tile.vertices.contents().assumingMemoryBound(to:UInt16.self)
            for row in tile.draws where kinds.contains(row.kind) {
                for j in row.start..<row.start+row.count {
                    if words[(row.base+Int(ids[j]))*16+14] != row.kind {
                        kinds.remove(row.kind)
                        break
                    }
                }
            }
        }
        return kinds.sorted()
    }

    // Values 0–15 identify landscape materials. 16 selects the vehicle
    // shader while preserving the individual material of every kart part.
    static let vehicle=16
    static func opaqueFragment(_ library:MTLLibrary, material:Int?) throws -> MTLFunction {
        let values=MTLFunctionConstantValues()
        var kind=Float(material ?? -1)
        values.setConstantValue(&kind,type:.float,index:4)
        return try library.makeFunction(name:"raceOpaque",constantValues:values)
    }

    init(device: MTLDevice, library: MTLLibrary, landscape: RaceLandscape, samples: Int = 1) throws {
        func upload(_ data: Data, _ label: String) throws -> MTLBuffer {
            guard let result = data.withUnsafeBytes({ bytes in
                device.makeBuffer(bytes: bytes.baseAddress!, length: bytes.count, options: .storageModeShared)
            }) else { throw ParkContentError.invalid("Could not upload \(label)") }
            result.label = label
            return result
        }
        func pipeline(_ vertex: String, _ fragment: String, color: Bool, solid: Int? = nil) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.label = vertex
            if color {
                p.rasterSampleCount = samples
                p.isAlphaToCoverageEnabled = samples > 1 && (fragment == "parkFragment" || fragment == "groveFragment")
            }
            p.vertexFunction = library.makeFunction(name: vertex)
            if fragment=="raceOpaque" {
                p.fragmentFunction=try Self.opaqueFragment(library,material:solid)
            } else {
                p.fragmentFunction = library.makeFunction(name: fragment)
            }
            if color { p.colorAttachments[0].pixelFormat = .rgba16Float }
            p.depthAttachmentPixelFormat = .depth32Float
            return try device.makeRenderPipelineState(descriptor: p)
        }
        shaded = try pipeline("raceVertex", "parkFragment", color: true)
        opaque = try pipeline("raceVertex", "raceOpaque", color: true)
        shadow = try pipeline("raceDepth", "raceCutout", color: false)
        objects = try landscape.streamed ? nil : upload(landscape.objects, "Race placements")
        exposure = try landscape.streamed ? nil : upload(landscape.exposure, "Race sky and contact visibility")
        olympic = landscape.code == "OLYM"
        horizon = LavaHorizon(landscape)
        items = try RaceItems(device: device, library: library, landscape: landscape, samples:samples)
        tiles = try landscape.meshes.map { mesh in
            try Tile(vertices: upload(mesh.vertices, "Course vertices"),
                     indices: upload(mesh.indices, "Course indices"), draws: mesh.draws)
        }
        // These circuits group many trunks and shrubs into one draw.
        // In Yosemite the two split-screen cameras can see very different
        // subsets of the 7,995 placements, especially on the starting grid.
        // Test each placement against the current eye (or sun) frustum
        // while retaining the original transform, lighting key and order.
        if ["GRSM","SUCR","REDW","YOSE"].contains(landscape.code),let objects,let tile=tiles.first {
            let kinds=Self.solidKinds(tiles)
            // The original draw order and transforms still apply. Only the
            // multi-instance volcanic props use the compacted key buffer.
            let basalt=landscape.code=="SUCR" && kinds.contains(5)
            var facets: Basalt?
            if basalt, let lava = LavaFacets(landscape) {
                let data = lava.indices.withUnsafeBytes { Data($0) }
                let buffer = try upload(data, "Lava corners")
                facets = try Basalt(color: pipeline("basaltVertex","basaltFragment",color:true),
                                    indices: buffer, starts: lava.starts)
            }
            grove=try Grove(trees:pipeline("groveVertex","groveFragment",color:true),
                            shrubs:pipeline("groveVertex","raceOpaque",color:true,solid:9),
                            shadow:pipeline("groveDepth","raceCutout",color:false),
                            volcanic:basalt ? pipeline("groveVertex","raceOpaque",color:true,solid:5) : nil,
                            facets:facets, bounds:Self.bounds(tile,objects,volcanic:basalt),
                            solid:Dictionary(uniqueKeysWithValues:kinds.map {
                                ($0,try pipeline("raceVertex","raceOpaque",color:true,solid:$0))
                            }))
        } else { grove=nil }
    }

    /// The caller supplies Frame at 1 and binds the foliage mask at fragment
    /// 0 in the sun pass. Scene color uses the normal parkFragment bindings.
    func draw(_ encoder: MTLRenderCommandEncoder, clip: simd_float4x4, eye: SIMD3<Float>, shadows: Bool) {
        guard let objects,let exposure else { return }
        let m = clip.transpose.columns
        let planes = [m.3 + m.0, m.3 - m.0, m.3 + m.1, m.3 - m.1, m.2, m.3 - m.2]
        var active:MTLRenderPipelineState?
        func bind(_ state:MTLRenderPipelineState) {
            if let active, active === state { return }
            encoder.setRenderPipelineState(state)
            active=state
        }
        encoder.setCullMode(.none)
        encoder.setVertexBuffer(objects, offset: 0, index: 3)
        if !shadows {
            var sizes = SIMD2(UInt32(objects.length / 64), UInt32(exposure.length))
            encoder.setVertexBuffer(exposure, offset: 0, index: 4)
            encoder.setVertexBytes(&sizes, length: 8, index: 5)
        }
        // Only a perspective colour pass has rays starting at eye.
        // A plan or a shadow can see the far side of an intervening hill.
        let perspective = simd_length_squared(SIMD3(m.3.x,m.3.y,m.3.z)) > 0.25
        let cover = !shadows && perspective ? horizon : nil
        let positive=planes.map {simd_abs($0)}
        var plants=[UInt32]()
        for tile in tiles {
            encoder.setVertexBuffer(tile.vertices, offset: 0, index: 0)
            for row in tile.draws {
                if row.kind == 12 { continue }
                if shadows && (row.kind == 0 || row.kind >= 11) { continue }
                let dist = simd_distance_squared(row.center, eye)
                if !row.inRange(dist, lavaFlow: horizon != nil) { continue }
                if olympic {
                    let limit = 425 + row.extent.sum()
                    if dist > limit * limit { continue }
                }
                if row.kind == 7 || row.kind == 9 {
                    let limit = (row.kind == 7 ? 134 : 125) + row.extent.x + row.extent.z
                    if dist > limit * limit { continue }
                }
                let point = SIMD4(row.center, 1)
                let bounds = SIMD4(row.extent + 0.25, 0)
                if planes.contains(where: { dot($0, point) + dot(simd_abs($0), bounds) < 0 }) { continue }
                let rock = row.kind==5 && row.instances>1 ? grove?.volcanic : nil
                if let grove,row.kind==8 || row.kind==9 || rock != nil {
                    plants.removeAll(keepingCapacity:true)
                    for key in row.first..<row.first+row.instances {
                        let plant=grove.bounds[key]
                        let p=SIMD4(plant.center,1),r=SIMD4(plant.extent,0)
                        if !planes.indices.contains(where:{ dot(planes[$0],p)+dot(positive[$0],r)<0 }) {
                            if let cover, cover.hidden(plant.center,plant.extent,eye:eye) { continue }
                            plants.append(UInt32(key))
                        }
                    }
                    if plants.isEmpty {continue}
                    var color = rock ?? (row.kind==8 ? grove.trees:grove.shrubs)
                    var buffer = tile.indices, offset = row.start
                    if rock != nil, let facets = grove.facets, tile.indices === tiles.first?.indices,
                       let start = facets.starts[SIMD3(row.start,row.count,row.base)] {
                        color = facets.color
                        buffer = facets.indices
                        offset = start
                    }
                    bind(shadows ? grove.shadow : color)
                    plants.withUnsafeBytes { bytes in
                        for j in stride(from:0,to:plants.count,by:1024) {
                            let count=min(1024,plants.count-j)
                            encoder.setVertexBytes(bytes.baseAddress!+j*4,length:count*4,index:8)
                            encoder.drawIndexedPrimitives(type:.triangle,indexCount:row.count,indexType:.uint32,
                                indexBuffer:buffer,indexBufferOffset:4*offset,instanceCount:count,
                                baseVertex:row.base,baseInstance:0)
                        }
                    }
                    continue
                }
                if shadows {
                    bind(shadow)
                } else if let state=grove?.solid[row.kind] {
                    bind(state)
                } else {
                    // Distant tree cards, canopy, sprays and mist need cutouts.
                    let mask = row.kind == 0 || row.kind == 8 || row.kind == 10 || row.kind >= 12
                    bind(mask ? shaded:opaque)
                }
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: row.count, indexType: .uint32,
                    indexBuffer: tile.indices, indexBufferOffset: 4 * row.start, instanceCount: row.instances,
                    baseVertex: row.base, baseInstance: row.first)
            }
        }
    }

    /// Draw after glass, once opaque vehicles have populated the depth buffer.
    func drawItems(_ encoder: MTLRenderCommandEncoder, race: RaceSession, eye: SIMD3<Float>, seat: Int = 0) {
        guard let resident = tiles.first else { return }
        items.draw(encoder, race: race, eye: eye, vertices: resident.vertices, indices: resident.indices, seat:seat)
    }
}
