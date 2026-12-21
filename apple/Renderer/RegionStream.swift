import Foundation
import Metal
import simd

/// A publication is a matched set of surface, placement and collision data.
/// Only the main actor swaps those inputs. A stale result from a previous
/// camera, teleport or session can never move the new player's ground.
@MainActor final class RegionStream {
    typealias Point = SIMD2<Double>
    private struct Ready:Sendable {
        let patch:RegionPatch
        let contact:RegionContact
        init(_ patch:RegionPatch) throws {
            self.patch=patch
            contact=try patch.contact()
        }
        var center:Point { [patch.x,patch.z] }
    }
    let draws:RegionDraws
    private let worker:RegionWorker
    private let ground:SkullRockGround
    private var current, spare, parked:Ready?
    private var task:Task<Void,Never>?
    private var ticket=0
    private var wanted=Point.zero
    private var traveling=false
    private var failedAt:Point?
    private var retryAfter=Date.distantPast
    private func failure(_ error:Error,at point:Point) {
        lastError=error.localizedDescription
        failedAt=point
        retryAfter=Date().addingTimeInterval(2.4)
    }
    private var publications=0
    private let followRadius = 34.0
    // A new ledge mesh changes the silhouette of the cached shadow map,
    // even if the kart stayed in the same 64 m terrain cell.
    var generation:Int { publications + draws.towerRevision }
    private(set) var lastError:String?
    private(set) var builds=0
    private(set) var restored=0
    init(device:MTLDevice,library:MTLLibrary,store:ParkContent,ground:SkullRockGround,samples:Int = 1) throws {
        self.ground=ground
        let code=ground.code == "VOGS" ? "VOGS":"JOTR"
        worker=RegionWorker(content:store,script:store.root.appendingPathComponent("region-worker.js"),code:code)
        draws=try RegionDraws(device:device,library:library,store:store,origin:ground.regionOrigin,code:code,samples:samples)
    }
    private func distance(_ a:Point,_ b:Point)->Double { simd_abs(a-b).max() }
    private func invalidate() {
        ticket += 1
        task?.cancel()
        task=nil
        failedAt=nil
    }
    private func commit(_ ready:Ready) throws {
        try draws.install(ready.patch)
        ground.install(ready.contact)
        if let current { spare=current }
        current=ready
        publications+=1
        lastError=nil
        failedAt=nil
    }
    private func available(_ p:Point,within radius:Double)->Ready? {
        // Check both cached patches against the caller's actual follow radius.
        // At a diagonal crossing the old cell can still be within 44 m, but
        // reinstalling it would immediately request another replacement.
        for item in [parked,spare] {
            if let item,distance(p,item.center)<=radius { return item }
        }
        return nil
    }
    func start(at point:Point) async throws {
        invalidate()
        parked=nil
        traveling=false
        wanted=point
        let t=ticket,worker=worker
        async let skyline:Void=draws.prepareSkyline(at:point)
        let ready=try await Task.detached(priority:.userInitiated) {
            try Ready(await worker.prepare(x:point.x,z:point.y))
        }.value
        try await skyline
        guard t==ticket else { throw CancellationError() }
        builds+=1
        try commit(ready)
    }
    /// For deterministic offline renders, after travel to the capture point.
    /// Live gameplay uses start(at:) and streams near geometry independently.
    func prepareCapture(at point:Point? = nil) throws {
        if let point { try travel(point,reuseRadius:followRadius) }
        guard current != nil else { throw ParkContentError.invalid("No active regional terrain") }
        try draws.prepareCapture()
    }
    func needsRefresh(at point:Point) -> Bool {
        guard let current else { return true }
        return distance(current.center,point)>followRadius
    }
    /// Explicit map travel can wait for a validated destination. The active
    /// frame and parked return point are preserved on a failed lookup.
    func travel(_ p:Point,reuseRadius:Double = 58) throws {
        guard p.x.isFinite,p.y.isFinite else { throw ParkContentError.invalid("Invalid park coordinates") }
        invalidate()
        wanted=p
        if let current,distance(p,current.center)<reuseRadius {
            ground.install(current.contact)
            return
        }
        if let ready=available(p,within:min(44,reuseRadius)) {
            restored+=1
            try commit(ready)
        } else {
            let ready=try Ready(worker.prepareSync(x:p.x,z:p.y))
            builds+=1
            try commit(ready)
        }
    }
    func attach(_ session:ExploreSession,atlas:ParkAtlas) {
        session.installAtlas(atlas)
        session.prepareTravel={ [weak self,weak session] p in
            guard let self else { return false }
            do { try self.travel(p); return true }
            catch {
                self.lastError=error.localizedDescription
                session?.signal("Ground unavailable. Try a nearby approach.")
                return false
            }
        }
        session.previewTravel={ [weak self] p in self?.request(p,preview:true) }
    }
    private func request(_ point:Point,preview:Bool) {
        guard task==nil,point.x.isFinite,point.y.isFinite else { return }
        if let failedAt,distance(point,failedAt)<64 && Date()<retryAfter { return }
        if let current, distance(current.center,point)<followRadius { return }
        if let ready=available(point,within:33) {
            if !preview { do { try commit(ready); restored+=1 } catch { lastError=error.localizedDescription } }
            return
        }
        let worker=worker,t=ticket
        task=Task { [weak self] in
            do {
                if preview { try await Task.sleep(for:.milliseconds(145)) }
                let patch=try await worker.prepare(x:point.x,z:point.y)
                let ready=try await Task.detached(priority:.userInitiated) { try Ready(patch) }.value
                guard let self,t==self.ticket else { return }
                self.task=nil
                self.builds+=1
                if preview { self.spare=ready; return }
                guard self.distance(self.wanted,ready.center)<108 else { return }
                try self.commit(ready)
            } catch {
                guard let self,t==self.ticket else { return }
                self.task=nil
                self.failure(error,at:point)
            }
        }
    }
    func follow(_ local:Point,flight:Bool) {
        let p=ground.toRegion(local)
        wanted=p
        if flight != traveling {
            traveling=flight
            if flight { parked=current }
            else {
                defer { parked=nil }
                do { try travel(p) } catch { lastError=error.localizedDescription }
                return
            }
        }
        guard let current else { return }
        let d=distance(current.center,p)
        if d>116 {
            if let failedAt,distance(p,failedAt)<64 && Date()<retryAfter { return }
            do { try travel(p) } catch { failure(error,at:p) }
        } else if d>followRadius {
            request(p,preview:false)
        }
    }
}
