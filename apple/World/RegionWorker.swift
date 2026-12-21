import Foundation
import JavaScriptCore

/// World coordinates are metres east and south of the park datum. Terrain
/// vertices and their culling boxes use the original renderer's scaled units.
/// Contacts and actor placements stay in metres, including relative heights.
struct RegionPatch: Sendable {
    let x, z, scale, datum: Double
    let code: String
    let stage, flares, courts: Bool
    let spans: [[Double]]
    let home, overview: [Double]
    let blocks: [[Double]]
    let meshNames: [String]
    let garden, grove, tunnel, hasSkullRim: Bool
    let bridge, falls: Double
    let level: Double?
    let pages, newPages: Int

    // world-sample.mjs array layout, little endian. No boxed vertex arrays.
    let vb: Data                    // 33 x 33 vertices per block, stride 32
    let alt, type: Data             // 257² Float32 heights and UInt8 habitat
    let valleyBed: Data?            // 4 m adjacent ring at Intersection Rock
    let mesaDelta: Data?            // 4 m and 16 m transitions, desert render layer only
    let mesaRoots: [SIMD4<Float>]   // 4 m offset, draw limit, hill offset, 8 m offset
    let mask, junctions: Data       // RGBA8 1024² and 512², road and water
    let inset, approach: Data       // RGBA8 257² and overview[2]²
    let actors, colliders: Data     // Float32 records of length 10 and 5
    let horizon, blockers: Data     // UInt32 ranges and Float32x8 occluders
    let shadows: Data               // RGBA8 512² near-ground occlusion

    /// Signed margin to either authored mesh, positive in its interior. The
    /// terrain shader keeps a 2 m recessed collar on the shared boundary.
    func gapToWalk(x: Double, z: Double) -> Double {
        guard home[2] > 0 else { return -.infinity }
        return min(x-home[0], z-home[1], home[0]+home[2]-x, home[1]+home[2]-z)
    }
    func gapToSkull(x: Double, z: Double) -> Double {
        code == "JOTR" ? min(x-9264, z-1480, 10608-x, 2696-z) : -.infinity
    }
    /// valley.js uses a smaller insert for tire contact than the visible lip.
    func insetGap(x: Double, z: Double) -> Double {
        guard valleyBed != nil else { return 1e4 }
        let outline = min(max(abs(x-768),abs(z+64))-100,
                          max(abs(x-833)-262,abs(z+344)-202),
                          max(abs(x-749)-32,abs(z+560)-36),
                          max(abs(x-918)-65,abs(z+96)-112))
        return max(outline,max(abs(x-self.x),abs(z-self.z))-100)
    }
    func source(x: Double, z: Double) -> String {
        if x >= home[0], z >= home[1], x < home[0]+home[2], z < home[1]+home[2] {
            let insert = (552...1112).contains(x) && (-564...56).contains(z) && insetGap(x:x,z:z) <= -2
            if !insert { return code+"-walk" }
        }
        return code+(gapToSkull(x:x,z:z) >= 0 ? "-skull" : "-region")
    }
}

/// A JSContext, its callbacks and all JSValue lifetimes are isolated to the
/// serial queue. Only immutable, owned Data and value metadata cross back.
final class RegionWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label:"parkbound.region",qos:.userInitiated)
    private let content: ParkContent
    private let script: URL
    private let code: String
    private let stage: Bool
    private var session: RegionSession?

    init(content: ParkContent, script: URL, code: String = "JOTR", stage: Bool = false) {
        self.content = content
        self.script = script
        self.code = code
        self.stage = stage
    }

    func prepare(x: Double, z: Double) async throws -> RegionPatch {
        try Task.checkCancellation()
        let patch: RegionPatch = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with:Result { try self.build(x:x,z:z) })
            }
        }
        try Task.checkCancellation()
        return patch
    }

    /// For command-line verification or initial creation on a loading thread.
    func prepareSync(x: Double, z: Double) throws -> RegionPatch {
        try queue.sync { try build(x:x,z:z) }
    }

    private func build(x: Double, z: Double) throws -> RegionPatch {
        dispatchPrecondition(condition:.onQueue(queue))
        guard x.isFinite, z.isFinite, abs(x)<200_000, abs(z)<200_000 else {
            throw ParkContentError.invalid("Invalid regional coordinates")
        }
        return try autoreleasepool {
            if session == nil { session = try RegionSession(content:content,script:script,code:code,stage:stage) }
            guard let session else { throw ParkContentError.invalid("Could not start regional worker") }
            return try session.prepare(x:x,z:z)
        }
    }
}

