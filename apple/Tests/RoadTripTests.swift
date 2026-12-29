import Foundation
import GameController

@main enum RoadTripTests {
    /// Navigate the new map with the compact layout, without direct
    /// selection, triggers, stick clicks or an analogue stick.
    @MainActor static func testPad(_ atlas:RoadTrips, trip:Int, districts:[DesertDistrict]) {
        let controller=GCController.withExtendedGamepad()
        guard let gc=controller.extendedGamepad else { fatalError("No controller snapshot") }
        let device=GamePad()
        device.attach(controller,index:0)
        device.choose(.zero2)
        var at=0.0
        var received=[RoadAction]()
        let saved=atlas.onAction
        atlas.onAction={ received.append($0) }
        defer { atlas.onAction=saved; atlas.reset() }
        func sample() {
            let reading=device.read(swap:false,zone:0.14)
            precondition(reading.left == .zero && reading.right == .zero)
            let sent=device.edges.sample(reading,at:at,menu:true)
            for action in sent { atlas.input(action) }
            at+=1.0/60.0
        }
        func press(_ b:GCControllerButtonInput) {
            b.setValue(1)
            sample()
            sample()
            b.setValue(0)
            sample()
        }
        func next() {
            gc.dpad.setValueForXAxis(0,yAxis:-1)
            sample()
            sample()
            gc.dpad.setValueForXAxis(0,yAxis:0)
            sample()
        }
        atlas.reset()
        sample()
        for _ in 0..<trip { next() }
        press(gc.buttonB)  // The physical A in the Mac profile.
        precondition(atlas.route==trip)
        if trip==0 {
            // Hidden Valley opens the race directly, the three stages have surveys.
            press(gc.buttonY)
            press(gc.buttonX)
            precondition(received == [.race("JOTR"),.explore("JOTR")])
            received.removeAll()
            next()
        }
        for district in districts {
            let code=district.code
            if trip==7 && code=="TIOG" {
                precondition(atlas.selected.race=="YOSE" && atlas.selected.explore=="YOSE")
                press(gc.buttonY)
                press(gc.buttonX)
                precondition(received == [.race("YOSE"),.explore("YOSE")])
                received.removeAll()
                next()
            }
            precondition(atlas.selected.race==district.courseCode && atlas.selected.explore==code)
            press(gc.buttonB)
            guard let survey=atlas.survey else { fatalError("No terrain preview") }
            let before=survey.lens
            press(gc.buttonY)
            press(gc.buttonX)
            precondition(survey.lens.wide != before.wide && survey.lens.turn==(before.turn+1)%4)
            press(gc.buttonA)
            precondition(atlas.survey==nil && received.isEmpty)
            press(gc.buttonY)
            press(gc.buttonX)
            precondition(received == [.race(district.courseCode),.explore(code)])
            received.removeAll()
            next()
        }
        if trip==4 {
            precondition(atlas.selected.race=="OLYM" && atlas.selected.explore=="OLYM")
            press(gc.buttonY)
            press(gc.buttonX)
            precondition(received == [.race("OLYM"),.explore("OLYM")])
        }
        press(gc.buttonA)
        precondition(atlas.route==nil && atlas.index==trip)
        print("PASS • Zero 2 snapshot •",trip+1,"D-pad,",districts.count,"terrain previews, race and Explore")
    }

