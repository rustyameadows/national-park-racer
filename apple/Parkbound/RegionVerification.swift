import AppKit
import Metal
import QuartzCore
import SwiftUI
import simd

/// Drive the production atlas, contacts and Metal renderer from a single
/// session. Never write a visit, trip setting or postcard into the live profile.
@MainActor enum RegionVerification {
    static func run(output:URL,film:Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let width=1440,height=900
        let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device=MTLCreateSystemDefaultDevice(),let target=device.makeTexture(descriptor:spec) else { throw ParkContentError.invalid("Regional target") }
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:CommandLine.arguments.contains("--east") ? "SKUL":"JOTR")
        let g=assets.ground
        let d=try Drive(ground:g,defaults:nil)
        let s=d.explore
        let view=try Renderer(device:device,assets:assets)
        let dashboard=Dashboard(trip:Trip())
        dashboard.saveTrip={ _ in }
        dashboard.explore=s
        dashboard.exploreCode=g.code
        dashboard.image=assets.map
        dashboard.screen(.driving)
        guard let stream=view.territory,let atlas=dashboard.parkAtlas else { throw ParkContentError.invalid("No regional content in app") }
        stream.attach(s,atlas:atlas)
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=target
        let clip=film ? try ReplayMovie(url:output.appendingPathComponent("Joshua-Tree.mp4"),width:width,height:height,fps:60):nil
        func check(_ ok:Bool,_ what:String) throws {
            if !ok { throw ParkContentError.invalid(what+" • "+(stream.lastError ?? s.mapError)) }
        }
        func draw(_ camera:Chase,_ frames:Int=4,record:Bool=false) throws {
            for _ in 0..<frames {
                try autoreleasepool {
                    guard let command=try view.render(pose:d.pose,camera:camera,ground:g,descriptor:pass,explore:s) else {
                        throw ParkContentError.invalid("Missed frame")
                    }
                    command.waitUntilCompleted()
                    if let error=command.error { throw error }
                    try check(command.status == .completed,"GPU did not finish")
                    if record { try clip?.append(target) }
                }
            }
        }
        func capture(_ name:String,menu:Bool=false) throws {
            if menu {
                let ui=Overlay(state:dashboard).frame(width:CGFloat(width),height:CGFloat(height)).environment(\.colorScheme,.dark)
                guard let overlay=ImageRenderer(content:ui).cgImage else { throw ParkContentError.invalid("Missing HUD "+name) }
                try VisitVerification.save(target,overlay:overlay,file:output.appendingPathComponent(name+".png"))
            } else {
                let url=try Postcard.save(Postcard.image(target),code:name,to:output)
                let file=output.appendingPathComponent(name+".png")
                let data=try Data(contentsOf:url)
                try data.write(to:file,options:.atomic)
                try FileManager.default.removeItem(at:url)
            }
        }
        let cinematic=[14,4,10,12,20,23,1]
        let indices=CommandLine.arguments.contains("--quick") ? [0,1,11,14,4,10,12,20,23]:Array(atlas.stops.indices)
        try check(atlas.stops.count==25 && atlas.camps.count==517 && atlas.lines.count==650,"Incomplete atlas")
        for i in indices {
            try autoreleasepool {
                let stop=atlas.stops[i]
                let start=CACurrentMediaTime()
                try stream.travel(stop.point)
                try check(s.visitStop(i),"Unable to land at "+stop.name)
                let position=g.toRegion(s.position)
                try check(simd_distance(position,stop.point)<6 && g.ready(s.position) && d.pose.y.isFinite,"Bad location "+stop.name)
                let initial=d.pose
                var camera=Chase()
                camera.orbit=0
                camera.keepOrbit=true
                camera.yaw=Float(initial.heading)
                dashboard.trail=[s.position]
                let slug=String(format:"%02d",i)
                try draw(camera)
                try capture(slug+"-Drive")
                if i==14 || i==1 || i==0 {
                    try capture(slug+"-HUD",menu:true)
                    s.openAtlas()
                    dashboard.screen(.map)
                    try capture(slug+"-Atlas",menu:true)
                    dashboard.screen(.driving)
                }
                if i==12 || i==0 || i==17 || i==22 || cinematic.contains(i) {
                    let aim=initial.position
                    let length=clip != nil && cinematic.contains(i) ? 144:1
                    for frame in 0..<length {
                        let t=length>1 ? Float(frame)/Float(length-1):0.5
                        let h=Float(initial.heading)-0.21+t*0.44
                        let direction=V3(sin(h),0,-cos(h))
                        let v=aim+V3(0,7+18*t,0)-direction*(18-16*t)
                        let local=SIMD2(Double(v.x),Double(v.z))
                        let ground=g.elevation(local)
                        let eye=V3(v.x,max(v.y,Float(ground)+2.3),v.z)
                        camera.sight=Sight(eye:eye,direction:normalize(direction-V3(0,0.32+t*0.31,0)),fov:1.01,showKart:true,shadowCenter:aim)
                        try draw(camera,frame==0 ? 5:1)
                        if length>1 { try clip?.append(target) }
                        if frame==length/2 { try capture(slug+"-Air") }
                    }
                }
                var input=PBInput()
                input.throttle=1
                for _ in 0..<60 { _=d.step(1/60,input) }
                try check(g.ready(s.position) && d.pose.floorY.isFinite && d.pose.y.isFinite,"Drive left supported ground")
                let moved=simd_distance(initial.position,d.pose.position)
                print(String(format:"%@ • %@  %.2fs • %d instances, %.2f m travelled",slug,stop.name,CACurrentMediaTime()-start,stream.draws.instanceCount,moved))
            }
        }
        try clip?.finish()
        for (key,id) in [("jumbo","14"),("black","7"),("cotton","A22"),("indian","42")] {
            guard let index=atlas.camps.firstIndex(where:{$0.camp==key && $0.id==id}) else { throw ParkContentError.invalid("Missing "+key+" "+id) }
            try stream.travel(atlas.camps[index].point)
            try check(s.visitRegionalCamp(index),"Campsite "+key)
            try check(simd_distance(g.toRegion(s.position),atlas.camps[index].point)<5,"Incorrect site approach "+key)
            var camera=Chase()
            camera.yaw=Float(d.pose.heading)
            try draw(camera)
            try capture(key+"-Camp")
            if key=="cotton" {
                s.openAtlas()
                dashboard.screen(.map)
                s.focusSite(index)
                try capture("Campsites",menu:true)
                dashboard.screen(.driving)
            }
            try check(s.undo(),"Return from "+key)
        }
        print("PASS • \(indices.count) starts, two local survey districts, regional drives, campsite travel and undo, \(stream.generation) terrain publications")
    }
}