/// Deliberately contains no references to JSContext, JSValue, or the worker.
/// The two JS callbacks retain only this file reader, avoiding a VM cycle.
private final class RegionReader {
    let content: ParkContent
    var failure: Error?

    init(_ content: ParkContent) { self.content = content }

    func register(in context: JSContext) {
        let manifest: @convention(block) (String) -> String? = { name in
            do { return String(decoding:try self.content.manifest(name),as:UTF8.self) }
            catch { self.failure = error; return nil }
        }
        let page: @convention(block) (String) -> JSValue? = { text in
            do {
                let spec = try JSONDecoder().decode(ParkBlock.self,from:Data(text.utf8))
                guard spec.size <= 16*1024*1024 else { throw ParkContentError.invalid("Oversized regional page") }
                let bytes = try self.content.load(spec)
                guard let ctx = JSContext.current(),
                      let array = JSObjectMakeTypedArray(ctx.jsGlobalContextRef,kJSTypedArrayTypeUint8Array,bytes.count,nil)
                else { throw ParkContentError.invalid("Cannot allocate terrain input") }
                if !bytes.isEmpty {
                    guard let ptr = JSObjectGetTypedArrayBytesPtr(ctx.jsGlobalContextRef,array,nil) else {
                        throw ParkContentError.invalid("Cannot write terrain input")
                    }
                    bytes.copyBytes(to:ptr.assumingMemoryBound(to:UInt8.self),count:bytes.count)
                }
                return JSValue(jsValueRef:array,in:ctx)
            } catch { self.failure = error; return nil }
        }
        context.setObject(manifest,forKeyedSubscript:"nativeManifest" as NSString)
        context.setObject(page,forKeyedSubscript:"nativePage" as NSString)
    }
}

private final class RegionSession {
    private struct Header: Decodable {
        let x, z, scale, datum: Double
        let code: String
        let flares, courts: Bool
        let spans: [[Double]]
        let home, overview: [Double]
        let blocks: [[Double]]
        let meshNames: [String]
        let garden, grove, tunnel, hasSkullRim: Bool
        let bridge, falls: Double
        let level: Double?
        let pages, newPages: Int
    }
    private let context: JSContext
    private let reader: RegionReader
    private let generate: JSValue
    private let code: String
    private let stage: Bool
    private var cachedRoad: Data?
    private var cachedRoadID = -1

    init(content: ParkContent, script: URL, code: String, stage: Bool) throws {
        let district = DesertDistrict.find(code)
        guard ["JOTR","OLYM","YOSE"].contains(code) || district != nil,
              !stage || district?.hasStage == true, let ctx = JSContext() else {
            throw ParkContentError.invalid("Unsupported regional catalogue or JSCore unavailable")
        }
        self.code = code
        self.stage = stage
        context = ctx
        reader = RegionReader(content)
        reader.register(in:ctx)
        ctx.name = "PARKBOUND regional terrain"
        let source = try String(contentsOf:script,encoding:.utf8)
        ctx.evaluateScript(source,withSourceURL:script)
        if let exception = ctx.exception { throw Self.issue(exception) }
        guard let open = ctx.objectForKeyedSubscript("openRegion"), !open.isUndefined,
              let build = open.call(withArguments:[code,stage]), !build.isUndefined else {
            throw reader.failure ?? Self.issue(ctx.exception)
        }
        generate = build
    }

    private static func issue(_ value: JSValue?) -> ParkContentError {
        .invalid("Regional worker: "+(value?.toString() ?? "Missing or incomplete worker script"))
    }

