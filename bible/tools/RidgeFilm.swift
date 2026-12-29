import AppKit
import Metal

extension Studio {
    /// Capture the player's camp action without manufacturing a second
    /// camera in the book. The kart stays parked and the live sky advances.
    static func recordMorning(at dest:URL, device:MTLDevice, pass:MTLRenderPassDescriptor,
                              target:MTLTexture, rim:Bool) throws {
        try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:rim ? "GOOS":"LCYN")
        let ground=assets.ground, renderer=try Renderer(device:device,assets:assets)
        let drive=try Drive(ground:ground,defaults:nil)
        let walk=drive.explore, dashboard=Dashboard(trip:Trip())
        dashboard.saveTrip={_ in}
        dashboard.explore=walk
        dashboard.exploreCode=ground.code
        dashboard.image=assets.map
        dashboard.screen(.driving)
        guard let atlas=dashboard.parkAtlas, let landscape=ground.ridge else {
            throw ParkContentError.invalid("Missing camp terrain")
        }
        walk.installAtlas(atlas)
        guard walk.visitStop(rim ? 9:8) else { throw ParkContentError.invalid("Missing campsite") }
        let visit=VisitCamera(drive,state:dashboard)
        guard visit.wakeAtCamp() else { throw ParkContentError.invalid("Cannot start sunrise") }
        let parked=walk.position
        var audio=try RaceSound()
        let movie=try ReplayMovie(url:dest.appendingPathComponent(rim ? "Rim-Sunrise.mp4":"Slickrock-Sunrise.mp4"),
                                  width:w,height:h,fps:60,bitRate:180_000_000)
        let count=Int(VisitCamera.morningLength*60)
        renderer.resetSampling(phase:0)
        for frame in -12..<count {
            try autoreleasepool {
                let pose=visit.step(frame<=0 ? 0:1/60,input:PBInput(),controls:KartControls())
                let shot=visit.sight
                guard let flight=visit.flight, walk.position==parked,
                      Double(shot.eye.y)>ground.elevation([Double(shot.eye.x),Double(shot.eye.z)])+0.52 else {
                    throw ParkContentError.invalid("Lost the view at camp")
                }
                renderer.conditions=dashboard.conditions
                renderer.conditions.daybreak=visit.daybreak
                guard let command=try renderer.render(pose:pose,camera:Chase(sight:shot),ground:ground,
                                                        descriptor:pass,explore:walk) else {
                    throw ParkContentError.invalid("Missing sunrise frame")
                }
                command.waitUntilCompleted()
                if let error=command.error { throw error }
                guard command.status == .completed else { throw ParkContentError.invalid("Incomplete sunrise") }
                guard frame>=0 else {return}
                let bed=landscape.ambience(at:ground.toRegion(flight.point),floor:flight.level,altitude:flight.altitude)
                audio.landscape(bed,pose,conditions:dashboard.conditions,light:visit.daybreak)
                try movie.append(target) { context in
                    if frame%120==0 || frame==count-1 {
                        guard let still=context.makeImage(),
                              let image=NSBitmapImageRep(cgImage:still).representation(using:.png,properties:[:])
                        else { throw ParkContentError.invalid("Missing sunrise reference") }
                        try image.write(to:dest.appendingPathComponent("Frame-\(frame).png"),options:.atomic)
                        print("\(ground.code) camp • frame \(frame) • light \(visit.daybreak)")
                    }
                }
            }
        }
        try movie.finish()
        try audio.write(to:dest,morning:true,name:rim ? "Rim":nil)
    }

    // The same 12 drivers, seed, input and camera as the stage inspection.
    // Advance from the grid. A cut is a distance in GPS metres, never a teleport.
    static func recordRidge(at dest:URL, device:MTLDevice, pass:MTLRenderPassDescriptor,
                            target:MTLTexture, islands:Bool, texas:Bool, canyon:Bool, california:Bool, staircase:Bool, sierra:Bool, passage:Bool, mesa:Bool, approach:Bool, atlas:String?) throws {
        let capture=ReplayCapture()
        guard capture.width==w,capture.height==h else { throw ParkContentError.invalid("Use --4k") }
        try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
        let extra=atlas.flatMap { atlasCuts[$0] }
        let movie=try ReplayMovie(url:dest.appendingPathComponent(atlas.map { $0+".mp4" } ?? (sierra ? "High-Sierra.mp4" : passage ? "Pacific-Passage.mp4" : mesa ? "Canyon-Country.mp4" : staircase ? "Grand-Staircase.mp4" : california ? "California-Dreamin.mp4" : approach ? "Grandview.mp4" : canyon ? "Grand-Canyon-Country.mp4" : texas ? "Far-West-Texas.mp4" : islands ? "Island-Time.mp4":"Blue-Ridge.mp4")),
                                  width:w,height:h,fps:60,bitRate:180_000_000)
        // On the continuous take, start by remaining distance and run to
        // the last camera hold. The frame cap only guards a stalled race.
        var toFlag=[Double]()
        let cuts:[(String,Double,Int)] = extra ?? (approach ? [("GRCA",0,3600)] : sierra ? [
            ("SEQU",6708,180),  // On approach and through Tunnel Log
            ("KICA",2784,180),  // Granite and pines above the South Fork
            ("YOSE",25,180),    // Original Cook’s Meadow loop
            ("TIOG",4542,180)   // From the river toward Lembert Dome
        ] : passage ? [
            ("DIAB",4391,180),   // Low across Thunder Arm
            ("DECP",3870,180),   // Second span above the moving channel
            ("EBEY",2964,180),   // Run along the beach beneath the bluff
            ("OLYM",28,180)      // Hoh forest
        ] : mesa ? [
            ("GOOS",39,180),     // Accelerate among the field on Utah 316
            ("VALL",110,180),    // Castle Butte above the first bend
            ("MOKI",1188,180),   // Watch swings over the lower hairpin
            ("NABR",890,180)     // Window through Sipapu
        ] : staircase ? [
            ("BRCA",58,180),     // Chase through the opening turns
            ("HOGB",8036,180),   // Watch rises above the ridge
            ("LCYN",712,180),    // Approach the sandstone narrows
            ("BURR",4071,180)    // Pivot on the nose of the hairpin
        ] : california ? [
            ("REDW",75,180),   // Into the grove with the pack
            ("MEND",795,180),  // Watch pans out over the bluffs
            ("PSUR",1770,180), // Following the arch of Bixby Creek Bridge
            ("LEOC",7337,180)  // From the park under the highway to the ocean
        ] : canyon ? [
            ("WACA",115,120),   // Into the ponderosas with the pack
            ("SUCR",386,120),   // The original Lava Flow lap
            ("WUPA",7890,120),  // San Francisco Peaks across the grassland
            ("GRCA",7723,360)   // Last pines, timing line and the Grandview lift
        ] : texas ? [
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
        ])
        var sound=(extra != nil || california || staircase || sierra || passage || mesa) ? try RaceSound(canyon:staircase || sierra || passage || mesa):nil
        // The older films have no sound report. Retain an exact frame
        // register for their browser map links, including unequal cuts.
        struct FilmStop:Encodable {
            let code:String
            let metres:[Double]
        }
        var routeLog=[FilmStop]()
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
                let conditions=Conditions(code:code)
                sound?.begin()
                var shot = -12, finish=0
                var stations=[Double]()
                // Some desert stages run past five minutes before the
                // last filmed corner. Use the same timeout as the tour.
                let ticks=Int(60*(race.route.length*Double(race.route.lapCount)/11+120))
                for _ in 0..<max(18000,ticks) {
                    let hud=race.step(1/60)
                    let kart=race.karts[0],pose=kart.pose
                    camera.update(1/60,pose:pose)
                    // The back row has a negative station before the green light.
                    // A GPS lookup would wrap a circuit to its last few metres.
                    // Classic loops carry the station on the original trail,
                    // which wraps away from the grid and can skip sections.
                    // Their lap odometer, like the HUD, starts at the line.
                    let fitted = (sierra || passage || mesa || (extra != nil && race.route.isStage)) && code != "OLYM" && code != "YOSE" && kart.station >= 0
                    let metres=fitted ? race.route.surveyMetres(at:kart.station):kart.station/race.route.scale
                    try sound?.advance(pose,ground:assets.ground,route:race.route,conditions:conditions,
                                   station:metres,record:shot>=0,
                                   preroll:metres > start-100)
                    if shot == -12 {
                        if (sierra || passage || extra != nil) && kart.station < 0 { continue }
                        if approach {
                            guard let m=hud.remainingMetres else { throw ParkContentError.invalid("Expected a stage") }
                            if m > 720 { continue }
                        } else if metres < start { continue }
                    }
                    if (california || staircase || sierra || passage || mesa) && shot>=0 {
                        // Keep each view unbroken. Fail if Watch moves a cut.
                        let scenic=["SEQU","KICA","TIOG","MEND","PSUR","HOGB","BURR","DIAB","DECP","VALL","MOKI","NABR"].contains(code)
                        guard (race.scenic != nil)==scenic else {
                            throw ParkContentError.invalid("Camera cut at "+code+" frame "+String(shot))
                        }
                    }
                    if approach && shot>=0,let m=hud.remainingMetres { toFlag.append(m) }
                    if shot>=0 && !approach {
                        // An older walking loop has its own trail origin.
                        // The map, like the lap odometer, starts at the grid.
                        let mark=race.route.isStage ? race.route.surveyMetres(at:min(kart.station,race.route.length)) : kart.station/race.route.scale
                        stations.append((mark*100).rounded()/100)
                    }
                    if hud.finished && code=="GRCA" {
                        let time=Double(finish)/60
                        panel.screen(.finish)
                        panel.victory=true
                        renderer.finishTime=time
                        camera = .finishing(race,seat:0,extra:time)
                        finish+=1
                    }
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
                            let reference = approach ? shot.isMultiple(of:120) || finish==1 || finish==186 :
                                                     shot==0 || shot==frames/2 || shot==frames-1
                            if reference {
                                guard let image=context.makeImage(),
                                      let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                                else { throw ParkContentError.invalid("Missing reference for "+code) }
                                try data.write(to:dest.appendingPathComponent("Frame-\(frame).png"),options:.atomic)
                                print("\(code) • frame \(frame) • \(Int(metres)) m")
                            }
                        }
                        frame+=1
                    }
                    shot+=1
                    if shot==frames || (approach && finish==186) { break }
                }
                if code=="GRCA" && !(151...188).contains(finish) { throw ParkContentError.invalid("Grandview lift frames "+String(finish)) }
                if approach {
                    guard finish==186, toFlag.count==shot, let first=toFlag.first,first>695,
                          toFlag.firstIndex(of:0)==shot-finish, toFlag.allSatisfy({$0.isFinite && $0>=0}) else {
                        throw ParkContentError.invalid("Incomplete Grandview approach")
                    }
                    let data=try JSONEncoder().encode(toFlag)
                    try data.write(to:dest.appendingPathComponent("Grandview.json"),options:.atomic)
                } else {
                    guard shot==frames,stations.count==frames else { throw ParkContentError.invalid("Short cut at "+code) }
                    routeLog.append(FilmStop(code:code,metres:stations))
                }
            }
        }
        try movie.finish()
        if !routeLog.isEmpty {
            let encoder=JSONEncoder()
            encoder.outputFormatting=[.sortedKeys]
            try encoder.encode(routeLog).write(to:dest.appendingPathComponent("film-map.json"),options:.atomic)
        }
        try sound?.write(to:dest,name:atlas ?? (sierra ? "Sierra" : passage ? "Passage" : mesa ? "Mesa":nil),shots:cuts.count)
        print("\(atlas ?? (sierra ? "High Sierra" : passage ? "Pacific Passage" : mesa ? "Canyon Country" : staircase ? "The Grand Staircase" : california ? "California Dreamin’" : approach ? "Grandview" : canyon ? "Grand Canyon Country" : texas ? "Far West Texas" : islands ? "Island Time":"Blue Ridge Run")) • \(frame) frames • \(w) × \(h) at 60 fps")
    }
}
