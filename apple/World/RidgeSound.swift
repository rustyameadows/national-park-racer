import simd

extension RidgeGround {
    /// Environmental gains follow the listener over land, water and vents.
    /// The listener can leave the vehicle behind with the free camera.
    struct Ambience: Sendable {
        var wind = 1.0
        var leaves = 1.0
        var rain = 1.0
        var flow = 0.0
        var shore = 0.0
        var surf = 0.0
        var steam = 0.0
    }

    // Use one stereo bed even when two karts are far apart. The listener
    // follows the active seat after the first driver crosses the line.
    func roadAir(_ a:Point,_ b:Point?=nil,floor:Double = .infinity,
                 otherFloor:Double = .infinity) -> Ambience {
        let first=ambience(at:a,floor:floor)
        guard let b else { return first }
        let second=ambience(at:b,floor:otherFloor)
        return Ambience(wind:(first.wind+second.wind)*0.5,leaves:(first.leaves+second.leaves)*0.5,
                        rain:(first.rain+second.rain)*0.5,flow:(first.flow+second.flow)*0.5,
                        shore:(first.shore+second.shore)*0.5,surf:(first.surf+second.surf)*0.5,
                        steam:(first.steam+second.steam)*0.5)
    }

    func ambience(at p:Point, floor:Double, altitude:Double = 0) -> Ambience {
        func fade(_ distance:Double, _ range:Double) -> Double {
            let t = min(1,max(0,1-distance/range))
            return t*t*(3-2*t)
        }
        let flight = fade(altitude,74)
        let land = area(p)
        let contact = sample(p,cap:floor+0.25)
        if contact.structure == 2 && altitude < 5 {
            return Ambience(wind:0.12,leaves:0.05,rain:0.08)
        }
        let exposure = max(1-flight, fade(350-contact.h,180))
        var air = Ambience(wind:1+0.54*exposure,leaves:1-0.84*exposure)
        guard flight>0, land.gap(p)>0 else { return air }

        // A small ring of taps follows the actual shore, island and stream
        // channels. A bridge hears the river below but stays dry on top.
        if manifest.code == "ABBT" || manifest.code == "SMKY" {
            let lake = manifest.code == "ABBT"
            for i in -3...3 {
                for j in -3...3 {
                    let offset = Point(Double(i),Double(j)) * (lake ? 10.0 : 4.0)
                    let bed = land.earth(p+offset)
                    guard bed.kind == (lake ? 80:81) else { continue }
                    let d = simd_length(offset)+max(0,contact.h-bed.height-1)
                    if lake { air.shore = max(air.shore,0.24*fade(d,45)) }
                    else { air.flow = max(air.flow,0.146*fade(d,19)) }
                }
            }
        }
        if manifest.code == "SMKY" {
            // P2, P3 and HO216 in smokies/observations.json, relative to
            // the district origin, with the northing axis flipped.
            let falls = min(simd_distance(p,[312.82,-433.00]),simd_distance(p,[8383.67,1542.61]))
            let wheel = simd_distance(p,[-27654.95,10423.49])
            air.flow = max(air.flow,0.49*fade(falls,105),0.26*fade(wheel,76))
        }
        switch manifest.code {
        case "BALD":
            air.flow=0.37*fade(streamDistance(p,level:contact.h),184)
            air.leaves=1.21
            air.wind=0.41+0.41*exposure
        case "MEND","PSUR","LEOC":
            // Use fixed 16 m posts. Moving a grid with the listener made
            // the nearest water tap appear and disappear along the cliffs.
            // Height uses some of the range before we reach the shore.
            let radius=max(0,197-0.69*max(0,contact.h))
            var nearest=radius*radius
            if radius>0 {
                let x=(p.x/16).rounded()*16, z=(p.y/16).rounded()*16
                let count=Int(ceil(radius/16))
                for i in -count...count {
                    let u=x+Double(i*16)
                    if (u-p.x)*(u-p.x)>=nearest { continue }
                    for j in -count...count {
                        let q=Point(u,z+Double(j*16))
                        let d=simd_distance_squared(p,q)
                        if d>=nearest { continue }
                        let sample=land.earth(q)
                        if sample.kind==80 || sample.height<0.78 { nearest=d }
                    }
                }
            }
            let sea=fade(nearest.squareRoot()+197-radius,197)
            air.surf=0.67*sea
            air.shore=0.29*sea
            air.wind=0.72+0.51*sea
            air.leaves=(manifest.code=="LEOC" ? 0.92:0.46)*(1-sea)
            air.flow=0.19*fade(streamDistance(p,level:contact.h),96)
            // Test the actual deck footprint. PCH and the beach road cross
            // at the same coordinates, including in a two-player race.
            if manifest.code=="LEOC", floor.isFinite, contact.structure != 1 {
                let deck=sample(p)
                if deck.structure==1 && floor<deck.h-landscapeDepth {
                    air.rain*=0.22
                    air.wind*=0.48
                }
            }
        case "WACA":
            let rim=fade(simd_distance(p,[-257,1860]),315)
            air.wind=0.64+0.65*rim
            air.leaves=1.18-0.36*rim
        case "BONI","WUPA":
            // Identical listener gains on either side of a saved trip.
            let forest=fade(80-contact.h,475)
            air.leaves=0.12+0.94*forest
            air.wind=1.34-0.65*forest
        case "GRCA":
            // Use position, independent of the timer. Wind rises just
            // outside the pines for a free camera and both local seats.
            let grandview=fade(simd_distance(p,[-2015,2848]),172)
            let point=max(grandview,fade(simd_distance(p,[3712,2120]),125),
                          fade(simd_distance(p,[10157,-928]),120),
                          fade(simd_distance(p,[12581,-2149]),165))
            let ledge=max(point,fade(contact.h+531,564))
            air.wind=0.59+0.94*ledge
            air.leaves=1.12-0.98*ledge
        case "BOQU","CHIS","ROSS","ELEN":
            // The road crosses from scrub to oak and pinyon, then
            // descends to the Rio Grande. Use the actual wet channel.
            let woods=fade(875-contact.h,547)
            air.wind=1.26-0.47*woods
            air.leaves=0.17+0.78*woods
            if contact.h < -43 {
                for i in -4...4 {
                    for j in -4...4 {
                        let offset=Point(Double(i),Double(j))*9
                        let wet=land.earth(p+offset)
                        guard wet.kind==80 else { continue }
                        let d=simd_length(offset)+max(0,contact.h-wet.height-1.2)
                        air.flow=max(air.flow,0.29*fade(d,49))
                        air.shore=max(air.shore,0.18*fade(d,24))
                        air.leaves=max(air.leaves,0.76*fade(d,67))
                    }
                }
            }
        case "AKAK":
            let primary=simd_distance(p,[-785,305])
            let secondary=simd_distance(p,[-510,-142])
            air.flow=max(0.56*fade(primary,456),0.42*fade(secondary,311))
            air.leaves=1.20
            // Include both boardwalks even where the deck itself is dry.
            for i in -2...2 {
                for j in -2...2 {
                    let delta=Point(Double(i),Double(j))*4
                    if land.earth(p+delta).kind==81 { air.flow=max(air.flow,0.22*fade(simd_length(delta),15)) }
                }
            }
        case "HILO","HAVO","COCR":
            let bay=manifest.code=="HILO"
            let level=contact.h+manifest.utm.z
            if !bay {
                air.leaves=0.15+0.65*fade(1150-level,420)
                air.wind=1.27+0.16*exposure
                if level > 1090 {
                    let vents: [Point] = [[-7096,-9113],[-7156,-9131],[-7024,-8989],[-7057,-9018]]
                    for vent in vents {
                        air.steam = max(air.steam,0.253*fade(simd_distance(p,vent),66))
                    }
                }
            }
            // Trace the measured shoreline. A rock ledge high above the
            // Pacific hears surf. A dry caldera above it stays quiet.
            if level<90 {
                for i in -4...4 {
                    for j in -4...4 {
                        let offset=Point(Double(i),Double(j))*(bay ? 9:23)
                        guard land.earth(p+offset).kind==80 else { continue }
                        let range=simd_length(offset)+max(0,level*0.66)
                        if bay {
                            air.shore=max(air.shore,0.30*fade(range,49))
                        } else {
                            air.surf=max(air.surf,0.52*fade(range,156))
                        }
                    }
                }
            }
        default: break
        }
        air.flow *= flight
        air.shore *= flight
        air.surf *= flight
        air.steam *= flight
        return air
    }

    /// Contact 3 is the unsealed vehicle road in the Texas survey.
    /// Reuse the gravel sound without changing traction or wheel height.
    func rollingSurface(_ kind:UInt8) -> UInt8 {
        kind == 3 && manifest.areas.first?.pitch == 16 ? 1:kind
    }

    /// The same road, rough ground, wash and powder gains as breeze.gd.
    /// Each seat calls this on its own contact, even across a split finish.
    static func tires(kind:UInt8, phenomenon:Int, speed:Double, airborne:Bool) -> SIMD4<Double> {
        guard !airborne else { return .zero }
        let rate = min(1,abs(speed)/13.5)
        let t = min(1,abs(speed)/0.93)
        let power = t*t*(3-2*t)
        if phenomenon == 2 { return [0,0,0,power*(0.071+0.033*rate)] }
        if phenomenon == 1 || phenomenon == 6 || kind == 4 { return [0,0,power*(0.051+0.069*rate),0] }
        if kind == 0 || kind == 1 || kind == 6 { return [0,power*(0.072+0.059*rate),0,0] }
        return [power*(0.049+0.063*rate),0,0,0]
    }
}