    func prepare(x: Double, z: Double) throws -> RegionPatch {
        // Prior result handles have left their autorelease pool. Collect
        // promptly between large builds, away from the simulation and GPU.
        if cachedRoad != nil { JSGarbageCollect(context.jsGlobalContextRef) }
        reader.failure = nil
        context.exception = nil
        guard let packet = generate.call(withArguments:[x,z]) else { throw Self.issue(context.exception) }
        if let error = reader.failure { throw error }
        if let exception = context.exception { throw Self.issue(exception) }
        if let error = packet.forProperty("error"), !error.isUndefined { throw Self.issue(error) }
        guard let json = packet.forProperty("metadata"), json.isString, let text = json.toString() else {
            throw ParkContentError.invalid("Regional worker did not finish its local page queue")
        }
        let h = try JSONDecoder().decode(Header.self,from:Data(text.utf8))
        // Desert districts start directly on the regional mesh. The
        // zero-size visit extent is deliberate, and its nine LOD rings
        // have a different block count and a larger resident page budget.
        let desert = DesertDistrict.find(code) != nil
        guard h.code == code, (1...3).contains(h.scale), h.home.count == 4,
              desert ? h.home[2] == 0 && !h.hasSkullRim : h.home[2] > 0,
              h.overview.count == 4, h.overview[2] == 1536, (1...(desert ? 27:23)).contains(h.pages),
              h.spans.count <= 32, h.spans.allSatisfy({ $0.count == 10 && $0[7]>0 && $0[9]>0 }),
              !h.meshNames.isEmpty, Set(h.meshNames).count == h.meshNames.count,
              desert ? h.blocks.count == 460 : [304,376,436,472].contains(h.blocks.count),
              h.blocks.enumerated().allSatisfy({ i,b in b.count == 8 && b[0] == Double(i*1089) }),
              abs(h.x-x) <= 32, abs(h.z-z) <= 32 else {
            throw ParkContentError.invalid("Invalid regional patch descriptor for "+code)
        }
        let ctx = context.jsGlobalContextRef
        func bytes(_ key: String, _ expected: Int? = nil, stride: Int = 1) throws -> Data {
            guard let view = packet.forProperty(key), view.isObject else {
                throw ParkContentError.invalid("Missing regional channel "+key)
            }
            let size = JSObjectGetTypedArrayByteLength(ctx,view.jsValueRef,nil)
            guard size <= 24*1024*1024, size.isMultiple(of:stride), expected == nil || expected == size,
                  JSObjectGetTypedArrayByteOffset(ctx,view.jsValueRef,nil) == 0 else {
                throw ParkContentError.invalid("Unexpected regional channel size for \(key): \(size)")
            }
            if size == 0 { return Data() }
            guard let src = JSObjectGetTypedArrayBytesPtr(ctx,view.jsValueRef,nil) else {
                throw ParkContentError.invalid("Unreadable terrain array "+key)
            }
            // JSCore may move the backing store during its next API call.
            return Data(bytes:src,count:size)
        }
        let samples = 257*257
        let hasValley = packet.forProperty("valleyBed")?.isObject == true
        guard let roadTag = packet.forProperty("roadID"), roadTag.isNumber else {
            throw ParkContentError.invalid("Missing regional approach generation")
        }
        let roadID = Int(roadTag.toInt32())
        let road: Data
        if roadID == cachedRoadID, let cachedRoad { road = cachedRoad }
        else {
            road = try bytes("approach",1536*1536*4)
            cachedRoad = road
            cachedRoadID = roadID
        }
        let actors=try bytes("actors",stride:40)
        let roots:[SIMD4<Float>] = desert ? try bytes("mesaRoots",actors.count/40*16).withUnsafeBytes {
            Array($0.bindMemory(to:SIMD4<Float>.self))
        } : []
        return try RegionPatch(x:h.x,z:h.z,scale:h.scale,datum:h.datum,code:code,
            stage:stage,flares:h.flares,courts:h.courts,spans:h.spans,home:h.home,
            overview:h.overview,blocks:h.blocks,meshNames:h.meshNames,garden:h.garden,grove:h.grove,
            tunnel:h.tunnel,hasSkullRim:h.hasSkullRim,bridge:h.bridge,falls:h.falls,level:h.level,
            pages:h.pages,newPages:h.newPages,vb:bytes("vb",h.blocks.count*1089*32),
            alt:bytes("alt",samples*4),type:bytes("type",samples),
            valleyBed:hasValley ? bytes("valleyBed",samples*4) : nil,
            mesaDelta:desert ? bytes("mesaDelta",samples*8):nil,mesaRoots:roots,
            mask:bytes("mask",1024*1024*4),
            junctions:bytes("junctions",512*512*4),inset:bytes("inset",samples*4),approach:road,
            actors:actors,colliders:bytes("colliders",stride:20),
            horizon:bytes("horizon",stride:8),blockers:bytes("blockers",stride:32),
            shadows:bytes("shadows",512*512*4))
    }
}
