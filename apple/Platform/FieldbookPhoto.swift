import Foundation
import ImageIO
import simd

/// The clean PNG stays usable independently of the game. Its neighboring
/// .json stores the lens and the camera's position in regional metres, never
/// the parked kart's position or the renderer’s rebased coordinates.
struct Postmark: Codable, Sendable {
    let version: Int
    let park, place: String
    let date: Date
    let eye: SIMD3<Double>, direction: SIMD3<Float>
    let fov: Float, showKart: Bool
    let time, weather: Int
    var favorite: Bool
    var point: SIMD2<Double> { [eye.x,eye.z] }
    var elevation: Int {
        let datum=DesertDistrict.find(park)?.utm.z ?? (park=="OLYM" ? 189:park=="YOSE" ? 1208:1270)
        return Int((eye.y+datum).rounded())
    }
    var bearing: Int { (Int((atan2(direction.x,-direction.z)*180 / .pi).rounded())+360)%360 }
    var valid: Bool {
        version==1 && (["JOTR","YOSE","OLYM"].contains(park) || DesertDistrict.find(park) != nil) && (1...100).contains(place.count) &&
        (0...2).contains(time) && (0...3).contains(weather) && (0.02...2.8).contains(fov) &&
        (0.995...1.005).contains(simd_length(direction)) &&
        (0...4_102_444_800).contains(date.timeIntervalSince1970) &&
        eye.x.isFinite && eye.y.isFinite && eye.z.isFinite &&
        abs(eye.x)<120000 && abs(eye.z)<120000 && abs(eye.y)<10000
    }
    func save(beside png:URL) throws {
        guard valid else { throw ParkContentError.invalid("Invalid postcard location") }
        try JSONEncoder().encode(self).write(to:png.appendingPathExtension("json"),options:.atomic)
    }
}

struct FieldPhoto: Identifiable, Sendable {
    var id: URL { url }
    let url: URL
    var stamp: Postmark
    static func album(in folder: URL, park: String) throws -> [FieldPhoto] {
        let files = FileManager.default
        guard files.fileExists(atPath:folder.path) else { return [] }
        let paths = try files.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.fileSizeKey,.isRegularFileKey],
                                                  options:[.skipsHiddenFiles,.skipsSubdirectoryDescendants])
        var result = [FieldPhoto]()
        for path in paths where path.lastPathComponent.hasSuffix(".png.json") {
            try Task.checkCancellation()
            let url = path.deletingPathExtension()
            guard let attrs = try? path.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]),
                  attrs.isRegularFile == true, attrs.isSymbolicLink != true, (attrs.fileSize ?? Int.max)<=16_384,
                  let bytes = try? Data(contentsOf:path), let mark = try? JSONDecoder().decode(Postmark.self,from:bytes),
                  mark.valid, mark.park == park,
                  let photo = try? url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey]),
                  photo.isRegularFile == true, photo.isSymbolicLink != true else { continue }
            result.append(.init(url:url,stamp:mark))
        }
        return result.sorted { a,b in
            a.stamp.date == b.stamp.date ? a.url.path < b.url.path : a.stamp.date > b.stamp.date
        }
    }
    func thumbnail(size: Int) -> CGImage? {
        let opts = [kCGImageSourceShouldCache:false] as CFDictionary
        guard let src = CGImageSourceCreateWithURL(url as CFURL,opts) else { return nil }
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                      kCGImageSourceCreateThumbnailWithTransform:true,
                                      kCGImageSourceShouldCacheImmediately:true,
                                      kCGImageSourceThumbnailMaxPixelSize:size]
        return CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary)
    }
}

/// Field assignments use measurable camera data. A match never claims a
/// plant, animal or rock was visible on the other side of an obstruction.
struct PhotoAssignment: Identifiable, Sendable {
    let id, title, brief, symbol: String
    let stop: Int?
    let matches: [Int]

