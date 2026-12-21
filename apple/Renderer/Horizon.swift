import Foundation
import Metal
import simd

/// The 128 m Joshua Tree regional DEM. It stays in Skull Rock's local
/// metre frame and contributes only to the image, never to wheel queries.
@MainActor
final class Horizon {
    private struct Region: Decodable {
        struct Files: Decodable { let ridges: ParkBlock }
        let version, coarse: Int
        let code: String
        let bounds: [Int]
        let utm: [Double]
        let files: Files
    }

    private let pipeline: MTLRenderPipelineState
    private let survey: MTLTexture
    private var grid: SIMD4<Float>

    init(device: MTLDevice, library: MTLLibrary, content: ParkContent) throws {
        let m = try JSONDecoder().decode(Region.self, from: content.manifest("JOTR-region"))
        guard m.code == "JOTR", m.version == 2, m.coarse == 128, m.bounds.count == 4,
              m.bounds[2] == 122_880, m.bounds[3] == 65_536, m.utm.count == 3,
              m.utm[2].isFinite, abs(m.utm[2]) < 10_000 else {
            throw ParkContentError.invalid("Unknown Joshua Tree ridge grid")
        }
        let width = m.bounds[2] / m.coarse + 1, height = m.bounds[3] / m.coarse + 1
        guard m.files.ridges.size == width * height * 3 else {
            throw ParkContentError.invalid("Incomplete Joshua Tree skyline")
        }
        // (x,z) is the survey offset into the texture. Heights are in
        // twelfths of a metre, offset by 128 m, above the park datum.
        grid = SIMD4(10_320 - Float(m.bounds[0]), 1_800 - Float(m.bounds[1]),
                     128 + 46 + Float(m.utm[2]), Float(m.coarse))
        let data = try content.load(m.files.ridges)
        var pixels = [SIMD2<UInt16>](repeating: .zero, count: width * height)
        data.withUnsafeBytes { raw in
            let bytes = raw.bindMemory(to: UInt8.self)
            // pack.py and land.js use unsigned horizontal deltas, reset on
            // each scanline. The third byte is the source land-cover class.
            for row in 0..<height {
                var elevation: UInt16 = 0
                let first = row * width
                for i in first..<(first + width) {
                    elevation &+= UInt16(bytes[3*i]) | (UInt16(bytes[3*i+1]) << 8)
                    pixels[i] = SIMD2(elevation, UInt16(bytes[3*i+2]) * 257)
                }
            }
        }
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg16Unorm, width: width, height: height, mipmapped: false)
        spec.storageMode = .shared
        spec.usage = .shaderRead
        guard let terrain = device.makeTexture(descriptor: spec),
              let vertex = library.makeFunction(name: "horizonVertex"),
              let fragment = library.makeFunction(name: "horizonFragment") else {
            throw ParkContentError.invalid("Cannot create the Joshua Tree horizon pass")
        }
        survey = terrain
        terrain.label = "Joshua Tree • 128 m relief and land cover"
        pixels.withUnsafeBytes { bytes in
            terrain.replace(region: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0,
                            withBytes: bytes.baseAddress!, bytesPerRow: width*4)
        }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.label = "Distant Joshua Tree relief"
        descriptor.colorAttachments[0].pixelFormat = .rgba16Float
        descriptor.depthAttachmentPixelFormat = .depth32Float
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func draw(_ encoder: MTLRenderCommandEncoder) {
        // One strip per row. The caller owns the reversed-depth state,
        // Frame and mineral texture, and restores the opaque kart pipeline.
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexTexture(survey, index: 0)
        encoder.setVertexBytes(&grid, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 514, instanceCount: 256)
    }
}
