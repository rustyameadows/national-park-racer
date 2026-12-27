import SwiftUI
import simd

private let ink = Color(red:0.024,green:0.147,blue:0.14)
private let spruce = Color(red:0.051,green:0.24,blue:0.21)
private let cream = Color(red:1,green:0.975,blue:0.873)
private let gold = Color(red:1,green:0.77,blue:0.191)
private let mint = Color(red:0.61,green:0.87,blue:0.73)
private let rust = Color(red:0.66,green:0.21,blue:0.1)
private func face(_ size:CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
private func titleFace(_ size:CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:size) }

private struct PhotoPrint: View {
    let photo: FieldPhoto
    let size: Int
    @State private var pixels: CGImage?
    @State private var missing = false
    var body: some View {
        ZStack {
            ink
            if let pixels { Image(decorative:pixels,scale:1).resizable().scaledToFit() }
            else if missing { Image(systemName:"photo.badge.exclamationmark").foregroundStyle(cream) }
            else { ProgressView().controlSize(.small) }
        }
        .task(id:photo.id) {
            pixels = nil; missing = false
            let copy = photo, limit = size
            let image = await Task.detached(priority:.userInitiated) { copy.thumbnail(size:limit) }.value
            if !Task.isCancelled { pixels = image; missing = image == nil }
        }
    }
}

struct FieldbookView: View {
    let state: Dashboard
    let book: Fieldbook
    private var s: ExploreSession { book.session }
    private var mark: Postmark { book.selected?.stamp ?? book.live }
    private var page: Fieldbook.Page { book.page }
    private var chart: CGImage? { s.atlas == nil ? state.image:nil }
    private var west: String { state.pad ? state.buttonLabel(.west):"X" }
    private var north: String { state.pad ? state.buttonLabel(.north):"Y" }
    private var nav: String { state.pad ? state.buttonLabel(.lb)+" / "+state.buttonLabel(.rb):"← →" }
    var body: some View {
        ZStack {
            ink.opacity(0.96)
            GeometryReader { g in
                let scale = min(g.size.width/1160,g.size.height/720)
                VStack(spacing:16) {
                    heading
                    if page == .cases { casePage } else if page == .assignments { assignments } else { photos }
                    footer
                }
                .frame(width:1090,height:675)
                .scaleEffect(scale).position(x:g.size.width*0.5,y:g.size.height*0.5)
            }
        }
        .font(face(18)).buttonStyle(.plain).foregroundStyle(cream)
        // Photo recall can close the album and open a case before the next
        // redraw. A reused view must load the new book's photos and jobs.
        .task(id:ObjectIdentifier(book)) { await book.load() }
    }

    private var heading: some View {
        HStack(spacing:10) {
            VStack(alignment:.leading,spacing:3) {
                Text(book.locationTitle.uppercased()).font(face(13)).tracking(2.2)
                    .lineLimit(1).minimumScaleFactor(0.77).foregroundStyle(mint)
                Text("Fieldbook").font(titleFace(39))
            }
            Spacer()
            Text(nav).foregroundStyle(mint).font(face(15))
            ForEach(Fieldbook.Page.allCases,id:\.rawValue) { item in
                Button { book.show(item) } label: {
                    Text(item.title).font(face(17)).padding(.horizontal,16).frame(height:40)
                        .foregroundStyle(item == page ? ink:cream).background(item == page ? gold:spruce,in:Capsule())
                }
            }
            Button { book.onClose() } label: {
                Label(state.back,systemImage:"xmark.circle.fill").padding(.leading,18)
            }.accessibilityLabel("Close fieldbook")
        }.frame(height:68)
    }

    private var photos: some View {
        VStack(spacing:14) {
            HStack(spacing:16) {
                ZStack {
                    if page == .map {
                        FieldbookMap(book:book,chart:chart,compact:false)
                    } else if let shot = book.selected {
                        if book.flipped { cardBack }
                        else { PhotoPrint(photo:shot,size:1580) }
                    } else {
                        FieldbookMap(book:book,chart:chart,compact:false)
                    }
                }
                .frame(width:706,height:414).clipped().padding(9).background(cream)
                .shadow(color:.black.opacity(0.25),radius:8,y:5)
                photoNotes
            }
            filmstrip
        }.frame(height:514)
    }

