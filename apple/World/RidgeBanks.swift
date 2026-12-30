import Foundation
import simd

extension RidgeGround {
    /// The two falls have an overhanging rock face, wet shelf and pool.
    /// Use the *highest* cut through their actual static triangles. A grid
    /// sampled below that lip is many metres too low for a detached camera.
    /// These spans never include the falling sheet, spray, leaves or rails.
    /// California also stores the river surfaces and paired rock window
    /// faces here. Their interiors are flight space, never landing points.
    struct Banks: Sendable {
        private let density:Double
        let pacific,hasOpenings:Bool
        private let tide:Double?
        private let vertices, indices: Data
        private let cells: [Int:[Int32]]
        // Nearby river surfaces in 184 m squares. This uses the same faces
        // as the flight camera, including where channels pass under a deck.
        private let streams: [Int:[SIMD3<Double>]]
        private static let reach=184.0

        private static func point(_ v: UnsafeBufferPointer<Float>, _ index: UInt32) -> Point {
            let i=Int(index)*8
            return Point(Double(v[i]),Double(v[i+2]))
        }

        init(_ content: ParkContent, _ manifest: Manifest, ground:Area) throws {
            let waters=["BALD","MEND","PSUR","LEOC"].contains(manifest.code)
            let sierra=DesertDistrict.find(manifest.code)?.isSierra == true
            let plateau=DesertDistrict.find(manifest.code)?.isUtahPlateau == true
            let passage=DesertDistrict.find(manifest.code)?.isPassage == true
            // Salt water in the Washington districts is 1.38 m in
            // their local datum. Each inland lake has its own level.
            // A narrow dry raster cell can sit below the actual ocean.
            // Use the rendered Pacific plane even between shoreline samples.
            tide=waters ? 0.78 : passage && manifest.code != "DIAB" ? 1.38 : nil
            hasOpenings=waters || plateau
            let permitted:Set<Int> = passage ? [7] : sierra ? [7,42] : plateau ? [7,18,33,42] : waters ? [18,42] : [7,30,32,33]
            let factor=passage ? 0.03125 : waters || plateau || sierra ? 0.25:1.0
            density=factor
            pacific=waters
            let error=ParkContentError.invalid("Water and banks for "+manifest.code)
            guard let ranges=manifest.banks, !ranges.isEmpty,
                  let v=manifest.geometry["v"], v.size>0, v.size%32==0,
                  let i=manifest.geometry["i"], i.size>0, i.size%12==0, i.size<=Int32.max else { throw error }
            let vertices=try content.load(v)
            let indices=try content.load(i)
            self.vertices=vertices
            self.indices=indices
            var bins=[Int:[Int32]]()
            var wet=Set<Int>(),rivers=[Int:[SIMD3<Double>]]()
            try vertices.withUnsafeBytes { buffer in
                let points=buffer.bindMemory(to:Float.self)
                let packed=buffer.bindMemory(to:UInt16.self)
                try indices.withUnsafeBytes { raw in
                    let faces=raw.bindMemory(to:UInt32.self)
                    var last=0
                    for range in ranges {
                        let first=range.x, count=range.y, material=range.z
                        guard permitted.contains(material), first>=last, first%3==0,
                              count>0, count%3==0, count<=faces.count, first<=faces.count-count
                        else { throw error }
                        last=first+count
                        for offset in stride(from:first,to:last,by:3) {
                            var low=Point(repeating:.infinity), high = -low
                            for k in offset...offset+2 {
                                let vertex=Int(faces[k])
                                guard vertex<points.count/8, packed[vertex*16+14]==material,
                                      abs(points[vertex*8+1])<6000 else { throw error }
                                let p=Self.point(points,faces[k])
                                guard abs(p.x)<60000, abs(p.y)<60000 else { throw error }
                                low=simd_min(p,low)
                                high=simd_max(p,high)
                            }
                            guard (high-low).max() < (passage ? 513:32) else { throw error }
                            if material==42 {
                                // One exposed vertex per four metres is enough for
                                // the mix. The skirts below dry land stay silent.
                                let i=Int(faces[offset])*8
                                let p=Self.point(points,faces[offset]),y=Double(points[i+1])
                                let id=Int(floor(p.x*factor))+Int(floor(p.y*factor))*131072
                                if (!waters || y>0.78) && !wet.contains(id) && y>ground.earth(p).height {
                                    wet.insert(id)
                                    let key=Int(floor(p.x/Self.reach))+Int(floor(p.y/Self.reach))*131072
                                    rivers[key,default:[]].append([p.x,y,p.y])
                                }
                            }
                            low*=factor
                            high*=factor
                            for z in Int(floor(low.y))...Int(floor(high.y)) {
                                for x in Int(floor(low.x))...Int(floor(high.x)) {
                                    bins[x+z*131072,default:[]].append(Int32(offset))
                                }
                            }
                        }
                    }
                }
            }
            cells=bins
            streams=rivers
        }

