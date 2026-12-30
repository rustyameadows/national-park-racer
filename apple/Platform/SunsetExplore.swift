import SwiftUI

extension ExploreStop {
    func location(_ catalog:RoadCatalog?) -> String {
        if let place=catalog?.place(for:code) { return place }
        return switch code {
        case "JUMB","SKUL","JOTR": "Joshua Tree National Park · California"
        case "VOGS": "Cedar Mesa · Utah"
        default: park
        }
    }
    var artworkKey:String {
        switch code {
        case "SKUL","JUMB","AMBO","KELS","WACA","JOTR","AMPH","GRCA","HOGB": "Explore"
        case "ABBT","DIAB","HILO","ROSS": "Water"
        case "HAVO","BONI","COCR": "Sunrise"
        case "AKAK": "Waterfall"
        case "NABR","LINN","DECP": "Bridge"
        case "PSUR","MEND","LEOC": "Beach"
        case "EBEY","WUPA": "Town"
        case "KICA","VALL","CHIS": "Mountain"
        case "SEQU","OLYM","BALD","SMKY": "Forest"
        case "MOKI","ARTD","BURR","SHEN","LCYN": "Road"
        case "BOQU","ELEN","GOOS": "River bends"
        default: "Explore"
        }
    }
}

struct SunsetStepper:View {
    let title:String
    var vertical=false
    var size:CGFloat=31
    var count:Int=2
    let change:(Int)->Void
    var body:some View {
        HStack(spacing:3) {
            Text(title).font(Sunset.action(size)).lineLimit(1).minimumScaleFactor(0.6)
            if count>1 {
                button(-1)
                button(1)
            }
        }
    }
    private func button(_ d:Int)->some View {
        let name=vertical ? (d<0 ? "chevron.up":"chevron.down"):(d<0 ? "chevron.left":"chevron.right")
        return Button { change(d) } label: {
            SunsetIcon(name,size*0.75,plain:true).foregroundStyle(Sunset.marigold)
                .frame(width:size*1.42,height:size*1.45).contentShape(Rectangle())
        }.buttonStyle(SunsetPress(travel:2)).focusable(false)
            .accessibilityLabel((d<0 ? "Previous ":"Next ")+title)
    }
}

struct SunsetDirectoryRow:View {
    let title:String
    let detail:String
    var icon:String?
    var number:Int?
    let selected:Bool
    var height:CGFloat=82
    var body:some View {
        HStack(spacing:21) {
            if let icon { SunsetIcon(icon,56) }
            if let number { SunsetIndex(number:number,selected:selected) }
            VStack(alignment:.leading,spacing:1) {
                Text(title.uppercased()).font(Sunset.tile(34)).tracking(0.52)
                    .foregroundStyle(selected ? Sunset.marigold:Sunset.birch)
                if !detail.isEmpty {
                    Text(detail).font(Sunset.sans(25)).foregroundStyle(selected ? Sunset.birch:Sunset.apricot)
                }
            }.lineLimit(1).minimumScaleFactor(0.56)
            Spacer(minLength:1)
            if selected {
                ZStack {
                    Circle().fill(Sunset.marigold).frame(width:37,height:37)
                    SunsetIcon("Selected",26,plain:true).foregroundStyle(Sunset.plum)
                }
            } else {
                Circle().strokeBorder(Sunset.apricot.opacity(0.8),lineWidth:1.8).frame(width:24,height:24).frame(width:37)
            }
        }.padding(.horizontal,24).frame(height:height)
            .background {
                if selected { RoundedRectangle(cornerRadius:17).fill(Sunset.focus) }
            }
            .overlay {
                if selected { RoundedRectangle(cornerRadius:17).strokeBorder(Sunset.marigold,lineWidth:2.4) }
            }
            .overlay(alignment:.bottom) {
                if !selected { Rectangle().fill(Sunset.apricot.opacity(0.24)).frame(height:1).padding(.horizontal,22) }
            }
    }
}

