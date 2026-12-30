import AppKit
import GameController
import SwiftUI
import simd

/// Exercise Game Controller's native mutable snapshot and the same dashboard
/// actions used by the window. Never read or write the player's preferences.
@MainActor enum MenuVerification {
    static func run(output: URL) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let state = Dashboard(trip:Trip())
        state.saveTrip = { _ in }
        var request: GameAction?
        state.command = { request = $0 }
        let controller = GCController.withExtendedGamepad()
        guard let pad = controller.extendedGamepad else { throw ParkContentError.invalid("No extended profile") }
        var edges = PadEdges()
        var clock = 0.0
        func sample() {
            let v = PadReading(pad,swap:false,zone:0.14)
            for key in edges.sample(v,at:clock,menu:true) { state.input(key) }
            clock += 1/60
        }
        func button(_ b:GCControllerButtonInput) {
            b.setValue(1)
            sample()
            sample()
            b.setValue(0)
            sample()
        }
        func move(_ x:Float,_ y:Float) {
            pad.leftThumbstick.setValueForXAxis(x,yAxis:y)
            sample()
            pad.leftThumbstick.setValueForXAxis(0,yAxis:0)
            sample()
        }
        func check(_ ok: Bool, _ test:String) throws {
            if !ok { throw ParkContentError.invalid("Menu test failed · "+test) }
        }
        let uhd=CommandLine.arguments.contains("--4k")
        func render<Content:View>(_ content:Content,_ name:String,small:Bool=false) throws {
            let fullHD=CommandLine.arguments.contains("--1080p")
            let compact=CommandLine.arguments.contains("--720p")
            let minimum=small || CommandLine.arguments.contains("--minimum")
            let w:CGFloat = uhd || fullHD ? 1920:compact ? 1280:minimum ? 720:1180
            let h:CGFloat = uhd || fullHD ? 1080:compact ? 720:minimum ? 460:736
            let scale:CGFloat = uhd ? 2:compact || fullHD ? 1:1.5
            // Flush AppKit's temporary bitmaps per scene. The complete tour
            // captures hundreds of 4K screens without a normal event loop.
            try autoreleasepool {
                let view = content.frame(width:w,height:h)
                    .environment(\.colorScheme,.dark).environment(\.displayScale,scale)
                let renderer = ImageRenderer(content:view)
                renderer.scale = scale
                guard let image = renderer.cgImage, image.width == Int(w*scale), image.height == Int(h*scale),
                      let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
                    throw ParkContentError.invalid("Unable to render "+name)
                }
                try data.write(to:output.appendingPathComponent(name+".png"))
            }
        }
        func capture(_ name:String,small:Bool=false) throws {
            try render(Overlay(state:state),name,small:small)
        }
        if CommandLine.arguments.contains("--sunset") {
            for face in Sunset.Face.allCases {
                let f=face.core(50)
                let variations=CTFontCopyVariation(f) as? [Int:NSNumber]
                let widthKey=face == .note ? 0x6F70737A:0x77647468
                try check((CTFontCopyPostScriptName(f) as String).hasPrefix(face.name)
                          && variations?[0x77676874]?.intValue == face.axes.0
                          && (variations?[widthKey]?.intValue ?? 100) == face.axes.1,"Variable font axes "+face.name)
            }
            let files=Set(DeskArt.icons.values)
            try check(files.count == 224 && DeskArt.illustrations.count == 3,"Sunset art")
            for name in files {
                try check(NSImage(contentsOf:DeskArt.folder.appendingPathComponent(name))?.isValid == true,"Icon "+name)
            }
            state.screen(.desk)
            state.input(.left)
            try check(state.focus == state.menu.count-1,"Wrap to settings")
            for i in state.menu.indices {
                state.input(.right)
                try check(state.focus == i,"Move to "+state.menu[i])
                try capture("Home "+state.menu[i])
            }
            state.input(.accept)
            try check(state.mode == .settings,"Settings card")
            state.input(.up); state.input(.accept)
            try check(state.mode == .controls,"Settings to controls")
            for chapter in Dashboard.ControlPage.allCases {
                try check(state.controlsPage == chapter,"Control page "+chapter.title)
                try capture("Controls "+chapter.title)
                state.input(.rb)
            }
            try check(state.controlsPage == .driving,"Cycle control pages")
            state.input(.lb); try check(state.controlsPage == .players,"Previous control page")
            state.input(.rb)
            state.input(.back); state.input(.back)
            state.focus=0; state.input(.accept)
            try check(state.mode == .setup,"Race card")
            try capture("Race setup")
            state.input(.up); state.input(.accept)
            try check(state.splitSetup && state.focus == state.playersRow,"Player switch")
            try capture("Split setup")
            state.input(.left)
            try check(state.splitSetup && state.focus == state.tripsRow,"Focus Road trips")
            state.input(.right)
            try check(state.focus == state.playersRow,"Focus Play solo")
            state.input(.accept)
            try check(!state.splitSetup && state.focus == state.playersRow,"Return to one player")
            state.input(.accept)
            try check(state.splitSetup && state.focus == state.playersRow,"Return to two players")
            state.input(.down); state.input(.accept)
            try check(state.mode == .lobby,"Players")
            try capture("Players")
            state.goBack()
            state.splitSetup=false
            state.screen(.courses)
            for index in Course.all.indices {
                state.focus=index
                let grid=CourseWindow(index,page:state.courses)
                try check(grid.range.count<=15 && grid.range.contains(index),"Focus visible")
                for i in grid.range {
                    let r=grid.rect(i)
                    try check(r.minX>=0 && r.maxX<=grid.width+0.01 && r.minY>=0 && r.maxY<=grid.height+0.01,"Tile in bounds")
                    for j in grid.range where i != j {
                        try check(!r.intersects(grid.rect(j)),"Adjacent courses overlap")
                    }
                }
                if [2,6,12,21,25,44,45].contains(index) || CommandLine.arguments.contains("--all-tiles") {
                    try capture("Grid "+Course.all[index].code)
                }
                state.input(.right)
                try check(state.focus == (index+1)%Course.all.count,"Reach the next race")
            }
            state.input(.left)
            let lastGrid=state.courses.range
            state.input(.up)
            try check(state.courses.range==lastGrid && lastGrid.contains(state.focus),"Stationary final grid")
            state.turnCourses(1)
            try check(state.courses.number==0 && state.courses.range.contains(state.focus),"Wrap course page")
            for code in ["SUCR","MEND","ROSS"] {
                guard let i=Course.all.firstIndex(where: { $0.code==code }) else {
                    throw ParkContentError.invalid("Missing arrival "+code)
                }
                state.trip.course=i; state.beginOpening(.launchRace); state.screen(.loading)
                try check(state.tripLeg(.launchRace) != nil && state.loading==Course.all[i].title,"Trip arrival "+code)
                try capture("Arrival "+code)
            }
            state.trip.course=0
            state.screen(.drivers,6); try capture("Drivers")
            state.screen(.settings,3); try capture("Settings")
            state.screen(.paused); try capture("Paused")
            state.screen(.destinations); try capture("Explore")
            for (i,stop) in ExploreStop.all.enumerated() {
                state.exploreCode=stop.code
                state.focus=i
                try check(state.destinationRange.contains(i) && state.destinationRange.count==10,"Visible destination "+stop.code)
                if ["TIOG","MEND","ABBT"].contains(stop.code) || CommandLine.arguments.contains("--all-tiles") {
                    try capture("Explore "+stop.code)
                }
            }
            let lastStops=state.destinationRange
            state.input(.left)
            try check(state.destinationRange==lastStops && state.destinationRange.contains(state.focus),"Stationary Explore list")
            state.turnDestinations(1)
            try check(state.destinations.number==0 && state.destinationRange.contains(state.focus),"Wrap Explore page")
            let trips=state.outings.trips
            state.outings.panel = .roads
            trips.reset()
            try capture("Road trips")
            for i in trips.pins.indices {
                trips.openTrip(i)
                trips.step(1)
                try check(trips.route==i && trips.index==1,"Open itinerary")
                if i==5 || i==9 || CommandLine.arguments.contains("--all-tiles") { try capture("Route "+String(i+1)) }
                trips.back()
            }
            trips.open(.races); trips.step(-1); try capture("Quick Race")
            trips.open(.explore); trips.step(-1); try capture("Explore map")
            state.outings.panel=nil
            guard let resources=Bundle.main.resourceURL else { throw ParkContentError.invalid("Missing resources") }
            let content=ParkContent(root:resources.appendingPathComponent("bundles"))
            let ground=try SkullRockGround(content:content,code:"MEND")
            let drive=try Drive(ground:ground,defaults:nil)
            state.explore=drive.explore
            state.exploreCode=ground.code
            guard let atlas=state.parkAtlas else { throw ParkContentError.invalid("Mendocino atlas") }
            state.explore?.installAtlas(atlas)
            state.screen(.paused)
            try capture("Visit pause")
            state.explore?.openAtlas()
            state.screen(.map)
            try check(state.explore?.atlasOpen == true && atlas.stops.count > 0,"Mendocino regional map")
            try capture("Visit atlas")
            state.showParks()
            try check(state.mapParkIndex == ExploreStop.all.firstIndex(where:{ $0.code==ground.code }),"Starts on current park")
            for i in ExploreStop.all.indices {
                let index=state.mapParkIndex ?? -1
                try check(state.mapParks.range.contains(index),"Visible map park")
                if i==0 || index==ExploreStop.all.count-1 { try capture("Change park \(index+1)") }
                state.input(.down)
            }
            state.input(.right); state.input(.back)
            try check(state.exploreCode==ground.code && state.mapParkIndex==nil && state.mode == .map,"Keep current drive")
            state.showParks(); state.input(.down); state.input(.accept)
            try check(request == .explore && state.exploreCode != ground.code,"Switch park from the map")
            state.exploreCode=ground.code
            state.outings.panel = .activities
            try capture("Visit activities")
            let visit = VisitCamera(drive,state:state)
            let album = output.appendingPathComponent("Empty album")
            let book = Fieldbook(visit:visit,folder:album)
            state.fieldbook=book; state.outings.panel = .book
            // Run the same asynchronous album load as the window, rooted only
            // in the test output. Wait for the real requests to populate.
            let task=Task { await book.load() }
            let until=Date().addingTimeInterval(10)
            while book.loading && Date() < until {
                RunLoop.main.run(until:Date().addingTimeInterval(0.01))
            }
            task.cancel()
            try check(!book.loading && !book.jobs.isEmpty && !book.cases.isEmpty,"Mendocino fieldbook")
            for page in Fieldbook.Page.allCases {
                book.show(page)
                try capture("Fieldbook "+page.title)
            }
            state.fieldbook=nil
            state.outings.panel=nil
            print("PASS • Sunset fonts, 224 symbols, cards, Fieldbook, menu paths and every course layout")
            return
        }
        func controllerViews() throws {
            for kind in PadKind.allCases where !kind.isCompact {
                let file = kind.rawValue+"-front.webp"
                guard let image = NSImage(contentsOf:DeskArt.folder.appendingPathComponent(file)),
                      let bitmap = image.representations.first, bitmap.pixelsWide * 2 == bitmap.pixelsHigh * 3 else {
                    throw ParkContentError.invalid("Missing or misaligned controller drawing "+file)
                }
            }
            try capture("Controller")
            state.padName = "Xbox Wireless Controller"
            state.padReportedName = state.padName
            state.padKind = .xbox
            state.padDetected = .xbox
            state.devices = ["Xbox Wireless Controller",""]
            state.wantsPad = true
            state.reading.keys = [.accept,.rb]
            try capture("Tester pad")
            state.reading = PadReading()
            state.padName = "Pro Controller"
            state.padReportedName = "Pro Controller"
            state.padKind = .nintendo
            state.padDetected = .nintendo
            state.devices = ["Pro Controller",""]
            state.wantsPad = true
            state.savesLayout = true
            state.chooseController()
            state.input(.down); state.input(.down)
            try check(state.padSetup == .choose(.pro3),"Pro 3 in selector")
            try capture("Choose controller")
            state.input(.accept)
            try check(request == .layout(PadPreference(layout:.pro3)),"choose Pro 3")
            state.padName = "8BitDo Pro 3"
            state.padKind = .pro3
            state.padLayout = .pro3
            state.reading.keys = [.accept,.rt]
            state.reading.left = [0.48,-0.26]
            state.reading.triggers = [0,0.72]
            try capture("8BitDo Pro 3")
            state.reading = PadReading()
            state.input(.map)
            state.matchButtons([.accept],using:.direct)
            try capture("Match buttons")
            state.matchButtons([.accept],using:.direct)
            if case .match(let progress) = state.padSetup {
                try check(!progress.warning.isEmpty && progress.inputs.count == 1,"duplicate in matching")
            } else { throw ParkContentError.invalid("Incomplete match applied") }
            state.input(.menu)
            state.padReportedName = "DUALSHOCK 4 Wireless Controller"
            state.padDetected = .ps4
            state.padName = "8BitDo Zero 2"
            state.padKind = .zero2
            state.padLayout = .zero2
            state.savesLayout = true
            state.wantsPad = true
            state.devices = ["8BitDo Zero 2",""]
            state.reading.keys = [.right,.accept,.rb]
            try capture("Zero 2")
            state.screen(.controls)
            try capture("Zero 2 controls")
            state.controlsPage = .explore
            try capture("Zero 2 camera")
            state.controlsPage = .driving
            state.screen(.desk,1)
            try capture("Zero 2 desk")
            state.screen(.tester)
            state.padName = nil
            state.padKind = .generic
            state.padReportedName = nil
            state.padDetected = .generic
            state.padLayout = .automatic
            state.savesLayout = false
            state.wantsPad = false
            state.devices = []
            state.reading = PadReading()
        }
        if CommandLine.arguments.contains("--controllers") {
            try GameView.verifyPair()
            try GameView.verifyCompact()
            try GameView.verifyPause()
            state.screen(.tester)
            try controllerViews()
            print("PASS • controller art, picker, button matching and compact controls")
            return
        }
        func boarding(_ code:String) throws {
            state.passage=nil
            guard code=="EBEY", let resources=Bundle.main.resourceURL else { return }
            let content=ParkContent(root:resources.appendingPathComponent("bundles"))
            let m=try JSONDecoder().decode(RidgeGround.Manifest.self,from:content.manifest("EBEY-ridge"))
            state.passage=m.crossing.flatMap(FerryPath.init)
            try check(state.passage != nil,"Ferry alignment")
        }
        func cross(_ code:String,skip:Bool) throws {
            guard code=="EBEY" else { return }
            let split=state.splitSetup
            try check(state.mode == .crossing && request==nil,"Board without starting a race")
            let old=state.trip, a=state.tripTimes?.first, b=state.tripTimes?.second
            button(pad.rightShoulder)
            try check(state.ferry?.angle == .deck,"Manual deck camera")
            pad.dpad.setValueForXAxis(0,yAxis:1)
            sample()
            pad.dpad.setValueForXAxis(0,yAxis:0)
            sample()
            try check(state.ferry?.clean == true,"Hide crossing controls")
            button(pad.buttonB)
            try check(state.mode == .finish && state.focus==3 && state.ferry==nil && request==nil,"Return to results")
            button(pad.buttonA)
            try check(state.ferry?.angle == .automatic && state.ferry?.clean==false,"Reboard")
            var prior:SIMD4<Float>?
            for i in 0..<(skip ? 12:599) {
                guard let shot=state.advanceFerry(0.1,scale:1.62,two:split) else {
                    throw ParkContentError.invalid("Premature crossing end")
                }
                try check((shot.passenger != nil)==split && shot.speed<=7.2,"Shared ferry at service speed")
                if let other=shot.passenger {
                    try check(abs(simd_distance(shot.driver.columns.3,other.columns.3)/1.62-3.6)<0.003,"Park both karts")
                }
                if let prior, ![109,110,229,230,369,370,489,490].contains(i) {
                    try check(simd_distance(shot.vessel.columns.3,prior)<0.723,"Jump in ferry motion")
                }
                prior=shot.vessel.columns.3
            }
            try check(old==state.trip && state.tripTimes?.first==a && state.tripTimes?.second==b,"Untimed crossing")
            if skip { button(pad.buttonA) }
            else { _=state.advanceFerry(0.21,scale:1.62,two:split) }
            try check(state.ferry==nil && state.course.code=="OLYM" && state.splitSetup==split,"Arrive at Olympic")
            state.passage=nil
        }
        // Time four player-input races in the real stop order. Use an
        // in-memory save, including when the results button changes course.
        func checkBests(_ trip:RoadCatalog.Trip) throws {
            sample() // Begin with every button released.
            let trips=state.outings.trips
            guard let page=trips.catalog?.trips.firstIndex(where:{ $0.id==trip.id }) else {
                throw ParkContentError.invalid(trip.name)
            }
            let codes=trip.stops.compactMap(\.race)
            state.trip=Trip()
            state.trip.best["JOTR"]=0.25 // a pre-existing lap that must survive
            state.trip.secondDriver=1
            state.trip.autoGas=true
            var saved=Data()
            state.saveTrip={ saved=(try? JSONEncoder().encode($0)) ?? Data() }
            defer { state.saveTrip={ _ in } }
            for split in [false,true] {
                state.screen(.desk)
                state.splitSetup=split
                state.trip.course=Course.all.firstIndex { $0.code==codes[0] }!
                var totals=[0.0,0.0],fastestLegs=0.0
                let key=trip.recordKey(split:split)
                for (i,code) in codes.enumerated() {
                    try check(state.course.code==code,"Course after Next "+code)
                    state.beginOpening(.launchRace)
                    let session=try RaceSession(code:code,driver:0,itemSeed:41,rules:.full,secondDriver:split ? 1:nil)
                    if split {
                        let second=Dashboard(trip:Trip())
                        second.trip.driver=1
                        second.seat=1
                        state.secondary=second
                    } else { state.secondary=nil }
                    state.screen(.driving)
                    state.best=false
                    var gas=PBInput()
                    gas.throttle=1
                    let limit=Int(10*(session.route.length*Double(session.route.lapCount)/9+195))
                    // Reverse the departure order so that no one driver's
                    // overall time equals the sum of the faster legs.
                    for tick in 0..<limit where !session.complete {
                        let hold=split && tick<(i==0 ? 570:220)
                        session.step(0.1,hold && i%2==0 ? PBInput():gas,
                                     second:hold && i%2==1 ? PBInput():gas)
                    }
                    try check(session.complete,"Human inputs ran out of road on "+code)
                    state.order=session.standings
                    state.race=session.hud
                    state.secondary?.race=session.secondHUD
                    totals[0]+=session.hud.elapsed
                    totals[1]+=session.secondHUD?.elapsed ?? 0
                    fastestLegs+=min(session.hud.elapsed,session.secondHUD?.elapsed ?? .infinity)
                    state.recordFinish(scored:true)
                    state.screen(.finish)
                    if i<3 {
                        try check(state.trip.best[key]==nil && state.tripBestSeat==nil,"Early best at "+code)
                        request=nil
                        for _ in 0..<3 { button(pad.rightShoulder) }
                        try boarding(code)
                        button(pad.buttonA)
                        try cross(code,skip:split)
                        try check(request == .launchRace,"Next on "+code+" at "+String(state.focus)+" with "+String(describing:request))
                    }
                }
                let winner=split && totals[1]<totals[0] ? 1:0
                let best=totals[winner]
                try check(!split || fastestLegs<best,"Split times must use one driver's entire run")
                try check(state.tripBestSeat==winner && state.trip.best[key]==best,"New trip best "+trip.name)
                try capture(trip.id+(split ? "-split-best":"-solo-best"),small:true)
                let restored=try JSONDecoder().decode(Trip.self,from:saved)
                try check(restored.valid && restored.best[key]==best && restored.best["JOTR"]==0.25,"Save "+trip.name)
                state.recordFinish(scored:true)
                try check(state.tripBestSeat==nil && state.trip.best[key]==best,"Tied time")
                state.race?.elapsed+=60
                state.secondary?.race?.elapsed+=60
                state.recordFinish(scored:true)
                try check(state.tripBestSeat==nil && state.trip.best[key]==best,"Slower retry")
                state.screen(.desk)
                state.trip=restored
                try check(state.tripTimes?.races==1 && state.trip.best[key]==best,"Leave results and reload")
                print("PASS •",trip.name,split ? "split":"solo","• P"+String(winner+1),raceTime(best))
            }
            state.splitSetup=false
            state.secondary=nil
            state.race=nil
            trips.reset()
            trips.openTrip(page)
            state.outings.panel = .roads
            try check(trips.route==page && [false,true].allSatisfy({ state.trip.best[trip.recordKey(split:$0)] != nil }),"Trip directory")
            try capture(trip.id+"-bests",small:true)
            trips.reset()
            state.outings.panel=nil
            // Force a manual takeover midway through a different split
            // attempt. An assisted faster driver cannot beat the other seat.
            state.screen(.desk)
            state.splitSetup=true
            state.trip=Trip()
            state.trip.course=Course.all.firstIndex { $0.code==codes[0] }!
            state.secondary=Dashboard(trip:Trip())
            for (index,code) in codes.enumerated() {
                state.beginOpening(.launchRace)
                let race=try RaceSession(code:code,driver:0,secondDriver:1)
                if index==1 { race.toggleAutomatic(); race.toggleAutomatic() }
                var first=race.hud,second=race.secondHUD!
                first.finished=true
                first.elapsed=60
                second.finished=true
                second.elapsed=75
                state.race=first
                state.secondary?.race=second
                state.recordFinish(scored:true)
                state.screen(.finish)
                if index<3 { state.focus=3; state.input(.accept) }
            }
            let splitKey=trip.recordKey(split:true)
            try check(state.tripBestSeat==1 && state.trip.best[splitKey]==300,"Keep the unassisted player")
            state.screen(.desk)
            state.trip.best[splitKey]=nil
            state.recordFinish(scored:true)
            try check(state.tripBestSeat==nil && state.trip.best[splitKey]==nil,"One race is not a full trip")
            state.splitSetup=false
            state.secondary=nil
            state.race=nil
        }
        func verifyTrip(_ trip:RoadCatalog.Trip) throws {
            sample() // Start from a released controller, including standalone series checks.
            let districts=trip.stops.compactMap(\.explore)
            let codes=trip.stops.compactMap(\.race)
            try check(districts.count==4 && codes.count==4,"Incomplete trip "+trip.name)
            // The original Hidden Valley map has its own local starts and stamp suite.
            let series=districts.compactMap(DesertDistrict.find)
            for d in series where d.isRidge {
                let board=Outings()
                board.panel = .passport
                board.cards=Freestyle(park:d.code,defaults:nil).cards
                let count=d.stops+1, width=count==19 ? 7:count>10 ? 6:5
                try check(board.stampColumns==width && board.cards.count==count && board.cards.last?.id==Freestyle.terrainGaps[d.code]?.id,"Passport columns "+d.code)
                for i in board.cards.indices {
                    board.stamp=i
                    board.input(.down)
                    try check(board.stamp==(i+width<count ? i+width:i%width),"Passport down "+d.code)
                    board.input(.up)
                    try check(board.stamp==i,"Passport up "+d.code)
                    if d.isUtahPlateau || d.usesHighHorizon {
                        try check(RangerStamp.hasArtwork(board.cards[i].id),"Missing icon "+board.cards[i].id)
                    }
                }
            }
            if (series.first?.isUtahPlateau == true || series.first?.usesHighHorizon == true) && uhd {
                // Artwork proof, without creating a fictitious save or scores.
                let art=VStack(alignment:.leading,spacing:72) {
                    ForEach(series,id:\.code) { d in
                        let goals=Freestyle.goals(for:d.code)
                        VStack(alignment:.leading,spacing:25) {
                            Text(d.name+"    /    "+d.park).font(Sunset.action(34))
                                .foregroundStyle(Color(red:0.04,green:0.21,blue:0.18))
                            HStack(spacing:10) {
                                ForEach(goals.indices,id:\.self) { i in
                                    RangerStamp(id:goals[i].id,number:i+1).frame(width:94,height:94)
                                }
                            }
                        }
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Color(red:1,green:0.975,blue:0.873))
                let title=series.first?.isSierra==true ? "High Sierra":series.first?.isPassage==true ? "Pacific Passage":series.first?.isCanyonCountry==true ? "Canyon Country":"Staircase"
                try render(art,title+" Stamps")
            }
            if CommandLine.arguments.contains("--stamp-sheets") { return }
            for i in codes.indices {
                let source=Course.all.firstIndex { $0.code==codes[i] }!
                let next=i+1<codes.count
                for split in [false,true] {
                    request=nil
                    state.trip.course=source
                    state.splitSetup=split
                    state.screen(.finish)
                    try check(state.count==3+(next ? 1:0)+(split ? 0:1),"Result choices")
                    if !split {
                        button(pad.leftShoulder)
                        try check(state.focus==state.count-1,"Controller selects Explore")
                        button(pad.buttonA)
                        try check(request == .explore && state.exploreCode==districts[i] &&
                                  state.arrivalIndex==0 && state.visitMode==0,"Local Explore after race")
                    }
                    state.screen(.finish)
                    if next {
                        request=nil
                        for _ in 0..<3 { button(pad.rightShoulder) }
                        let before=state.trip
                        button(pad.buttonA)
                        var expected=before
                        expected.course=Course.all.firstIndex { $0.code==codes[i+1] }!
                        try check(request == .launchRace && state.trip==expected && state.splitSetup==split,"Keep seats and rules")
                    }
                }
            }
            let name=trip.name
            state.wantsPad=false
            state.outings.panel=nil
            state.victory=false
            state.best=false
            let grid=Course.all.firstIndex { $0.code==codes[0] }!
            for split in [false,true] {
                state.screen(.desk)
                state.splitSetup=split
                state.trip=Trip()
                state.trip.course=grid
                state.trip.driver=0
                state.trip.secondDriver=1
                state.trip.format=1
                var a=0.0,b=0.0
                for (i,code) in codes.enumerated() {
                    try check(state.course.code==code && state.splitSetup==split,"Continuation "+code)
                    state.beginOpening(.launchRace)
                    try check(state.tripLeg(state.opening)?.index==i,"Travel card "+code)
                    if !split { try capture(code+" Arrival") }
                    let session=try RaceSession(code:code,driver:0,mode:.watch,itemSeed:41,rules:.full,secondDriver:split ? 1:nil)
                    if split {
                        var trip=state.trip
                        trip.driver=1
                        let guest=Dashboard(trip:trip)
                        guest.seat=1
                        state.secondary=guest
                        session.toggleAutomatic(seat:0)
                        session.toggleAutomatic(seat:1)
                    } else { state.secondary=nil }
                    state.screen(.driving)
                    state.race=session.hud
                    try check(state.tripTimes==nil,"No unfinished time")
                    let limit=Int(10*(session.route.length*Double(session.route.lapCount)/10+165))
                    for _ in 0..<limit where !session.complete { _=session.step(0.1) }
                    try check(session.complete,"Finish "+code)
                    state.race=session.hud
                    state.order=session.standings
                    try check(!split || state.tripTimes==nil,"Wait for second driver")
                    state.secondary?.race=session.secondHUD
                    state.recordFinish(scored:split)
                    try check(state.trip.best[trip.recordKey(split:split)]==nil && state.tripBestSeat==nil,"Watch cannot claim a best")
                    state.screen(.finish)
                    a+=session.hud.elapsed
                    b+=session.secondHUD?.elapsed ?? 0
                    let totals=state.tripTimes
                    try check(totals?.races==i+1 && totals?.first==a && totals?.second==(split ? b:nil),"Trip timing "+code)
                    // Re-entering results after a replay must never add an extra event.
                    state.screen(.driving)
                    state.screen(.finish)
                    try check(state.tripTimes?.first==a && state.tripTimes?.races==i+1,"Retry time")
                    if i+1<codes.count { for _ in 0..<3 { button(pad.rightShoulder) } }
                    try boarding(code)
                    try capture(code+(split ? " Split record":" Record"))
                    if i+1<codes.count {
                        request=nil
                        button(pad.buttonA)
                        try cross(code,skip:!split)
                        try check(request == .launchRace,"Next from "+code)
                    }
                }
                print("PASS •",name,"•",split ? "split":"solo",raceTime(a),split ? raceTime(b):"")
            }
            state.secondary=nil
            state.splitSetup=false
            state.screen(.desk)
            state.screen(.finish)
            try check(state.tripTimes?.races==1,"Standalone final race")
            for (i,site) in districts.enumerated() {
                state.exploreCode=site
                state.visitMode=0
                state.arrivalByPark[site]=[2,7,5,9][i]
                state.beginOpening(.explore)
                try check(state.tripLeg(state.opening)?.index==i,"Local departure "+site)
                try capture(site+" Visit")
            }
            state.beginOpening(.studio)
            try check(state.tripLeg(state.opening)==nil,"Studio loading")
            state.screen(.desk)
        }
        let completeTrips=state.outings.trips.catalog?.trips.filter(\.isComplete) ?? []
        if CommandLine.arguments.contains("--stamp-sheets") {
            try check(uhd && !completeTrips.isEmpty,"Use --4k and a complete trip catalog for stamp sheets")
            for trip in completeTrips { try verifyTrip(trip) }
            print("PASS •",completeTrips.count,"trip passports and 4K stamp sheets")
            return
        }
        let tripID=CommandLine.arguments.contains("--mojave") ? "mojave-madness" : DesertDistrict.reviewTrip(CommandLine.arguments)?.id
        let itinerariesOnly=CommandLine.arguments.contains("--itineraries")
        if itinerariesOnly {
            let atlas=state.outings.trips
            guard let catalog=atlas.catalog else { throw ParkContentError.invalid("Missing trips") }
            state.outings.panel = .roads
            for (i,trip) in catalog.trips.enumerated() {
                atlas.select(i)
                atlas.input(.accept)
                try check(atlas.route==i && atlas.pins.allSatisfy { $0.caption != nil },trip.name)
                try capture(String(format:"Trip %02d",i+1))
                atlas.input(.back)
            }
            print("PASS •",catalog.trips.count,"regional itineraries")
            return
        }
        if CommandLine.arguments.contains("--trip-bests") {
            let selection=completeTrips.filter { tripID==nil || $0.id==tripID }
            try check(!selection.isEmpty,"Missing record tests")
            for trip in selection { try checkBests(trip) }
            return
        }
        let road = state.outings.trips
        var destination:RoadAction?
        // A trip-only run must exercise exactly the same lenses and map
        // constraints as the full desk. Race and Explore use separate gates.
        func verifyMap(_ i:Int) throws -> [String] {
            var available=[String]()
            road.select(i); road.input(.accept)
            try check(road.route == i && road.pins.count == 4 && road.stop == 0,"regional itinerary")
            try capture(String(format:"Trip %02d",i+1))
            if uhd, let study=road.study(at:0), study.sierra || study.passage || study.canyonCountry || study.staircase || study.california {
                let region=study.sierra ? "High-Sierra":study.passage ? "Pacific-Passage":study.canyonCountry ? "Canyon-Country":study.staircase ? "Staircase":"California"
                road.input(.rt)
                try check(road.showingSources,region+" map credits")
                try capture(region+"-Sources")
                road.input(.back)
                try check(!road.showingSources && road.route==i,"Return from "+region+" credits")
                road.select(study.passage ? 2:3)
                try capture(study.sierra ? "High-Sierra-Pass":study.passage ? "Pacific-Passage-Prairie":study.canyonCountry ? "Canyon-Country-Bridges":study.staircase ? "Staircase-Switchbacks":"California-North-Beach")
            }
            for j in 0..<4 {
                road.select(j); destination=nil
                let chosen=road.selected
                road.input(.west)
                try check(destination == chosen.race.map(RoadAction.race),"race gate")
                if let code=chosen.race { available.append(code) }
                destination=nil; road.input(.north)
                try check(destination == chosen.explore.map(RoadAction.explore),"Explore gate")
                if uhd, road.study(at:j) != nil {
                    try autoreleasepool {
                        destination=nil
                        road.input(.accept)
                        guard let survey=road.survey else { throw ParkContentError.invalid("Missing terrain preview at \(chosen.name) on trip \(i+1)") }
                        try check(survey.place.rawValue == road.catalog?.trips[i].stops[j].id,"Wrong study")
                        for wide in [false,true] {
                            if wide { road.input(.west) }
                            try check(survey.lens.wide == wide,"Switch regional extent")
                            survey.select(survey.marks[wide ? 1:3])
                            for turn in 0..<4 {
                                try check(survey.lens.turn==turn,"Rotate map")
                                let name=survey.place.rawValue+(wide ? "-Region":"-Stage")+(turn==0 ? "":"-\(turn)")
                                try autoreleasepool {
                                    try survey.renderForReview()
                                    guard let frame=survey.frame, frame.image.width==3840, frame.image.height==2160,
                                          frame.line.count==survey.terrain.route.count, frame.north.isFinite,
                                          frame.line.allSatisfy({ (0.04...0.96).contains($0.x) && (0.1...0.77).contains($0.y) })
                                    else { throw ParkContentError.invalid("Clipped or undersized map "+name) }
                                    try capture(name)
                                }
                                road.input(.north)
                            }
                        }
                        road.input(.back)
                        try check(road.survey==nil && road.stop==j && destination==nil,"Preview launched gameplay")
                    }
                }
            }
            road.input(.back)
            return available
        }
        if let id=tripID {
            guard let trip=completeTrips.first(where:{ $0.id==id }),
                  let page=road.catalog?.trips.firstIndex(where:{ $0.id==id }) else {
                throw ParkContentError.invalid("Missing trip "+id)
            }
            state.outings.panel = .roads
            road.onAction = { destination = $0 }
            let codes=try verifyMap(page)
            try check(codes==trip.stops.compactMap(\.race),"Trip race order")
            road.reset(); road.onAction = { _ in }
            state.outings.panel=nil
            try verifyTrip(trip)
            return
        }
        for i in 0..<12 {
            for file in ["kart_\(i).webp","face_\(i).webp"] {
                try check(NSImage(contentsOf:DeskArt.folder.appendingPathComponent(file)) != nil,file)
            }
        }
        for c in Course.all {
            try check(NSImage(contentsOf:DeskArt.folder.appendingPathComponent(c.photo)) != nil,c.title)
        }
        sample()
        try capture("Desk")
        road.onAction = { destination = $0 }
        state.outings.panel = .roads
        try check(road.catalog != nil && road.pins.count == 10,"bundled road trips")
        try capture("United States")
        let catalogStops=road.catalog?.trips.flatMap(\.stops) ?? []
        let races=catalogStops.compactMap(\.race)
        let visits=Set(catalogStops.compactMap(\.explore)).union(road.catalog!.areas.compactMap(\.explore))
        var available=[String]()
        for i in 0..<10 {
            available.append(contentsOf:try verifyMap(i))
        }
        try check(available==races && Set(races).isSubset(of:Set(Course.all.map(\.code))),"existing races on itineraries")
        road.input(.right)
        try check(road.pins.count == Course.all.count && road.section == .races,"Quick Race")
        try capture("Quick Race")
        for i in road.pins.indices {
            road.select(i); road.input(.accept)
            try check(destination == .race(Course.all[i].code),"available course")
        }
        try check(road.selected.race==Course.all.last?.code && road.directoryRange.contains(road.index),"Last race off screen")
        try capture("Natural Bridges on the race map")
        road.input(.right)
        try check(road.pins.count == visits.count+1 && Set(road.pins.compactMap(\.explore))==visits &&
                  road.pins.contains(where: { $0.explore==nil && $0.race=="YELL" }),"Explore areas")
        try capture("Explore areas")
        road.select(1)
        try check(road.selected.explore == "VOGS","Southern Utah available")
        road.input(.accept)
        try check(destination == .explore("VOGS"),"Southern Utah launch")
        let districts=DesertDistrict.all.filter(\.hasStage)+DesertDistrict.trips.flatMap { $0 }
        for d in districts {
            guard let row=road.pins.firstIndex(where: { $0.explore==d.code }) else {
                throw ParkContentError.invalid("Missing Explore stop "+d.code)
            }
            road.select(row)
            road.input(.accept)
            try check(destination == .explore(d.code),"Explore launch from map")
            road.input(.west)
            try check(destination == .race(d.courseCode),"Race launch from map")
        }
        try check(road.selected.explore==DesertDistrict.districts.last?.code && road.directoryRange.contains(road.index),"Last area off screen")
        try capture("Natural Bridges on the Explore map")
        road.reset(); road.onAction = { _ in }
        state.outings.panel = .activities
        try capture("Activities")
        let free = Freestyle(park:"JOTR",defaults:nil)
        state.outings.score = free.hud; state.outings.cards = free.cards
        state.outings.panel = .passport
        try capture("Passport")
        state.outings.revealed = true
        try capture("Stamp hint",small:true)
        state.outings.panel = nil
        try GameView.verifyPair()
        try GameView.verifyCompact()
        try GameView.verifyPause()
        try check(mph(160.9344) == 100 && mph(100) == 62 && mph(0) == 0,"mph conversion")
        let oldTrip = try JSONEncoder().encode(Trip())
        let migrated = try JSONDecoder().decode(Trip.self,from:oldTrip)
        try check(migrated.valid && migrated.time == 0 && migrated.weather == 0, "old trip defaults")
        state.click(0)
        state.input(.up)
        try check(state.focus == state.playersRow,"players reachable from the start action")
        state.input(.accept)
        try check(state.splitSetup && state.focus == state.playersRow,"switch to split screen")
        state.input(.down)
        try capture("Split setup")
        state.input(.accept)
        try check(state.mode == .lobby,"two-player lobby")
        try capture("Shared keyboard")
        state.devices = ["Xbox Wireless Controller","DualSense Wireless Controller"]
        state.layouts = [.xbox,.ps5]
        state.join(0,.accept)
        state.join(1,.accept)
        try capture("Two controllers")
        state.devices[0] = "8BitDo Zero 2"
        state.layouts[0] = .zero2
        try capture("Mixed pads")
        state.join(1,.menu)
        try check(request == .launchRace,"race after both players ready")
        state.devices = []
        state.layouts = []
        state.stack.removeAll()
        state.screen(.desk)
        state.click(1)
        state.input(.right)
        state.input(.left)
        state.input(.rb)
        state.input(.down)
        try check(state.visitMode == 1 && state.arrivalIndex == 1,"on foot at alternate entrance")
        try capture("Trailheads")
        state.input(.right)
        state.input(.right)
        state.input(.right)
        try check(state.exploreCode=="VOGS" && state.arrivals.count==10,"Utah picker")
        for _ in 0..<10 {
            guard let stop=state.selectedRegionStop else { throw ParkContentError.invalid("Missing Utah stop") }
            try check(NSImage(contentsOf:DeskArt.folder.appendingPathComponent(state.exploreArt)) != nil,stop.name)
            state.input(.rb)
        }
        state.input(.down)
        try check(state.selectedRegionStop?.mode=="switchbacks" && state.visitMode==2,"First guide")
        state.input(.lb)
        try check(state.selectedRegionStop?.mode=="highways","Last guide")
        try capture("Cedar Mesa",small:true)
        let mesa=Freestyle(park:"VOGS",defaults:nil)
        try check(mesa.enabled && mesa.cards.count==11,"Cedar Mesa passport")
        state.outings.cards=mesa.cards
        state.outings.score=mesa.hud
        state.outings.panel = .passport
        state.outings.stamp=3
        try capture("Utah Passport")
        state.outings.panel=nil
        state.outings.stamp=0
        for d in districts {
            state.input(.right)
            try check(state.exploreCode==d.code && state.arrivals.count==d.guides,"District guide picker")
            let visible=state.destinationRange
            try check(visible.count<=12 && visible.contains(state.focus) && ExploreStop.all[state.focus].code==d.code,
                      "Explore picker hides the selected park "+d.code)
            for _ in 0..<d.guides {
                guard let stop=state.selectedRegionStop,state.parkAtlas?.canGuide(stop.i)==true else {
                    throw ParkContentError.invalid("Unguideable start in guide picker")
                }
                state.input(.rb)
            }
            try capture(d.code+" Guided")
            state.input(.up)
            try check(state.visitMode==1 && state.arrivals.count==d.stops,"All walking starts")
            for _ in 0..<d.stops {
                let art=DeskArt.folder.appendingPathComponent(state.exploreArt)
                try check(NSImage(contentsOf:art) != nil,"Missing arrival art "+art.lastPathComponent)
                state.input(.rb)
            }
            state.input(.up)
            try check(state.visitMode==0 && state.arrivals.count==d.stops,"All driving starts")
            try capture(d.code+" Explore")
            state.input(.down); state.input(.down)
        }
        state.input(.up)
        for _ in 0..<(ExploreStop.all.count-3) { state.input(.left) }
        state.input(.accept)
        try check(request == .explore && state.exploreCode == "JOTR","Lost & Found departure")
        state.goBack()
        state.focus = 0
        button(pad.buttonA)
        try check(state.mode == .setup && state.focus == 0,"desk to setup")
        try capture("Race setup")
        move(0,-1)
        button(pad.buttonA)
        move(1,0)
        move(1,0)
        try check(state.mode == .courses && state.focus == 2,"course picker")
        try capture("Courses")
        for c in Course.all.indices where Course.all[c].isStage {
            state.focus=c
            try capture(Course.all[c].code+" Race")
        }
        state.focus=2
        button(pad.buttonA)
        move(0,-1)
        button(pad.buttonA)
        move(0,-1)
        move(1,0)
        move(1,0)
        try check(state.mode == .drivers && state.focus == 6,"driver grid")
        try capture("Drivers")
        button(pad.buttonA)
        try check(state.name == "Fern" && state.course.code == "YOSE","chosen driver and course")
        move(0,1)
        move(0,1)
        button(pad.buttonA)
        try check(request == .launchRace,"launch with confirm")
        state.screen(.paused)
        state.stack.removeAll()
        for _ in 0..<3 { move(0,-1) }
        button(pad.buttonA)
        button(pad.buttonA)
        try check(state.mode == .settings && state.trip.autoGas,"pause to settings")
        try capture("Settings",small:true)
        state.backingPixels = CGSize(width:3840,height:2160)
        for _ in 0..<3 { move(0,-1) }
        move(1,0)
        try check(state.trip.rendering == .high,"Balanced to High detail")
        move(1,0)
        try check(state.trip.rendering == .native4K && state.renderingHint.contains("3840 × 2160"),"Native 4K setting")
        try capture("4K Settings",small:true)
        var saved = state.trip
        saved.best["JOTR"] = 83.75
        let data = try JSONEncoder().encode(saved)
        let restored = try JSONDecoder().decode(Trip.self,from:data)
        try check(restored.valid && restored == saved,"UHD save retains records")
        guard var legacy = try JSONSerialization.jsonObject(with:data) as? [String:Any] else {
            throw ParkContentError.invalid("Missing trip")
        }
        legacy.removeValue(forKey:"native4K")
        let previous = try JSONDecoder().decode(Trip.self,from:JSONSerialization.data(withJSONObject:legacy))
        try check(previous.valid && previous.rendering == .high && previous.best == saved.best,"previous trip format")
        for (w,h,x,y) in [(3840,2160,3840,2160),(5120,2880,3840,2160),(3024,1964,3024,1964),
                          (3840,2400,3456,2160),(1920,1080,1920,1080),(5120,2160,3840,1620)] {
            for (race,split) in [(false,false),(true,false),(true,true)] {
                let result = restored.rendering.drawable(backing:CGSize(width:w,height:h),racing:race,split:split)
                try check(result == CGSize(width:x,height:y),"Native \(w) × \(h)")
            }
        }
        move(1,0)
        try check(state.trip.rendering == .performance,"wrap from UHD")
        move(-1,0)
        try check(state.trip.rendering == .native4K,"reverse from Performance")
        move(1,0)
        move(1,0)
        try check(state.trip.rendering == .balanced,"restored Balanced")
        print("PASS • Native 4K setting, controller, old trips and six backing sizes across three modes")
        button(pad.buttonB)
        move(0,-1)
        button(pad.buttonA)
        try check(state.mode == .controls,"controller guide")
        try capture("Controls")
        button(pad.buttonA)
        try check(state.mode == .tester,"tester")
        try controllerViews()
        button(pad.buttonMenu)
        move(1,0)
        button(pad.buttonA)
        try check(state.mode == .guide,"item guide")
        try capture("Items")
        button(pad.buttonB)
        button(pad.buttonB)
        button(pad.buttonB)
        try check(request == .resume,"resume from controller")
        let race = try RaceSession(code:state.course.code,driver:state.trip.driver,mode:.watch,itemSeed:7243,rules:.full)
        for _ in 0..<7500 where !race.hud.finished { _ = race.step(0.1) }
        try check(race.hud.finished && race.hud.laps.count == 3,"three completed laps")
        state.screen(.finish)
        state.race = race.hud
        state.order = race.standings
        try capture("Results")
        button(pad.buttonA)
        try check(request == .replay,"play again")
        for series in completeTrips {
            try verifyTrip(series)
        }
        print("PASS •",completeTrips.flatMap(\.stops).count,"finish menus, solo departures and split continuation")
        print("PASS • GCController snapshot → course + driver → launch, pause, settings, controller test, item guide, resume, full Watch results and replay.")
    }
}
