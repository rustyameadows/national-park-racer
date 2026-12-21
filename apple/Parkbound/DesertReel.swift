import Foundation
import Metal
import simd

/// A short native reference for the four desert districts. The camera moves
/// through the same geometry as free flight. All four drives run VisitCamera
/// with the production guides or normal kart input, with no time scaling.
@MainActor struct DesertReel {
    let district:DesertDistrict
    let arrival:Int
    let lens:[Double]
    let movie:ReplayMovie
    private let twilight:Bool

    static func record(_ output:URL,root:URL) throws {
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        struct Cedar:Decodable { let stops:[[Double]] }
        let decoder=JSONDecoder()
        let cedar=try decoder.decode(Cedar.self,from:Data(contentsOf:root.appendingPathComponent("geography/fieldwork/cedar-mesa/cameras.json")))
        var lenses=try decoder.decode([String:[[Double]]].self,from:Data(contentsOf:root.appendingPathComponent("web/gpu/parks/mojave/lenses.json")))
        lenses["VOGS"]=cedar.stops
        let movie=try ReplayMovie(url:output.appendingPathComponent("Desert-Drive.mp4"),width:3840,height:2160,fps:60)
        let shots:[(DesertDistrict,Int,Int,Bool)]=[
            (.cedar,8,0,false),(.amboy,0,2,false),(.kelso,1,0,true),(.artists,0,6,false)
        ]
        for (district,index,arrival,golden) in shots {
            try autoreleasepool {
                guard let views=lenses[district.code],views.indices.contains(index),
                      views[index].count==7,views[index].allSatisfy(\.isFinite) else {
                    throw ParkContentError.invalid("Missing survey camera for "+district.name)
                }
                let shot=DesertReel(district:district,arrival:arrival,lens:views[index],movie:movie,twilight:golden)
                try RegionVerification.run(output:output,film:false,shot:shot)
            }
        }
        try movie.finish()
        print("Saved Desert-Drive.mp4 • 1,440 native 3840 × 2160 frames at 60 Hz")
    }

    func render(drive:Drive,state:Dashboard,atlas:ParkAtlas,stream:RegionStream,renderer:Renderer,target:MTLTexture,
                draw:(Chase,Int)throws->Void,capture:(String)throws->Void) throws {
        let code=district.code,session=drive.explore,ground=session.ground
        guard target.width==3840,target.height==2160,code==atlas.code,atlas.stops.indices.contains(arrival) else {
            throw ParkContentError.invalid("Expected native 4K and the matching atlas for "+code)
        }
        renderer.conditions=Conditions(time:twilight ? 1:0,weather:0,code:code)
        let stop=atlas.stops[arrival]
        state.arrivalByPark[code]=arrival
        let location=SIMD2(lens[0],lens[1])
        try stream.prepareCapture(at:location)
        let eye=V3(Float(location.x),Float(ground.elevation(location)+lens[4]),Float(location.y))
        let forward=normalize(V3(Float(lens[2]-lens[0]),0,Float(lens[3]-lens[1])))
        let side=cross(forward,V3(0,1,0))
        let angle=Float((lens[5]-(code=="AMBO" ? 12:0)) * .pi/180)
        let aerial=lens[4]>30
        let focus=eye+(forward+V3(0,tan(angle),0))*(aerial ? 300:120)
        guard eye.y.isFinite && focus.x.isFinite else { throw ParkContentError.invalid("Survey lens "+code) }
        renderer.resetSampling(phase:0)
        for tick in 0..<120 {
            let t=Float(tick)/119
            let from=eye+side*((t-0.5)*(aerial ? 15:1.8))+V3(0,t*(aerial ? 7:0.65),0)
            let camera=Chase(sight:Sight(eye:from,direction:normalize(focus-from),
                fov:Float(lens[6] * .pi/180)*(1-0.038*t),showKart:false,shadowCenter:eye))
            try draw(camera,tick==0 ? 8:1)
            if tick==60 { try capture(code+"-View") }
            try movie.append(target)
        }
        try stream.prepareCapture(at:stop.point)
        let guided=atlas.canGuide(arrival)
        guard session.visitStop(arrival,guided:guided) else { throw ParkContentError.invalid(stop.name) }
        let rig=VisitCamera(drive,state:state)
        let start=session.position
        renderer.resetSampling(phase:0)
        for tick in 0..<240 {
            var action=PBInput()
            if !guided {
                action.throttle=1
                action.jump=(56..<110).contains(tick) ? 1:0
            }
            let pose=rig.step(1/60,input:action,controls:KartControls())
            if stream.needsRefresh(at:session.position) { try stream.prepareCapture(at:session.position) }
            guard pose.y.isFinite,ground.ready(session.position),!guided || session.touring else {
                throw ParkContentError.invalid("Lost drive at "+stop.name)
            }
            try draw(Chase(sight:rig.sight),tick==0 ? 6:1)
            if tick==120 { try capture(code+"-Drive") }
            try movie.append(target)
        }
        let distance=simd_distance(start,session.position)
        guard distance>5 else { throw ParkContentError.invalid("Stationary drive at "+stop.name) }
        print(String(format:"%@ • %@ • %.1f m • 360 UHD frames",district.name,stop.name,distance))
    }
}