struct SunsetExplore:View {
    let state:Dashboard
    var body:some View {
        ZStack {
            Sunset.panel
            SunsetStage { height in
                HStack(spacing:0) {
                    directory(height).frame(width:766,height:height)
                    Rectangle().fill(Sunset.marigold).frame(width:4,height:height)
                    destination(height).frame(width:1150,height:height).clipped()
                }
            }
        }
    }
    private func directory(_ height:CGFloat)->some View {
        let range=state.destinations.range
        let stops=ExploreStop.all
        let selected=stops.firstIndex { $0.code==state.exploreCode } ?? 0
        return VStack(spacing:0) {
            HStack(spacing:17) {
                SunsetIcon("Explore",69)
                Text("Explore").font(Sunset.action(67))
                Spacer()
                SunsetBack(size:26,action:state.goBack)
            }.padding(.horizontal,46).frame(height:132)
                .background(alignment:.trailing) {
                    SunsetLandscape(scene:.forest,sun:CGPoint(x:0.49,y:0.54),horizon:0.70,trees:false)
                        .frame(width:396,height:132)
                        .mask(LinearGradient(stops:[.init(color:.clear,location:0),
                          .init(color:.black,location:0.42),.init(color:.black,location:1)],startPoint:.leading,endPoint:.trailing))
                }
            HStack {
                Text("Destinations").font(Sunset.action(35))
                Spacer()
                SunsetPager(page:state.destinations,size:28,change:state.turnDestinations)
            }.padding(.horizontal,45).frame(height:68)
            ForEach(range,id:\.self) { i in
                let stop=stops[i]
                Choice(state,i) {
                    SunsetDirectoryRow(title:stop.title,detail:stop.location(state.outings.trips.catalog),
                                       icon:stop.artworkKey,selected:i==selected,height:(height-240)/10)
                }.padding(.horizontal,26)
            }
            Spacer(minLength:0)
        }.background(TrailLines())
    }
    private func destination(_ height:CGFloat)->some View {
        let site=state.exploringStop
        let arrivals=state.arrivals
        let start=arrivals.indices.contains(state.arrivalIndex) ? arrivals[state.arrivalIndex]:"Loop entrance"
        let detail=state.selectedRegionStop?.detail(walking:state.visitMode==1) ?? site.note
        return ZStack(alignment:.bottomLeading) {
            artwork(state.exploreArt).resizable().scaledToFill().frame(width:1150,height:height).clipped()
            LinearGradient(stops:[.init(color:.clear,location:0.29),
                                  .init(color:Sunset.plum.opacity(0.54),location:0.47),
                                  .init(color:Sunset.plum.opacity(0.96),location:0.66),
                                  .init(color:Sunset.night,location:1)],startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:15) {
                HStack(spacing:16) {
                    SunsetLabel(text:site.location(state.outings.trips.catalog),size:25)
                    if let d=state.district {
                        Rectangle().fill(Sunset.birch).frame(width:34,height:2)
                        Text("\(d.stops) stops  ·  \(d.guides) guided drives")
                            .font(Sunset.sans(26)).lineLimit(1).minimumScaleFactor(0.76)
                    }
                }
                SunsetTitle(text:placeLines(site.title,limit:15),size:site.title.count>15 ? 80:150,lines:site.title.count>15 ? 2:1)
                    .frame(maxWidth:1048,maxHeight:site.title.count>15 ? 156:152,alignment:.leading)
                HStack(spacing:17) {
                    Text("Start at").font(Sunset.action(34)).foregroundStyle(Sunset.apricot)
                    SunsetStepper(title:start,size:38,count:arrivals.count,change:state.selectArrival)
                }
                Text(detail).font(Sunset.sans(29)).lineLimit(2).minimumScaleFactor(0.76)
                    .frame(maxWidth:.infinity,minHeight:42,alignment:.topLeading)
                HStack(spacing:24) {
                    SunsetStepper(title:state.visitModes[state.visitMode],vertical:true,size:28,change:state.selectVisit)
                    Spacer()
                    SunsetStepper(title:Conditions.times[state.trip.time],size:26) { delta in
                        state.trip.time=(state.trip.time+3+delta)%3; state.saveTrip(state.trip)
                    }.accessibilityLabel("Light")
                    SunsetStepper(title:state.conditions.title,size:26) { delta in
                        state.trip.weather=(state.trip.weather+4+delta)%4; state.saveTrip(state.trip)
                    }.accessibilityLabel("Weather")
                }.padding(.vertical,8)
                HStack(spacing:36) {
                    Button { state.depart() } label: { SunsetCTA(title:"Start visit",height:81) }
                        .buttonStyle(SunsetPress())
                    Spacer()
                    if state.visitMode != 2 {
                        Button { state.depart(map:true) } label: {
                            HStack(spacing:13) { SunsetIcon("Map pin",33); Text("Map") }
                        }
                    }
                    Button { state.outings.act(.roads) } label: {
                        HStack(spacing:13) { SunsetIcon("Road trips",37); Text("Road trips") }
                    }
                }.font(Sunset.action(29)).padding(.top,8)
            }.padding(.horizontal,54).padding(.bottom,43)
        }
    }
}
