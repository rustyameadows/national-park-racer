import Foundation
import simd

extension BlueRidgeTests {
    /// Sweep a level camera along the actual sampled stage. Count changes
    /// in the detail decision, including plants outside the frustum. This
    /// isolates group popping from motion, wind and temporal sampling.
    static func checkDetail(_ route: RaceRoute, _ terrain: RidgeGround, _ content: ParkContent) throws -> [String] {
        struct Group {
            let center, half: SIMD3<Float>
            let span: Range<Int>
        }
        let scene=terrain.manifest.geometry
        guard let stage=route.stage, let meshes=scene["rows"], let poses=scene["objects"] else {
            return ["Missing scenery for "+route.code]
        }
        let rows=try content.load(meshes), objects=try content.load(poses)
        let limit:Float=27 // Near sage tier in grand_canyon/botany.py.
        let threshold=limit*limit
        typealias Point=SIMD3<Float>
        return objects.withUnsafeBytes { raw in
            let transforms=raw.bindMemory(to:Float.self)
            guard let basis=transforms.baseAddress, raw.count%64==0, rows.count%52==0 else {
                return ["Invalid volume table"]
            }
            var sage=[Group]()
            let valid=rows.withUnsafeBytes { table -> Bool in
                let a=table.bindMemory(to:Float.self), multilevel=RidgeDetail.multilevel(a)
                for j in stride(from:0,to:a.count,by:13) {
                    let offset=Int(a[j+2]), count=Int(a[j+3])
                    guard offset>=0, count>0, offset+count<=raw.count/64 else { return false }
                    let span=offset..<(offset+count)
                    guard multilevel.contains(span), a[j+11]==0 else { continue }
                    let center=Point(a[j+4],a[j+5],a[j+6]), half=Point(a[j+7],a[j+8],a[j+9])
                    // The fast path bounds all transforms, including those
                    // near the edge of an irregular or very sparse cell.
                    for i in span {
                        let p=RidgeDetail.anchor(basis,i)
                        if !(simd_abs(p-center)-half).max().isFinite ||
                            (simd_abs(p-center)-half).max()>0 { return false }
                    }
                    if a[j+12]==limit { sage.append(Group(center:center,half:half,span:span)) }
                }
                return true
            }
            guard valid, !sage.isEmpty else { return ["Invalid shared instance bounds in "+route.code] }
            for distance in [threshold.nextDown,threshold,threshold.nextUp] {
                let close=RidgeDetail.contains(distance,near:0,far:threshold)
                let next=RidgeDetail.contains(distance,near:threshold,far:0)
                if close==next || close != (distance<threshold) { return ["Overlapping detail levels"] }
            }
            var peak=0, blockPeak=0, hits=0
            let trace=route.points[stage.apron...(stage.apron+stage.count)]
            func eye(_ p: Point) -> Point { p/Float(stage.scale)+Point(0,2,0) }
            // Use the actual bounds of a short section to avoid visiting
            // thousands of unrelated cells on every half-metre step.
            for begin in stride(from:trace.startIndex,to:trace.endIndex-1,by:64) {
                let end=min(trace.endIndex-1,begin+64)
                let positions=trace[begin...end].map(eye)
                let low=positions.reduce(positions[0],simd_min)-limit
                let high=positions.reduce(positions[0],simd_max)+limit
                let active=sage.filter { ($0.center-$0.half-high).max()<=0 && (low-$0.center-$0.half).max()<=0 }
                for (a,b) in zip(positions,positions.dropFirst()) {
                    var groups=0, singles=0
                    for row in active {
                        if (simd_distance_squared(row.center,a)<threshold) != (simd_distance_squared(row.center,b)<threshold) {
                            groups+=row.span.count
                        }
                        let before=RidgeDetail.coverage(a-row.center,half:row.half,near:0,far:threshold,scale:1)
                        let after=RidgeDetail.coverage(b-row.center,half:row.half,near:0,far:threshold,scale:1)
                        for i in row.span {
                            let p=RidgeDetail.anchor(basis,i)
                            let d0=simd_distance_squared(a,p), d1=simd_distance_squared(b,p)
                            let was=before == .whole || (before == .individual && RidgeDetail.contains(d0,near:0,far:threshold))
                            let now=after == .whole || (after == .individual && RidgeDetail.contains(d1,near:0,far:threshold))
                            if was != (d0<threshold) || now != (d1<threshold) { return ["Wrong level at \(p)"] }
                            if was != now {
                                if min(d0,d1)<100 { return ["Change beside camera at \(p)"] }
                                singles+=1
                            }
                        }
                    }
                    peak=max(peak,singles)
                    blockPeak=max(blockPeak,groups)
                    hits+=singles
                }
            }
            guard hits>0, peak<blockPeak else { return ["Group-sized detail change on "+route.code] }
            print("PASS • \(route.code) \(trace.count) camera samples • peak simultaneous shrub changes \(blockPeak) by group, \(peak) by plant")
            return []
        }
    }
}
