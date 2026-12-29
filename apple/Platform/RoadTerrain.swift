import CryptoKit
import Foundation
import Metal
import CoreGraphics
import simd
import zlib

/// Compact cartography only. The survey never supplies a race spawn, a kart
/// collision surface or a playable park code. See Tools/roadmap/surveys.py.
struct RoadTerrain: Sendable {
    struct Grid: Decodable, Sendable {
        let width, height, offset, size: Int
        let x0, z0, pitch, low, high: Float
    }
    struct Study: Decodable, Sendable {
        let stations: [[Float]]
        let route, whole: Grid
    }
    struct Frame: Sendable {
        let image: CGImage
        let line: [CGPoint]
        let north: Double
    }
    enum Issue: Error { case file, grid, device, shader, draw }

    let route: [SIMD4<Float>] // Local x, absolute height, local z, distance in metres.
    let place: RoadStudy
    private let data: Data
    private let start: Int
    private let study: Study

    // The packager checks this same table against every survey in Assets.
    private static let surveyDigests = [
        "SierraSurveys.bin": "81cace9a2a7b3e1e74fac10544f72ffef2b1c58194cceebdde46258ffadc1206",
        "PassageSurveys.bin": "fcff9daee887dc3fd232d931b2c2252efbbe4f6166aa5c961b119c563aaa5a45",
        "CountrySurveys.bin": "02e914308fa5136f75ad836afca23e6de194075a6af028598d628af8131e7586",
        "StaircaseSurveys.bin": "d08a157037c878ce6fb939e702a3d9999737e68b10edbc281a39d74a461a0d8e",
        "CaliforniaSurveys.bin": "cc9292464fd7e5450146168ecc0717a6d588464a3efbbe103bc7d7ac9f8cb7e4",
        "ArizonaSurveys.bin": "d05a115d5f3d53747e08f1e9d59c4f0f7aa562b86dbd9ab190759fa31df3c2d9",
        "BigBendSurveys.bin": "246059cf0f8882e6bc16392312bf2c197f285005365a9f88177567fcc8a022d0",
        "IslandTimeSurveys.bin": "b0501cdb27318ff4080e5ba63e57f523a781460d855b3045fa8c54627350c173",
        "BlueRidgeSurveys.bin": "bfac872b804912b932b09b09f3dc1d017bda9f4495aeab85bc813b69c5b0279c",
        "MojaveSurveys.bin": "065ad935d7d3b88a7151bcdc96baf410bb307de66557a350245b0d3a2ea9af01",
    ]

