import AppKit
import Metal
import simd

/// Run a real line at each Explore start with a temporary trip and no user defaults.
/// The optional passport images include the actual notification and newly earned stamp.
@MainActor enum RoamCapture {
    static func run(output:URL) throws {
        let args=CommandLine.arguments
        let selected=args.firstIndex(of:"--district").flatMap { args.indices.contains($0+1) ? args[$0+1]:nil }
        let stops=ExploreStop.all.filter { selected==nil || $0.code==selected }
        let dimensions=ReplayCapture()
        guard !stops.isEmpty, !args.contains("--district") || selected != nil,
              dimensions.width==3840,dimensions.height==2160 else {
            throw ParkContentError.invalid("Use --roam-smoke DIRECTORY --4k [--district CODE] [--passport] [--depart [--motion]]")
        }
        if args.contains("--motion") && !args.contains("--depart") {
            throw ParkContentError.invalid("Use --motion with --depart for continuous driving")
        }
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        guard let device=MTLCreateSystemDefaultDevice() else { throw ParkContentError.invalid("Metal device") }
        for entry in stops {
            try autoreleasepool {
                try render(entry.code,on:device,into:output,dimensions:dimensions,passport:args.contains("--passport"))
            }
        }
        print("PASS •",stops.count,"Explore lines at 3840 × 2160")
    }

    private static func render(_ code:String,on device:MTLDevice,into folder:URL,
                               dimensions:ReplayCapture,passport:Bool) throws {
        let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:dimensions.width,
                                                        height:dimensions.height,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let target=device.makeTexture(descriptor:spec) else {throw ParkContentError.invalid("Roam target")}
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:code)
        let g=assets.ground, d=try Drive(ground:g,defaults:nil)
        let s=d.explore
        let view=try Renderer(device:device,assets:assets)
        let dash=Dashboard(trip:Trip())
        dash.saveTrip={_ in}
        dash.explore=s; dash.exploreCode=code; dash.image=assets.map; dash.screen(.driving)
        if g.regional {
            guard let atlas=dash.parkAtlas else {throw ParkContentError.invalid("No atlas for "+code)}
            if let stream=view.territory {stream.attach(s,atlas:atlas)} else {s.installAtlas(atlas)}
        }
        let gap=Freestyle.terrainGaps[code]
        let depart=CommandLine.arguments.contains("--depart")
        let motion=CommandLine.arguments.contains("--motion")
        if !depart,let gap {
            try RoamVerification.start(gap.goal,in:d)
        } else if !depart && code != "SKUL" {
            // The three Joshua Tree entries share a passport. Drive from a
            // lane into the rocks at Jumbo and out past the trail at Hidden Valley.
            let point:SIMD2<Double>=code=="JUMB" ? [9819.325,2435.719]:[299.476,-405.53]
            let angle:Double=code=="JUMB" ? -168.75:56.25
            guard s.travel(to:g.fromRegion(point),heading:angle * .pi/180) else {
                throw ParkContentError.invalid("Joshua Tree approach "+s.mapError)
            }
        }
        try view.territory?.prepareCapture(at:s.absolute)
        let visit=VisitCamera(d,state:dash)
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=target
        func capture(_ name:String) throws {
            try autoreleasepool {
                guard let hud=dimensions.overlay(Overlay(state:dash)) else {throw ParkContentError.invalid("HUD "+code)}
                try VisitVerification.save(target,overlay:hud,file:folder.appendingPathComponent(code+"-"+name+".png"))
            }
        }
        var timing=[Double]()
        func draw(_ pose:PBPose, _ name:String?) throws {
            dash.speed=mph(abs(pose.speed)*3.6)
            dash.outings.score=d.freestyle.hud
            dash.outings.cards=d.freestyle.cards
            view.freestyle=d.freestyle.hud
            if !motion { view.resetSampling(phase:0) }
            let camera=Chase(sight:visit.sight)
            for _ in 0..<(motion ? 1:8) {
                try autoreleasepool {
                    guard let cmd=try view.render(pose:pose,camera:camera,ground:g,descriptor:pass,explore:s)
                    else {throw ParkContentError.invalid("Missing frame "+code)}
                    cmd.waitUntilCompleted()
                    if let e=cmd.error { throw e }
                    if motion && cmd.gpuEndTime>cmd.gpuStartTime {
                        timing.append((cmd.gpuEndTime-cmd.gpuStartTime)*1000)
                    }
                    guard cmd.status == .completed else {throw ParkContentError.invalid("Incomplete frame "+code)}
                }
            }
            if let name {try capture(name)}
        }
        if depart {
            let span=try RoamVerification.depart(d,visit:visit) { frame,pose,link in
                if let stream=view.territory,stream.needsRefresh(at:s.absolute) {
                    try stream.prepareCapture(at:s.absolute)
                }
                let name=frame==0 ? "arrival":link>0 ? "jump-\(link)":nil
                if name != nil || (motion && frame%2==0) { try draw(pose,name) }
            }
            if motion {
                timing.sort()
                guard timing.count>20 else {throw ParkContentError.invalid("No motion profiling samples")}
                print(code,"GPU",timing.count,"frames, p50",timing[timing.count/2],"p95",timing[timing.count*95/100],"ms")
            }
            print("PASS",code,"from the normal start •",Int(span),"m off road")
            return
        }

        let expected=gap?.id ?? (code=="SKUL" ? "gap":"")
        var controls=KartControls()
        let air=code=="SKUL" ? 148:96
        for tick in 0..<270 {
            let sample:KartSample
            if let gap { sample=RoamVerification.sample(gap.goal,gap:gap,tick:tick) }
            else if code=="SKUL" { sample=KartSample(gas:true,slide:(72..<126).contains(tick)) }
            else { sample=KartSample(fast:true,slide:(6..<66).contains(tick)) }
            let input=controls.poll(sample,dt:1.0/60,exploring:true)
            let pose=visit.step(1.0/60,input:input,controls:controls)
            if tick==air {
                guard pose.airborne != 0 else {throw ParkContentError.invalid("Missed launch "+code)}
                try draw(pose,"air")
            }
            if tick==140,gap?.finish == .salute {try draw(pose,"salute")}
            if tick>air,pose.airborne==0,d.freestyle.hud.landed>0,
               expected.isEmpty || d.freestyle.hud.noticeID==expected {
                try draw(pose,"landing")
                if passport,let i=d.freestyle.cards.firstIndex(where:{$0.id==expected && $0.unlocked}) {
                    dash.outings.panel = .passport
                    dash.outings.stamp=i
                    dash.outings.revealed=true
                    try capture("passport")
                    if ["MEND","OLYM","JOTR","HOGB","EBEY"].contains(code) {
                        dash.outings.panel = .activities
                        dash.outings.replay=d.replay
                        try capture("activities")
                        for kind in [PadKind.pro3,.zero2] {
                            dash.padKind=kind; dash.padName=kind.title; dash.wantsPad=true
                            try capture("activities-"+kind.rawValue)
                        }
                    }
                }
                print("PASS",code,d.freestyle.hud.notice,d.freestyle.hud.label,"at",s.absolute)
                return
            }
        }
        throw ParkContentError.invalid("Landing "+code+" "+d.freestyle.hud.label)
    }
}
