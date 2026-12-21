import Foundation

@main enum RoadTripTests {
    @MainActor static func main() throws {
        let url=URL(fileURLWithPath:"../docs/road-trips/catalog.json")
        let surveys=URL(fileURLWithPath:"Assets/MojaveSurveys.bin")
        let atlas=RoadTrips(url:url,surveyURL:surveys)
        guard let data=atlas.catalog, let heights=RoadElevation(url:URL(fileURLWithPath:"Assets/RoadRelief.bin")) else {
            fatalError("Missing trip catalog or terrain")
        }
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
                    precondition(!marks[i].box.isEmpty && sheet.contains(marks[i].box))
                }
                for j in 0..<i {
                    let a=marks[i].center, b=marks[j].center
                    precondition(hypot(a.x-b.x,a.y-b.y)>39)
                }
            }
        }
        precondition(atlas.pins.count==10 && data.trips.count==10)
        markers()
        test(.rt,nil); precondition(atlas.showingSources)
        test(.down,nil); precondition(atlas.index==0)
        test(.back,nil); precondition(!atlas.showingSources)
        var playable=Set<String>(), exploration=Set<String>()
        for (i,trip) in data.trips.enumerated() {
            atlas.select(i)
            test(.accept,nil)
            precondition(atlas.route==i && atlas.pins.count==4)
            precondition(heights.image(i)?.width==240 && heights.image(i)?.height==155)
            markers()
            for (j,stop) in trip.stops.enumerated() {
                atlas.select(j)
                precondition(stop.name==atlas.selected.name)
                let study=RoadStudy(rawValue:stop.id)
                let action=stop.race ?? study?.code, visit=stop.explore ?? study?.code
                test(.west,action.map(RoadAction.race))
                if stop.explore == "VOGS" { precondition(atlas.utahStart == (stop.id == "valley-of-the-gods" ? 1:0)) }
                test(.north,visit.map(RoadAction.explore))
                if let race=action { playable.insert(race) }
                if let code=visit { exploration.insert(code) }
                test(.accept,stop.race.map(RoadAction.race) ?? stop.explore.map(RoadAction.explore))
                if let expected=study {
                    guard let survey=atlas.survey else { fatalError("Missing survey for "+stop.name) }
                    precondition(survey.place==expected && atlas.selected.playable)
                    for wide in [false,true] {
                        let (grid,values)=try survey.terrain.unpack(wide:wide)
                        precondition(grid.pitch == (wide ? 16 : [2,3,4][expected.index]))
                        for point in survey.terrain.route {
                            let x=Int((point.x-grid.x0)/grid.pitch), z=Int((point.z-grid.z0)/grid.pitch)
                            precondition((0..<grid.width).contains(x) && (0..<grid.height).contains(z))
                            let code=values[z*grid.width+x] & 32767
                            precondition(code>0 && abs(Float(code)/20-256-point.y)<grid.pitch*2)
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
        precondition(playable.count==10 && exploration==["JOTR","OLYM","YOSE","VOGS","AMBO","KELS","ARTD"])
        test(.rb,nil)
        precondition(atlas.pins.count==16)
        markers()
        for (i,c) in Course.all.enumerated() {
            atlas.select(i); test(.accept,.race(c.code))
        }
        test(.right,nil)
        markers()
        precondition(atlas.pins.count==10)
        for (i,p) in atlas.pins.enumerated() {
            atlas.select(i)
            test(.north,p.explore.map(RoadAction.explore))
            test(.accept,p.explore.map(RoadAction.explore) ?? p.race.map(RoadAction.race))
            if atlas.route != nil { test(.back,nil) }
        }
        test(.back,.close)
        let missing=RoadTrips(url:url,surveyURL:nil)
        missing.openTrip(0); missing.select(1); missing.activate()
        precondition(missing.survey==nil && missing.selected.race=="AMBO" && missing.primary=="Quick Race")
        let invalid=RoadTrips(url:url,surveyURL:url)
        invalid.openTrip(0); invalid.select(1); invalid.activate()
        precondition(invalid.survey==nil && invalid.surveyUnavailable)
        let fallback=RoadTrips(url:nil)
        precondition(fallback.section == .races && fallback.pins.count==16)
        print("10 trips, 40 ordered stops, 10 terrain grids, 3 Mojave surveys at both scales, 16 races, 7 Explore launches, 10 area entries and offline fallback passed")
    }
}