    init(_ place: RoadStudy, url: URL? = Bundle.main.url(forResource:"MojaveSurveys",withExtension:"bin")) throws {
        let file=place.sierra ? "SierraSurveys.bin":place.passage ? "PassageSurveys.bin":place.canyonCountry ? "CountrySurveys.bin":place.staircase ? "StaircaseSurveys.bin":place.california ? "CaliforniaSurveys.bin":place.arizona ? "ArizonaSurveys.bin":place.bend ? "BigBendSurveys.bin":place.island ? "IslandTimeSurveys.bin":"BlueRidgeSurveys.bin"
        let source=place.ridge ? url?.deletingLastPathComponent().appendingPathComponent(file):url
        guard let digest=Self.surveyDigests[place.ridge ? file:"MojaveSurveys.bin"],
              let source, let bytes = try? Data(contentsOf:source,options:.mappedIfSafe),
              bytes.count > 8, bytes.prefix(4) == Data((place.arizona || place.california || place.staircase || place.canyonCountry || place.passage || place.sierra ? "PBA1":place.bend ? "PBT1":place.island ? "PBI1":place.ridge ? "PBR1":"PBM1").utf8),
              SHA256.hash(data:bytes).map({String(format:"%02x",$0)}).joined() == digest
        else { throw Issue.file }
        let end = 8+Int(bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset:4,as:UInt32.self) })
        guard end <= bytes.count else { throw Issue.file }
        let list = try JSONDecoder().decode([String:Study].self,from:bytes[8..<end])
        guard let item = list[place.rawValue], item.stations.count >= 2,
              item.stations.allSatisfy({ $0.count == 4 && $0.allSatisfy(\.isFinite) }),
              item.stations.first?[0] == 0,
              zip(item.stations,item.stations.dropFirst()).allSatisfy({ $0[0] < $1[0] }) else { throw Issue.file }
        self.place=place
        route=item.stations.map { SIMD4($0[1],$0[2],$0[3],$0[0]) }
        study=item
        data=bytes
        start=end
    }

    func unpack(wide:Bool) throws -> (Grid,[UInt16]) {
        let g = wide ? study.whole:study.route
        guard (2...4096).contains(g.width), (2...4096).contains(g.height),
              g.pitch>0, g.high>g.low, g.offset>=0, g.size>0, g.size<=data.count-start,
              g.offset<=data.count-start-g.size else { throw Issue.grid }
        var map = [UInt16](repeating:0,count:g.width*g.height)
        var length = uLongf(map.count*2)
        let status = map.withUnsafeMutableBytes { target in
            data.withUnsafeBytes { source in
                uncompress(target.bindMemory(to:UInt8.self).baseAddress,&length,
                           source.bindMemory(to:UInt8.self).baseAddress?.advanced(by:start+g.offset),uLong(g.size))
            }
        }
        guard status == Z_OK, length == map.count*2 else { throw Issue.grid }
        for row in stride(from:0,to:map.count,by:g.width) {
            for i in (row+1)..<(row+g.width) { map[i] &+= map[i-1] }
        }
        return (g,map)
    }

    /// The same affine projection feeds the vertex shader and the vector
    /// route. Work in local metres before converting any UTM value to Float.
    private struct Lens {
        var right, down, cell, relief: SIMD4<Float>
        init(_ g:Grid,_ study:RoadStudy,_ line:[SIMD4<Float>],wide:Bool,turn:Int) {
            let angle = (wide ? 0 : study.heading) + Float(turn)*(.pi/2)
            let c=cos(angle), s=sin(angle)
            let tilt:Float = wide ? 0.75:0.66
            let exaggeration = wide ? study.wideScale:study.scale
            var u=SIMD4<Float>(c,0,s,0), v=SIMD4<Float>(-tilt*s,-exaggeration,tilt*c,0)
            var low=SIMD2<Float>(repeating:.infinity), high = -low
            func fit(_ p:SIMD4<Float>) {
                let q = SIMD2(simd_dot(p,u),simd_dot(p,v))
                low=simd_min(low,q)
                high=simd_max(high,q)
            }
            if wide {
                for x in [g.x0,g.x0+Float(g.width)*g.pitch] {
                    for z in [g.z0,g.z0+Float(g.height)*g.pitch] {
                        for y in [g.low,g.high] { fit(SIMD4(x,y,z,1)) }
                    }
                }
            } else {
                for point in line { fit(point) }
            }
            let extent=high-low, center=(high+low)*0.5
            let aspect:Float = 16/9
            let span=max(extent.x/(wide ? 0.86:0.72),extent.y*aspect/(wide ? 0.68:0.49))
            u.w = -center.x
            v.w = -center.y
            right = u/span
            down = v*(aspect/span)
            right.w += 0.51
            down.w += 0.447
            cell=SIMD4(g.x0,g.z0,g.pitch,Float(study.index))
            relief=SIMD4(g.low,g.high,exaggeration,wide ? 1:0)
        }
        func project(_ p:SIMD4<Float>) -> CGPoint {
            let xyz = SIMD4(p.x,p.y,p.z,1)
            return CGPoint(x:CGFloat(simd_dot(right,xyz)),y:CGFloat(simd_dot(down,xyz)))
        }
    }

    /// One native UHD render per lens change. Moving along the elevation
    /// profile only updates the vector overlay. No continuous GPU work at rest.
    func render(wide:Bool,turn:Int) throws -> Frame {
        try Task.checkCancellation()
        let (g,values)=try unpack(wide:wide)
        try Task.checkCancellation()
        var lens=Lens(g,place,route,wide:wide,turn:turn)
        guard let device=MTLCreateSystemDefaultDevice(), let library=device.makeDefaultLibrary(),
              let queue=device.makeCommandQueue(), let command=queue.makeCommandBuffer() else { throw Issue.device }
        func raster(_ format:MTLPixelFormat,_ w:Int,_ h:Int,_ shared:Bool) throws -> MTLTexture {
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
            d.storageMode=shared ? .shared:.memoryless
            d.usage=format == .r16Uint ? .shaderRead:.renderTarget
            guard let t=device.makeTexture(descriptor:d) else { throw Issue.device }
            return t
        }
        let map=try raster(.r16Uint,g.width,g.height,true)
        values.withUnsafeBytes { raw in
            if let base=raw.baseAddress {
                map.replace(region:MTLRegionMake2D(0,0,g.width,g.height),mipmapLevel:0,withBytes:base,bytesPerRow:g.width*2)
            }
        }
        let width=3840, height=2160
        let surface=try raster(.bgra8Unorm,width,height,true)
        let pipe=MTLRenderPipelineDescriptor()
        pipe.vertexFunction=library.makeFunction(name:"surveyReliefVertex")
        pipe.fragmentFunction=library.makeFunction(name:"surveyReliefColor")
        pipe.colorAttachments[0].pixelFormat=surface.pixelFormat
        pipe.depthAttachmentPixelFormat = .depth32Float
        let depth=MTLDepthStencilDescriptor()
        depth.depthCompareFunction = .less
        depth.isDepthWriteEnabled = true
        guard let test=device.makeDepthStencilState(descriptor:depth) else { throw Issue.shader }
        let state=try device.makeRenderPipelineState(descriptor:pipe)
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=surface
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0)
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture=try raster(.depth32Float,width,height,false)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        guard let encoder=command.makeRenderCommandEncoder(descriptor:pass) else { throw Issue.draw }
        encoder.setRenderPipelineState(state)
        encoder.setDepthStencilState(test)
        encoder.setVertexBytes(&lens,length:MemoryLayout<Lens>.stride,index:0)
        encoder.setFragmentBytes(&lens,length:MemoryLayout<Lens>.stride,index:0)
        encoder.setVertexTexture(map,index:0)
        encoder.setFragmentTexture(map,index:0)
        encoder.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:(g.width+2)*2,instanceCount:g.height+1)
        encoder.endEncoding()
        try Task.checkCancellation()
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed else { throw command.error ?? Issue.draw }
        try Task.checkCancellation()
        var pixels=Data(count:width*height*4)
        pixels.withUnsafeMutableBytes { raw in
            if let base=raw.baseAddress {
                surface.getBytes(base,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
            }
        }
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let space=CGColorSpace(name:CGColorSpace.sRGB), let provider=CGDataProvider(data:pixels as CFData),
              let image=CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                                space:space,bitmapInfo:CGBitmapInfo(rawValue:flags),provider:provider,decode:nil,
                                shouldInterpolate:true,intent:.defaultIntent) else { throw Issue.draw }
        let north = atan2(-Double(lens.right.z)*16/9,Double(lens.down.z))
        return Frame(image:image,line:route.map(lens.project),north:north)
    }
}