    private var photoNotes: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text(book.selected == nil ? "CURRENT VIEW":"POSTCARD   \(book.index+1) / \(book.photos.count)")
                    .font(face(14)).tracking(1.8).foregroundStyle(mint)
                Spacer()
                if mark.favorite { Image(systemName:"heart.fill").foregroundStyle(gold) }
            }
            Text(mark.place).font(titleFace(29)).lineLimit(2).minimumScaleFactor(0.75)
            if let photo = book.selected {
                Text(mark.date.formatted(date:.abbreviated,time:.shortened)).font(face(17))
                if page == .map {
                    Button { book.show(.album) } label: { PhotoPrint(photo:photo,size:760).frame(height:156) }
                        .accessibilityLabel("Open selected postcard")
                } else {
                    FieldbookMap(book:book,chart:chart,compact:true).frame(height:156).accessibilityLabel("Open photo map")
                }
                Label(Conditions.times[mark.time]+"  ·  "+Conditions(time:mark.time,weather:mark.weather,code:mark.park).title,
                      systemImage:mark.time == 2 ? "moon.stars.fill":"sun.max.fill")
                Label("\(mark.elevation) m   ·   Bearing \(mark.bearing)°",systemImage:"location.north.fill")
                Spacer(minLength:0)
                Text("Revisit this view with its saved light and weather. Your kart stays parked.").font(.system(size:15,weight:.medium)).foregroundStyle(mint)
            } else {
                Spacer()
                Image(systemName:"camera.viewfinder").font(.system(size:47)).foregroundStyle(gold)
                Text(book.loading ? "Opening album…":"Your first postcard").font(titleFace(26))
                Text("Frame a view, then press O to save it. With a controller, use the postcard button in flight, on a guided drive or while paused.")
                    .font(.system(size:18,weight:.medium)).lineSpacing(3)
                Spacer()
                Text("Pictures / PARKBOUND / Postcards").font(face(15)).foregroundStyle(mint)
            }
        }.padding(21).frame(width:350,height:432,alignment:.topLeading).background(spruce,in:RoundedRectangle(cornerRadius:16))
    }

    private var filmstrip: some View {
        let first = max(0,min(book.index-4,book.photos.count-9))
        let last = min(book.photos.count,first+9)
        return HStack(spacing:10) {
            if last>0 {
                Button { book.input(.up) } label: { Image(systemName:"chevron.left.circle.fill").font(.system(size:26)) }
                    .accessibilityLabel("Previous photo")
                ForEach(first..<last,id:\.self) { i in
                    let photo = book.photos[i]
                    Button { book.select(i) } label: {
                        PhotoPrint(photo:photo,size:220).frame(width:97,height:56)
                            .padding(3).background(i == book.index ? gold:cream.opacity(0.65))
                            .overlay(alignment:.topTrailing) {
                                if photo.stamp.favorite { Image(systemName:"heart.fill").font(face(12)).padding(4).foregroundStyle(gold).background(ink,in:Circle()) }
                            }
                    }.accessibilityLabel(photo.stamp.place)
                }
                Button { book.input(.down) } label: { Image(systemName:"chevron.right.circle.fill").font(.system(size:26)) }
                    .accessibilityLabel("Next photo")
            } else { Text("Photos taken in "+book.parkName+" appear here.").foregroundStyle(mint) }
        }.frame(height:68)
    }

    private var cardBack: some View {
        HStack(spacing:27) {
            VStack(alignment:.leading,spacing:10) {
                Text("Greetings from").font(.system(size:23,weight:.medium,design:.serif)).italic()
                Text(book.parkName).font(titleFace(46))
                Text(s.ground.district?.isArizona == true ? "GRAND  CANYON  COUNTRY" : s.ground.district?.isBend == true ? "FAR  WEST  TEXAS" : s.ground.district?.isIsland == true ? "ISLAND  TIME" : (s.ground.ridge != nil ? "BLUE  RIDGE  RUN" : "NATIONAL  PARK")).font(face(14)).tracking(3).foregroundStyle(rust)
                Spacer()
                Text(mark.place).font(titleFace(27))
                Text(mark.date.formatted(date:.long,time:.shortened))
                Text(Conditions.times[mark.time]+"  ·  "+Conditions(time:mark.time,weather:mark.weather,code:mark.park).title)
                Spacer()
                Text("P A R K B O U N D").font(face(13)).foregroundStyle(rust)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Rectangle().fill(ink.opacity(0.25)).frame(width:1)
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Spacer()
                    VStack(spacing:5) {
                        Image(systemName:"mountain.2.fill").font(.system(size:33))
                        Text(mark.park).font(face(14)).tracking(2)
                        Text(mark.date.formatted(.dateTime.month(.abbreviated).day().year())).font(face(11))
                    }.frame(width:113,height:113).foregroundStyle(rust)
                        .overlay(Circle().stroke(rust,lineWidth:2)).overlay(Circle().inset(by:5).stroke(rust,lineWidth:1))
                        .rotationEffect(.degrees(-11))
                }
                Spacer()
                Text("ELEVATION    \(mark.elevation) m")
                Divider().overlay(ink.opacity(0.35))
                Text("BEARING    \(mark.bearing)°")
                Divider().overlay(ink.opacity(0.35))
                Text("LENS    \(Int((mark.fov*180 / .pi).rounded()))°")
                Divider().overlay(ink.opacity(0.35))
            }.font(face(16)).frame(width:232)
        }.padding(36).frame(width:706,height:414).foregroundStyle(ink).background(cream)
    }

    @ViewBuilder private var casePage: some View {
        if let job = book.currentCase {
            HStack(spacing:20) {
                VStack(alignment:.leading,spacing:8) {
                    Text(s.stationName.uppercased()+"   /   \(s.caseFile.solved.count) OF \(book.cases.count) RETURNED").font(face(14)).tracking(1.6).foregroundStyle(mint)
                    ForEach(book.cases.indices,id:\.self) { i in
                        caseButton(i,book.cases[i])
                    }
                }.frame(width:370)
                caseLetter(job)
            }.frame(height:514)
        } else {
            VStack(spacing:24) {
                Image(systemName:"envelope.open.fill").font(.system(size:65)).foregroundStyle(gold)
                Text("Letters from the parks").font(titleFace(33))
                Text("Visit Joshua Tree, Blue Ridge, Island Time or Big Bend to help local rangers return missing belongings.")
                if book.session.inUtah { Text("Try a photo assignment at Muley Point, Dugway Summit or Castle Butte.").foregroundStyle(mint) }
                else if book.session.inDesert { Text("Try a photo assignment for \(book.session.stop.park) or revisit a saved view.").foregroundStyle(mint) }
                else { Text("Local Lost & Found requests are still available on this park’s map.").foregroundStyle(mint) }
            }.frame(height:514)
        }
    }

    private func caseButton(_ i: Int, _ job: ExploreSession.RangerCase) -> some View {
        let active = i == book.caseIndex
        let complete = s.caseFile.solved.contains(i)
        let found = s.caseFile.carried.contains(i)
        return Button { book.selectCase(i) } label: {
            HStack(spacing:14) {
                Image(systemName:complete ? "checkmark.seal.fill":job.icon)
                    .font(.system(size:25)).frame(width:43)
                VStack(alignment:.leading,spacing:5) {
                    Text(job.title).font(titleFace(21)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(complete ? "Returned  ·  "+job.patch:found ? "Carry to ranger station":ExploreSession.names[job.kind])
                        .font(face(15)).lineLimit(1).minimumScaleFactor(0.72)
                }
                Spacer()
                if active { Image(systemName:"chevron.right") }
            }.padding(.horizontal,14).frame(height:83)
                .foregroundStyle(active ? ink:cream).background(active ? gold:spruce,in:RoundedRectangle(cornerRadius:12))
        }
    }

    private func caseLetter(_ job: ExploreSession.RangerCase) -> some View {
        let level = s.caseFile.clues[book.caseIndex]
        return VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("RANGER FILE   /   0\(book.caseIndex+1)").font(face(14)).tracking(1.8)
                Spacer()
                Text(book.solved ? "RETURNED":book.carried ? "FOUND":book.tracking ? "TRACKING":"MISSING")
                    .font(face(15)).tracking(1.6).padding(.horizontal,11).padding(.vertical,5)
                    .overlay(RoundedRectangle(cornerRadius:3).stroke(rust,lineWidth:1.6)).rotationEffect(.degrees(-4))
            }.foregroundStyle(rust)
            Text(job.title).font(titleFace(36))
            Text("“"+(book.solved ? job.thanks:job.letter)+"”")
                .font(.system(size:23,weight:.medium,design:.serif)).italic().lineSpacing(4).fixedSize(horizontal:false,vertical:true)
            Text("— "+job.visitor).font(face(17))
            Spacer(minLength:2)
            if book.solved {
                HStack(spacing:18) {
                    Image(systemName:job.icon).font(.system(size:29)).frame(width:66,height:66)
                        .background(gold,in:Circle()).overlay(Circle().inset(by:4).stroke(ink,style:StrokeStyle(lineWidth:2,dash:[3,2])))
                    VStack(alignment:.leading,spacing:4) {
                        Text(job.patch+" patch").font(titleFace(25))
                        Text("One bonus stamp in your journal")
                    }
                }
            } else if book.carried {
                Text("Ready to return").font(titleFace(25))
                Text("Take the "+ExploreSession.names[job.kind].lowercased()+" to the "+s.stationName+" ranger window to receive your patch and a thank-you letter.")
                    .font(.system(size:18,weight:.medium))
            } else {
                if level > 0 {
                    Text(job.clue).font(.system(size:18,weight:.semibold)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                }
                if level == 2 { Text(s.caseBearing(book.caseIndex)).font(face(17)).foregroundStyle(rust) }
                if level == 0 { Text("Read the letter, then explore the trail or reveal a clue.").font(face(17)) }
                Text("REWARD   /   "+job.patch.uppercased()+" PATCH  +  1 STAMP").font(face(13)).tracking(1.3).foregroundStyle(rust)
            }
        }.padding(35).frame(width:700,height:490,alignment:.topLeading)
            .foregroundStyle(ink).background(cream).shadow(color:.black.opacity(0.28),radius:8,y:5)
    }
    private func action(_ key:PadKey, _ title:String, primary:Bool=false) -> some View {
        Button { book.input(key) } label: {
            Text(title).font(face(17)).foregroundStyle(primary ? ink:cream).padding(.horizontal,17)
                .frame(height:44).background(primary ? gold:spruce,in:Capsule())
        }
    }
    private var assignments: some View {
        HStack(spacing:24) {
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text("RANGER REQUESTS").tracking(1.5)
                    Spacer()
                    Text("\(book.jobs.filter { !$0.matches.isEmpty }.count) / \(book.jobs.count)")
                }.font(face(16)).foregroundStyle(mint).padding(.bottom,5)
                ForEach(book.jobs.indices,id:\.self) { i in
                    let job=book.jobs[i], active=book.assignment==i
                    Button { book.chooseAssignment(i) } label: {
                        HStack(spacing:15) {
                            Image(systemName:job.symbol).font(.system(size:21,weight:.bold)).frame(width:33)
                            Text(job.title).font(titleFace(book.jobs.count>6 ? 22:24)).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            Image(systemName:job.matches.isEmpty ? "circle":"checkmark.seal.fill")
                        }.padding(.horizontal,20).frame(height:book.jobs.count>6 ? 55:66).foregroundStyle(active ? ink:cream)
                            .background(active ? gold:spruce,in:RoundedRectangle(cornerRadius:14))
                    }
                }
                Spacer(minLength:0)
            }.frame(width:465)
            if let job = book.job {
                VStack(alignment:.leading,spacing:13) {
                    Text(job.matches.isEmpty ? "PHOTO ASSIGNMENT":"FILED IN YOUR ALBUM").tracking(1.5).font(face(15)).foregroundStyle(rust)
                    Text(job.title).font(titleFace(34)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(job.brief).font(face(19)).fixedSize(horizontal:false,vertical:true).lineSpacing(3)
                    Spacer(minLength:0)
                    if job.matches.isEmpty {
                        Label("Take the shot with "+(state.pad ? state.padKind.west+" in flight":"O")+".",systemImage:"camera.fill")
                        Text("Your album checks the camera settings and location. Favorite a matching photo to feature it here.").font(face(17)).foregroundStyle(spruce)
                    } else {
                        HStack(spacing:7) {
                            ForEach(job.matches,id:\.self) { i in
                                let photo = book.photos[i]
                                Button { book.select(i); book.show(.album) } label: {
                                    VStack(spacing:6) {
                                        PhotoPrint(photo:photo,size:1100).frame(maxWidth:.infinity).frame(height:202)
                                        Text(Conditions.times[photo.stamp.time]+"   ·   "+photo.stamp.place).font(face(15)).lineLimit(1)
                                    }
                                }
                            }
                        }
                    }
                }.foregroundStyle(ink).padding(31).frame(maxWidth:.infinity,alignment:.leading)
                    .frame(height:480).background(cream,in:RoundedRectangle(cornerRadius:18))
            } else { Spacer(); ProgressView(); Spacer() }
        }.frame(height:514)
    }
    private var footer: some View {
        HStack(spacing:10) {
            if !book.message.isEmpty {
                Text(book.message).foregroundStyle(gold).lineLimit(2).minimumScaleFactor(0.8)
            } else { Text(page == .cases ? "↑ ↓   Choose a case":page == .assignments ? "↑ ↓   Choose a request":"↑ ↓   Browse photos").foregroundStyle(mint) }
            Spacer(minLength:10)
            if page == .assignments {
                if let job = book.job {
                    let title = !job.matches.isEmpty ? "Open photo":job.stop != nil ? "Pin on park map":job.id=="again" && !book.photos.isEmpty ? "Choose a photo":"Keep exploring"
                    action(.accept,state.ok+"   "+title,primary:true)
                }
            } else if page == .cases {
                if book.currentCase != nil, !book.solved {
                    if !book.carried, s.caseFile.clues[book.caseIndex]<2 {
                        action(.west,west+"   Reveal clue")
                    }
                    action(.north,north+(book.carried ? "   Go to ranger":"   Go to search stop"))
                    action(.accept,state.ok+(book.tracking ? "   Stop tracking":book.carried ? "   Track ranger":"   Track find"),primary:true)
                }
            } else if book.selected != nil {
                action(.north,north+(mark.favorite ? "   Unfavorite":"   Favorite"))
                action(.west,west+(book.flipped ? "   Show photo":"   Flip card"))
                action(.accept,state.ok+"   Return to camera",primary:true)
            }
        }.frame(height:55)
    }
}
