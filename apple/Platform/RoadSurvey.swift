import Foundation
import Observation

enum RoadStudy: String, CaseIterable, Sendable {
    case amboy = "amboy-crater", kelso = "kelso-dunes", artists = "artists-drive"

    var code:String { switch self { case .amboy:"AMBO"; case .kelso:"KELS"; case .artists:"ARTD" } }
    var index:Int { switch self { case .amboy: 0; case .kelso: 1; case .artists: 2 } }
    var title:String { ["Amboy Crater","Kelso Dunes","Artists Drive"][index] }
    var area:String { ["Route 66","Mojave National Preserve","Death Valley National Park"][index] }
    var heading:Float { [2.76,3.1,-1.32][index] }
    var scale:Float { [4.6,3.2,1.9][index] }
    var wideScale:Float { [11,4,1.6][index] }

    struct Stop: Sendable {
        let distance: Float
        let title, note: String
        init(_ distance:Float,_ title:String,_ note:String) {
            self.distance=distance
            self.title=title
            self.note=note
        }
    }
    // Interpretive stops on the stage. Distances follow the
    // original station axis. The Palette spur is not part of the race line.
    var stops: [Stop] {
        switch self {
        case .amboy:
            [Stop(0,"Route 66","Look left across the lava field for the black cone."),
             Stop(565,"Crater Road","The line turns southwest toward the monument."),
             Stop(1455,"Lava apron","A sandy path threads between low ridges of basalt."),
             Stop(3460,"Western breach","The steep climb leads through a break in the cone."),
             Stop(4491,"South rim","Two pale patches lie inside the bowl below the finish.")]
        case .kelso:
            [Stop(0,"Dunes Road","The first long bend drops away toward the sand."),
             Stop(1360,"Trailhead","The line leaves the gravel and slips between the fences."),
             Stop(2220,"Low dunes","The sand bottoms out here before the long climb."),
             Stop(3570,"The shoulder","A fold in the dune hides the highest crest."),
             Stop(3893,"High crest","The field of dunes stretches out to the west.")]
        case .artists:
            [Stop(0,"South entrance","The climb begins below sea level on the valley floor."),
             Stop(4855,"High shelf","The road crests the fan and turns into the cuts."),
             Stop(5615,"Pale wash","Sediment spills across a sharp dip in the asphalt."),
             Stop(6977,"Palette turn","The painted folds hide behind a ridge on the side spur."),
             Stop(10250,"Lower cuts","The road slips between tight rock walls."),
             Stop(14194,"Salt flats","A final descent opens onto the floor of Death Valley.")]
        }
    }
}

@MainActor @Observable final class RoadSurvey {
    let terrain: RoadTerrain
    struct View: Equatable, Sendable { var wide=false, turn=0 }
    private(set) var lens=View()
    private(set) var frame:RoadTerrain.Frame?
    private(set) var displayed:View?
    private(set) var failed=false
    private(set) var index=0
    private(set) var stop=0
    let marks:[Int]

    init(_ terrain: RoadTerrain) {
        self.terrain=terrain
        let route=terrain.route
        marks=terrain.place.stops.map { place in
            route.indices.min { abs(route[$0].w-place.distance) < abs(route[$1].w-place.distance) } ?? 0
        }
    }

    var place:RoadStudy { terrain.place }
    var point:SIMD4<Float> { terrain.route[index] }
    var distance:Float { terrain.route.last?.w ?? 0 }
    var fraction:Double { Double(point.w/distance) }
    func select(_ i:Int) {
        index = min(max(0,i),terrain.route.count-1)
        stop = marks.lastIndex(where:{ $0 <= index }) ?? 0
    }
    func seek(_ fraction:Double) {
        guard fraction.isFinite else { return }
        let target=Float(min(max(0,fraction),1))*distance
        select(terrain.route.indices.min { abs(terrain.route[$0].w-target)<abs(terrain.route[$1].w-target) } ?? 0)
    }
    func step(_ delta:Int) {
        if delta < 0, index > marks[stop] { select(marks[stop]); return }
        select(marks[(stop+marks.count+delta)%marks.count])
    }
    func input(_ key: PadKey) {
        switch key {
        case .left,.lb: step(-1)
        case .right,.rb,.accept: step(1)
        case .west: lens.wide.toggle()
        case .north: lens.turn=(lens.turn+1)%4
        case .up: seek(fraction+0.02)
        case .down: seek(fraction-0.02)
        default: break
        }
    }

    // SwiftUI cancels the previous request when the lens changes. Publish
    // the map and its matching projection together, including after reentry.
    func load() async {
        let target=lens, source=terrain
        failed=false
        let job=Task.detached(priority:.userInitiated) { try source.render(wide:target.wide,turn:target.turn) }
        let result=await withTaskCancellationHandler { await job.result } onCancel: { job.cancel() }
        guard !Task.isCancelled, target==lens else { return }
        switch result {
        case .success(let value): frame=value; displayed=target
        case .failure: failed=true
        }
    }
    func renderForReview() throws {
        frame=try terrain.render(wide:lens.wide,turn:lens.turn)
        displayed=lens
    }
}
