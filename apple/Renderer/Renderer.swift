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
    var probeRect, lens: V4
    var lastWorld = matrix_identity_float4x4
    var lastKart = matrix_identity_float4x4
    var temporal = V4.zero
    var race = V4.zero
    var weather = V4.zero
    var clock = V4.zero
    var eyeRemainder = V4.zero
    var bodyOffset = V4.zero

    var cameraSpace:CameraSpace {
        CameraSpace(clip:viewProjection,eye:eye,remainder:eyeRemainder,model:model,relative:bodyOffset)
    }
}

private struct GPUScene {
    let vertex, index: MTLBuffer
    let count, glassCount: Int
    let patches: [MeshPatch]

    init(_ device: MTLDevice, _ mesh: SceneMesh, name: String) throws {
        let indices = mesh.glass.isEmpty ? mesh.indices : mesh.indices + mesh.glass
        guard !mesh.vertices.isEmpty, !mesh.indices.isEmpty,
              let vertex = mesh.vertices.withUnsafeBytes({ bytes in
                  device.makeBuffer(bytes: bytes.baseAddress!,length: bytes.count,options: .storageModeShared)
              }),
              let index = indices.withUnsafeBytes({ bytes in
                  device.makeBuffer(bytes: bytes.baseAddress!,length: bytes.count,options: .storageModeShared)
              }) else { throw ParkContentError.invalid("Could not upload \(name)") }
        vertex.label = name + " vertices"
        index.label = name + " indices"
        self.vertex = vertex
        self.index = index
        count = mesh.indices.count
        glassCount = mesh.glass.count
        patches = mesh.patches
    }

    func draw(_ encoder: MTLRenderCommandEncoder, _ frame: inout Frame, clip: Matrix, glass: Bool = false) {
        encoder.setVertexBuffer(vertex, offset: 0, index: 0)
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 1)
        func range(_ start: Int, _ length: Int) {
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: length, indexType: .uint32,
                                          indexBuffer: index, indexBufferOffset: start*4)
        }
        if glass {
            if glassCount > 0 { range(count, glassCount) }
            return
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

private struct FilmTargets {
    let scene, depth, indirect: MTLTexture
    let history: [MTLTexture]
    let coveredColor, coveredDepth: MTLTexture?

    init(device: MTLDevice, width: Int, height: Int, samples:Int) throws {
        // Keep coverage in Apple GPU tile memory. Only the color and closest
        // reversed-Z surface are resolved for the single-sample film pass.
        func coverage(_ name:String,_ format:MTLPixelFormat) throws -> MTLTexture? {
            guard samples>1 else { return nil }
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:width,height:height,mipmapped:false)
            spec.textureType = .type2DMultisample
            spec.sampleCount = samples
            spec.storageMode = .memoryless
            spec.usage = .renderTarget
            guard let ms = device.makeTexture(descriptor:spec) else { throw Renderer.TargetAllocationError(name:name) }
            ms.label = name
            return ms
        }
        coveredColor = try coverage("Track coverage",.rgba16Float)
        coveredDepth = try coverage("Track coverage Z",.depth32Float)
        func target(_ name: String, _ format: MTLPixelFormat, divisor: Int = 1) throws -> MTLTexture {
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,
                width:max(1,(width+divisor-1)/divisor),height:max(1,(height+divisor-1)/divisor),mipmapped:false)
            spec.usage = [.renderTarget, .shaderRead]
            spec.storageMode = .private
            guard let result = device.makeTexture(descriptor:spec) else { throw Renderer.TargetAllocationError(name:name) }
            result.label = name
            return result
        }
        scene = try target("Scene radiance",.rgba16Float)
        depth = try target("Camera depth",.depth32Float)
        indirect = try target("Contact and glow",.rgba16Float,divisor:2)
        history = try [target("Reprojection A",.rgba16Float),target("Reprojection B",.rgba16Float)]
    }
}

@MainActor
final class Renderer {
    struct TargetAllocationError: LocalizedError {
        let name: String
        var errorDescription: String? { "Insufficient graphics memory for " + name }
    }
    func discardTargets() {
        for eye in eyes {
            eye.previous = nil
            eye.film = nil
            eye.output = nil
        }
    }
    static let format = MTLPixelFormat.bgra8Unorm_srgb
    let device: MTLDevice
    let samples: Int
    var timings:PassTimings?
    private let queue: MTLCommandQueue
    private let shaded, sky, depthOnly, masked, glass, gather, finish: MTLRenderPipelineState
    private let shadowState, skyState, depthState: MTLDepthStencilState
    private let shadows, contact, stone, loom, leaves, signs, nap, cedar, clouds, transport, slopeMap: MTLTexture
    private let probeRect: V4
    private let probeHeight: Float
    private let coat: Coat
    private let tracks: Tracks
    private let secondTracks: Tracks?
    private let dust: Dust
    private let horizon: Horizon?
    private final class ViewState {
        var previous: Frame?
        var previousTick: UInt64?
        var patchGeneration = -1
        var sampleIndex = 0
        var film: FilmTargets?
        var sunAnchor: V3?
        var conditions: Conditions?
        var output: MTLTexture?
    }
    private let eyes = [ViewState(),ViewState()]
    private let secondSun: MTLTexture?
    private let secondActor: Int?
    private let secondCoat: Coat?
    var freestyle:FreestyleHUD {
        get { acting.freestyle }
        set { acting.freestyle = newValue }
    }
    private let acting: DriverActing
    private let region: ExploreDraws?
    private struct Companion {
        let draws: ExploreDraws
        let origin: V3
        let light,leaves: MTLTexture
        let probe: V4
        let height: Float
    }
    private let companion: Companion?
    let territory: RegionStream?
    let ridge: RidgeDraws?
    private let ridgeFinds: FindDraws?
    let secondTerritory: RegionStream?
    private var liveStage = false
    private let walkIndex: Int?
    var conditions = Conditions()
    var studio = false
    private var studioSide = 0.0
    func replayGesture() { acting.replay(studioCue,side:studioSide) }
    func setupStudio(side:Double,empty:Bool) { studioSide = side; acting.emptyCockpit = empty }
    var studioCue: Int? {
        didSet {
            acting.studioCue = studioCue
            if oldValue != studioCue { replayGesture() }
        }
    }
    var finishTime = 0.0
    private let forecast: ForecastDraws
    // A centered eight-point low-discrepancy sequence in pixel units.
    private static let offsets: [SIMD2<Float>] = [
        [1,-3],[-3,3],[5,-7],[-7,-1],[3,5],[-1,-5],[7,1],[-5,7]
    ]
    private let landscape: GPUScene?
    private let maple: GPUScene
    private let actor: Int
    private let road: RaceDraws?
    private let courseSun: V3
    private let courseData: V4
    private let pack: [Int:(GPUScene,[V3])]
    private let hubs: [V3]
    private let frames = DispatchSemaphore(value:3)
    var linked=false
    var recordGPU:(@Sendable (Double)->Void)?

    // A display link already schedules its drawable. Timed presentation
    // is valid only for drawables obtained directly from the view.
    private func present(_ drawable:CAMetalDrawable,on command:MTLCommandBuffer,racing:Bool) {
        if !linked && racing { command.present(drawable,afterMinimumDuration:0.0155) }
        else { command.present(drawable) }
        command.addCompletedHandler { [frames,recordGPU] buffer in
            frames.signal()
            recordGPU?((buffer.gpuEndTime-buffer.gpuStartTime)*1000)
        }
    }

