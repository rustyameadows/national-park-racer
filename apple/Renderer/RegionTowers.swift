import Foundation
import Metal
import simd

/// The buttes, switchbacks, and regional skyline use terrain vertices, in
/// scaled world space. A separate, always-resident silhouette is essential:
/// a narrow fin can disappear entirely between samples of a coarser ring.
@MainActor final class RegionTowers {
    struct Entry: Decodable, Sendable {
        let name: String
        let box: [Double]
        let top: Double
        let backdrop: Bool?
        let far: Shape
        let near: Shape?
    }
    struct Shape: Decodable, Sendable {
        let vb, ib: ParkBlock
        let count: Int
        let draws: [[Double]]?
    }
    private struct Section: Sendable {
        let start, count: Int
        let center, half: V3
    }
    private struct Decoded: Sendable {
        let vertices, indices: Data
        let sections: [Section]
        let inModelSpace: Bool
        nonisolated init(_ shape: Shape, store: ParkContent, backdrop: Bool) throws {
            guard shape.vb.size > 0, shape.vb.size % 32 == 0, shape.count > 0,
                  shape.count % 3 == 0, shape.ib.size % 4 == 0, shape.ib.size/4 == shape.count else {
                throw ParkContentError.invalid("Invalid regional landmark mesh")
            }
            var pieces = [Section]()
            var end = 0
            for d in shape.draws ?? [] {
                guard d.count == 8, d[0] == Double(end), d[1] > 0, d[1] <= Double(shape.count-end),
                      d[1].truncatingRemainder(dividingBy:3) == 0, d[5] >= 0, d[6] >= 0, d[7] >= 0 else {
                    throw ParkContentError.invalid("Invalid regional landmark section")
                }
                let center = V3(Float(d[2]),Float(d[3]),Float(d[4]))
                let half = V3(Float(d[5]),Float(d[6]) + (backdrop ? 167 : 0),Float(d[7]))
                pieces.append(Section(start:end,count:Int(d[1]),center:center,half:half))
                end += Int(d[1])
            }
            guard pieces.isEmpty || end == shape.count else {
                throw ParkContentError.invalid("Incomplete regional landmark")
            }
            vertices = try store.load(shape.vb)
            indices = try store.load(shape.ib)
            let limit = UInt32(shape.vb.size/32)
            guard indices.withUnsafeBytes({ $0.bindMemory(to:UInt32.self).allSatisfy { $0 < limit } }) else {
                throw ParkContentError.invalid("Landmark index outside the vertex buffer")
            }
            // The two largest sheets contain long, spatially coherent runs.
            // Bound them in their original order so the road and shadow
            // passes can reject unseen slopes without changing a triangle.
            if pieces.isEmpty && !backdrop && shape.count>=600_000 {
                sections=Self.partition(vertices,indices)
                inModelSpace=true
            } else {
                sections=pieces
                inModelSpace=false
            }
        }
        nonisolated private static func partition(_ vb:Data,_ ib:Data)->[Section] {
            vb.withUnsafeBytes { raw in
                ib.withUnsafeBytes { index in
                    let positions=raw.bindMemory(to:Float.self)
                    let ids=index.bindMemory(to:UInt32.self)
                    let span=768*3
                    var result=[Section]()
                    for start in stride(from:0,to:ids.count,by:span) {
                        let end=min(start+span,ids.count)
                        var low=V3(repeating:.infinity),high = -low
                        for k in start..<end {
                            let i=Int(ids[k])*8
                            let p=V3(positions[i],positions[i+1],positions[i+2])
                            low=simd_min(low,p)
                            high=simd_max(high,p)
                        }
                        result.append(Section(start:start,count:end-start,center:(low+high)*0.5,
                                              half:(high-low)*0.5+0.1))
                    }
                    return result
                }
            }
        }
    }
    private struct Mesh {
        let vb, ib: MTLBuffer
        let sections: [Section]
        let inModelSpace: Bool
        init(_ data: Decoded, device: MTLDevice) throws {
            inModelSpace=data.inModelSpace
            vb = try RegionDraws.buffer(device,data.vertices)
            ib = try RegionDraws.buffer(device,data.indices)
            sections = data.sections
        }
    }

    private let entries: [Entry]
    private let store: ParkContent
    private let device: MTLDevice
    private var resident = [Mesh]()
    var count: Int { resident.count }
    var closeCount: Int { resident.isEmpty ? 0:entries.filter { $0.near != nil }.count }

    init(_ entries: [Entry], store: ParkContent, device: MTLDevice) throws {
        guard !entries.isEmpty, entries.count <= 128, entries.allSatisfy({
            $0.box.count == 6 && $0.box[2] > 0 && $0.box[3] > 0 && $0.top >= $0.box[4]
        }) else { throw ParkContentError.invalid("Invalid regional landmark catalogue") }
        self.entries = entries
        self.store = store
        self.device = device
    }

    /// The detailed survey of all fourteen Utah landmarks occupies
    /// 63 MB. Keep one mesh per landmark, including both driving surfaces.
    /// Approaching the Dugway from below used to replace the entire cliff
    /// in a single frame at 1,840 m. The large regional horizon is separate.
    nonisolated private static func decode(_ entries:[Entry],_ store:ParkContent) throws -> [Decoded] {
        try entries.map { item in
            try Task.checkCancellation()
            return try Decoded(item.near ?? item.far,store:store,backdrop:item.backdrop == true)
        }
    }

    func prepare() async throws {
        guard resident.isEmpty else { return }
        let entries=self.entries, store=self.store
        let sky=try await Task.detached(priority:.userInitiated) {
            try Self.decode(entries,store)
        }.value
        try Task.checkCancellation()
        if resident.isEmpty { resident=try sky.map { try Mesh($0,device:device) } }
    }

    func prepareCapture() throws {
        guard resident.isEmpty else { return }
        resident=try Self.decode(entries,store).map { try Mesh($0,device:device) }
    }

    func draw(_ e: MTLRenderCommandEncoder, datum: Float, inverseScale: Float, origin: V3, shadows: Bool, visible: (V3,V3)->Bool) {
        for i in resident.indices {
            let entry = entries[i]
            if shadows && entry.backdrop == true { continue }
            let box = entry.box
            let center = V3(Float(box[0]),Float((entry.top+box[4]-27)*0.5)-datum,Float(box[1]))
            let half = V3(Float(box[2]+9),Float((entry.top-box[4]+38)*0.5),Float(box[3]+9))
            guard visible(center-origin,half) else { continue }
            let mesh = resident[i]
            e.setVertexBuffer(mesh.vb,offset:0,index:0)
            func send(_ start: Int, _ count: Int) {
                e.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:.uint32,indexBuffer:mesh.ib,indexBufferOffset:start*4)
            }
            if mesh.sections.isEmpty { send(0,mesh.ib.length/4); continue }
            let factor:Float = mesh.inModelSpace ? inverseScale : 1
            // Skyline sections are adjacent in the authored index buffer.
            // Merge contiguous runs so a broad vista needs few Metal draws.
            var start = 0, count = 0
            for part in mesh.sections {
                if visible(part.center*factor-origin,part.half*factor) {
                    if count == 0 { start = part.start }
                    count += part.count
                } else if count > 0 {
                    send(start,count)
                    count = 0
                }
            }
            if count > 0 { send(start,count) }
        }
    }
}