        func streamDistance(_ p:Point,level:Double) -> Double {
            guard !streams.isEmpty else { return .infinity }
            let x=Int(floor(p.x/Self.reach)),z=Int(floor(p.y/Self.reach))
            let ear=SIMD3(p.x,level,p.y)
            var nearest=Self.reach*Self.reach
            for j in z-1...z+1 {
                for i in x-1...x+1 {
                    guard let sources=streams[i+j*131072] else { continue }
                    for q in sources { nearest=min(nearest,simd_distance_squared(ear,q)) }
                }
            }
            return nearest.squareRoot()
        }

        func surface(_ p: Point,above bed: Double) -> (height: Double, kind: UInt8)? {
            var h=max(tide ?? -.infinity,bed)
            var kind: UInt8=h>bed ? 80:0
            intersections(p) { y,material in
                guard material != 18, y>h else { return }
                h=y
                switch material {
                case 7: kind=80
                case 32,42: kind=81
                default: kind=0
                }
            }
            return h>bed ? (h,kind):nil
        }

        func opening(_ p:Point) -> (soffit:Double,crown:Double)? {
            var low=Double.infinity, high = -low
            intersections(p) { y,material in
                guard material==18 else { return }
                low=min(low,y)
                high=max(high,y)
            }
            return high>low ? (low,high):nil
        }

        private func intersections(_ p:Point,visit:(Double,UInt16)->Void) {
            guard let nearby=cells[Int(floor(p.x*density))+Int(floor(p.y*density))*131072] else { return }
            vertices.withUnsafeBytes { buffer in
                let v=buffer.bindMemory(to:Float.self)
                let packed=buffer.bindMemory(to:UInt16.self)
                indices.withUnsafeBytes { raw in
                    let faces=raw.bindMemory(to:UInt32.self)
                    for j in nearby {
                        let i=Int(j)
                        let a=Self.point(v,faces[i])
                        let u=Self.point(v,faces[i+1])-a
                        let w=Self.point(v,faces[i+2])-a
                        let det=u.x*w.y-u.y*w.x
                        if abs(det)<1e-11 { continue }
                        let d=p-a
                        let s=(d.x*w.y-d.y*w.x)/det
                        if s < -1e-9 || s > 1.000000001 { continue }
                        let t=(d.y*u.x-d.x*u.y)/det
                        if t < -1e-9 || t+s > 1.000000001 { continue }
                        let ia=Int(faces[i])*8
                        let y=Double(v[ia+1])*(1-s-t)+Double(v[Int(faces[i+1])*8+1])*s
                             + Double(v[Int(faces[i+2])*8+1])*t
                        visit(y,packed[ia*2+14])
                    }
                }
            }
        }
    }
}

extension RidgeGround {
    /// The cooled lava lobes are low enough to ride across. Their vertical
    /// silhouette varies with the rocks beneath them. Intersect the actual
    /// full-detail triangles, reusing the two meshes for all placements.
    struct Crust: Sendable {
        private struct Shape: Sendable {
            let points:[SIMD3<Float>]
            let faces:[Int]
        }
        private struct Plate: Sendable {
            let x,y,z:SIMD4<Float>
            let bounds:SIMD4<Float>
            let shape:Int
        }
        private let shapes:[Shape]
        private let plates:[Plate]
        private let cells:[Int:[Int32]]

