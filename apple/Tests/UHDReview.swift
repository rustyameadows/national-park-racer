import AVFoundation
import Foundation
import CoreGraphics
import ImageIO

/// Compare the encoded picture with the exact Metal frame in the same color space.
@main struct Review {
    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = message }
    }

    static func rgba(_ image: CGImage) throws -> CGContext {
        let w = image.width, h = image.height
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                                  space:srgb,bitmapInfo:flags) else { throw Failure("Unable to allocate sRGB frame") }
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        return ctx
    }

    static func compare(_ a: CGImage, _ b: CGImage, name: String) throws {
        let w = 3840, h = 2160
        guard a.width == w, a.height == h, b.width == w, b.height == h else {
            throw Failure("Expected 3840 × 2160 • " + name)
        }
        let raw = try rgba(a), decoded = try rgba(b)
        guard let p = raw.data?.assumingMemoryBound(to:UInt8.self),
              let q = decoded.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure("Missing pixels") }
        defer { withExtendedLifetime((raw,decoded)) {} }
        func y(_ buf:UnsafePointer<UInt8>,_ k:Int) -> Double {
            0.0722 * Double(buf[k]) + 0.7152 * Double(buf[k+1]) + 0.2126 * Double(buf[k+2])
        }
        var delta = 0.0, square = 0.0, rawEdges = 0.0, encodedEdges = 0.0
        for k in stride(from:0,to:w*h*4,by:4) {
            let x = y(p,k), z = y(q,k)
            delta += z-x
            square += (x-z)*(x-z)
            if k % (4*w) >= 8 {
                rawEdges += abs(x-y(p,k-8))
                encodedEdges += abs(z-y(q,k-8))
            }
        }
        let count = Double(w*h)
        let bias = delta/count
        let psnr = 10 * log10((255*255*count)/max(1,square))
        let detail = encodedEdges/max(1,rawEdges)
        print(String(format:"%@ • sRGB luma bias %+.2f of 255 • PSNR %.2f dB • contrast ratio %.3f",name,bias,psnr,detail))
        guard abs(bias) < 2, psnr >= 35, (0.70...1.30).contains(detail) else {
            throw Failure("Check the source frame, color tags and compression for " + name)
        }
    }

    // Compare two deterministic runs of the same scene. An average over
    // the entire image can hide a missing object or a broken silhouette.
    // Report the worst 16 x 16 block in addition to full-frame counts.
    static func matchFrames(_ newer:URL, _ earlier:URL) throws {
        func names(_ dir:URL) throws -> [String] {
            try FileManager.default.contentsOfDirectory(atPath:dir.path)
                .filter { $0.hasSuffix(".png") }.sorted()
        }
        let files=try names(newer), previous=try names(earlier)
        guard !files.isEmpty, files==previous else {
            let mismatches=Set(files).symmetricDifference(previous).sorted()
            throw Failure("Expected matching, nonempty PNG sets in "+newer.path+" and "+earlier.path+" "+mismatches.prefix(3).joined(separator:", "))
        }
        func pixels(_ file:URL) throws -> CGContext {
            guard let source=CGImageSourceCreateWithURL(file as CFURL,nil),
                  let image=CGImageSourceCreateImageAtIndex(source,0,nil),
                  image.width==3840, image.height==2160 else {
                throw Failure("Expected a native 3840 × 2160 frame in "+file.path)
            }
            return try rgba(image)
        }
        var alerts=[String]()
        for name in files {
            try autoreleasepool {
                let a=try pixels(earlier.appendingPathComponent(name))
                let b=try pixels(newer.appendingPathComponent(name))
                defer { withExtendedLifetime((a,b)) {} }
                guard let p=a.data?.assumingMemoryBound(to:UInt8.self),
                      let q=b.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure("Missing pixels for "+name) }
                var blocks=[Int](repeating:0,count:240*135)
                var sum=0, three=0, twelve=0, peak=0
                for y in 0..<2160 {
                    for x in 0..<3840 {
                        let k=(y*3840+x)*4
                        let delta=max(abs(Int(p[k])-Int(q[k])),abs(Int(p[k+1])-Int(q[k+1])),abs(Int(p[k+2])-Int(q[k+2])))
                        sum+=delta*delta
                        peak=max(peak,delta)
                        if delta>3 { three+=1 }
                        if delta>12 { twelve+=1; blocks[(y/16)*240+x/16]+=1 }
                    }
                }
                let worst=blocks.max() ?? 0
                let index=blocks.firstIndex(of:worst) ?? 0
                let rms=sqrt(Double(sum)/(3840*2160))
                print(String(format:"%@ • RGB max-channel RMS %.4f • peak %d • >3 %d • >12 %d • block %d at %d,%d",
                             name,rms,peak,three,twelve,worst,(index%240)*16,(index/240)*16))
                if rms>1 || worst>32 { alerts.append(name) }
            }
        }
        guard alerts.isEmpty else { throw Failure("Inspect changed frames • "+alerts.joined(separator:", ")) }
        print("PASS • \(files.count) matched native 4K frames in "+newer.lastPathComponent)
    }

    // Heights differentiated within a 2 × 2 fragment quad can shade both
    // rows (or columns) alike. Even a stationary image can exhibit this.
    // Compare equal numbers of within-pair and across-pair edges in each
    // 240 × 180 tile. Clip isolated high-contrast silhouettes and divide
    // split-screen races at their true viewport boundary.
    static func alternatingEdges(_ p:UnsafePointer<UInt8>,row:Int,start:Int,width:Int) -> Double {
        var tiles=[Double]()
        @inline(__always) func intensity(_ i:Int)->Int {
            (Int(p[i])*19+Int(p[i+1])*183+Int(p[i+2])*54)>>8
        }
        for y in stride(from:0,to:2160,by:180) {
            for x in stride(from:start,to:start+width,by:240) {
                var dx=0,dy=0
                for j in 0..<178 {
                    var i=(y+j)*row+x*4
                    for k in 0..<238 {
                        let v=intensity(i)
                        let h=min(45,abs(v-intensity(i+4))), w=min(45,abs(v-intensity(i+row)))
                        dx += k.isMultiple(of:2) ? -h:h
                        dy += j.isMultiple(of:2) ? -w:w
                        i+=4
                    }
                }
                tiles.append(Double(max(abs(dx),abs(dy)))/(119*178))
            }
        }
        return tiles.sorted()[tiles.count*95/100]
    }

    // A screen-door fade can survive the row/column test. In the fixed
    // Moki shot, group nearby pixels by the old coverage phase. A mask
    // leaves one group much darker on rocks changing detail. Compare
    // locally to avoid mistaking the cliff's own gradient for that mask.
    static func checkMokiRocks(_ image:CGImage) throws {
        let bytes=try rgba(image)
        guard let p=bytes.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure("Moki rocks") }
        defer { withExtendedLifetime(bytes) {} }
        var differences=[Double](), crest=[Int]()
        for y in stride(from:912,to:1040,by:16) {
            for x in stride(from:1408,to:1632,by:16) {
                var a=0,b=0,n=0
                for j in y..<y+16 {
                    for i in x..<x+16 {
                        let k=j*bytes.bytesPerRow+4*i
                        let luma=(19*Int(p[k])+183*Int(p[k+1])+54*Int(p[k+2]))>>8
                        let u=Float(i)*0.06711056+Float(j)*0.00583715
                        let v=(u-floor(u))*52.982
                        if v-floor(v)<0.5 { a+=luma; n+=1 } else { b+=luma }
                        if (1580..<1613).contains(i) && (930..<949).contains(j) { crest.append(luma) }
                    }
                }
                guard n>0 && n<256 else { throw Failure("Missing Moki coverage samples") }
                differences.append(abs(Double(a)/Double(n)-Double(b)/Double(256-n)))
            }
        }
        let mask=differences.sorted()[differences.count*95/100]
        crest.sort()
        let range=crest[crest.count*95/100]-crest[crest.count*5/100]
        print(String(format:"Moki Ascent • coverage pattern p95 %.2f levels • rock contrast %d",mask,range))
        guard mask<4 && range>50 else { throw Failure("Dotted or missing Moki boulders") }
    }

    // Fixed reference frames from --region-smoke --utah --4k --weather.
    // Crop coordinates are native image pixels, measured from the top left.
    // Visit both ends of every scan line. Test each half independently so
    // a blank second viewport cannot pass on the strength of the first one.
    // The same 4K tour cameras see the open cone, the stone retaining
    // face and the lava pile just below the second bend. Whole-frame
    // contrast can pass with every one of those regions broken.
    static func checkLavaFlow(_ p:UnsafePointer<UInt8>,row:Int,name:String) throws {
        func green(_ x:Int,_ y:Int)->Int { Int(p[row*y+4*x+1]) }
        if name=="SUCR-Grid" {
            // Repeated probe texels cast straight stripes along the slope.
            // Compare differences at equal spacing along both image axes.
            var across=0, along=0
            for y in 115..<345 {
                for x in 2690..<3229 {
                    let g=green(x,y)
                    across+=abs(g-green(x+11,y))
                    along+=abs(g-green(x,y+11))
                }
            }
            let n=Double((345-115)*(3229-2690))
            let ratio=Double(across)/Double(max(1,along))
            print(String(format:"Sunset cone • across %.3f, along %.3f levels • ratio %.2f",
                         Double(across)/n,Double(along)/n,ratio))
            guard Double(along)/n>1,ratio>0.36,ratio<1.7 else {
                throw Failure("Striped or flat lighting on the Sunset Crater cone")
            }
            // The bank just right of the arch has two dark patches in
            // the light field even when its basalt has gone missing.
            // Inspect the sharp vertical edges of the rocks in both rows.
            func basaltEdges(_ xs:Range<Int>, _ ys:Range<Int>) -> Int {
                var count=0
                for y in ys {
                    for x in xs where abs(green(x,y)-green(x+3,y))>12 { count+=1 }
                }
                return count
            }
            let high=basaltEdges(2280..<2457,522..<567)
            let low=basaltEdges(2264..<2454,589..<640)
            print("Sunset ridge • basalt edges", high,low)
            guard high>50,low>70 else { throw Failure("Missing volcanic rocks behind the starting arch") }
            var white=0
            for y in 685..<760 {
                for x in 2548..<2990 where green(x,y)>164 { white+=1 }
            }
            print("Sunset bank • "+String(white)+" bright samples")
            guard white<1200 else { throw Failure("Missing stone on the Lava Flow bank") }
        }
        if name=="SUCR-02-Middle" {
            var black=0
            for y in 1015..<1230 {
                for x in 2790..<3145 where green(x,y)<5 { black+=1 }
            }
            let clipped=Double(black)/Double((3145-2790)*(1230-1015))
            print(String(format:"Lava Flow • %.2f%% near black in sunlit basalt",100*clipped))
            guard clipped<0.14 else { throw Failure("Missing basalt colour at the second bend") }
        }
    }

    static func checkFrames(_ dir:URL,_ names:[String],split:Bool=false) throws {
        var worst=0.0, scene="", tested=0
        for name in names {
            try autoreleasepool {
                let url=dir.appendingPathComponent(name+".png")
                guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),
                      let image=CGImageSourceCreateImageAtIndex(source,0,nil),
                      image.width==3840 && image.height==2160 else {
                    throw Failure("Missing or non-UHD frame "+name)
                }
                let bytes=try rgba(image)
                guard let p=bytes.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure(name) }
                defer { withExtendedLifetime(bytes) {} }
                if !split, name.hasPrefix("SUCR-") { try checkLavaFlow(p,row:bytes.bytesPerRow,name:name) }
                let width=split ? image.width/2:image.width
                for start in stride(from:0,to:image.width,by:width) {
                    var low=255,high=0,sum=0,sum2=0
                    for y in 0..<image.height {
                        let row=y*bytes.bytesPerRow+4*start
                        for x in 0..<width {
                            let v=Int(p[row+4*x+1])
                            low=min(low,v)
                            high=max(high,v)
                            sum+=v
                            sum2+=v*v
                        }
                    }
                    let n=Double(width*image.height)
                    let variance=Double(sum2)/n-pow(Double(sum)/n,2)
                    guard high-low>20 && variance>9 else { throw Failure("Flat view at x=\(start) in "+name) }
                    let views=["-Drive","-View","-Motion","-Grid","-Line","-Entry","-Middle","-Lead","-Separated"]
                    if views.contains(where:{ name.hasSuffix($0) }) || name.contains("-Road-") || name.contains("-Vista-") ||
                        name.hasPrefix("Clear-") || name.hasPrefix("Contact-") || name=="Rooster-Air" {
                        let score=alternatingEdges(p,row:bytes.bytesPerRow,start:start,width:width)
                        if score>worst { worst=score; scene=name+" x="+String(start) }
                        tested+=1
                    }
                }
            }
        }
        if tested>0 {
            print(String(format:"%d native views • highest alternating-edge p95 %.3f levels • %@",tested,worst,scene))
            guard worst<2.5 else { throw Failure("Visible row or column shading pattern in "+scene) }
        }
    }

    static func checkStages(_ dir:URL, ridge:Bool=false, island:Bool=false, bend:Bool=false, canyon:Bool=false, california:Bool=false, staircase:Bool=false, mesa:Bool=false, passage:Bool=false, sierra:Bool=false) throws {
        var sections=[String](),split=[String]()
        let courses: [(String,Int)]
        if sierra { courses = [("SEQU",12),("KICA",13),("YOSE",8),("TIOG",14)] }
        else if passage { courses = [("DIAB",9),("DECP",11),("EBEY",8),("OLYM",8)] }
        else if mesa { courses = [("GOOS",8),("VALL",10),("MOKI",10),("NABR",10)] }
        else if staircase { courses = [("BRCA",8),("HOGB",9),("LCYN",9),("BURR",9)] }
        else if california { courses = [("REDW",8),("MEND",8),("PSUR",10),("LEOC",11)] }
        else if canyon { courses = [("WACA",7),("SUCR",8),("WUPA",7),("GRCA",7)] }
        else if bend { courses = [("BOQU",7),("CHIS",7),("ROSS",6),("ELEN",7)] }
        else if island { courses = [("AKAK",8),("HILO",8),("HAVO",6),("COCR",6)] }
        else if ridge { courses = [("SHEN",6),("ABBT",8),("LINN",5),("GRSM",8)] }
        else { courses = [("AMBO",7),("KELS",7),("ARTD",10)] }
        for (code,count) in courses {
            sections += ["Grid","Grid-HUD","Map-HUD","Line","Line-HUD","Finish-HUD"].map { code+"-"+$0 }
            for i in 1...count {
                let prefix=code+String(format:"-%02d-",i)
                sections += ["Entry","Middle","Middle-HUD"].map { prefix+$0 }
            }
            if code=="LEOC" { sections+=["Junction","Deck","Gate","Approach","Underpass","Ocean","Point","Point-Drive","Flag","Climb","Beach"].map { code+"-"+$0 } }
            if code=="MEND" { sections+=["MEND-Bluff","MEND-Bluff-Drive"] }
            if code=="PSUR" { sections+=["Rocky","Castle","Bixby","Bixby-Drive","River"].map { code+"-"+$0 } }
            if code=="GRCA" { sections+=["GRCA-Flag","GRCA-Climb","GRCA-Rim"] }
            if code=="HOGB" { sections+=["River","River-Drive","Crest","Crest-Drive"].map { code+"-"+$0 } }
            if code=="LCYN" { sections+=["Narrows","Narrows-Drive","Wingate","Wingate-Drive"].map { code+"-"+$0 } }
            if code=="BURR" { sections+=["Lip","Lip-Drive","Return","Return-Drive","Shelf","Shelf-Drive","Flag","Climb","Fold"].map { code+"-"+$0 } }
            if code=="DIAB" { sections += ["DIAB-Shelf","DIAB-Approach"] }
            if code=="DECP" { sections.append("DECP-Island") }
            if code=="EBEY" { sections.append("EBEY-Hill") }
            if code=="KICA" { sections.append("KICA-Roaring") }
            if code=="TIOG" { sections += ["TIOG-Dome","TIOG-Crest"] }
            if let cuts=["SEQU":["Grove","Meadow","Approach","Trunk","Exit","Cleared"],"KICA":["Zumwalt","Sentinel","Fork"],
                         "TIOG":["Grass","River","Dana"],"DIAB":["Dam","Arm","Overlook"],"DECP":["Canoe","Long","Lake"],
                         "EBEY":["Farm","Bluff","Beach"],"GOOS":["Elbow","Overlook","Rim"],"VALL":["Castle","Wash","Shelf"],
                         "MOKI":["FirstTurn","Valley","Cap"],"NABR":["Sipapu","Kachina","Owachomo"]][code] {
                sections+=cuts.flatMap { [code+"-"+$0,code+"-"+$0+"-Drive"] }
                sections+=["Flag","Climb","Arrival"].map { code+"-"+$0 }
            }
            let names = ["YOSE","EBEY","OLYM","BRCA","ABBT","GRSM","AKAK","HILO","SUCR","REDW","MEND"].contains(code)
                ? ["Grid","Lap","FirstFinish","Flag","Finish"]:["Grid","Lead","Separated","FirstFinish","Results"]
            split += names.map { "Split-"+code+"-"+$0 }
        }
        try checkFrames(dir.appendingPathComponent("Stages"),sections)
        try checkFrames(dir.appendingPathComponent("Split"),split,split:true)
        let sectors=courses.reduce(0) { $0+$1.1 }
        print("PASS • \(sectors) sectors • \(sections.count) 4K race frames and \(split.count) 4K splits, both views")
    }

    static func checkDistrict(_ dir:URL,code:String) throws {
        func open(_ name:String) throws -> CGImage {
            let url = dir.appendingPathComponent(name+".png")
            guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
                  let image = CGImageSourceCreateImageAtIndex(source,0,nil),
                  image.width == 3840, image.height == 2160 else {
                throw Failure("Missing or non-UHD frame "+name)
            }
            return image
        }
        guard let (starts,vistas)=["VOGS":(10,10),"AMBO":(12,13),"KELS":(11,12),"ARTD":(10,11),
                                  "SHEN":(9,10),"ABBT":(8,9),"LINN":(7,8),"SMKY":(14,15),
                                  "AKAK":(11,12),"HILO":(13,14),"HAVO":(15,16),"COCR":(14,15),
                                  "BOQU":(15,16),"CHIS":(15,16),"ROSS":(15,16),"ELEN":(15,16),
                                  "WACA":(15,16),"BONI":(15,16),"WUPA":(15,16),"GRCA":(15,16),
                                  "BALD":(15,16),"MEND":(15,16),"PSUR":(18,19),"LEOC":(18,19),
                                  "AMPH":(17,18),"HOGB":(17,18),"LCYN":(17,18),"BURR":(17,18),
                                  "GOOS":(17,19),"VALL":(17,19),"MOKI":(17,19),"NABR":(17,20),
                                  "DIAB":(17,19),"DECP":(17,19),"EBEY":(17,19),
                                  "SEQU":(17,20),"KICA":(17,20),"TIOG":(17,20)][code] else {
            throw Failure("Unknown district "+code)
        }
        var names = code == "VOGS" ? ["Cedar-Passport","Rooster-Roll","Rooster-Air"]:[code+"-Stamp",code+"-Passport"]
        names += ["Clear-Day","Clear-Night","Contact-Day","Contact-Night"]
        for i in 0..<max(starts,vistas) {
            let prefix = String(format:"%02d-",i)
            let variants=["Night","Golden","Local","Rain","Snow"]
            if i<starts {
                names += ["Drive","HUD","Atlas","Menu"].map { prefix+$0 }
                if ["BOQU","CHIS","ROSS","ELEN","WACA","BONI","WUPA","GRCA","BALD","MEND","PSUR","LEOC","AMPH","HOGB","LCYN","BURR",
                    "GOOS","VALL","MOKI","NABR","DIAB","DECP","EBEY","SEQU","KICA","TIOG"].contains(code), i>=starts-4 { names.append(prefix+"Guide") }
                let walks=["WACA":[8,9,10],"BONI":[4,5],"GRCA":[6,7,9,10],
                           "BALD":[1,2,3,4,7],"MEND":[1,2,3,5,9,10],"PSUR":[1,4,7,10,11,12],"LEOC":[5,7,9,10,11,12,13],
                           "AMPH":[0,1,2,3,4,5,6,7,8,9,10,12],
                           "HOGB":[0,2,3,5,6,8,9,10,11],
                           "LCYN":[0,2,3,4,5,6,7,8,12],
                           "BURR":[0,1,3,4,5,6,8,10,11],
                           "GOOS":[0,1,2,6,7,8,9,10,11],
                           "VALL":[0,1,2,3,5,6,7,8,9,11,12],
                           "MOKI":[0,1,3,4,5,6,7,8,9,11],
                           "NABR":[0,1,2,3,5,6,8,9,10,11],
                           "SEQU":[1,2,3,4,5,7,8,10,11,12],"KICA":[1,2,3,5,6,7,8,9,10,11],
                           "TIOG":[1,2,3,5,6,7,9,10,11,12],"DIAB":[3,4,5,10],"DECP":[2,3,4,8,9],"EBEY":[4,5,6,7,11,12]]
                if walks[code]?.contains(i)==true { names.append(prefix+"Walk") }
                names += variants.map { prefix+"Road-"+$0 }
            }
            if i<vistas {
                names.append(prefix+"View")
                names += variants.map { prefix+"Vista-"+$0 }
            }
        }
        if code=="VOGS" { try checkMokiRocks(open("08-View")) }
        try checkFrames(dir,names)
        func brightness(_ name:String,_ area:CGRect) throws -> Double {
            guard let rect = try open(name).cropping(to:area) else { throw Failure("Missing area in "+name) }
            let image = try rgba(rect)
            guard let p = image.data?.assumingMemoryBound(to:UInt8.self) else { throw Failure(name) }
            defer { withExtendedLifetime(image) {} }
            var total = 0.0
            for k in stride(from:0,to:image.bytesPerRow*image.height,by:4) {
                total += 0.0722*Double(p[k])+0.7152*Double(p[k+1])+0.2126*Double(p[k+2])
            }
            return total/Double(image.width*image.height)
        }
        // Check the light cone ahead of the hood. A clear frame alone can
        // pass the hidden-kart test even when the headlights never switch on.
        let beam=CGRect(x:1350,y:180,width:1140,height:640)
        let gain=try brightness("Contact-Night",beam)-brightness("Clear-Night",beam)
        print(String(format:"%@ • headlamps add %.1f levels on road ahead",code,gain))
        guard gain>10 else { throw Failure("Missing headlamp beam in "+code) }
        guard code=="VOGS" else {
            print("PASS • \(code) • \(names.count) native 4K frames • \(starts) arrivals, \(vistas) views and five variations")
            return
        }
        // Beyond 5 km a former sky cutoff left bands of fully sunlit
        // terrain in the night scene. Include a driving and a survey view.
        for (day,night,box) in [
            ("00-Drive","00-Road-Night",CGRect(x:2710,y:674,width:340,height:46)),
            ("02-View","02-Vista-Night",CGRect(x:1300,y:930,width:1170,height:130))
        ] {
            let a = try brightness(day,box), b = try brightness(night,box)
            print(String(format:"%@ • distant ridge luma %.1f by day, %.1f at night",night,a,b))
            guard a > 75, b>15, b < a*0.75 else { throw Failure("Check distant terrain lighting at "+night) }
        }
        print("PASS • \(names.count) native 4K frames • daylight, gold, night, local weather, rain and snow")
    }


    /// A correct 60 Hz time stamp can still contain a repeat of the previous
    /// picture. Compare the middle of the road scene in decoded video range,
    /// away from the corner HUD, speedometer, timer and the player's kart.
    struct DrivingFrames {
        private static let xs = Array(stride(from: 484, to: 3364, by: 8))
        private static let ys = Array(stride(from: 436, to: 1156, by: 8))
        private var previous = [UInt8](repeating: 0, count: xs.count * ys.count)
        var pairs = 0
        var minimum = 1.0
        var frame = 0

        mutating func check(_ pixels: CVPixelBuffer, index: Int, cut: Bool) throws {
            guard CVPixelBufferLockBaseAddress(pixels, .readOnly) == kCVReturnSuccess else {
                throw Failure("Unable to read frame \(index)")
            }
            defer { CVPixelBufferUnlockBaseAddress(pixels, .readOnly) }
            guard let address = CVPixelBufferGetBaseAddressOfPlane(pixels, 0) else {
                throw Failure("Missing luma at frame \(index)")
            }
            let bytes = address.assumingMemoryBound(to: UInt8.self)
            let pitch = CVPixelBufferGetBytesPerRowOfPlane(pixels, 0)
            // Sample actual luma, one point per 8 × 8 cell, without rescaling.
            var changed = 0, sample = 0
            for y in Self.ys {
                let row = bytes.advanced(by: y * pitch)
                for x in Self.xs {
                    let now = row[x]
                    if abs(Int(now) - Int(previous[sample])) > 4 { changed += 1 }
                    previous[sample] = now
                    sample += 1
                }
            }
            if cut { return }
            let share = Double(changed) / Double(sample)
            if share < minimum { minimum = share; frame = index }
            pairs += 1
            guard share > 0.01 else { throw Failure("Possible held driving frame at \(index)") }
        }
    }

    static func main() async {
        do { try await run() }
        catch {
            FileHandle.standardError.write(Data("FAIL • \(error)\n".utf8))
            exit(1)
        }
    }

    static func run() async throws {
        if CommandLine.arguments.count==4,CommandLine.arguments[2]=="--compare-frames" {
            try matchFrames(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),
                            URL(fileURLWithPath:CommandLine.arguments[3],isDirectory:true))
            return
        }
        if CommandLine.arguments.count>3,CommandLine.arguments[2]=="--frames" {
            try checkFrames(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),Array(CommandLine.arguments.dropFirst(3)))
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--high-sierra" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),sierra:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--pacific-passage" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),passage:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--canyon-country" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),mesa:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--grand-staircase" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),staircase:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--california" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),california:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--grand-canyon" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),canyon:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--big-bend" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),bend:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--island-time" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),island:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--blue-ridge" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),ridge:true)
            return
        }
        if CommandLine.arguments.count==3,CommandLine.arguments[2]=="--stages" {
            try checkStages(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
            return
        }
        if CommandLine.arguments.count == 3, CommandLine.arguments[2] == "--utah" {
            try checkDistrict(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),code:"VOGS")
            return
        }
        if CommandLine.arguments.count==4,CommandLine.arguments[2]=="--district" {
            try checkDistrict(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),code:CommandLine.arguments[3])
            return
        }
        let desert=CommandLine.arguments.count==3 && CommandLine.arguments[2]=="--desert"
        let series=(3...4).contains(CommandLine.arguments.count) ? CommandLine.arguments[2]:""
        let island=series=="--island-film"
        let texas=series=="--texas-film"
        let staircase=series=="--staircase-film"
        let sierra=series=="--sierra-film"
        let passage=series=="--passage-film"
        let country=series=="--mesa-film"
        let fourStops=series=="--california-film" || staircase || sierra || passage || country
        let canyon=series=="--canyon-film"
        let rim=series=="--rim-film"
        let sunrise=series=="--sunrise-film" || rim
        let approach=series=="--grandview-film"
        let ridge=series=="--ridge-film" || island || texas || canyon || fourStops || sunrise || approach
        let browser=ridge && CommandLine.arguments.count==4
        guard desert || ridge || CommandLine.arguments.count == 2 else {
            throw Failure("Supply a film directory, --desert, --ridge-film, --island-film, --texas-film, --canyon-film, --california-film, --staircase-film, --sierra-film, --passage-film, --mesa-film, --rim-film, --sunrise-film or --grandview-film [browser.mp4], --utah or --district CODE")
        }
        let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        var expected=(sunrise ? 16 : fourStops || canyon ? 12 : ridge ? 10 : desert ? 24 : 11)*60
        let file = rim ? "Rim-Sunrise.mp4" : sierra ? "High-Sierra.mp4" : passage ? "Pacific-Passage.mp4" : country ? "Canyon-Country.mp4" : sunrise ? "Slickrock-Sunrise.mp4" : staircase ? "Grand-Staircase.mp4" : fourStops ? "California-Dreamin.mp4" : approach ? "Grandview-score.mp4" : canyon ? "Grand-Canyon-Country.mp4" : texas ? "Far-West-Texas.mp4" : island ? "Island-Time.mp4" : ridge ? "Blue-Ridge.mp4" : desert ? "Desert-Drive.mp4" : "Cedar-Mesa-Sample.mp4"
        let asset = AVURLAsset(url:browser ? URL(fileURLWithPath:CommandLine.arguments[3]):dir.appendingPathComponent(file))
        if approach {
            let distances=try JSONDecoder().decode([Double].self,from:Data(contentsOf:dir.appendingPathComponent("Grandview.json")))
            expected=distances.count
            guard expected>600, distances.firstIndex(of:0)==expected-186 else { throw Failure("Missing Grandview finish") }
        }
        if approach || fourStops || sunrise {
            guard let audio=try await asset.loadTracks(withMediaType:.audio).first,
                  let format=try await audio.load(.formatDescriptions).first,
                  let stream=CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
                  stream.mChannelsPerFrame==2, stream.mSampleRate==48000 else {
                throw Failure("Expected 48 kHz stereo")
            }
            let span=try await audio.load(.timeRange)
            guard abs(span.start.seconds)<0.001, abs(span.duration.seconds-Double(expected)/60)<1/60 else {
                throw Failure("Sound is out of sync")
            }
        }
        if !approach, abs(try await asset.load(.duration).seconds - Double(expected)/60) >= 0.001 {
            throw Failure("Unexpected movie duration")
        }
        let codec = browser ? "H.264":"HEVC"
        guard let track = try await asset.loadTracks(withMediaType:.video).first,
              let desc = try await track.load(.formatDescriptions).first,
              CMFormatDescriptionGetMediaSubType(desc) == (browser ? kCMVideoCodecType_H264:kCMVideoCodecType_HEVC),
              try await track.load(.naturalSize) == CGSize(width:3840,height:2160),
              // A 256/15360 timebase reports 59.999996 as a Float. Require
              // the exact rational duration here and every frame time below.
              CMTimeCompare(try await track.load(.minFrameDuration),CMTime(value:1,timescale:60)) == 0,
              abs(try await track.load(.timeRange).duration.seconds - Double(expected)/60) < 0.001 else { throw Failure("Expected \(expected) 4K60 \(codec) frames") }
        let mbps = try await track.load(.estimatedDataRate)/1e6
        guard browser || mbps > 90 else { throw Failure("Unexpected bitrate for the UHD reference film") }
        let generator = AVAssetImageGenerator(asset:asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        var samples=[(1,"Moki-Aerial"),(5,"00-Chase"),(9,"03-Chase")]
        if desert {
            samples.removeAll()
            for (i,code) in ["VOGS","AMBO","KELS","ARTD"].enumerated() {
                samples.append((6*i+1,code+"-View"))
                samples.append((6*i+4,code+"-Drive"))
            }
            try checkFrames(dir,samples.map(\.1))
        }
        if ridge {
            // Sample the original uncompressed first, middle and last HUD
            // images at every cut, including both sides of each transition.
            let anchors = sunrise ? Array(stride(from:0,to:expected,by:120))+[expected-1] :
                          approach ? Set(Array(stride(from:0,to:expected,by:120))+[expected-186,expected-1]).sorted() :
                          fourStops ? [0,90,179,180,270,359,360,450,539,540,630,719] :
                          canyon ? [0,60,119,120,180,239,240,300,359,360,540,719] :
                          texas ? [0,75,149,150,232,314,315,382,449,450,525,599] :
                         island ? [0,82,164,165,240,314,315,382,449,450,525,599] :
                                   [0,82,164,165,240,314,315,390,464,465,532,599]
            samples=anchors.map { ($0,"Frame-\($0)") }
        }
        for (time,name) in samples {
            let frame = try await generator.image(at:CMTime(value:CMTimeValue(time),timescale:ridge ? 60:1))
            let url = dir.appendingPathComponent(name+".png")
            guard let input = CGImageSourceCreateWithURL(url as CFURL,nil),
                  let original = CGImageSourceCreateImageAtIndex(input,0,nil) else { throw Failure("Missing " + name) }
            try compare(original,frame.image,name:name)
        }
        let reader = try AVAssetReader(asset:asset)
        let output = AVAssetReaderTrackOutput(track:track,outputSettings:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw Failure("Cannot decode sample movie") }
        var n=0, motion=DrivingFrames()
        // The finish has a separate reprojection check. Use the exact Watch
        // flag in the long take and the earliest valid finish in the cut.
        let drivingFrames = fourStops ? expected : approach ? expected-186 : canyon ? expected-188 : 0
        while let sample = output.copyNextSampleBuffer() {
            let pts = CMSampleBufferGetPresentationTimeStamp(sample)
            guard let pixels = CMSampleBufferGetImageBuffer(sample),
                  CVPixelBufferGetWidth(pixels) == 3840, CVPixelBufferGetHeight(pixels) == 2160,
                  abs(pts.seconds - Double(n)/60) < 0.0001 else { throw Failure("Missing or mistimed frame \(n)") }
            if n < drivingFrames {
                try motion.check(pixels, index:n, cut:n == 0 || (fourStops && n%180==0) || (canyon && [120,240,360].contains(n)))
            }
            n += 1
        }
        if drivingFrames > 0 {
            print(String(format:"Driving • %d pairs • least change %.2f%% at frame %d",motion.pairs,motion.minimum*100,motion.frame))
        }
        guard n == expected, reader.status == .completed else { throw Failure("Incomplete film at frame \(n)") }
        print(String(format:"PASS • %d native 4K frames at 60 Hz • %.1f Mbps %@",n,mbps,codec))
    }
}