    init(device: MTLDevice, assets: DriveAssets, secondDriver: Int? = nil, highDetail: Bool = false) throws {
        guard MemoryLayout<MeshVertex>.stride == 64, MemoryLayout<MeshVertex>.offset(of: \.uv) == 56,
              MemoryLayout<Frame>.stride == 704, MemoryLayout<Frame>.offset(of: \.lastWorld) == 480,
              MemoryLayout<Frame>.offset(of: \.eyeRemainder) == 672,
              let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary()
        else { throw ParkContentError.invalid("Metal library or buffer layout is invalid") }
        self.device = device
        self.queue = queue
        queue.label = "Parkbound"
        let preferred = highDetail ? [4, 2] : [2, 4]
        let desert = assets.ground.district != nil, stage = assets.race?.streamed == true
        let mountainRace = assets.race != nil && (assets.ground.ridge != nil || assets.race?.code=="GRSM")
        let coverage = assets.race == nil && !desert ? 1 : (preferred.first { device.supportsTextureSampleCount($0) } ?? 1)
        samples = coverage
        func pipeline(_ vertex: String, _ fragment: String? = nil, color: MTLPixelFormat = .rgba16Float,
                      depthTest: Bool = true, translucent: Bool = false) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.label = vertex
            if depthTest && fragment != nil && color != .invalid { p.rasterSampleCount = coverage }
            p.vertexFunction = library.makeFunction(name:vertex)
            if let fragment {
                if fragment=="raceOpaque" {
                    p.fragmentFunction=try RaceDraws.opaqueFragment(library,material:mountainRace ? RaceDraws.vehicle:nil)
                } else {
                    p.fragmentFunction = library.makeFunction(name:fragment)
                }
                p.colorAttachments[0].pixelFormat = color
                if fragment == "printImage" { p.colorAttachments[1].pixelFormat = .rgba16Float }
                if translucent {
                    let attachment = p.colorAttachments[0]!
                    attachment.isBlendingEnabled = true
                    attachment.sourceRGBBlendFactor = .sourceAlpha
                    attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
                    attachment.sourceAlphaBlendFactor = .one
                    attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                }
            }
            p.depthAttachmentPixelFormat = depthTest ? .depth32Float : .invalid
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
        func pattern(_ data: Data, _ name: String, size: Int = 1024, rows: Int? = nil,
                     paired: Bool = false) throws -> MTLTexture {
            let height = rows ?? size
            let stride = size * (paired ? 2 : 4)
            guard data.count == stride*height else { throw ParkContentError.invalid(name+" size") }
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:paired ? .rg8Unorm : .rgba8Unorm,
                                                                width:size,height:height,mipmapped:true)
            spec.usage = .shaderRead
            spec.storageMode = .shared
            guard let result = device.makeTexture(descriptor:spec), let command = queue.makeCommandBuffer(),
                  let blit = command.makeBlitCommandEncoder() else { throw ParkContentError.invalid(name) }
            result.label = name
            data.withUnsafeBytes {
                result.replace(region:MTLRegionMake2D(0,0,size,height),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:stride)
            }
            blit.generateMipmaps(for:result)
            blit.endEncoding()
            command.commit()
            return result
        }
        // Blue Ridge roads use their own pipelines. Only opaque kart
        // bodies use this program, including in the two-camera path.
        let opaqueCars = mountainRace || (assets.race != nil && !stage)
        shaded = try pipeline("parkVertex",opaqueCars ? "raceOpaque":"parkFragment")
        glass = try pipeline("parkVertex","glassFragment",translucent:true)
        masked = try pipeline("canopyVertex","canopyMask",color:.invalid)
        gather = try pipeline("skyVertex","gatherLight",depthTest:false)
        finish = try pipeline("skyVertex","printImage",color:Renderer.format,depthTest:false)
        sky = try pipeline("skyVertex","skyFragment")
        depthOnly = try pipeline("shadowVertex")
        shadowState = try depth(.less)
        depthState = try depth(.greater)
        skyState = try depth(.greaterEqual,write:false)
        let split = secondDriver != nil
        secondActor = secondDriver
        secondSun = split ? try map(3072,"P2 • granite and sun") : nil
        shadows = try map(split || (assets.race != nil && !highDetail) ? 3072 : 4096,"Granite and sun")
        forecast = try ForecastDraws(device:device,library:library,samples:coverage)
        walkIndex = assets.explore.flatMap { $0.isWalk ? $0.index : nil }
        region = try assets.explore.map { try ExploreDraws(device:device,library:library,landscape:$0) }
        if let other=assets.companion {
            let store=assets.content
            let plants:MTLTexture
            if let spray=other.spray { plants=try pattern(spray,"Hidden Valley foliage") }
            else {
                struct Page:Decodable { let files:[String:ParkBlock] }
                let atlas=try JSONDecoder().decode(Page.self,from:store.manifest("JOTR-skull"))
                guard let block=atlas.files["leaves"] else { throw ParkContentError.invalid("Missing Skull Rock leaves") }
                plants=try MTKTextureLoader(device:device).newTexture(data:store.load(block),options:[.SRGB:false,.generateMipmaps:true])
            }
            companion=try Companion(draws:ExploreDraws(device:device,library:library,landscape:other),
                origin:other.isWalk ? .zero:V3(10320,46,1800),light:pattern(other.transport,"Companion irradiance",size:2048),
                leaves:plants,probe:other.probeRect,height:other.probeHeight)
        } else { companion=nil }
        ridge = try assets.ground.ridge.map {
            guard let block=$0.manifest.geometry["fabric"] else {throw ParkContentError.invalid("Mountain surface material")}
            let fabric = try pattern(assets.content.load(block), "Leaf and crown texture", size: 512)
            let code = $0.manifest.code
            let habitat, flanks, canopy: MTLTexture
            if let district=DesertDistrict.find(code), district.usesSparseRelief {
                guard let cover = $0.manifest.geometry["habitat"],
                      let desert = $0.manifest.geometry["canopy"] else {
                    throw ParkContentError.invalid("Missing land cover for "+code)
                }
                habitat = try pattern(assets.content.load(cover), code+" • Land cover", size: Int(district.bounds.z)/16, rows: Int(district.bounds.w)/16)
                canopy = try pattern(assets.content.load(desert), code+" • Scrub and grasses", size: 512)
                if district.isArizona || district.isCalifornia || district.usesHighHorizon || district.isUtahPlateau {
                    guard let light = $0.manifest.geometry["flanks"] else {
                        throw ParkContentError.invalid("Missing wall light for "+code)
                    }
                    flanks = try pattern(assets.content.load(light), code+" • Slopes and sun exposure", size: Int(district.bounds.z)/16, rows: Int(district.bounds.w)/16)
                } else {
                    flanks = fabric
                }
            } else if DesertDistrict.find(code)?.isIsland == true {
                guard let cover = $0.manifest.geometry["habitat"],
                      let uplands = $0.manifest.geometry["flanks"],
                      let leaves = $0.manifest.geometry["canopy"] else {
                    throw ParkContentError.invalid("Missing cover for " + code)
                }
                let side = code == "HILO" ? 1536 : code == "AKAK" ? 1024 : 2560
                canopy = try pattern(assets.content.load(leaves), "Island • Broadleaf and fern")
                flanks = try pattern(assets.content.load(uplands), "Island • Distant slopes", size: 2176, rows: 2880)
                habitat = try pattern(assets.content.load(cover), code + " • Vegetation and rock", size: side)
            } else {
                habitat = fabric
                flanks = fabric
                canopy = fabric
            }
            let basalt, strata, summit: MTLTexture
            if code == "HAVO" || code == "COCR" {
                guard let relief = $0.manifest.geometry["basalt"],
                      let outcrops = $0.manifest.geometry["strata"],
                      let flows = $0.manifest.geometry["summit"] else {
                    throw ParkContentError.invalid("Missing lava or surveyed relief for " + code)
                }
                basalt = try pattern(assets.content.load(relief), "Kīlauea • Basalt")
                strata = try pattern(assets.content.load(outcrops), "Kīlauea • Measured slopes", size: 2560)
                summit = try pattern(assets.content.load(flows), "Halemaʻumaʻu • April relief", size: 2980, rows: 2260)
            } else if DesertDistrict.find(code)?.isCanyonCountry == true {
                guard let slopes = $0.manifest.geometry["ledges"] else {
                    throw ParkContentError.invalid("Missing local cliff lighting for " + code)
                }
                basalt = fabric
                strata = fabric
                summit = try pattern(assets.content.load(slopes), "Cedar Mesa • Cliffs and shade", size: 4096, rows: 2048)
            } else {
                basalt = fabric
                strata = fabric
                summit = fabric
            }
            return try RidgeDraws(device: device, library: library, content: assets.content, ground: $0,
                                  samples: coverage, fabric: fabric, habitat: habitat, basalt: basalt, strata: strata,
                                  summit: summit, flanks: flanks, canopy: canopy) { field in
                try pattern(field, "Loop Road • Juniper and pine shade", size: CinderShade.width,
                            rows: CinderShade.rows, paired: true)
            }
        }
        ridgeFinds = try assets.ground.ridge != nil && assets.race == nil ? FindDraws(device,library,content:assets.content,samples:coverage):nil
        territory = try assets.ground.regional && assets.ground.ridge == nil ? RegionStream(device:device,library:library,store:assets.content,
            ground:assets.ground,samples:coverage,stage:stage):nil
        if stage && split && assets.ground.ridge == nil {
            let secondGround = try SkullRockGround(content:assets.content,code:assets.ground.code)
            secondTerritory = try RegionStream(device:device,library:library,store:assets.content,
                ground:secondGround,samples:coverage,stage:true)
            secondTracks = try Tracks(device:device,library:library)
        } else { secondTerritory=nil; secondTracks=try stage && split ? Tracks(device:device,library:library) : nil }
        secondCoat = try secondDriver.map { try Coat(device:device,library:library,queue:queue,content:assets.content,pose:assets.poseURL,driver:$0,samples:coverage) }
        contact = try map(assets.race == nil || split ? 1024 : (highDetail ? 2048 : 1536),"Kart contact")
        stone = try pattern(assets.stone,"Desert mineral")
        loom = try pattern(assets.loom,"Driver weave")
        nap = try pattern(assets.nap,"Undercoat")
        cedar = try pattern(assets.cedar,"Weathered cedar")
        transport = try pattern(assets.transport,"Skull Rock indirect illumination",size:2048)
        probeRect = assets.race?.probeRect ?? assets.probeRect
        probeHeight = assets.race?.probeHeight ?? assets.probeHeight
        clouds = try MTKTextureLoader(device:device).newTexture(data:assets.sky,options:[.SRGB:!desert && (assets.race != nil || walkIndex != nil),.generateMipmaps:true,.origin:MTKTextureLoader.Origin.topLeft])
        slopeMap = try Self.gradients(device:device,queue:queue,library:library,stone:stone)
        tracks = try Tracks(device:device,library:library)
        dust = try Dust(device:device,library:library,samples:coverage)
        horizon = try desert ? nil : Horizon(device:device,library:library,content:assets.content)
        coat = try Coat(device:device,library:library,queue:queue,content:assets.content,pose:assets.poseURL,driver:assets.actor,samples:coverage)
        if let race = assets.race {
            leaves = try stage ? MTKTextureLoader(device:device).newTexture(data:assets.leaves,options:[.SRGB:false,.generateMipmaps:true]) : pattern(assets.leaves,"Race foliage")
            road = try RaceDraws(device:device,library:library,landscape:race,samples:coverage)
            courseSun = race.sun
            courseData = V4(Float(race.index+1),race.scale,0,0)
            landscape = nil
        } else {
            leaves = try walkIndex != nil ? pattern(assets.leaves,"Walk foliage") : MTKTextureLoader(device:device).newTexture(data:assets.leaves,options:[.SRGB:false,.generateMipmaps:true])
            road = nil
            courseSun = assets.districtSun ?? assets.explore?.sun ?? .zero
            courseData = .zero
            landscape = assets.explore == nil && !desert ? try GPUScene(device,assets.terrain,name:"Skull Rock") : nil
        }
        signs = try MTKTextureLoader(device:device).newTexture(data:assets.signs,options:[.SRGB:true,.generateMipmaps:true,.origin:MTKTextureLoader.Origin.topLeft])
        actor = assets.actor
        pack = try assets.opponents.mapValues { (try GPUScene(device,$0,name:"Rival"),$0.hubs) }
        maple = try GPUScene(device,assets.maple,name:ParkGeometry.driverNames[assets.actor])
        hubs = assets.maple.hubs
        var animated = pack.mapValues { $0.0.vertex }
        animated[assets.actor] = maple.vertex
        acting = try DriverActing(device:device,library:library,content:assets.content,pose:assets.poseURL,
                                  driver:assets.actor,vertices:animated)
    }

    private static func gradients(device: MTLDevice, queue: MTLCommandQueue,
                                  library: MTLLibrary, stone: MTLTexture) throws -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:stone.width,height:stone.height,mipmapped:true)
        desc.storageMode = .private
        desc.usage = [.shaderRead,.shaderWrite]
        guard let texture = device.makeTexture(descriptor:desc),
              let kernel = library.makeFunction(name:"mineralGradient"),
              let command = queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder()
        else { throw ParkContentError.invalid("Could not prepare mineral gradients") }
        let pipeline = try device.makeComputePipelineState(function:kernel)
        texture.label = "Filtered stone and sand gradients"
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(stone,index:0)
        encoder.setTexture(texture,index:1)
        encoder.dispatchThreads(MTLSize(width:stone.width,height:stone.height,depth:1),
                                threadsPerThreadgroup:MTLSize(width:16,height:16,depth:1))
        encoder.endEncoding()
        guard let blit = command.makeBlitCommandEncoder() else { throw ParkContentError.invalid("Gradient mipmaps") }
        blit.generateMipmaps(for:texture)
        blit.endEncoding()
        command.commit()
        return texture
    }

    private func uniforms(pose: PBPose, camera: Chase, ground: SkullRockGround, aspect: Float, anchor: V3) -> Frame {
        let (eye,view) = camera.view(pose,ground:ground)
        let fov = camera.sight?.fov ?? (0.82+Float(abs(pose.speed))*0.0035)
        let projection = camera.sight?.orthoWidth.map {
            // Fit the entire relief between the near and far planes, from
            // rim to riverbed or from the Coast Ranges to the Pacific.
            studioProjection(width:$0,aspect:aspect,far:["GRCA","PSUR","LEOC","AMPH","HOGB","LCYN","BURR","GOOS","VALL","MOKI","NABR","DIAB","DECP","EBEY","SEQU","KICA","TIOG"].contains(ground.code) ? 3600 : 1000)
        } ?? perspective(aspect:aspect,fov:fov)
        let clip = projection*view
        let sun = conditions.light(simd_length_squared(courseSun) > 0.2 ? normalize(courseSun) : normalize(V3(-0.87751,0.43048,0.21134)))
        let p = pose.position
        let model = pose.model
        func hub(_ i: Int, _ elevation: Double) -> V4 {
            let h = hubs[i]
            let rest = (model * V4(h.x,0,h.z,1)).y
            let movement = pose.airborne == 0 ? min(0.042,max(-0.05,Float(elevation-46)-rest)) : 0
            return V4(h,movement)
        }
        var frame = Frame(viewProjection:clip, inverseViewProjection:clip.inverse,
                     sunView:sunlight(anchor,sun:sun,radius:66,staticRaceMapSize:ground.district != nil ? shadows.width:0),
                     closeView:sunlight(p,sun:sun,radius:2.4),
                     model:matrix_identity_float4x4, eye:V4(eye,1),sun:V4(sun,0),
                     kart:V4(p,1),motion:V4(Float(pose.spinDistance),Float(pose.steer),Float(pose.charge),Float(actor)),
                     leftRear:hub(0,pose.wheelRL),rightRear:hub(1,pose.wheelRR),
                     leftFront:hub(2,pose.wheelFL),rightFront:hub(3,pose.wheelFR),
                     probeRect:probeRect,lens:V4(probeHeight,tan(fov/2),camera.distance,Float(pose.speed)))
        if ground.district != nil && !studio && camera.sight?.orthoWidth == nil {
            let low=camera.sight?.eyeRemainder ?? .zero
            frame.eyeRemainder=V4(low,1)
            let center=SIMD3(pose.x-10320,pose.y-46,pose.z-1800)
            let relative=V3(center-SIMD3<Double>(eye))-low
            frame.bodyOffset=V4(relative,1)
            if pose.stuntRoll != 0 || pose.stuntFlip != 0 {
                frame.bodyOffset+=pose.model(at:.zero).columns.3-V4(0,0,0,1)
            }
        }
        return frame
    }

    private func raceFrame(_ session: RaceSession, _ camera: Chase, aspect: Float, anchor: V3, seat: Int, ferry:FerryView?) -> Frame {
        let kart = session.karts[seat]
        let courseSun = conditions.light(self.courseSun)
        let cut = ferry.map { RaceScenic(eye:$0.eye,target:$0.target,fov:$0.fov) } ?? camera.finishShot ?? session.scenic
        let column=ferry?.driver.columns.3
        let position=column.map { V3($0.x,$0.y,$0.z) } ?? kart.position
        // Studio can project the original lap mesh onto its surveyed map.
        // All normal race views, including the finish, stay in perspective.
        let (eye,view,offset): (V3,Matrix,V3)
        if let sight = camera.sight, sight.orthoWidth != nil {
            (eye,view) = sight.view
            offset = eye-position
        } else {
            (eye,view,offset) = cut.map { ($0.eye,lookAt($0.eye,$0.target),$0.eye-position) } ?? camera.raceView(kart,route:session.route)
        }
        let standard = session.chaseFieldOfView(seat:seat,aspect:aspect)
        let fov = cut.map { $0.fov * .pi/180 } ?? (standard+(57 * Float.pi/180-standard)*camera.raceBlend)
        let clip = (camera.sight?.orthoWidth.map { studioProjection(width:$0,aspect:aspect) } ?? perspective(aspect:aspect,fov:fov))*view
        var f = Frame(viewProjection:clip,inverseViewProjection:clip.inverse,
                      sunView:sunlight(anchor,sun:courseSun,radius:91,staticRaceMapSize:shadows.width),
                      closeView:sunlight(position,sun:courseSun,radius:22),
                      model:matrix_identity_float4x4,eye:V4(eye,1),sun:V4(courseSun,0),
                      kart:V4(position,1),motion:.zero,
                      leftRear:.zero,rightRear:.zero,leftFront:.zero,rightFront:.zero,
                      probeRect:probeRect,lens:V4(probeHeight,tan(fov/2),camera.distance,Float(kart.speed)))
        f.race = V4(courseData.x,courseData.y,Float(session.route.length),Float(session.raceTime))
        if session.route.isStage || ridge != nil {
            f.eyeRemainder=V4(cut == nil ? offset-(eye-position):.zero,1)
            f.bodyOffset=V4(-offset,1)
        }
        if let ferry {
            f.lens.w=0
            f.race.w=ferry.seconds
        }
        return f
    }
    private func driverFrame(_ f: Frame, kart: RaceKart, hubs: [V3]) -> Frame {
        var v = f
        v.model = kart.model
        v.bodyOffset=kart.model.columns.3-f.eye-f.eyeRemainder
        v.bodyOffset.w=1
        v.kart = V4(kart.position,1)
        v.motion = V4(Float(kart.pose.spinDistance)*0.62/1.62,Float(kart.pose.steer),Float(kart.pose.charge),Float(kart.driver))
        v.leftRear = V4(hubs[0],0); v.rightRear = V4(hubs[1],0)
        v.leftFront = V4(hubs[2],0); v.rightFront = V4(hubs[3],0)
        return v
    }

    private func stageCenter(_ race:RaceSession,_ seat:Int) -> SIMD2<Double> {
        let p=race.karts[seat].position
        return SIMD2(Double(p.x),Double(p.z))/race.route.scale
    }
    func startStage(_ race: RaceSession) async throws {
        guard race.route.isStage && ridge == nil else { return }
        guard let territory, !race.isSplit || secondTerritory != nil else {
            throw ParkContentError.invalid("Missing stage viewport")
        }
        let point=stageCenter(race,0)
        async let first:Void=territory.start(at:point)
        if let secondTerritory { try await secondTerritory.start(at:stageCenter(race,1)) }
        try await first
        liveStage=true
    }
    private func drawPark(_ encoder:MTLRenderCommandEncoder, frame:Frame, eye:V3,
                          shadow:Bool, glass:Bool = false, visit:ExploreSession?, seat:Int = 0) {
        let stream = seat == 0 ? territory:secondTerritory
        let country:RegionDraws? = !studio && stream?.draws.active == true ? stream?.draws:nil
        var f=frame
        func bind(_ f:inout Frame) {
            encoder.setVertexBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
            encoder.setFragmentBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
        }
        if glass,let ridgeFinds,let visit {
            bind(&f)
            ridgeFinds.props(encoder,visit,eye,accents:true)
            return
        }
        if !glass && (country != nil || ridge != nil) {
            // A race keeps its authored scaled station, chassis and camera.
            // Terrain, culling and road paint always use survey metres.
            if frame.race.z>0 {
                let k=frame.race.y
                let scale=Matrix(diagonal:V4(k,k,k,1))
                f.viewProjection=frame.viewProjection*scale
                f.sunView=frame.sunView*scale
                f.closeView=frame.closeView*scale
                f.eye/=V4(k,k,k,1)
                let exact=(SIMD3<Double>(eye)+SIMD3(Double(frame.eyeRemainder.x),Double(frame.eyeRemainder.y),
                                                  Double(frame.eyeRemainder.z)))/Double(k)
                f.eyeRemainder=V4(V3(exact-SIMD3<Double>(eye/k)),frame.eyeRemainder.w)
                f.kart/=V4(k,k,k,1)
                bind(&f)
                ridge?.draw(encoder,clip:shadow ? f.sunView:f.viewProjection,eye:eye/k,shadow:shadow,race:true)
                country?.draw(encoder,clip:shadow ? f.sunView:f.viewProjection,eye:eye/k,shadows:shadow)
                return
            }
            bind(&f)
            ridge?.draw(encoder,clip:shadow ? f.sunView:f.viewProjection,eye:eye,shadow:shadow,race:false)
            if !shadow,let ridgeFinds, let visit { ridgeFinds.props(encoder,visit,eye,accents:false) }
            country?.draw(encoder,clip:shadow ? f.sunView:f.viewProjection,eye:eye,shadows:shadow)
        }
        func materials(_ foliage:MTLTexture,_ light:MTLTexture) {
            if shadow { encoder.setFragmentTexture(foliage,index:0) }
            else {
                encoder.setFragmentTexture(foliage,index:4)
                encoder.setFragmentTexture(signs,index:5)
                encoder.setFragmentTexture(light,index:7)
            }
        }
        guard let region else { return }
        let walk=walkIndex != nil
        if let country,let companion,walk ? country.showsSkull:country.showsWalk {
            let offset=companion.origin-(walk ? .zero:V3(10320,46,1800))
            let shift=translation(offset)
            var other=frame
            other.viewProjection=frame.viewProjection*shift
            other.sunView=frame.sunView*shift
            other.closeView=frame.closeView*shift
            other.eye -= V4(offset,0)
            other.kart -= V4(offset,0)
            other.probeRect=companion.probe
            other.lens.x=companion.height
            other.race=walk ? .zero:V4(1,1,0,frame.clock.x)
            other.clock.w=1
            bind(&other)
            materials(companion.leaves,companion.light)
            companion.draws.draw(encoder,clip:shadow ? other.sunView:other.viewProjection,eye:eye-offset,
                                 shadows:shadow,glass:glass,explore:nil,country:country)
        }
        materials(leaves,transport)
        if let companion, country?.showsWalk == true, !walk, !shadow, let visit, visit.isWalk {
            bind(&f)
            companion.draws.props(encoder,visit,eye,accents:glass)
        }
        if country == nil || (walk ? country?.showsWalk == true:country?.showsSkull == true) {
            f.clock.w = country == nil ? 0:1
            bind(&f)
            region.draw(encoder,clip:shadow ? f.sunView:f.viewProjection,eye:eye,shadows:shadow,glass:glass,explore:visit,country:country)
        }
    }

    @discardableResult
    func render(pose: PBPose, camera: Chase, ground: SkullRockGround, descriptor: MTLRenderPassDescriptor,
                drawable: CAMetalDrawable? = nil, race: RaceSession? = nil, explore: ExploreSession? = nil,
                seat: Int = 0, postcard: MTLTexture? = nil, pair:MTLCommandBuffer? = nil,
                rivalLimit:Float = .infinity, ferry:FerryView? = nil) throws -> MTLCommandBuffer? {
        let eyeState = eyes[seat]
        // Each seat retains its own light grid. Switching to the other
        // driver's cached map during a recenter changes whole patches of shade.
        let shadows = seat == 0 ? self.shadows : (secondSun ?? self.shadows)
        let actor = seat == 0 ? self.actor : (secondActor ?? self.actor)
        let (maple,hubs) = pack[actor] ?? (self.maple,self.hubs)
        let coat = seat == 0 ? self.coat : (secondCoat ?? self.coat)
        if eyeState.conditions != conditions {
            eyeState.previous = nil
            eyeState.sunAnchor = nil
            eyeState.conditions = conditions
        }
        let terrain = seat == 0 ? territory : secondTerritory
        if let race,race.route.isStage,ridge == nil {
            guard let terrain else { throw ParkContentError.invalid("Missing race terrain") }
            let point=stageCenter(race,seat)
            if liveStage { terrain.follow(point,flight:false) }
            else if terrain.needsRefresh(at:point) { try terrain.prepareCapture(at:point) }
            guard terrain.draws.active,terrain.draws.towerCount>0 else {
                throw ParkContentError.invalid("Missing stage skyline")
            }
        }
        if let terrain,terrain.generation != eyeState.patchGeneration {
            eyeState.patchGeneration=terrain.generation
            eyeState.sunAnchor=nil
        }
        let previousTick = eyeState.previousTick
        let sampleIndex = eyeState.sampleIndex
        let sunAnchor = eyeState.sunAnchor
        if drawable != nil && frames.wait(timeout:.now()) != .success { return nil }
        var committed = false
        defer { if drawable != nil && !committed { frames.signal() } }
        guard let color = descriptor.colorAttachments[0].texture,
              let command = pair ?? queue.makeCommandBuffer() else { throw ParkContentError.invalid("Metal command buffer") }
        command.label = race?.route.code ?? ground.code+" drive"
        if eyeState.film?.scene.width != color.width || eyeState.film?.scene.height != color.height {
            eyeState.previous = nil
            eyeState.film = nil
            eyeState.film = try FilmTargets(device:device,width:color.width,height:color.height,samples:samples)
        }
        guard let film = eyeState.film else { throw ParkContentError.invalid("Offscreen surfaces") }
        // The ferry is the one moving landscape caster. Render it into
        // reflections and refresh its shadow as it leaves the pier.
        let wasSailing=ridge?.vesselPose != nil
        ridge?.vesselPose=ferry?.vessel
        let model = ferry?.driver ?? race?.karts[seat].model ?? pose.model
        let pos = ferry.map { V3($0.driver.columns.3.x,$0.driver.columns.3.y,$0.driver.columns.3.z) }
                  ?? race?.karts[seat].position ?? pose.position
        let focus = camera.sight?.shadowCenter ?? pos
        let refresh = ferry != nil || wasSailing || (sunAnchor.map { simd_distance($0,focus) > 14 } ?? true)
        let anchor = refresh ? focus : (sunAnchor ?? focus)
        // At Cook’s Meadow, restarting the landscape pass intermittently
        // stalls the GPU before the kart shadows on M1 Pro. Keep issuing
        // the pass, but retain the 14 m anchor so texels stay fixed.
        let redrawSun = refresh || race?.route.code == "YOSE"
        let aspect = Float(color.width)/Float(color.height)
        var f = race.map { raceFrame($0,camera,aspect:aspect,anchor:anchor,seat:seat,ferry:ferry) }
            ?? uniforms(pose:pose,camera:camera,ground:ground,aspect:aspect,anchor:anchor)
        if let district=ground.district { f.race.x = district.material }
        if let walkIndex { f.race = V4(Float(walkIndex+1),1,0,Float(pose.ticks)/120) }
        f.weather = conditions.uniforms
        let seconds = race.map { $0.raceTime } ?? Double(pose.ticks)/120
        // In multisampled passes clock.w enables fractional foliage coverage. A
        // single-sample fallback must still discard transparent pixels.
        f.clock = V4(ferry?.seconds ?? Float(seconds+finishTime),Float(conditions.time),Float(conditions.phenomenon),samples > 1 ? 1:0)
        if seat == 0 {
            let surface = race == nil && !studio ? Int(ground.surface(x:pose.x,z:pose.z)) : -1
            try acting.encode(command:command,pose:pose,race:race,coat:self.coat,secondCoat:secondCoat,
                              studio:studio,finishTime:finishTime,surface:surface,
                              collected:explore?.book.bag ?? 0,stamps:explore?.book.stamps ?? 0)
        }
        // Project the moving kart separately so the parked camera and the
        // moving background never share a velocity. A new view starts clean.
        func direction(_ clip:Matrix) -> V3 {
            let r = clip.transpose.columns.3
            return V3(r.x,r.y,r.z)
        }
        var snapshot = f
        snapshot.model = model
        if ferry == nil, !wasSailing, let prior = eyeState.previous, let tick = previousTick, pose.ticks >= tick, pose.ticks-tick <= 16,
           simd_length(prior.eye-f.eye) < (race == nil ? 1.35:5.0), abs(prior.lens.z-f.lens.z)<0.45,
           (race == nil && f.race.x >= 0 || dot(direction(prior.viewProjection),direction(f.viewProjection))>0.85) {
            if f.eyeRemainder.w>0 && prior.eyeRemainder.w>0 {
                (f.lastWorld,f.lastKart)=snapshot.cameraSpace.history(from:prior.cameraSpace)
            } else {
                f.lastWorld = prior.viewProjection * f.inverseViewProjection
                f.lastKart = prior.viewProjection * prior.model * model.inverse * f.inverseViewProjection
            }
            f.temporal.x = 1
        }
        // With multisampled geometry, a narrow phase supplies
        // new shading samples without moving fine silhouettes a pixel.
        let span:Float = race == nil && f.race.x >= 0 ? 1 : (f.temporal.x == 0 ? 0:0.16)
        let jitter = Self.offsets[sampleIndex] * (span/16)
        f.temporal.y = Float(sampleIndex)
        f.temporal.z = jitter.x
        f.temporal.w = jitter.y
        var shift = matrix_identity_float4x4
        shift.columns.3.x = 2*jitter.x/Float(color.width)
        shift.columns.3.y = -2*jitter.y/Float(color.height)
        f.viewProjection = shift * f.viewProjection
        f.inverseViewProjection = f.viewProjection.inverse
        var rider = race.map { driverFrame(f,kart:$0.karts[seat],hubs:hubs) } ?? f
        rider.model = model
        rider.bodyOffset=f.bodyOffset
        let eye = V3(f.eye.x,f.eye.y,f.eye.z)
        var rivals: [(GPUScene,Frame)] = []
        if let ferry, let race {
            func park(_ car: inout Frame,_ model:Matrix) {
                car.kart=model.columns.3
                car.bodyOffset=model.columns.3-f.eye
                car.bodyOffset.w=1
                car.model=model
                car.motion=V4(0,0,0,car.motion.w)
            }
            park(&rider,ferry.driver)
            if let other=ferry.passenger,race.isSplit,let (mesh,wheels)=pack[race.karts[1].driver] {
                var guest=driverFrame(f,kart:race.karts[1],hubs:wheels)
                park(&guest,other)
                rivals.append((mesh,guest))
            }
        } else if let race {
            // The next arm of the Fold can be 600 m ahead on the road
            // and only 175 m across the ravine. Cull in survey metres
            // before the per-seat frustum pass. Depth still tests each rim.
            let reach = min(rivalLimit, race.route.code == "BURR" ? 560 * Float(race.route.scale) : 145)
            for kart in race.karts where kart.driver != actor && kart.visible && simd_distance_squared(kart.position,pos) < reach*reach {
                let entry = kart.driver == self.actor ? (self.maple,self.hubs) : pack[kart.driver]
                guard let (mesh,wheels) = entry else { continue }
                rivals.append((mesh,driverFrame(f,kart:kart,hubs:wheels)))
            }
        }
        // Only submit visible competitors to the color and glass passes.
        // Cars behind the camera still cast shadows onto the track ahead.
        let visible = rivals.filter { _, car in
            // A trailing kart between the camera and this driver can otherwise
            // fill the screen during a pass. Keep its shadow and the other view.
            let toPlayer = pos-eye
            let gap = V3(car.kart.x,car.kart.y,car.kart.z)-eye
            let along = dot(gap,toPlayer)/max(0.01,simd_length_squared(toPlayer))
            if ferry == nil && along < 0.84 && along > -0.32 && simd_length(gap-toPlayer*along) < 2.36 { return false }
            let d = f.viewProjection * V4(car.kart.x,car.kart.y+1.15,car.kart.z,1)
            return d.w > -1.7 && abs(d.x) < d.w+5.5 && abs(d.y) < d.w+6.2
        }
        let mask: MTLTexture
        if let race,race.route.isStage || ridge != nil {
            let tires = seat == 0 ? tracks : (secondTracks ?? tracks)
            mask = try tires.encode(command:command,pose:pose,hubs:hubs,kart:race.karts[seat],scale:f.race.y)
        } else { mask = try race == nil ? tracks.encode(command:command,pose:pose,hubs:hubs) : stone }
        for (index, target) in [shadows,contact].enumerated() {
            if index == 0 && !redrawSun { continue }
            let pass = MTLRenderPassDescriptor()
            pass.depthAttachment.texture = target
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .store
            try timings?.mark(index==0 ? .landscape:.karts,pass)
            guard let encoder = command.makeRenderCommandEncoder(descriptor:pass) else {
                throw ParkContentError.invalid("Metal shadow encoder")
            }
            encoder.label = target.label
            encoder.setRenderPipelineState(depthOnly)
            encoder.setDepthStencilState(shadowState)
            encoder.setDepthBias(0.000005,slopeScale:1.25,clamp:0.001)
            var close = UInt32(index)
            encoder.setVertexBytes(&close,length:4,index:2)
            if index == 0 {
                encoder.setRenderPipelineState(masked)
                encoder.setFragmentTexture(leaves,index:0)
                if let road, terrain == nil, ridge == nil {
                    encoder.setVertexBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
                    encoder.setFragmentBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
                    road.draw(encoder,clip:f.sunView,eye:eye,shadows:true)
                } else if region != nil || territory != nil || ridge != nil {
                    drawPark(encoder,frame:f,eye:eye,shadow:true,visit:explore,seat:seat)
                } else { landscape?.draw(encoder,&f,clip:f.sunView) }
            } else {
                for (mesh, var car) in rivals where simd_length(car.kart-f.kart)<31 {
                    mesh.draw(encoder,&car,clip:f.closeView)
                }
                if !camera.hideKart { maple.draw(encoder,&rider,clip:f.closeView) }
            }
            encoder.endEncoding()
        }
        var lake: MTLTexture?
        var waterPlane=SIMD2<Float>.zero
        if let ridge, f.race.x == -6 || f.race.x == -10 || f.race.x == -13 || f.race.x <= -24 {
            let k:Float=f.race.z>0 ? f.race.y:1
            let scale=Matrix(diagonal:V4(k,k,k,1))
            let localEye=eye/k
            lake=try ridge.mirror(command,clip:f.viewProjection*scale,eye:localEye) { mirror, level, gain in
                waterPlane=SIMD2(level,gain)
                // Reflect around the local water level. Use the same transform for
                // clip and eye so camera-relative projection stays precise.
                var reflected=f
                var plane=Matrix(diagonal:V4(1,-1,1,1))
                plane.columns.3.y = 2*level
                reflected.viewProjection=f.viewProjection*scale*plane
                reflected.eye=plane*V4(localEye,1)
                reflected.eyeRemainder/=V4(k,-k,k,1)
                reflected.sunView=f.sunView*scale
                reflected.closeView=f.closeView*scale
                reflected.bodyOffset.w = -2
                reflected.bodyOffset.x = level
                reflected.kart.w=0
                mirror.setDepthStencilState(depthState)
                mirror.setVertexBytes(&reflected,length:MemoryLayout<Frame>.stride,index:1)
                mirror.setFragmentBytes(&reflected,length:MemoryLayout<Frame>.stride,index:1)
                var none=V4.zero
                mirror.setFragmentBytes(&none,length:16,index:7)
                for (n,t) in [(0,shadows),(1,contact),(2,stone),(10,mask),(11,cedar),(13,stone)] {
                    mirror.setFragmentTexture(t,index:n)
                }
                ridge.draw(mirror,clip:reflected.viewProjection,eye:V3(localEye.x,2*level-localEye.y,localEye.z),
                           shadow:false,race:race != nil,mirror:true,plane:level)
            }
        }
        let scene = MTLRenderPassDescriptor()
        scene.depthAttachment.texture = film.depth
        scene.depthAttachment.clearDepth = 0
        scene.depthAttachment.loadAction = .clear
        scene.depthAttachment.storeAction = .store
        scene.colorAttachments[0].texture = film.scene
        scene.colorAttachments[0].loadAction = .clear
        scene.colorAttachments[0].storeAction = .store
        if let color = film.coveredColor, let depth = film.coveredDepth {
            scene.colorAttachments[0].texture = color
            scene.colorAttachments[0].resolveTexture = film.scene
            scene.colorAttachments[0].storeAction = .multisampleResolve
            scene.depthAttachment.texture = depth
            scene.depthAttachment.resolveTexture = film.depth
            scene.depthAttachment.depthResolveFilter = .max
            scene.depthAttachment.storeAction = .multisampleResolve
        }
        try timings?.mark(.scene,scene)
        guard let pass = command.makeRenderCommandEncoder(descriptor:scene) else {
            throw ParkContentError.invalid("Metal scene encoder")
        }
        pass.label = race?.route.code ?? ground.code+" • "+Conditions.times[conditions.time]
        pass.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
        for (i, texture) in [shadows,contact,stone,loom,leaves,signs,nap,transport,clouds,slopeMap,mask,cedar].enumerated() {
            pass.setFragmentTexture(texture,index:i)
        }
        // Analytic underbody occlusion supplements the directional shadow
        // in tree shade. One center and two in-plane axes per nearby kart.
        var footprint = [V4](repeating:.zero,count:25)
        if let ferry {
            let cars=[ferry.driver]+(ferry.passenger.map { [$0] } ?? [])
            footprint[0].x=Float(cars.count)
            for (i,car) in cars.enumerated() {
                let side=normalize(SIMD2(car.columns.0.x,car.columns.0.z))
                footprint[i*2+1]=car.columns.3
                footprint[i*2+1].w=0
                footprint[i*2+2]=V4(side.x,side.y,-side.y,side.x)
            }
        } else if let race {
            var n = 0
            let shadowReach:Float = race.route.code == "BURR" ? 560 * Float(race.route.scale):45
            for kart in race.karts where kart.visible && kart.pose.lift < 1.65 &&
                simd_distance_squared(kart.position,pos) < shadowReach*shadowReach {
                let side = normalize(SIMD2(kart.model.columns.0.x,kart.model.columns.0.z))
                footprint[1+2*n] = V4(kart.position,Float(kart.pose.lift))
                footprint[2+2*n] = V4(side.x,side.y,-side.y,side.x)
                n += 1
            }
            footprint[0].x = Float(n)
        }
        footprint.withUnsafeBytes { pass.setFragmentBytes($0.baseAddress!,length:$0.count,index:7) }
        pass.setRenderPipelineState(shaded)
        pass.setDepthStencilState(depthState)
        if let road, terrain == nil, ridge == nil {
            pass.setVertexBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
            pass.setFragmentBytes(&f,length:MemoryLayout<Frame>.stride,index:1)
            road.draw(pass,clip:f.viewProjection,eye:eye,shadows:false)
        } else if region != nil || territory != nil || ridge != nil {
            // Desert ground uses the kart axes to project contact under
            // each wheel. Keep survey-only views free of an invisible car.
            var groundFrame=f
            if let ferry {
                groundFrame.model=ferry.vessel
                groundFrame.motion=V4(0,0,ferry.speed,-1)
            }
            if ridge != nil {
                pass.setFragmentTexture(lake ?? stone,index:13)
                if lake != nil {
                    groundFrame.bodyOffset.w = -1
                    if f.race.x == -13 || f.race.x <= -24 {
                        groundFrame.bodyOffset.x = waterPlane.x
                        groundFrame.bodyOffset.y = waterPlane.y
                    }
                }
            }
            if race == nil {
                if ground.district != nil { groundFrame.model=model }
                // 0 hides the kart, 1 keeps contact shadows, 2 also clears chase foliage.
                groundFrame.kart.w=camera.hideKart ? 0:(camera.sight?.attached == true ? 2:1)
            }
            drawPark(pass,frame:groundFrame,eye:eye,shadow:false,visit:explore,seat:seat)
            if walkIndex == nil && (territory?.draws.active != true || studio) { horizon?.draw(pass) }
        } else {
            landscape?.draw(pass,&f,clip:f.viewProjection)
            horizon?.draw(pass)
        }
        pass.setCullMode(.none)
        pass.setRenderPipelineState(shaded)
        pass.setDepthStencilState(depthState)
        for (mesh,var car) in visible {
            car.clock.w = -1 // no rigid-body history for other drivers
            pass.setFragmentBytes(&car,length:MemoryLayout<Frame>.stride,index:1)
            mesh.draw(pass,&car,clip:f.viewProjection)
        }
        pass.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
        if !camera.hideKart { maple.draw(pass,&rider,clip:f.viewProjection) }
        pass.setDepthStencilState(skyState)
        pass.setRenderPipelineState(sky)
        pass.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        if !camera.hideKart && !(studio && acting.emptyCockpit) { coat.draw(pass,distance:simd_distance(eye,pos)*(race == nil ? 1 : 0.62/1.62),speed:Float(pose.speed),time:Float(pose.ticks)/(race == nil ? 120 : 60)) }
        pass.setDepthStencilState(skyState)
        pass.setRenderPipelineState(glass)
        pass.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
        if region != nil || ridgeFinds != nil {
            drawPark(pass,frame:f,eye:eye,shadow:false,glass:true,visit:explore)
            pass.setRenderPipelineState(glass)
        } else { landscape?.draw(pass,&f,clip:f.viewProjection,glass:true) }
        for (mesh,var car) in visible where mesh.glassCount > 0 {
            pass.setFragmentBytes(&car,length:MemoryLayout<Frame>.stride,index:1)
            mesh.draw(pass,&car,clip:f.viewProjection,glass:true)
        }
        pass.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
        if !camera.hideKart { maple.draw(pass,&rider,clip:f.viewProjection,glass:true) }
        if let race {
            if ferry == nil { road?.drawItems(pass,race:race,eye:eye,seat:seat) }
        } else if !camera.hideKart && conditions.phenomenon == 0 { dust.draw(pass,pose:pose,hubs:hubs,ground:ground) }
        if conditions.phenomenon != 0 {
            pass.setVertexBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
            pass.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
            forecast.draw(pass,conditions:conditions,race:race,pose:pose)
        }
        pass.endEncoding()

        // A detached night photo must not be lit by an invisible kart.
        // Keep headlamps for the cockpit and first-person walking rig.
        if camera.hideKart && camera.sight?.headlamps != true && race == nil {
            rider.kart.w=0
        }
        func fullscreen(_ pipeline: MTLRenderPipelineState, _ texture: MTLTexture,
                        _ inputs: [MTLTexture], _ name: String) throws {
            let output = MTLRenderPassDescriptor()
            output.colorAttachments[0].texture = texture
            output.colorAttachments[0].loadAction = .dontCare
            output.colorAttachments[0].storeAction = .store
            if pipeline === finish {
                output.colorAttachments[1].texture = film.history[sampleIndex & 1]
                output.colorAttachments[1].loadAction = .dontCare
                output.colorAttachments[1].storeAction = .store
            }
            try timings?.mark(pipeline === finish ? .film:.light,output)
            guard let encoder = command.makeRenderCommandEncoder(descriptor:output)
            else { throw ParkContentError.invalid(name) }
            encoder.label = name
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&rider,length:MemoryLayout<Frame>.stride,index:1)
            for (id,input) in inputs.enumerated() { encoder.setFragmentTexture(input,index:id) }
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding()
        }
        try fullscreen(gather,film.indirect,[film.scene,film.depth,shadows],"Contact, scattered light and bloom")
        try fullscreen(finish,color,[film.scene,film.depth,film.indirect,film.history[(sampleIndex+1) & 1]],
                       "Temporal antialiasing, lens and film response")
        // Copy before presentation. A drawable is private and may be recycled
        // as soon as it reaches the display. The overlay is a separate view.
        if let postcard {
            guard postcard.width == color.width, postcard.height == color.height,
                  let copy = command.makeBlitCommandEncoder() else { throw ParkContentError.invalid("Postcard size") }
            copy.copy(from:color,to:postcard)
            copy.endEncoding()
        }
        eyeState.previous = snapshot
        eyeState.previousTick = pose.ticks
        eyeState.sampleIndex = (sampleIndex+1) % Self.offsets.count
        if refresh { eyeState.sunAnchor = anchor }
        if let drawable { present(drawable,on:command,racing:race != nil) }
        if pair==nil { command.commit() }
        committed = true
        return command
    }
}

