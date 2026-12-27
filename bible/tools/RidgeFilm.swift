import AppKit
import Metal

extension Studio {
    // The same 12 drivers, seed, input and camera as the stage inspection.
    // Advance from the grid. A cut is a distance in GPS metres, never a teleport.
    static func recordRidge(at dest:URL, device:MTLDevice, pass:MTLRenderPassDescriptor,
                            target:MTLTexture, islands:Bool, texas:Bool) throws {
        let capture=ReplayCapture()
        guard capture.width==w,capture.height==h else { throw ParkContentError.invalid("Use --4k") }
        try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
        let movie=try ReplayMovie(url:dest.appendingPathComponent(texas ? "Far-West-Texas.mp4" : islands ? "Island-Time.mp4":"Blue-Ridge.mp4"),
                                  width:w,height:h,fps:60,bitRate:180_000_000)
        let cuts:[(String,Double,Int)] = texas ? [
            ("BOQU",122,150),   // The pack on the road to Boquillas
            ("CHIS",4288,165),  // Setting up for the hairpin
            ("ROSS",3745,135),  // Left turn down the volcanic slope
            ("ELEN",7540,150)   // Limestone rim along the final approach
        ] : islands ? [
            ("AKAK",365,165), // First opening onto the falls
            ("HILO",245,150), // The seawall and Mokuʻola
            ("HAVO",6860,135), // Crossing the wet forest
            ("COCR",6050,150) // Pali turn toward the Pacific
        ] : [
            ("SHEN",1067,165), // Sunlight at the far portal
            ("ABBT",260,150),  // Lodge turn and Sharp Top
            ("LINN",2028,150), // First bank over the ravine
            ("GRSM",80,135)    // First pickups in the woods
        ]
        var frame=0
        for (code,start,frames) in cuts {
            try autoreleasepool {
                guard let index=Course.all.firstIndex(where:{$0.code==code}) else {
                    throw ParkContentError.invalid("No course "+code)
                }
                let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,itemSeed:126315,rules:.full)
                let assets=try DriveAssets.load(driver:0,course:code,rivals:true)
                let renderer=try Renderer(device:device,assets:assets)
                var trip=Trip()
                trip.course=index
                trip.driver=0
                trip.rules=RaceRules.full.rawValue
                let panel=Dashboard(trip:trip)
                panel.saveTrip={ _ in }
                panel.circuit=race.route.mapTrace
                panel.screen(.driving)
                var camera=Chase.racing(race.karts[0])
                var shot = -12
                for _ in 0..<18000 {
                    let hud=race.step(1/60)
                    let kart=race.karts[0],pose=kart.pose
                    camera.update(1/60,pose:pose)
                    if shot == -12 && kart.station < start*race.route.scale { continue }
                    try autoreleasepool {
                        guard let cmd=try renderer.render(pose:pose,camera:camera,ground:assets.ground,
                                                           descriptor:pass,race:race) else {
                            throw ParkContentError.invalid("Missing race frame for "+code)
                        }
                        var overlay:CGImage?
                        if shot>=0 {
                            panel.race=hud
                            panel.speed=mph(hud.kph)
                            panel.racers=race.karts.map { SIMD2($0.position.x,$0.position.z) }
                            panel.order=race.standings
                            panel.boosted=pose.boosting != 0
                            panel.charge=pose.charge
                            panel.heading=pose.heading
                            overlay=capture.overlay(Overlay(state:panel))
                        }
                        cmd.waitUntilCompleted()
                        if let error=cmd.error { throw error }
                        guard cmd.status == .completed else { throw ParkContentError.invalid("Incomplete "+code) }
                        guard shot>=0 else { return }
                        guard let overlay else { throw ParkContentError.invalid("Missing HUD for "+code) }
                        try movie.append(target) { context in
                            context.draw(overlay,in:CGRect(x:0,y:0,width:w,height:h))
                            if shot==0 || shot==frames/2 || shot==frames-1 {
                                guard let image=context.makeImage(),
                                      let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                                else { throw ParkContentError.invalid("Missing reference for "+code) }
                                try data.write(to:dest.appendingPathComponent("Frame-\(frame).png"),options:.atomic)
                                print("\(code) • frame \(frame) • \(Int(kart.station/race.route.scale)) m")
                            }
                        }
                        frame+=1
                    }
                    shot+=1
                    if shot==frames { break }
                }
                guard shot==frames else { throw ParkContentError.invalid("Short cut at "+code) }
            }
        }
        try movie.finish()
        print("\(texas ? "Far West Texas" : islands ? "Island Time":"Blue Ridge Run") • \(frame) frames • \(w) × \(h) at 60 fps")
    }
}
