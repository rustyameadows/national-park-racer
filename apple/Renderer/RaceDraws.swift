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

    init(device: MTLDevice, library: MTLLibrary, landscape: RaceLandscape, samples: Int = 1) throws {
        func upload(_ data: Data, _ label: String) throws -> MTLBuffer {
            guard let result = data.withUnsafeBytes({ bytes in
                device.makeBuffer(bytes: bytes.baseAddress!, length: bytes.count, options: .storageModeShared)
            }) else { throw ParkContentError.invalid("Could not upload \(label)") }
            result.label = label
            return result
        }
        func pipeline(_ vertex: String, _ fragment: String, color: Bool) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.label = vertex
            if color {
                p.rasterSampleCount = samples
                p.isAlphaToCoverageEnabled = samples > 1 && fragment == "parkFragment"
            }
            p.vertexFunction = library.makeFunction(name: vertex)
            p.fragmentFunction = library.makeFunction(name: fragment)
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
        items = try RaceItems(device: device, library: library, landscape: landscape, samples:samples)
        tiles = try landscape.meshes.map { mesh in
            try Tile(vertices: upload(mesh.vertices, "Course vertices"),
                     indices: upload(mesh.indices, "Course indices"), draws: mesh.draws)
        }
    }

    /// The caller supplies Frame at 1 and binds the foliage mask at fragment
    /// 0 in the sun pass. Scene color uses the normal parkFragment bindings.
    func draw(_ encoder: MTLRenderCommandEncoder, clip: simd_float4x4, eye: SIMD3<Float>, shadows: Bool) {
        guard let objects,let exposure else { return }
        let m = clip.transpose.columns
        let planes = [m.3 + m.0, m.3 - m.0, m.3 + m.1, m.3 - m.1, m.2, m.3 - m.2]
        encoder.setRenderPipelineState(shadows ? shadow : shaded)
        encoder.setCullMode(.none)
        encoder.setVertexBuffer(objects, offset: 0, index: 3)
        if !shadows {
            var sizes = SIMD2(UInt32(objects.length / 64), UInt32(exposure.length))
            encoder.setVertexBuffer(exposure, offset: 0, index: 4)
            encoder.setVertexBytes(&sizes, length: 8, index: 5)
        }
        var masking = true
        for tile in tiles {
            encoder.setVertexBuffer(tile.vertices, offset: 0, index: 0)
            for row in tile.draws {
                if row.kind == 12 { continue }
                if shadows && (row.kind == 0 || row.kind >= 11) { continue }
                let dist = simd_distance_squared(row.center, eye)
                if dist < row.near * row.near || (row.far > 0 && dist > row.far * row.far) { continue }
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
                if !shadows {
                    // Distant tree cards, canopy, sprays and mist need cutouts.
                    let mask = row.kind == 0 || row.kind == 8 || row.kind == 10 || row.kind >= 12
                    if mask != masking {
                        masking = mask
                        encoder.setRenderPipelineState(mask ? shaded : opaque)
                    }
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