extension Renderer {
    // Both cameras share geometry, animation and command ordering. Only the
    // view-dependent film histories and cached sun maps need a second copy.
    @discardableResult
    func split(race: RaceSession, cameras: [Chase], ground: SkullRockGround,
               target: MTLTexture, drawable: CAMetalDrawable? = nil) throws -> MTLCommandBuffer? {
        guard race.isSplit, cameras.count == 2, secondActor == race.karts[1].driver,
              target.width >= 2 else { throw ParkContentError.invalid("Two assigned racers are required") }
        if drawable != nil && frames.wait(timeout:.now()) != .success { return nil }
        var committed = false
        defer { if drawable != nil && !committed { frames.signal() } }
        let mid = target.width/2
        // Keep both views and presentation in one unit of work. A separate
        // tiny blit can otherwise wait behind another frame of scene draws.
        guard let command=queue.makeCommandBuffer() else { throw ParkContentError.invalid("Split frame") }
        var halves = [MTLTexture]()
        for seat in 0...1 {
            let width = seat == 0 ? mid : target.width-mid
            let eye = eyes[seat]
            if eye.output?.width != width || eye.output?.height != target.height {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Self.format,width:width,height:target.height,mipmapped:false)
                d.storageMode = .private
                d.usage = .renderTarget
                eye.output = device.makeTexture(descriptor:d)
            }
            guard let half = eye.output else { throw TargetAllocationError(name:"second camera") }
            halves.append(half)
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = half
            try render(pose:race.karts[seat].pose,camera:cameras[seat],ground:ground,descriptor:pass,race:race,seat:seat,pair:command)
        }
        guard let blit = command.makeBlitCommandEncoder()
        else { throw ParkContentError.invalid("Could not present two cameras") }
        command.label = "Side by side"
        for (i,half) in halves.enumerated() {
            blit.copy(from:half,sourceSlice:0,sourceLevel:0,sourceOrigin:.init(x:0,y:0,z:0),
                      sourceSize:.init(width:half.width,height:half.height,depth:1),
                      to:target,destinationSlice:0,destinationLevel:0,destinationOrigin:.init(x:i*mid,y:0,z:0))
        }
        blit.endEncoding()
        if let drawable { present(drawable,on:command,racing:true) }
        command.commit()
        committed = true
        return command
    }
}