        init(_ content:ParkContent,_ m:Manifest) throws {
            let error=ParkContentError.invalid("Kīlauea lava contacts")
            guard let spans=m.floes, spans.count==2,
                  let mesh=m.geometry["v"], mesh.size%32==0,
                  let faces=m.geometry["i"], faces.size%12==0,
                  let objects=m.geometry["objects"], objects.size%64==0 else { throw error }
            var shapes=[Shape](), plates=[Plate](), cells=[Int:[Int32]]()
            var lastFace=0, lastObject=0
            for s in spans {
                guard s.x>=lastFace, s.x%3==0, (3...6000).contains(s.y), s.y%3==0,
                      s.x<=faces.size/4-s.y, s.z>=lastObject, (1...300000).contains(s.w),
                      s.z<=objects.size/64-s.w else { throw error }
                lastFace=s.x+s.y
                lastObject=s.z+s.w
                let ib=try content.load(faces,bytes:s.x*4..<lastFace*4)
                let indices=ib.withUnsafeBytes { $0.bindMemory(to:UInt32.self).map { Int($0) } }
                let lo=indices.min()!, hi=indices.max()!
                guard hi<mesh.size/32, hi-lo<1024 else { throw error }
                let vb=try content.load(mesh,bytes:lo*32..<(hi+1)*32)
                var low=SIMD3<Float>(repeating:.infinity), high = -low
                let points=try vb.withUnsafeBytes { b -> [SIMD3<Float>] in
                    let v=b.bindMemory(to:Float.self), kind=b.bindMemory(to:UInt16.self)
                    return try (0...(hi-lo)).map { i in
                        let p=SIMD3(v[i*8],v[i*8+1],v[i*8+2])
                        guard kind[16*i+14]==31, abs(p.x)<1, abs(p.y)<1, abs(p.z)<1 else { throw error }
                        low=simd_min(low,p)
                        high=simd_max(high,p)
                        return p
                    }
                }
                let id=shapes.count
                shapes.append(Shape(points:points,faces:indices.map{$0-lo}))
                let middle=SIMD4((low+high)*0.5,1), size=SIMD4((high-low)*0.5,0)
                let data=try content.load(objects,bytes:s.z*64..<lastObject*64)
                try data.withUnsafeBytes { b in
                    let rows=b.bindMemory(to:SIMD4<Float>.self)
                    for i in stride(from:0,to:rows.count,by:4) {
                        let x=rows[i], y=rows[i+1], z=rows[i+2]
                        func valid(_ r:SIMD4<Float>) -> Bool {
                            abs(r.x)<20 && abs(r.y)<20 && abs(r.z)<20 && abs(r.w)<32768
                        }
                        guard valid(x), valid(y), valid(z) else { throw error }
                        let center=SIMD2(simd_dot(x,middle),simd_dot(z,middle))
                        let radius=SIMD2(simd_dot(simd_abs(x),size),simd_dot(simd_abs(z),size))+0.004
                        guard radius.max()<18 else { throw error }
                        let a=center-radius, b=center+radius
                        let index=Int32(plates.count)
                        plates.append(Plate(x:x,y:y,z:z,bounds:SIMD4(lowHalf:a,highHalf:b),shape:id))
                        for row in Int(floor(a.y/8))...Int(floor(b.y/8)) {
                            for col in Int(floor(a.x/8))...Int(floor(b.x/8)) {
                                cells[col+row*32768,default:[]].append(index)
                            }
                        }
                    }
                }
            }
            self.shapes=shapes
            self.plates=plates
            self.cells=cells
        }

        func surface(_ p:Point,above bed:Double) -> Double {
            guard let nearby=cells[RidgeGround.key(p)] else { return bed }
            var result=bed
            let u=Float(p.x), v=Float(p.y)
            for index in nearby {
                let plate=plates[Int(index)], b=plate.bounds
                if u<b.x || u>b.z || v<b.y || v>b.w { continue }
                let shape=shapes[plate.shape]
                // Subtract the query first. Transforming into large world
                // coordinates first would round off fine detail at the coast.
                let dx=Float(p.x-Double(plate.x.w)), dz=Float(p.y-Double(plate.z.w))
                let x=SIMD4<Float>(plate.x.x,plate.x.y,plate.x.z,-dx)
                let z=SIMD4<Float>(plate.z.x,plate.z.y,plate.z.z,-dz)
                let y=SIMD4<Float>(plate.y.x,plate.y.y,plate.y.z,0)
                withUnsafeTemporaryAllocation(of:SIMD3<Float>.self,capacity:shape.points.count) { projected in
                    for j in shape.points.indices {
                        let q=SIMD4(shape.points[j],1)
                        projected[j]=SIMD3(simd_dot(x,q),simd_dot(z,q),simd_dot(y,q))
                    }
                    var top = -Float.infinity
                    let f=shape.faces
                    for i in stride(from:0,to:f.count,by:3) {
                        let a=projected[f[i]],b=projected[f[i+1]],c=projected[f[i+2]]
                        let r=b.x*c.y-b.y*c.x, s=c.x*a.y-c.y*a.x, t=a.x*b.y-a.y*b.x
                        if min(r,s,t)<0 && max(r,s,t)>0 { continue }
                        let sum=r+s+t
                        if abs(sum)>1e-10 { top=max(top,(r*a.z+s*b.z+t*c.z)/sum) }
                    }
                    result=max(result,Double(plate.y.w)+Double(top))
                }
            }
            return result
        }
    }
}