    @MainActor static func main() throws {
        let url=URL(fileURLWithPath:"../docs/road-trips/catalog.json")
        let surveys=URL(fileURLWithPath:"Assets/MojaveSurveys.bin")
        let atlas=RoadTrips(url:url,surveyURL:surveys)
        guard let data=atlas.catalog, let heights=RoadElevation(url:URL(fileURLWithPath:"Assets/RoadRelief.bin")) else {
            fatalError("Missing trip catalog or terrain")
        }
        testPad(atlas,trip:0,districts:[.amboy,.kelso,.artists])
        testPad(atlas,trip:1,districts:DesertDistrict.california)
        testPad(atlas,trip:2,districts:DesertDistrict.canyonCountry)
        testPad(atlas,trip:3,districts:DesertDistrict.staircase)
        testPad(atlas,trip:4,districts:DesertDistrict.passage)
        testPad(atlas,trip:5,districts:DesertDistrict.blueRidge)
        testPad(atlas,trip:6,districts:DesertDistrict.islandTime)
        testPad(atlas,trip:7,districts:DesertDistrict.highSierra)
        testPad(atlas,trip:8,districts:DesertDistrict.grandCanyon)
        testPad(atlas,trip:9,districts:DesertDistrict.bigBend)
        var actions=[RoadAction]()
        atlas.onAction={ actions.append($0) }
        func test(_ key:PadKey,_ expected:RoadAction?) {
            actions.removeAll()
            atlas.input(key)
            precondition(actions == [expected].compactMap { $0 }, "\(key) dispatched \(actions)")
        }
        func markers() {
            let sheet=CGRect(origin:.zero,size:RoadProjection.size)
            let marks=RoadMap.markers(atlas.pins,route:atlas.route)
            for i in marks.indices {
                precondition(sheet.contains(marks[i].center))
                if atlas.route != nil {
                    let box=marks[i].box
                    precondition(!box.isEmpty && sheet.contains(box))
                    if let route=atlas.route {
                        let stop=data.trips[route].stops[i], caption=stop.caption
                        precondition(caption.place.contains(" · ") && caption.compact.contains(" · "))
                        precondition(!caption.title.isEmpty && marks[i].label==caption.title && box==caption.box)
                        if stop.id=="goosenecks" {
                            precondition(caption.detail(for:stop.name,short:false)=="San Juan Rim · Utah")
                        }
                        if stop.id=="peaks-of-otter" {
                            precondition(caption.place=="Blue Ridge Parkway · Virginia" && caption.title==stop.name)
                        }
                        precondition(!marks.contains(where:{ box.insetBy(dx:-18,dy:-18).contains($0.center) }))
                        precondition(!marks.prefix(i).contains(where:{ $0.box.intersects(box) }))
                        // Check the full stroke running between adjacent shields.
                        let clearance=box.insetBy(dx:-8,dy:-8)
                        for (a,b) in zip(marks,marks.dropFirst()) {
                            let dx=b.center.x-a.center.x, dy=b.center.y-a.center.y
                            let steps=Int(ceil(hypot(dx,dy)))
                            for n in 0...steps {
                                let t=CGFloat(n)/CGFloat(steps)
                                precondition(!clearance.contains(CGPoint(x:a.center.x+t*dx,y:a.center.y+t*dy)))
                            }
                        }
                    }
                }
                for j in 0..<i {
                    let a=marks[i].center, b=marks[j].center
                    precondition(hypot(a.x-b.x,a.y-b.y)>39,"Map pins \(atlas.pins[i].name) and \(atlas.pins[j].name)")
                }
            }
        }
        precondition(atlas.pins.count==10 && data.trips.count==10)
        let keys=data.trips.filter(\.isComplete).flatMap { [$0.recordKey(split:false),$0.recordKey(split:true)] }
        precondition(Set(keys).count==keys.count && Set(keys).isDisjoint(with:Course.all.map(\.code)))
        let series=["SHEN","ABBT","LINN","GRSM"]
        for i in series.indices {
            let actions=atlas.tripFinish(series[i])
            precondition(actions.explore==DesertDistrict.blueRidge[i].code)
            precondition(actions.next.map { Course.all[$0].code }==series.dropFirst(i+1).first)
        }
        for (i,d) in DesertDistrict.islandTime.enumerated() {
            let actions=atlas.tripFinish(d.code)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="island-time")
            precondition(actions.next.map { Course.all[$0].code }==DesertDistrict.islandTime.dropFirst(i+1).first?.code)
        }
        for (i,d) in DesertDistrict.bigBend.enumerated() {
            let actions=atlas.tripFinish(d.code)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="far-west-texas")
            precondition(actions.next.map { Course.all[$0].code }==DesertDistrict.bigBend.dropFirst(i+1).first?.code)
        }
        let arizona=DesertDistrict.grandCanyon
        precondition(arizona.map(\.courseCode)==["WACA","SUCR","WUPA","GRCA"])
        for (i,d) in arizona.enumerated() {
            let actions=atlas.tripFinish(d.courseCode)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="grand-canyon-country")
            precondition(actions.next.map { Course.all[$0].code }==arizona.dropFirst(i+1).first?.courseCode)
        }
        let sierra=["SEQU","KICA","YOSE","TIOG"]
        precondition(data.trips.allSatisfy(\.isComplete))
        precondition(DesertDistrict.highSierra.map(\.courseCode)==sierra.filter { $0 != "YOSE" })
        for (i,code) in sierra.enumerated() {
            let actions=atlas.tripFinish(code)
            precondition(actions.explore==code && atlas.series(explore:code)?.id=="high-sierra")
            precondition(actions.next.map { Course.all[$0].code }==sierra.dropFirst(i+1).first)
        }
        let washington=["DIAB","DECP","EBEY","OLYM"]
        precondition(DesertDistrict.passage.map(\.courseCode)==Array(washington.prefix(3)))
        for (i,code) in washington.enumerated() {
            let actions=atlas.tripFinish(code)
            precondition(actions.explore==code && atlas.series(explore:code)?.id=="pacific-passage")
            precondition(actions.next.map { Course.all[$0].code }==washington.dropFirst(i+1).first)
        }
        let country=DesertDistrict.canyonCountry
        precondition(country.map(\.courseCode)==["GOOS","VALL","MOKI","NABR"])
        for (i,d) in country.enumerated() {
            let actions=atlas.tripFinish(d.courseCode)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="canyon-country")
            precondition(actions.next.map { Course.all[$0].code }==country.dropFirst(i+1).first?.courseCode)
        }
        let stair=DesertDistrict.staircase
        precondition(stair.map(\.courseCode)==["BRCA","HOGB","LCYN","BURR"])
        for (i,d) in stair.enumerated() {
            let actions=atlas.tripFinish(d.courseCode)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="grand-staircase")
            precondition(actions.next.map { Course.all[$0].code }==stair.dropFirst(i+1).first?.courseCode)
        }
        let coast=DesertDistrict.california
        precondition(coast.map(\.courseCode)==["REDW","MEND","PSUR","LEOC"])
        for (i,d) in coast.enumerated() {
            let actions=atlas.tripFinish(d.courseCode)
            precondition(actions.explore==d.code && atlas.series(explore:d.code)?.id=="california-dreamin")
            precondition(actions.next.map { Course.all[$0].code }==coast.dropFirst(i+1).first?.courseCode)
        }
        let desert=["JOTR","AMBO","KELS","ARTD"]
        for (i,code) in desert.enumerated() {
            let actions=atlas.tripFinish(code)
            precondition(actions.explore==code && atlas.series(explore:code)?.id=="mojave-madness")
            precondition(actions.next.map { Course.all[$0].code }==desert.dropFirst(i+1).first)
        }
        precondition(atlas.tripFinish("OLYM").next==nil)
        markers()
        test(.rt,nil); precondition(atlas.showingSources)
        test(.down,nil); precondition(atlas.index==0)
        test(.back,nil); precondition(!atlas.showingSources)
        var playable=Set<String>(), exploration=Set<String>()
        var surveyed=Set<RoadStudy>()
        for (i,trip) in data.trips.enumerated() {
            atlas.select(i)
            test(.accept,nil)
            precondition(atlas.route==i && atlas.pins.count==4 && atlas.tripTitle==trip.name)
            precondition(heights.image(i)?.width==240 && heights.image(i)?.height==155)
            markers()
            for (j,stop) in trip.stops.enumerated() {
                atlas.select(j)
                precondition(stop.name==atlas.selected.name)
                let study=RoadStudy(rawValue:stop.id)
                let action=stop.race, visit=stop.explore
                test(.west,action.map(RoadAction.race))
                if let visit { precondition(data.tripName(explore:visit)==trip.name) }
                if stop.explore == "VOGS" { precondition(atlas.utahStart == (stop.id == "valley-of-the-gods" ? 1:0)) }
                test(.north,visit.map(RoadAction.explore))
                if let race=action { playable.insert(race) }
                if let code=visit { exploration.insert(code) }
                test(.accept,study == nil ? (stop.race.map(RoadAction.race) ?? stop.explore.map(RoadAction.explore)):nil)
                if let expected=study {
                    guard let survey=atlas.survey else { fatalError("Missing survey for "+stop.name) }
                    precondition(survey.place==expected && atlas.selected.playable)
                    surveyed.insert(expected)
                    for wide in [false,true] {
                        let (grid,values)=try survey.terrain.unpack(wide:wide)
                        precondition(grid.pitch == (wide ? expected.regionPitch : expected.routePitch))
                        if expected.california {
                            // PBA1 eighths. Both the local and outer sheets
                            // end at sea level rather than the submerged DEM.
                            let ocean=Int(((256.0 + 0.78)*8).rounded())
                            precondition(values.allSatisfy { Int($0 & 32767)>=ocean })
                        }
                        precondition(survey.marks.first==0 && survey.marks.last==survey.terrain.route.count-1,
                                         "\(expected) missing route endpoint, length \(survey.distance)")
                        precondition(zip(survey.marks,survey.marks.dropFirst()).allSatisfy { $0<$1 })
                        for point in survey.terrain.route {
                            let x=Int((point.x-grid.x0)/grid.pitch), z=Int((point.z-grid.z0)/grid.pitch)
                            precondition((0..<grid.width).contains(x) && (0..<grid.height).contains(z))
                            let code=values[z*grid.width+x] & 32767
                            let delta=Float(code)/(expected.arizona || expected.california || expected.staircase || expected.canyonCountry || expected.passage || expected.sierra ? 8:expected.ridge ? 10:20)-256-point.y
                            // The ground is above the tunnel and below the viaduct.
                            let bore=expected == .skyline && (805...1300).contains(point.w)
                            let bridges:[ClosedRange<Float>]=[234...375,1015...1160,1248...1393,2018...2445,3000...3115]
                            let span=expected == .linn && bridges.contains { $0.contains(point.w) }
                            // Both rainforest decks bridge deeply incised stream beds.
                            let creek=expected == .falls && ((248...284).contains(point.w) || (576...604).contains(point.w))
                            let arch=expected == .pointSur &&
                                ((705...861).contains(point.w) || (1720...1950).contains(point.w))
                            // The height preview draws the incised bed under three spans.
                            // Project the inventory abutments onto the westbound race axis.
                            let kingsDeck=expected == .kings && ((2944...2988).contains(point.w) ||
                                (3667...3701).contains(point.w) || (8668...8754).contains(point.w))
                            let canal=expected == .deception &&
                                ((3558...3730).contains(point.w) || (3774...4105).contains(point.w))
                            let arm=expected == .diablo && (4404...4481).contains(point.w)
                            precondition(code>0 && (abs(delta)<grid.pitch*2 ||
                                (kingsDeck && delta<0 && delta > -8.65) ||
                                (canal && delta<0 && delta > -63) || (arm && delta<0 && delta > -9) || (arch && delta<0 && delta > -87) ||
                                (bore && delta >= 0 && delta < 58) || (span && delta <= 0 && delta > -26) ||
                                (creek && delta<0 && delta > -8)),
                                "\(expected) at \(point.w) m, ground offset \(delta)")
                        }
                    }
                    test(.right,nil)
                    precondition(survey.index==survey.marks[1])
                    test(.left,nil); test(.left,nil)
                    precondition(survey.fraction==1)
                    test(.accept,nil)
                    precondition(survey.fraction==0)
                    test(.west,nil); test(.north,nil)
                    precondition(survey.lens.wide && survey.lens.turn==1)
                    survey.seek(0.75)
                    precondition(abs(survey.fraction-0.75)<0.002)
                    test(.back,nil)
                    precondition(atlas.survey==nil && atlas.route==i && atlas.stop==j)
                }
            }
            if atlas.route != nil { test(.map,nil) }
        }
        precondition(playable.count==40 && exploration==["JOTR","OLYM","YOSE","AMBO","KELS","ARTD","SHEN","ABBT","LINN","SMKY","AKAK","HILO","HAVO","COCR","BOQU","CHIS","ROSS","ELEN","WACA","BONI","WUPA","GRCA","BALD","MEND","PSUR","LEOC","AMPH","HOGB","LCYN","BURR","GOOS","VALL","MOKI","NABR","DIAB","DECP","EBEY","SEQU","KICA","TIOG"])
        test(.rb,nil)
        precondition(atlas.pins.count==46)
        markers()
        for (i,c) in Course.all.enumerated() {
            atlas.select(i); test(.accept,.race(c.code))
            precondition(atlas.directoryRange.contains(i) && atlas.directoryRange.count<=19)
        }
        test(.right,nil)
        markers()
        precondition(atlas.pins.count==42)
        for (i,p) in atlas.pins.enumerated() {
            atlas.select(i)
            precondition(atlas.directoryRange.contains(i) && atlas.directoryRange.count<=14)
            test(.north,p.explore.map(RoadAction.explore))
            test(.accept,p.explore.map(RoadAction.explore) ?? p.race.map(RoadAction.race))
            if atlas.route != nil { test(.back,nil) }
        }
        test(.back,.close)
        let areas=atlas.pins.count
        let missing=RoadTrips(url:url,surveyURL:nil)
        missing.openTrip(0); missing.select(1); missing.activate()
        precondition(missing.survey==nil && missing.selected.race=="AMBO" && missing.primary=="Quick Race")
        let invalid=RoadTrips(url:url,surveyURL:url)
        invalid.openTrip(0); invalid.select(1); invalid.activate()
        precondition(invalid.survey==nil && invalid.surveyUnavailable)
        let fallback=RoadTrips(url:nil)
        precondition(fallback.section == .races && fallback.pins.count==Course.all.count)
        precondition(surveyed == Set(RoadStudy.allCases))
        print("\(data.trips.count) trips, \(surveyed.count) surveys at both scales, \(Course.all.count) races, " +
              "\(exploration.count) Explore launches, \(areas) area entries and offline fallback passed")
    }
}
