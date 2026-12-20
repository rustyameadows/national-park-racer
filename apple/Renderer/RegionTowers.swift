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
            sections = pieces
            vertices = try store.load(shape.vb)
            indices = try store.load(shape.ib)
            let limit = UInt32(shape.vb.size/32)
            guard indices.withUnsafeBytes({ $0.bindMemory(to:UInt32.self).allSatisfy { $0 < limit } }) else {
                throw ParkContentError.invalid("Landmark index outside the vertex buffer")
            }
        }
    }
    private struct Mesh {
        let vb, ib: MTLBuffer
        let sections: [Section]
        init(_ data: Decoded, device: MTLDevice) throws {
            vb = try RegionDraws.buffer(device,data.vertices)
            ib = try RegionDraws.buffer(device,data.indices)
            sections = data.sections
        }
    }

    private let entries: [Entry]
    private let store: ParkContent
    private let device: MTLDevice
    private var resident = [Mesh]()
    private var detail = [Int:Mesh]()
    private var pending = [Int]()
    private var fetching = Set<Int>()
    private var retry = [Int:ContinuousClock.Instant]()
    private(set) var revision = 0
    private(set) var lastError: String?
    var count: Int { resident.count }
    var closeCount: Int { detail.count }

    init(_ entries: [Entry], store: ParkContent, device: MTLDevice) throws {
        guard !entries.isEmpty, entries.count <= 128, entries.allSatisfy({
            $0.box.count == 6 && $0.box[2] > 0 && $0.box[3] > 0 && $0.top >= $0.box[4]
        }) else { throw ParkContentError.invalid("Invalid regional landmark catalogue") }
        self.entries = entries
        self.store = store
        self.device = device
    }

    /// The Dugway and Muley sheets include the actual driving surface. Keep
    /// their near passes ready on arrival, before the loading screen disappears.
    func prepare(at point:SIMD2<Double>) async throws {
        let entries = self.entries, store = self.store, needsSky = resident.isEmpty
        let needed = entries.indices.filter { i in
            let b=entries[i].box
            return entries[i].near != nil && detail[i] == nil &&
                hypot(max(0,abs(point.x-b[0])-b[2]),max(0,abs(point.y-b[1])-b[3])) < 1840
        }
        let (sky,near) = try await Task.detached(priority:.userInitiated) {
            let sky = needsSky ? try entries.map { try Decoded($0.far,store:store,backdrop:$0.backdrop == true) } : []
            var near=[Int:Decoded]()
            for i in needed {
                if let shape=entries[i].near { near[i]=try Decoded(shape,store:store,backdrop:false) }
            }
            return (sky,near)
        }.value
        try Task.checkCancellation()
        if needsSky { resident = try sky.map { try Mesh($0,device:device) } }
        for (id,data) in near { detail[id] = try Mesh(data,device:device) }
        revision += 1
    }

    /// Synchronous verification has no main run loop to service asynchronous
    /// uploads. Complete the exact same request set before encoding the frame.
    func prepareCapture() throws {
        if resident.isEmpty {
            resident = try entries.map { entry in
                let data = try Decoded(entry.far,store:store,backdrop:entry.backdrop == true)
                return try Mesh(data,device:device)
            }
            revision += 1
        }
        for id in pending where detail[id] == nil {
            guard let shape = entries[id].near else { continue }
            let data = try Decoded(shape,store:store,backdrop:false)
            detail[id] = try Mesh(data,device:device)
            retry[id] = nil
            revision += 1
        }
    }

    /// Production distance policy (runtime/towers.js). Refresh on a patch
    /// publication, retaining already loaded ledges through the exit band.
    func request(x: Double, z: Double) {
        var nearest = [(id:Int,gap:Double)]()
        for i in entries.indices where entries[i].near != nil {
            let box = entries[i].box
            nearest.append((i,hypot(max(0,abs(x-box[0])-box[2]),max(0,abs(z-box[1])-box[3]))))
        }
        nearest.sort { $0.gap < $1.gap }
        pending.removeAll(keepingCapacity:true)
        for (rank,item) in nearest.enumerated() {
            if rank < 8 && item.gap < 1840 { pending.append(item.id) }
            if rank >= 8 || item.gap > 2228 {
                if detail.removeValue(forKey:item.id) != nil { revision += 1 }
            }
        }
        advance()
    }

    private func advance() {
        guard !resident.isEmpty else { return }
        let store = self.store
        for id in pending {
            guard fetching.count < 2 else { break }
            guard detail[id] == nil, !fetching.contains(id), let shape = entries[id].near else { continue }
            if let time = retry[id], time > .now { continue }
            fetching.insert(id)
            Task { [weak self] in
                defer {
                    self?.fetching.remove(id)
                    self?.advance()
                }
                guard self?.pending.contains(id) == true, self?.detail[id] == nil else { return }
                do {
                    let decoded = try await Task.detached(priority:.utility) {
                        try Decoded(shape,store:store,backdrop:false)
                    }.value
                    if let self, self.pending.contains(id), self.detail[id] == nil {
                        self.detail[id] = try Mesh(decoded,device:self.device)
                        self.revision += 1
                        self.retry[id] = nil
                    }
                } catch {
                    self?.lastError = error.localizedDescription
                    self?.retry[id] = .now.advanced(by:.milliseconds(4500))
                }
            }
        }
    }

    func draw(_ e: MTLRenderCommandEncoder, datum: Float, origin: V3, shadows: Bool, visible: (V3,V3)->Bool) {
        for i in resident.indices {
            let entry = entries[i]
            if shadows && entry.backdrop == true { continue }
            let box = entry.box
            let center = V3(Float(box[0]),Float((entry.top+box[4]-27)*0.5)-datum,Float(box[1]))
            let half = V3(Float(box[2]+9),Float((entry.top-box[4]+38)*0.5),Float(box[3]+9))
            guard visible(center-origin,half) else { continue }
            let mesh = detail[i] ?? resident[i]
            e.setVertexBuffer(mesh.vb,offset:0,index:0)
            func send(_ start: Int, _ count: Int) {
                e.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:.uint32,indexBuffer:mesh.ib,indexBufferOffset:start*4)
            }
            if mesh.sections.isEmpty { send(0,mesh.ib.length/4); continue }
            // Skyline sections are adjacent in the authored index buffer.
            // Merge contiguous runs so a broad vista needs few Metal draws.
            var start = 0, count = 0
            for part in mesh.sections {
                if visible(part.center-origin,part.half) {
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