    static func evaluate(_ photos:[FieldPhoto],atlas:ParkAtlas?) -> [Self] {
        var results = [Self]()
        func add(_ id:String,_ title:String,_ brief:String,_ symbol:String,_ stop:Int? = nil,
                 eligible:(Postmark)->Bool) {
            let anchor = stop.flatMap { index in atlas?.stops.first { $0.i == index }?.point }
            if stop != nil && anchor == nil { return }
            let qualifying = photos.indices.filter { i in
                let mark = photos[i].stamp
                return eligible(mark) && (anchor.map { simd_distance(mark.point,$0)<=350 } ?? true)
            }
            let favorite = qualifying.first { photos[$0].stamp.favorite }
            results.append(.init(id:id,title:title,brief:brief,symbol:symbol,stop:stop,
                                 matches:(favorite ?? qualifying.first).map { [$0] } ?? []))
        }
        add("opening","Your first postcard","Save a photograph anywhere in this park. Try a low angle from beside the trail.","camera.fill") { _ in true }
        add("weather","Local color","Switch to the local weather and take a photograph. Look for what changes in the distance.","cloud.sun.fill") { $0.weather == 1 }
        if atlas?.code == "VOGS" {
            add("rim","Last light at Muley Point","Set golden hour within 350 m of the Muley Point start. Keep the horizon in the middle third of a wide frame.","sunset.fill",2) {
                $0.time == 1 && $0.fov>=0.8 && abs($0.direction.y) <= sin($0.fov/6)
            }
            add("switchbacks","The Dugway from above","Fly within 350 m of Dugway Summit. Tilt down at least 45° to frame the switchbacks.","bird.fill",7) {
                $0.direction.y <= -0.7071
            }
            add("butte","Night at Castle Butte","Visit Castle Butte after dark. Stay within 350 m of the start and tilt up toward the stars.","moon.stars.fill",3) {
                $0.time == 2 && $0.direction.y>0.13
            }
        } else if let atlas,DesertDistrict.find(atlas.code)?.isRidge == true {
            switch atlas.code {
            case "SHEN":
                add("portal","Out of the mountain","Within 350 m of Tunnel Overlook, face northwest toward the tunnel. Keep the camera nearly level.","mountain.2.fill",1) {
                    (315...360).contains($0.bearing) && abs($0.direction.y)<0.2
                }
                add("hollow","Mist in the hollow","At Buck Hollow, switch to local weather and look east within 350 m of the ledge.","cloud.fog.fill",2) {
                    $0.weather == 1 && (45...135).contains($0.bearing)
                }
                add("thorn","Last ridge of the day","At golden hour, take a wide, level landscape within 350 m of Thorofare.","sunset.fill",7) {
                    $0.time == 1 && $0.fov>=0.8 && abs($0.direction.y) <= sin($0.fov/6)
                }
            case "ABBT":
                add("top","Across the water","Within 350 m of Sharp Top view, look south across Abbott Lake. Leave room above the water for the peak.","mountain.2.fill",1) {
                    (155...210).contains($0.bearing) && $0.direction.y >= 0 && $0.direction.y < 0.4
                }
                add("reverse","Back to the lodge","From Sharp Top summit, face north and tilt down 8° to 25° to find the lake.","binoculars.fill",7) {
                    ($0.bearing >= 345 || $0.bearing <= 15) && (-0.423 ... -0.139).contains($0.direction.y)
                }
                add("reflection","Lake at sundown","Keep the horizon in the middle third of the frame at golden hour within 350 m of West meadow.","sunset.fill",0) {
                    $0.time == 1 && abs($0.direction.y) <= sin($0.fov/6)
                }
                add("shore","Cut from the forest","Fly over the water within 350 m of Across the dam and point the lens down at least 60°.","bird.fill",3) {
                    $0.direction.y <= -0.866
                }
            case "LINN":
                add("piers","Under the curve","Tilt up at least 20° within 350 m of Below the deck. Try a low angle looking up at the concrete.","arrow.up.right",5) {
                    $0.direction.y >= sin(Float.pi/9)
                }
                add("road","Over the viaduct","Fly within 350 m of South approach. Look down at least 45° to trace the arc from above.","bird.fill",4) {
                    $0.direction.y <= -0.7071
                }
                add("beacon","Beacon after dark","Within 350 m of Beacon Heights, photograph the night sky with the lens tilted up.","moon.stars.fill",6) {
                    $0.time == 2 && $0.direction.y>0.13
                }
            case "SMKY":
                add("wheel","Turning water","In daylight, zoom in near Cable Mill. Stay within 350 m of the start and use a lens narrower than 35°.","camera.macro",13) {
                    $0.time == 0 && $0.fov < 35 * .pi / 180
                }
                add("grotto","Water in the woods","Find a wide angle within 350 m of Grotto Falls. Switch to local weather to catch leaves in the spray.","drop.fill",9) {
                    $0.weather == 1 && $0.fov >= 0.8
                }
                add("meadow","Evening in the cove","Within 350 m of Cades Cove, look west across the valley at golden hour.","sunset.fill",10) {
                    $0.time == 1 && (225...315).contains($0.bearing)
                }
            default: break
            }
        } else if let atlas,DesertDistrict.find(atlas.code)?.hasStage==true {
            let locations:[Int]
            switch atlas.code {
            case "AMBO": locations=[0,7,9]
            case "KELS": locations=[6,4,3]
            default: locations=[0,5,9]
            }
            let names = locations.compactMap { i in atlas.stops.first { $0.i == i }?.name }
            if names.count == locations.count {
            add("gold","Last light at "+names[0],"Set golden hour within 350 m of \(names[0]). Keep the horizon in the middle third of a wide frame.","sunset.fill",locations[0]) {
                $0.time == 1 && $0.fov>=0.8 && abs($0.direction.y) <= sin($0.fov/6)
            }
            add("aerial","Above "+names[1],"Fly within 350 m of \(names[1]) and tilt down at least 45° for a bird’s-eye view.","bird.fill",locations[1]) {
                $0.direction.y <= -0.7071
            }
            add("stars","Night at "+names[2],"Within 350 m of \(names[2]), switch to night. Tilt up to frame the sky.","moon.stars.fill",locations[2]) {
                $0.time == 2 && $0.direction.y>0.13
            }
            }
        } else if atlas?.code == "JOTR" {
            add("garden","Cholla in gold","Work within 350 m of Cholla Cactus Garden at golden hour. Keep the horizon in the middle third of a wide frame.","sunset.fill",4) {
                $0.time == 1 && $0.fov>=0.8 && abs($0.direction.y) <= sin($0.fov/6)
            }
            add("aerial","Above Skull Rock","Fly within 350 m of Skull Rock. Aim the lens down at least 45° for a study of the granite from above.","bird.fill",1) {
                $0.direction.y <= -0.7071
            }
            add("night","Night at Jumbo Rocks","Make a night postcard within 350 m of the Jumbo Rocks arrival. Tilt up so the sky fills most of the frame.","moon.stars.fill",20) {
                $0.time == 2 && $0.direction.y>0.13
            }
        }
        let pair = compare(photos)
        results.append(.init(id:"again",title:"Same frame, different light",
            brief:"Return to a photo’s camera. Change the time of day and take it again without moving. Match the lens, angle and position.",
            symbol:"rectangle.on.rectangle.angled",stop:nil,matches:pair))
        return results
    }

    private static func compare(_ photos:[FieldPhoto]) -> [Int] {
        // Restrict comparisons to neighboring spatial cells at another time
        // of day, even for albums with many photos from a single visit.
        struct Cell: Hashable { let at:SIMD3<Int>, time:Int }
        var seen = [Cell:[Int]]()
        for (i,photo) in photos.enumerated() {
            let a = photo.stamp, p = SIMD3<Int>(floor(a.eye/2))
            for time in 0...2 where time != a.time {
                for x in -1...1 { for y in -1...1 { for z in -1...1 {
                    let key = Cell(at:p &+ SIMD3(x,y,z),time:time)
                    guard let candidates = seen[key] else { continue }
                    for j in candidates {
                        let b = photos[j].stamp
                        if simd_distance(a.eye,b.eye)<=2 && simd_dot(a.direction,b.direction)>0.999 &&
                            abs(a.fov-b.fov)<0.02 { return [j,i] }
                    }
                }}}
            }
            seen[Cell(at:p,time:a.time),default:[]].append(i)
        }
        return []
    }
}
