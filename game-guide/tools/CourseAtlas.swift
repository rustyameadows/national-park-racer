import simd
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Metal
import Foundation

// Extra stills for the course atlas, using the Watch simulation without
// entering the player's session. Both forecast plates share the first pose.
extension Studio {
    // Starts in metres from the line. Keep the short circuits on the
    // race odometer. Their original trail can start at another point.
    static let atlasCuts:[String:[(String,Double,Int)]] = [
        "ROMO":[("ROMO",42,180),("ROMO",570,180)],
        "WHSA":[("WHSA",45,180),("WHSA",344,180)],
        "YELL":[("YELL",25,180),("YELL",1044,180)],
        "ACAD":[("ACAD",112,180),("ACAD",1530,180)],
        "MORA":[("MORA",27,180),("MORA",272,180)],
        "LAVO":[("LAVO",45,180),("LAVO",589,180)],
        "Mojave":[("JOTR",44,180),("AMBO",2732,180),("KELS",2630,180),("ARTD",11282,180)]
    ]

    // The older ParkAtlas districts have no indexed paper layer. Draw the
    // game's shaded 128 m base and its available 8 m cells into the same
    // projected rectangle as the aerial. The web page adds paths and pins.
    static func atlasPaper(_ dest:URL) throws {
        struct Window:Decodable {
            let bounds:[Double]
            let shape:[Int]
            let pitch:Double
        }
        let url=URL(fileURLWithPath:"game-guide/measurements/course-layers.json")
        let sheets=try JSONDecoder().decode([String:Window].self,from:Data(contentsOf:url))
        guard let resources=Bundle.main.resourceURL else {throw ParkContentError.invalid("Resources")}
        let store=ParkContent(root:resources.appendingPathComponent("bundles"))
        // Use the valley inset at guide scale so the 8 m game cells survive
        // reduction of the 60 km park sheet to a browser-sized image.
        for name in ["jotr-area","jotr-valley","ambo-area","kels-area","artd-area","shen-area","abbt-area","linn-area","smky-area"] {
            try autoreleasepool {
                let code=name.prefix(4).uppercased()
                let key=name.hasSuffix("-area") ? code.lowercased():name
                let error=ParkContentError.invalid("Explore relief "+code)
                guard let s=sheets[name] else {throw error}
                let chart=try ParkAtlas(content:store,code:code)
                let left=s.bounds[0]-chart.utm.x,top=chart.utm.y-s.bounds[3]
                let w=s.shape[1],h=s.shape[0]
                let region=CGRect(x:left,y:top,width:Double(w)*s.pitch,height:Double(h)*s.pitch)
                guard chart.reliefRect.contains(region),
                      let space=CGColorSpace(name:CGColorSpace.sRGB),
                      let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
                              space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
                else {throw error}
                ctx.interpolationQuality = .high
                // CG draws to a bottom-left origin. The chart's Z grows south.
                func draw(_ image:CGImage,_ r:CGRect) {
                    ctx.draw(image,in:CGRect(x:(r.minX-left)/s.pitch,y:(region.maxY-r.maxY)/s.pitch,
                                             width:r.width/s.pitch,height:r.height/s.pitch))
                }
                draw(chart.relief,chart.reliefRect)
                let columns=Int(chart.bounds.z)/2048
                var tiles=0
                for i in 0..<(columns*(Int(chart.bounds.w)/2048)) {
                    let r=chart.tileRect(i)
                    if r.intersects(region),let tile=chart.tile(i) {
                        draw(tile,r)
                        tiles+=1
                    }
                }
                let path=dest.appendingPathComponent(key+"-map.png")
                guard tiles>0,let result=ctx.makeImage(),
                      let sink=CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)
                else {throw error}
                CGImageDestinationAddImage(sink,result,nil)
                guard CGImageDestinationFinalize(sink) else {throw error}
                print(code,w,h,tiles)
            }
        }
    }

    // Both original Explore arrivals can alias the sand. Keep the parked
    // kart at its actual starting position and use a settled Explore lens.
    static func atlasArrivals(device:MTLDevice,save:(String)throws->Void,
                        draw:(Renderer,SkullRockGround,PBPose,Chase,ExploreSession)throws->Void) throws {
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:"JOTR")
        let g=assets.ground
        let drive=try Drive(ground:g,defaults:nil)
        let renderer=try Renderer(device:device,assets:assets,highDetail:true)
        let state=Dashboard(trip:Trip())
        state.saveTrip={ _ in }
        state.explore=drive.explore
        state.exploreCode=g.code
        state.image=assets.map
        state.screen(.driving)
        let error=ParkContentError.invalid("Joshua Tree arrivals")
        guard let stream=renderer.territory,let atlas=state.parkAtlas else {throw error}
        stream.attach(drive.explore,atlas:atlas)
        renderer.conditions=state.conditions
        for stop in [0,20] {
            try stream.travel(atlas.stops[stop].point)
            guard drive.explore.visitStop(stop) else {throw error}
            try stream.prepareCapture()
            let pose=drive.pose,p=pose.position
            var camera=Chase()
            if stop==20 {
                camera.sight=VisitCamera(drive,state:state).sight
            } else {
                let h=Float(pose.heading)-0.35,dir=V3(sin(h),0,-cos(h))
                var eye=p+V3(0,15,0)-dir*15
                eye.y=max(eye.y,Float(g.elevation(SIMD2(Double(eye.x),Double(eye.z))))+1.4)
                camera.sight=Sight(eye:eye,direction:normalize(dir-V3(0,0.22,0)),fov:1.01,showKart:true,shadowCenter:p)
            }
            renderer.resetSampling(phase:0)
            try draw(renderer,g,pose,camera,drive.explore)
            try save("JOTR-\(stop)-Drive")
        }
    }

    static func atlasStills(code:String,grid:Bool,device:MTLDevice,save:(String)throws->Void,
                            draw:(Renderer,SkullRockGround,PBPose,Chase,RaceSession,Int)throws->Void) throws {
        guard Course.all.contains(where: { $0.code==code }) else { throw ParkContentError.invalid(code) }
        let assets=try DriveAssets.load(driver:0,course:code,rivals:true)
        let renderer=try Renderer(device:device,assets:assets,highDetail:true)
        let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,itemSeed:126315,rules:.full)
        let route=race.route
        var camera=Chase.racing(race.karts[0])
        if grid {
            for option in 0...1 {
                let conditions=Conditions(time:0,weather:option,code:code)
                renderer.conditions=conditions
                let w=conditions.uniforms
                race.setWeather(damp:Double(w.x),frost:Double(w.y),grit:Double(w.z))
                renderer.resetSampling(phase:0)
                try draw(renderer,assets.ground,race.karts[0].pose,camera,race,12)
                try save(code+(option==0 ? "-grid":"-grid-local"))
            }
            return
        }
        // A tree can cross the Watch camera mid-turn. Revisit the same
        // lap at a nearby station, without moving the camera or the tree.
        let sectors=route.stage?.sectors ?? (0..<8).map { route.length*Double($0)/8 }
        let distance=route.length*Double(route.lapCount)
        var shots=[(Double,String)]()
        for (i,start) in sectors.enumerated() {
            let end=i+1<sectors.count ? sectors[i+1]:route.length
            let name=String(format:"%@-%02d",code,i+1)
            let mid:Double = name=="ROMO-04" ? 0.27:0.5
            // Move beyond the high cutaway on the Yellowstone rise.
            // Its long, narrow tree shadows alias on the road surface.
            // From the upper cut the Atlantic carries a dark streak.
            // Continue to the kart view on the same coastal bend.
            let entry:Double = name=="YELL-03" ? 0.29:name=="ACAD-03" ? 0.30:0.05
            shots.append((start+(end-start)*entry,name+"-Entry"))
            shots.append((start+(end-start)*mid,name+"-Middle"))
        }
        shots.append((distance-36,code+"-Line"))
        var warm=0
        for _ in 1...Int(60*(distance/11+120)) {
            let hud=race.step(1/60)
            let kart=race.karts[0]
            camera.update(1/60,pose:kart.pose)
            if let (position,name)=shots.first,kart.station>=position {
                if warm==0 { renderer.resetSampling(phase:0) }
                try draw(renderer,assets.ground,kart.pose,camera,race,1)
                warm+=1
                if warm==12 {
                    try save(name)
                    print(name,"•",hud.section ?? "lap \(hud.lap)","•",Int(hud.remainingMetres ?? max(0,distance-kart.station)/route.scale),"m remaining")
                    warm=0
                    shots.removeFirst()
                }
            }
            if hud.finished { break }
        }
        guard shots.isEmpty,race.hud.laps.count==route.lapCount,race.hud.finished else { throw ParkContentError.invalid(code) }
        print("PASS •",code,"• Watch positions")
    }
}