extension Renderer {
    /// Only for serial offscreen diagnostics. Reversed Z clears to zero,
    /// which distinguishes a smooth patch of sky from a blurred hillside.
    func readLandscapeDepth(_ buffer:MTLBuffer,rows:Int) throws {
        guard let depth=eyes[0].film?.depth,depth.pixelFormat == .depth32Float,
              rows>0,rows<=depth.height,buffer.length>=depth.width*rows*4,
              let job=queue.makeCommandBuffer(),let copy=job.makeBlitCommandEncoder() else {
            throw ParkContentError.invalid("Missing native depth for image verification")
        }
        copy.copy(from:depth,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),
                  sourceSize:MTLSize(width:depth.width,height:rows,depth:1),to:buffer,
                  destinationOffset:0,destinationBytesPerRow:depth.width*4,destinationBytesPerImage:0)
        copy.endEncoding()
        job.commit()
        job.waitUntilCompleted()
        if let error=job.error { throw error }
        guard job.status == .completed else { throw ParkContentError.invalid("Incomplete depth read") }
    }

    /// Locate the changes on the same square distance scale as the survey
    /// rings. Count the uncovered sky separately from the furthest ridge.
    func changedRanges(_ before:[UInt8],_ after:[UInt8]) throws -> String {
        guard let frame=eyes[0].previous,let film=eyes[0].film,before.count==after.count,
              let buffer=device.makeBuffer(length:before.count*4,options:.storageModeShared) else {
            throw ParkContentError.invalid("Missing landscape comparison")
        }
        let w=film.depth.width,h=film.depth.height
        try readLandscapeDepth(buffer,rows:before.count/w)
        let depth=buffer.contents().assumingMemoryBound(to:Float.self)
        let bounds:[Float]=[90,144,300,448,580,850,1120,1460,1800,2560,.infinity]
        var counts=[Int](repeating:0,count:bounds.count+1)
        for k in before.indices where abs(Int(before[k])-Int(after[k]))>12 {
            if depth[k]==0 { counts[bounds.count]+=1; continue }
            let x=2*(Float(k%w)+0.5)/Float(w)-1,y=1-2*(Float(k/w)+0.5)/Float(h)
            let q=frame.inverseViewProjection*V4(x,y,depth[k],1)
            let range=max(abs(q.x/q.w-frame.eye.x),abs(q.z/q.w-frame.eye.z))
            if let index=bounds.firstIndex(where:{ range<$0 }) { counts[index]+=1 }
        }
        return counts.enumerated().compactMap { i,n -> String? in
            if n==0 { return nil }
            let label=i==bounds.count ? "sky" : i==bounds.count-1 ? "farther":"<\(Int(bounds[i])) m"
            return label+" · "+String(n)
        }.joined(separator:", ")
    }

    // Make two runs with the same input sequence but different subpixel
    // phases comparable without reloading the full park.
    func resetSampling(phase:Int) {
        for eye in eyes {
            eye.sampleIndex = phase % Self.offsets.count
            eye.previous = nil
            eye.previousTick = nil
            eye.sunAnchor = nil
        }
    }
}
