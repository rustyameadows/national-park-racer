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
    // Optional for older photos. A dawn shot recalls the exact light, even before sunrise.
    var dawn: Float? = nil
    var point: SIMD2<Double> { [eye.x,eye.z] }
    var elevation: Int {
        let datum=DesertDistrict.find(park)?.utm.z ?? (park=="OLYM" ? 189:park=="YOSE" ? 1208:1270)
        return Int((eye.y+datum).rounded())
    }
    var bearing: Int { (Int((atan2(direction.x,-direction.z)*180 / .pi).rounded())+360)%360 }
    var valid: Bool {
        (dawn.map { time==1 && ["HOGB","LCYN","BURR","GOOS","VALL","MOKI","NABR"].contains(park) && (0...1).contains($0) } ?? true) &&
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
        func add(_ id:String,_ title:String,_ brief:String,_ symbol:String,_ stop:Int? = nil,radius:Double=350,
                 eligible:(Postmark)->Bool) {
            let anchor = stop.flatMap { index in atlas?.stops.first { $0.i == index }?.subject }
            if stop != nil && anchor == nil { return }
            let qualifying = photos.indices.filter { i in
                let mark = photos[i].stamp
                return eligible(mark) && (anchor.map { simd_distance(mark.point,$0)<=radius } ?? true)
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
            case "AKAK":
                add("akak-window","Through the trees","From within 60 m of ʻAkaka Falls, face southwest and include the lip in a wide view.","drop.fill",0,radius:60) {
                    (220...256).contains($0.bearing) && $0.fov>0.76 && abs($0.direction.y)<0.21
                }
                add("akak-veil","A second cascade","Face northwest near Kahūnā Falls. Stay within 45 m and zoom below 38° through the gap.","binoculars.fill",1,radius:45) {
                    (309...351).contains($0.bearing) && $0.fov<38 * .pi/180
                }
                add("akak-pool","Into the pool","Fly within 55 m of The plunge pool. Face southwest and look down at least 22°.","arrow.down.right",3,radius:55) {
                    (214...264).contains($0.bearing) && $0.direction.y <= -0.375
                }
                add("akak-ginger","Wet leaves","Switch to local rain near Ginger bend. Come within 65 m and aim down at the leaves.","leaf.fill",4,radius:65) {
                    $0.weather==1 && $0.direction.y < -0.16
                }
            case "HILO":
                add("hilo-bridge","Vermilion","Look northeast near Waihonu Pond. Keep a level lens within 48 m of the start.","camera.fill",0,radius:48) {
                    (27...68).contains($0.bearing) && abs($0.direction.y)<0.16
                }
                add("hilo-waterline","Seawall sunset","At golden hour, face northwest over the bay. Keep the horizon level within 70 m of The seawall.","sunset.fill",1,radius:70) {
                    $0.time==1 && (290...349).contains($0.bearing) && abs($0.direction.y)<0.16
                }
                add("hilo-reverse","Island side","Stay within 50 m of Mokuʻola. Look back southeast towards the mainland in a wide frame.","water.waves",5,radius:50) {
                    (124...174).contains($0.bearing) && $0.fov >= 0.8
                }
                add("hilo-roots","Look up","Within 80 m of Banyan Drive, tilt the lens up at least 20° under the branches.","tree.fill",6,radius:80) {
                    $0.direction.y >= sin(Float.pi/9)
                }
            case "HAVO":
                add("havo-bowl","Old lava lake","From within 90 m of Kīlauea Iki Overlook, face west-southwest with a wide lens.","mountain.2.fill",0,radius:90) {
                    (227...269).contains($0.bearing) && $0.fov>=0.82
                }
                add("havo-nested","Concentric rims","Fly within 125 m of Kīlauea Overlook. Point southeast and angle down 5° to 25°.","scope",2,radius:125) {
                    (119...169).contains($0.bearing) && (-0.423 ... -0.087).contains($0.direction.y)
                }
                add("havo-steam","Steam in the mist","Use local weather within 85 m of Steam Vents. Keep the lens close to level.","cloud.fog.fill",3,radius:85) {
                    $0.weather==1 && abs($0.direction.y)<0.2
                }
                add("havo-above","Stars over the floor","Set night on the Crater floor. Within 140 m of the start, tilt up at least 15° to frame the sky.","moon.stars.fill",5,radius:140) {
                    $0.time==2 && $0.direction.y>=0.2588
                }
            case "COCR":
                add("cocr-ledge","Beyond the deck","From within 75 m of Kealakomo, face south-southeast and tilt down 5° to 25°.","binoculars.fill",0,radius:75) {
                    (136...183).contains($0.bearing) && (-0.423 ... -0.087).contains($0.direction.y)
                }
                add("cocr-pit","Down the throat","Fly within 100 m of Puhimau Crater. Look down at least 45° to trace the crater wall.","bird.fill",1,radius:100) {
                    $0.direction.y <= -0.7071
                }
                add("cocr-inland","Looking back","Within 110 m of Looking inland, turn northwest to the pali and tilt up a little.","mountain.2.fill",7,radius:110) {
                    (296...347).contains($0.bearing) && $0.direction.y>=0.065
                }
                add("cocr-surf","Ocean of gold","Visit End of the road at golden hour. Face southeast in a wide frame within 80 m of the bluff.","sunset.fill",9,radius:80) {
                    $0.time==1 && (113...172).contains($0.bearing) && $0.fov>0.8
                }
            case "BOQU":
                add("boqu-gap","Limestone gate","At River overlook, face northeast within 60 m of the stop. Zoom below 42° to frame the notch.","binoculars.fill",1,radius:60) {
                    (39...64).contains($0.bearing) && $0.fov<42 * .pi/180
                }
                add("boqu-bank","Across the river","Come within 55 m of Canyon floor. Face southeast and keep the river near the middle of the frame.","water.waves",4,radius:55) {
                    (125...172).contains($0.bearing) && abs($0.direction.y)<0.16
                }
                add("boqu-bore","Through the ridge","From East tunnel, face east with a wide lens. Stay within 48 m of the start.","mountain.2.fill",7,radius:48) {
                    (70...108).contains($0.bearing) && $0.fov>0.74
                }
                add("boqu-dusk","Last light on the village","Use golden hour within 65 m of Village overlook. Look south and angle down to the floodplain.","sunset.fill",2,radius:65) {
                    $0.time==1 && (132...200).contains($0.bearing) && $0.direction.y < -0.057
                }
            case "CHIS":
                add("chis-window","The Window","From Window View, point west-northwest through the gap. Stay within 46 m and zoom below 44°.","binoculars.fill",8,radius:46) {
                    (278...304).contains($0.bearing) && $0.fov<44 * .pi/180
                }
                add("chis-massif","Casa Grande","Face south and tilt up toward the cliffs within 60 m of Panther Pass.","mountain.2.fill",3,radius:60) {
                    (172...213).contains($0.bearing) && $0.direction.y>0.08
                }
                add("chis-bends","Hairpin from above","Fly within 95 m of Basin switchbacks. Look down at least 30° at the road.","bird.fill",5,radius:95) {
                    $0.direction.y <= -0.5
                }
                add("chis-oak","Rain in the oaks","Switch to the local shower at Oak woodland. Stay within 64 m and tilt up into the leaves.","cloud.rain.fill",1,radius:64) {
                    $0.weather==1 && $0.direction.y>0.1
                }
            case "ROSS":
                add("ross-canyon","The distant cut","At Sotol Vista, face west-southwest within 48 m of the stop. Zoom below 23° and keep a level horizon.","binoculars.fill",1,radius:48) {
                    (247...264).contains($0.bearing) && $0.fov<23 * .pi/180 && abs($0.direction.y)<0.089
                }
                add("ross-ears","Two peaks","From within 50 m of Mule Ears, point southeast and zoom below 34° to catch both tips.","mountain.2.fill",5,radius:50) {
                    (115...140).contains($0.bearing) && $0.fov<34 * .pi/180
                }
                add("ross-tuff","Pale stone","Within 60 m of Tuff Canyon, look down at least 20° into the wash.","arrow.down.right",6,radius:60) {
                    $0.direction.y < -0.342
                }
                add("ross-stars","Stars over the mesa","At night within 90 m of Burro Mesa, tilt up above the rim.","moon.stars.fill",4,radius:90) {
                    $0.time==2 && $0.direction.y>0.31
                }
            case "ELEN":
                add("elen-rim","Framed by limestone","From Canyon overlook, face west-southwest and tilt up slightly. Stay within 50 m.","mountain.2.fill",4,radius:50) {
                    (232...259).contains($0.bearing) && $0.direction.y>0.04
                }
                add("elen-water","Where the waters meet","Near Terlingua Creek, turn west-southwest with a wide lens. Stay within 45 m of the bank stop.","water.waves",6,radius:45) {
                    (229...272).contains($0.bearing) && $0.fov>0.73
                }
                add("elen-mist","In the cottonwoods","Use local mist within 72 m of River landing. Face northwest along the road.","cloud.fog.fill",3,radius:72) {
                    $0.weather==1 && (284...332).contains($0.bearing)
                }
                add("elen-bridge","The dry crossing","Fly within 82 m of Dry crossing. Tilt down at least 32° to show the bridge deck and the wash.","bird.fill",1,radius:82) {
                    $0.direction.y <= -0.53
                }
            case "WACA":
                add("waca-ceiling","Pine ceiling","Within 55 m of North forest, turn on the pine shower and tilt at least 20° up into the branches.","cloud.rain.fill",1,radius:55) {
                    $0.weather==1 && $0.direction.y>=sin(Float.pi/9)
                }
                add("waca-island","Island ridge","From the patio, stay within 45 m and aim south. Tilt down between 5° and 24°.","mountain.2.fill",8,radius:45) {
                    (164...202).contains($0.bearing) && (-0.407 ... -0.087).contains($0.direction.y)
                }
                add("waca-bands","Layers of limestone","Within 48 m of Second overlook, face south-southeast. Zoom below 33° to isolate the far wall.","binoculars.fill",9,radius:48) {
                    (147...181).contains($0.bearing) && $0.fov<33 * .pi/180
                }
                add("waca-path","Above the loop","Fly above the Upper path stop at golden hour. Stay within 65 m and aim down at least 35°.","bird.fill",10,radius:65) {
                    $0.time==1 && $0.direction.y < -0.5735
                }
            case "BONI":
                add("boni-cone","Burnt orange","At golden hour, face southwest at Cinder Hills. Zoom below 40° within 60 m of the overlook.","sunset.fill",7,radius:60) {
                    $0.time==1 && (218...256).contains($0.bearing) && $0.fov<40 * .pi/180
                }
                add("boni-lava","Broken black","Look down at least 28° along Bonito path. Stay within 48 m of the walking start.","square.stack.3d.up.fill",4,radius:48) {
                    $0.direction.y < -0.4694
                }
                add("boni-oleary","Above the flow","Within 50 m of the Flow edge walking start, face north toward O’Leary Peak. Tilt up slightly.","mountain.2.fill",5,radius:50) {
                    ($0.bearing>=334 || $0.bearing<11) && $0.direction.y>0.018
                }
                add("boni-back","Cinders in the air","At Lenox view, turn on cinder gusts. Aim west-southwest within 82 m of the stop.","wind",9,radius:82) {
                    $0.weather==1 && (234...276).contains($0.bearing)
                }
            case "WUPA":
                add("wupa-plain","Edge of the sky","From within 64 m of Painted horizon, look northeast. Keep the horizon level in a wide frame of at least 48°.","sun.horizon.fill",2,radius:64) {
                    (21...69).contains($0.bearing) && abs($0.direction.y)<0.127 && $0.fov>=48 * .pi/180
                }
                add("wupa-peaks","Distant peaks","Within 60 m of The high return, aim southwest. Zoom below 25° to bring the San Francisco Peaks into view.","binoculars.fill",7,radius:60) {
                    (219...240).contains($0.bearing) && $0.fov<25 * .pi/180 && abs($0.direction.y)<0.147
                }
                add("wupa-doney","Dust over Doney","Within 75 m of Doney view, face west toward the rise with dust gusts on.","wind",5,radius:75) {
                    $0.weather==1 && (259...304).contains($0.bearing)
                }
                add("wupa-stars","Strawberry sky","Visit Northern grasslands after dark. Stay within 59 m and point south at least 12° above the horizon.","moon.stars.fill",9,radius:59) {
                    $0.time==2 && (160...206).contains($0.bearing) && $0.direction.y>0.2079
                }
            case "SEQU":
                add("sequ-sherman","The first fork","From the General Sherman rail, face north-northeast and tilt up at least 28°. Stay within 18 m of the walk.","tree.fill",1,radius:18) {
                    (6...39).contains($0.bearing) && $0.direction.y>0.46947
                }
                add("sequ-meadow","A ring of trees","Take a wide picture northwest across Round Meadow at golden hour. Stay within 42 m of the walk.","sunset.fill",3,radius:42) {
                    $0.time==1 && (277...325).contains($0.bearing) && $0.fov>0.84
                }
                add("sequ-summit","Last step","At the top of Moro Rock face south within 30 m of the walk. Look slightly down the crest.","mountain.2.fill",7,radius:30) {
                    (147...195).contains($0.bearing) && $0.direction.y<0 && $0.direction.y > -0.38
                }
                add("sequ-portal","Cut through","Approach Tunnel Log from the west. Keep a level lens facing east-northeast within 80 m of the start.","camera.fill",9,radius:80) {
                    (47...87).contains($0.bearing) && abs($0.direction.y)<0.10
                }
            case "KICA":
                add("kica-dome","The north wall","Face north-northwest from the North Dome walk and tilt up at least 15°. Stay within 42 m.","mountain.2.fill",2,radius:42) {
                    (316...358).contains($0.bearing) && $0.direction.y>0.2588
                }
                add("kica-sentinel","Last light on granite","At golden hour look east from the Grand Sentinel walk. Use a field of view below 50° within 60 m.","sunset.fill",5,radius:60) {
                    $0.time==1 && (80...119).contains($0.bearing) && $0.fov<50 * .pi/180
                }
                add("kica-roaring","In the chute","Look south toward Roaring River Falls from within 24 m of the walk. Tilt up between 3° and 25°.","water.waves",6,radius:24) {
                    (163...211).contains($0.bearing) && (0.0523...0.4226).contains($0.direction.y)
                }
                add("kica-span","Above the fork","At Cedar Grove look east along the bridge. Keep the camera level within 65 m of the walk.","road.lanes",8,radius:65) {
                    (62...113).contains($0.bearing) && abs($0.direction.y)<0.093
                }
            case "TIOG":
                add("tiog-pothole","Glacial polish","Look east from Pothole Dome. Include the road and skyline in a wide, level view within 55 m.","camera.fill",0,radius:55) {
                    (80...119).contains($0.bearing) && abs($0.direction.y)<0.145 && $0.fov>=0.83
                }
                add("tiog-lembert","Across the grass","Face east-northeast at Tuolumne Meadows during golden hour. Hold a level lens within 45 m of the walk.","sunset.fill",1,radius:45) {
                    $0.time==1 && (51...93).contains($0.bearing) && abs($0.direction.y)<0.145
                }
                add("tiog-dana","Over the saddle","At Gaylor Lakes face east-southeast toward Mount Dana. Tilt up 4° or more within 55 m of the walk.","mountain.2.fill",10,radius:55) {
                    (88...128).contains($0.bearing) && $0.direction.y>0.06975
                }
                add("tiog-shore","Looking back","Face northeast across Tioga Lake and tip the camera slightly down within 46 m of the walk.","water.waves",12,radius:46) {
                    (17...65).contains($0.bearing) && $0.direction.y<0 && $0.direction.y > -0.224
                }
            case "DIAB":
                add("diab-colonial","Peak above the lake","On the Diablo Lake Overlook shelf, face south-southwest. Tilt up at least 4° and zoom below 45° within 75 m of the walk.","mountain.2.fill",10,radius:75) {
                    (191...222).contains($0.bearing) && $0.direction.y>0.06975 && $0.fov<45 * .pi/180
                }
                add("diab-arm","At water level","At Thunder Arm, look northeast along the bridge. Keep the lens level within 55 m of the start.","water.waves",6,radius:55) {
                    (30...71).contains($0.bearing) && abs($0.direction.y)<0.085
                }
                add("diab-gates","Over the crest","At Dam road, point north toward the dam in golden hour. Stay within 65 m and keep the horizon in view.","sunset.fill",1,radius:65) {
                    $0.time==1 && ($0.bearing>349 || $0.bearing<40) && abs($0.direction.y)<0.17
                }
                add("diab-knob","From the trees","At the end of the Thunder Knob walk, look north and down at least 6° over the lake. Stay within 45 m.","tree.fill",3,radius:45) {
                    ($0.bearing>326 || $0.bearing<24) && $0.direction.y < -0.1045
                }
            case "DECP":
                add("decp-steel","Two spans","At the end of the Lighthouse Point walk, look east and zoom below 35° to frame the bridges. Stay within 60 m.","binoculars.fill",4,radius:60) {
                    (84...115).contains($0.bearing) && $0.fov<35 * .pi/180
                }
                add("decp-beach","From below","Take the North Beach path. Look northeast and tilt up at least 8° toward the steelwork within 50 m of the walk.","arrow.up.right",9,radius:50) {
                    (12...55).contains($0.bearing) && $0.direction.y>0.1391
                }
                add("decp-canoe","First arch","In golden hour face southeast across Canoe Pass. Stand within 50 m of the start and keep the camera level.","sunset.fill",5,radius:50) {
                    $0.time==1 && (123...166).contains($0.bearing) && abs($0.direction.y)<0.087
                }
                add("decp-goose","High above the tide","Face northwest from the Goose Rock walk. Frame the strait within 65 m and tilt down at least 7°.","mountain.2.fill",8,radius:65) {
                    (303...348).contains($0.bearing) && $0.direction.y < -0.12186
                }
            case "EBEY":
                add("ebey-prairie","Edge of the prairie","At the Bluff Trail viewpoint, look southeast along the bluff and tilt down at least 5°. Stay within 75 m.","camera.fill",6,radius:75) {
                    (103...149).contains($0.bearing) && $0.direction.y < -0.0871
                }
                add("ebey-hairpin","Back to the bend","At the end of The beach turn walk in golden hour, look southeast toward the hairpin within 65 m.","sunset.fill",5,radius:65) {
                    $0.time==1 && (111...151).contains($0.bearing)
                }
                add("ebey-light","Lantern room","From the Admiralty Head walk face north-northeast, tilt up at least 5° and zoom below 45°. Stay within 45 m.","light.beacon.max.fill",11,radius:45) {
                    (5...43).contains($0.bearing) && $0.direction.y>0.0871 && $0.fov<45 * .pi/180
                }
                add("ebey-keystone","Ferry passage","Look northeast across the water at the end of the Keystone Harbor walk. Keep a level horizon within 60 m.","ferry.fill",12,radius:60) {
                    (28...82).contains($0.bearing) && abs($0.direction.y)<0.084
                }
            case "GOOS":
                add("goos-meanders","One river twice","From the San Juan overlook walk, turn southwest and tilt down at least 12° to include both bends. Stay within 55 m.","water.waves",0,radius:55) {
                    (193...232).contains($0.bearing) && $0.direction.y < -0.2079
                }
                add("goos-crosscut","Across the beds","Within 60 m of the Far point walk, look northwest in golden hour. Tilt down over the opposite wall.","sunset.fill",2,radius:60) {
                    $0.time==1 && (298...338).contains($0.bearing) && $0.direction.y < -0.08
                }
                add("goos-alhambra","Beyond the rim","At Alhambra Rock face south and zoom below 26°. Keep the horizon level within 75 m of the walk.","binoculars.fill",7,radius:75) {
                    (149...185).contains($0.bearing) && abs($0.direction.y)<0.09 && $0.fov<26 * .pi/180
                }
                add("goos-lamps","A light left on","After dark, stand within 45 m of the Rim camp walk and point north toward the tents.","lantern.fill",9,radius:45) {
                    $0.time==2 && ($0.bearing>334 || $0.bearing<36) && abs($0.direction.y)<0.22
                }
            case "VALL":
                add("vall-castle","Above the walls","At Castle Butte, face southwest and tilt up at least 12° within 60 m of the walk.","mountain.2.fill",0,radius:60) {
                    (217...259).contains($0.bearing) && $0.direction.y>0.2079
                }
                add("vall-seven","All aboard","Look southwest from the Seven Sailors walk. Use a lens below 30° within 75 m to gather the whole line.","sailboat.fill",2,radius:75) {
                    (194...235).contains($0.bearing) && $0.fov<30 * .pi/180
                }
                add("vall-rooster","First call","In golden hour point north toward Rooster Butte. Look a little above the horizon within 70 m of the walk.","sunrise.fill",3,radius:70) {
                    $0.time==1 && ($0.bearing>335 || $0.bearing<16) && $0.direction.y>0.026
                }
                add("vall-shelf","The road ahead","At The next climb, face west-northwest toward Moki Dugway. Zoom below 23° within 65 m of the walk and look up slightly.","road.lanes",11,radius:65) {
                    (274...301).contains($0.bearing) && $0.fov<23 * .pi/180 && (0.03...0.21).contains($0.direction.y)
                }
            case "MOKI":
                add("moki-valley","The road behind","Return the view from The shelf. Look east-southeast, zoom below 32° and tilt down a little within 70 m of the walk.","road.lanes",0,radius:70) {
                    (93...121).contains($0.bearing) && $0.fov<32 * .pi/180 && (-0.246 ... -0.025).contains($0.direction.y)
                }
                add("moki-tiers","On top of the turns","Rise over Upper turns and tilt down at least 35°. Stay within 100 m of the walking start.","arrow.uturn.right",7,radius:100) {
                    $0.direction.y < -0.5735
                }
                add("moki-gusts","Dust below","Choose High wind. Look east across the valley with a level horizon, within 70 m of the Red towers walk.","wind",6,radius:70) {
                    $0.weather==1 && (68...107).contains($0.bearing) && abs($0.direction.y)<0.13
                }
                add("moki-beyond","All the way south","At Muley Point, frame the ridges southeast in golden hour. Keep a wide view within 85 m of the walk.","sunset.fill",11,radius:85) {
                    $0.time==1 && (119...165).contains($0.bearing) && $0.fov>0.66
                }
            case "NABR":
                add("nabr-sipapu","First opening","At Upper Sipapu Trail, turn northeast and tip down into White Canyon within 55 m of the walking start.","viewfinder",6,radius:55) {
                    (30...67).contains($0.bearing) && $0.direction.y < -0.057
                }
                add("nabr-kachina","The thick span","Within 60 m of the Kachina Bridge walk, look northwest and zoom below 24°. Tilt down toward the broad crown.","binoculars.fill",8,radius:60) {
                    (303...339).contains($0.bearing) && $0.direction.y < -0.035 && $0.fov<24 * .pi/180
                }
                add("nabr-owachomo","Under the ribbon","Take the walk at Under Owachomo. Within 38 m, tilt at least 34° up to put sky below the bridge.","cloud.sun.fill",11,radius:38) {
                    $0.direction.y>0.5591
                }
                add("nabr-stars","The dark above","At The campground, tilt up at least 32° on a clear night. Stay within 42 m of the walk.","moon.stars.fill",3,radius:42) {
                    $0.time==2 && $0.weather==0 && $0.direction.y>0.5299
                }
            case "AMPH":
                add("amph-rose","Rose at the rim","Take a wide golden-hour view southeast from the Sunset Point walk. Tilt down over the fins within 45 m.","sunrise.fill",0,radius:45) {
                    $0.time==1 && (121...163).contains($0.bearing) && $0.direction.y < -0.10 && $0.fov>0.75
                }
                add("amph-hammer","Balanced","At Thor’s Hammer, look northeast from within 26 m of the walk. Aim up a little and zoom below 43°.","binoculars.fill",1,radius:26) {
                    (24...49).contains($0.bearing) && (0.02...0.42).contains($0.direction.y) && $0.fov < 43 * .pi/180
                }
                add("amph-snow","Snow in the garden","Choose Snow, face northeast and look up from Queen’s Garden. Stay within 40 m of the walking start.","snowflake",5,radius:40) {
                    $0.weather==1 && (25...69).contains($0.bearing) && $0.direction.y>0
                }
                add("amph-window","Open sky","From the Wall of Windows walk, face west. Within 36 m tilt up 14° or more and zoom below 39°.","viewfinder",8,radius:36) {
                    (255...288).contains($0.bearing) && $0.direction.y>0.24 && $0.fov<39 * .pi/180
                }
            case "HOGB":
                add("hogb-crown","On a knife edge","Catch the wind on The Hogback. In High wind, look southeast and tilt down within 60 m of the crest walk.","wind",0,radius:60) {
                    $0.weather==1 && (127...174).contains($0.bearing) && $0.direction.y<0
                }
                add("hogb-span","Through the cottonwoods","Look south-southwest at Escalante Natural Bridge. Stay within 36 m of the walk, tilt up and zoom below 37°.","binoculars.fill",3,radius:36) {
                    (193...221).contains($0.bearing) && $0.direction.y>0.04 && $0.fov<37 * .pi/180
                }
                add("hogb-swing","On the boards","At golden hour, use the Cottonwood crossing walk. Within 25 m look west along the footbridge with the camera nearly level.","sunset.fill",5,radius:25) {
                    $0.time==1 && (243...283).contains($0.bearing) && abs($0.direction.y)<0.17
                }
                add("hogb-mist","Through the spray","Stand within 38 m of the Lower Calf Creek Falls walk. Face northwest and tilt up by at least 10°.","water.waves",6,radius:38) {
                    (302...345).contains($0.bearing) && $0.direction.y>0.1735
                }
            case "LCYN":
                add("lcyn-red","All the way up","With the Sun shower on, aim a wide lens up the northeast wall within 50 m of the Long Canyon walk.","cloud.sun.rain.fill",0,radius:50) {
                    $0.weather==1 && (29...84).contains($0.bearing) && $0.direction.y>0.08 && $0.fov>0.72
                }
                add("lcyn-echo","A sliver of sky","From within 24 m of the Singing Canyon walk, tilt up 28° or more to find the gap above the slot.","waveform",3,radius:24) {
                    $0.direction.y>=0.469
                }
                add("lcyn-first-light","First light at camp","At Slickrock camp choose Wake for sunrise. Photograph the eastern horizon within 50 m of the tent as the sun clears Mount Pennell.","sunrise.fill",8,radius:50) {
                    $0.time==1 && (67...103).contains($0.bearing) && (0.31...0.81).contains($0.dawn ?? -1)
                }
                add("lcyn-five","A distant range","At Five summits, look east-northeast with the camera level. Zoom below 31° within 60 m of the walk.","mountain.2.fill",12,radius:60) {
                    (52...87).contains($0.bearing) && abs($0.direction.y)<0.11 && $0.fov<31 * .pi/180
                }
            case "BURR":
                add("burr-fold","At the lip","Stay within 60 m of the Waterpocket Fold walk. In golden light face northeast and tilt down over the first drop.","sunset.fill",0,radius:60) {
                    $0.time==1 && (30...67).contains($0.bearing) && $0.direction.y < -0.07
                }
                add("burr-strike","Beyond the reef","At Strike Valley Overlook, look east-northeast to the Henry Mountains. Zoom below 40° within 60 m of the walk.","mountain.2.fill",4,radius:60) {
                    (48...88).contains($0.bearing) && $0.fov<40 * .pi/180
                }
                add("burr-turns","The road below","At Two turns down, rise over the switchbacks within 85 m of the walk. Tilt down at least 25° to frame the lower turns.","bird.fill",6,radius:85) {
                    $0.direction.y < -0.4226
                }
                add("burr-dust","Dust in the cut","Choose Sand gusts near East narrows, within 95 m of the walk. Face northeast and look up between the walls.","wind",8,radius:95) {
                    $0.weather==1 && (27...72).contains($0.bearing) && $0.direction.y>0.04
                }
            case "BALD":
                add("bald-crown","At the crowns","Within 38 m of the Lady Bird Johnson Grove walk, tilt up at least 35° for the redwood crowns.","tree.fill",1,radius:38) {
                    $0.direction.y>0.5735
                }
                add("bald-timber","One road above another","From the timber bridge walk, tilt down at least 29° over the rail. Stay within 21 m of the start.","arrow.down.right",2,radius:21) {
                    $0.direction.y < -0.484
                }
                add("bald-mist","Depth in the grove","In Grove mist, look north or northwest within 56 m of Berry Glen’s walking start.","cloud.fog.fill",3,radius:56) {
                    $0.weather==1 && ($0.bearing>=291 || $0.bearing<=13) && abs($0.direction.y)<0.26
                }
                add("bald-creek","Bend in the creek","Near By the water, look southwest from the walk. Tilt down a little and stay within 88 m.","water.waves",7,radius:88) {
                    (191...230).contains($0.bearing) && (-0.38 ... -0.018).contains($0.direction.y)
                }
            case "MEND":
                add("mend-island","Island at dusk","At golden hour face west-southwest within 53 m of the Goat Island walk. Keep the horizon level.","sunset.fill",1,radius:53) {
                    $0.time==1 && (235...275).contains($0.bearing) && abs($0.direction.y)<0.16
                }
                add("mend-window","A hole in the bluff","At The sea arch walking start, face northwest and tilt down 4° to 19°. Zoom below 32° within 25 m.","camera.aperture",3,radius:25) {
                    (298...325).contains($0.bearing) && (-0.326 ... -0.069).contains($0.direction.y) && $0.fov < 32 * .pi/180
                }
                add("mend-roofs","Above Main Street","From the Main Street walk, face east-northeast toward the village. Zoom below 34° within 48 m.","house.fill",5,radius:48) {
                    (51...86).contains($0.bearing) && $0.fov < 34 * .pi/180
                }
                add("mend-bay","Low cloud","Set Sea fog and look east across the inlet from the Mendocino Bay walk. Use a wide lens within 60 m.","cloud.fog.fill",10,radius:60) {
                    $0.weather==1 && (62...109).contains($0.bearing) && $0.fov>0.78
                }
            case "PSUR":
                add("psur-arch","Between the ribs","From the Bixby Creek walking start, look southeast and tilt down 3° to 24° to frame the arch within 40 m.","camera.fill",1,radius:40) {
                    (124...153).contains($0.bearing) && (-0.407 ... -0.052).contains($0.direction.y)
                }
                add("psur-return","The road behind","Look north from the Hurricane Point walk. Stay within 54 m and zoom below 21° toward Bixby Creek.","binoculars.fill",4,radius:54) {
                    ($0.bearing>=346 || $0.bearing<=11) && $0.fov < 21 * .pi/180
                }
                add("psur-spit","Little Sur at sunset","Face north at golden hour. Stay within 64 m of The sand spit walk and tilt down over the river mouth.","sunset.fill",7,radius:64) {
                    $0.time==1 && ($0.bearing>=332 || $0.bearing<=14) && $0.direction.y < -0.033
                }
                add("psur-light","Night watch","At night frame the lamp to the west-northwest from the Lantern room walk. Zoom below 41° within 42 m.","flashlight.on.fill",11,radius:42) {
                    $0.time==2 && (276...314).contains($0.bearing) && $0.fov < 41 * .pi/180
                }
            case "LEOC":
                add("leoc-camp","Under the sycamores","From the Campground walk, switch to Sun shower and look up at least 15°. Stay within 70 m.","cloud.sun.rain.fill",5,radius:70) {
                    $0.weather==1 && $0.direction.y>0.2588
                }
                add("leoc-below","Two levels","From Arroyo Sequit, look southeast and tilt up at the concrete deck. Stay within 32 m on the lower road.","arrow.up.right",8,radius:32) {
                    (126...165).contains($0.bearing) && $0.direction.y>0.034 && $0.eye.y<6.0
                }
                add("leoc-rock","Double window","Within 14 m of the South cove walk, face west-southwest through the rock. Keep the lens close to level.","circle.grid.2x1.fill",10,radius:14) {
                    (227...262).contains($0.bearing) && abs($0.direction.y)<0.17
                }
                add("leoc-beach","Last light on the sand","At golden hour, face southwest from South Beach. Use a wide lens within 70 m of the walk.","sunset.fill",11,radius:70) {
                    $0.time==1 && (220...266).contains($0.bearing) && $0.fov>0.79
                }
            case "GRCA":
                add("grca-duck","Duck or stone?","Zoom below 20° from the Duck on a Rock pullout. Aim northeast, close to level, within 28 m of the stop.","binoculars.fill",1,radius:28) {
                    (33...49).contains($0.bearing) && $0.fov<20 * .pi/180 && abs($0.direction.y)<0.1046
                }
                add("grca-temple","Vishnu Temple","At Grandview Point, face north-northeast in the last sunlight. Stay within 130 m and tilt slightly down.","sunset.fill",5,radius:130) {
                    $0.time==1 && (11...41).contains($0.bearing) && (-0.28 ... -0.026).contains($0.direction.y)
                }
                add("grca-river","Ribbon of water","Fly within 85 m of the Lipan Point walking start. Aim northwest and tilt 6° to 24° down toward the Colorado.","water.waves",9,radius:85) {
                    (297...341).contains($0.bearing) && (-0.407 ... -0.1045).contains($0.direction.y)
                }
                add("grca-tower","Snow on the tower","Set snow near the Desert View walking start. Within 57 m, look northwest and tilt up to frame the tower.","snowflake",10,radius:57) {
                    $0.weather==1 && (304...352).contains($0.bearing) && $0.direction.y>0.052
                }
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
