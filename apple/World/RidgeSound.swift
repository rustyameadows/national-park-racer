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
        var echo = 0.0

        func shared(with second:Self?) -> Self {
            guard let second else { return self }
            return Ambience(wind:(wind+second.wind)*0.5,leaves:(leaves+second.leaves)*0.5,
                            rain:(rain+second.rain)*0.5,flow:(flow+second.flow)*0.5,
                            shore:(shore+second.shore)*0.5,surf:(surf+second.surf)*0.5,
                            steam:(steam+second.steam)*0.5,echo:(echo+second.echo)*0.5)
        }
    }

    // Use one stereo bed even when two karts are far apart. The listener
    // follows the active seat after the first driver crosses the line.
    func roadAir(_ a:Point,_ b:Point?=nil,floor:Double = .infinity,
                 otherFloor:Double = .infinity) -> Ambience {
        let first=ambience(at:a,floor:floor)
        guard let b else { return first }
        let second=ambience(at:b,floor:otherFloor)
        return first.shared(with:second)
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
        case "SEQU","KICA","TIOG":
            let pass=manifest.code=="TIOG", grove=manifest.code=="SEQU"
            let stream=fade(streamDistance(p,level:contact.h),grove ? 51:113)
            let spray=manifest.code=="KICA" ? fade(simd_distance(p,[1523,1048]),149):0
            var lake=0.0
            if pass {
                for i in -2...2 {
                    for j in -2...2 {
                        let delta=Point(Double(i)*15,Double(j)*15)
                        if let level=lakeSurface(p+delta) {
                            lake=max(lake,fade(simd_length(delta)+abs(level-contact.h)*0.7,55))
                        }
                    }
                }
            }
            let summit=grove ? fade(simd_distance(p,[-192,1881]),236):0
            let sheltered=grove && simd_distance(p,[159.54,968.15])<2.4 && altitude<2.45
            let canopy=grove ? (1-summit):pass ? 0.69*fade(contact.h+416,450):0.87
            air.flow=max(0.56*stream,0.95*spray)
            air.shore=0.29*lake
            air.leaves=flight*canopy*max(0,1.14-0.95*lake-0.25*stream)
            air.wind=1.53-(0.19+0.829*canopy)*flight
            if !grove { air.echo=flight*reflection(at:p,level:contact.h) }
            if sheltered { air.rain*=0.17; air.wind*=0.35; air.echo=max(air.echo,0.54) }
        case "DIAB","DECP","EBEY":
            // Read the same basins as the tyres. A bridge can sound wet
            // underneath even when both karts are on the dry deck.
            let alpine=manifest.code=="DIAB"
            let pass=manifest.code=="DECP"
            var salt=0.0,water=0.0
            for i in -2...2 {
                for j in -2...2 {
                    let offset=Point(Double(i),Double(j))*16
                    guard let level=lakeSurface(p+offset) else { continue }
                    let d=simd_length(offset)+max(0,contact.h-level)*0.45
                    if !alpine && level<1.45 { salt=max(salt,fade(d,66)) }
                    else { water=max(water,fade(d,55)) }
                }
            }
            let open=max(salt,water,contact.structure==1 ? 0.82:0)
            let treeline=alpine ? fade(contact.h-584,362):1
            let leaves=(alpine || pass ? 1.06:0.34)*treeline*(1-0.94*open)
            air.leaves=leaves*flight
            air.wind=1.46-(0.42+0.41*leaves-0.31*salt)*flight
            air.shore=max(0.33*water,0.24*salt)
            air.surf=(pass ? 0.46:0.61)*salt
            if alpine {
                air.flow=0.54*fade(simd_distance(p,[-1549,-836]),177)
            } else if pass {
                let channel=max(fade(simd_distance(p,[-696,-518]),301),
                                fade(simd_distance(p,[-751,-801]),158))
                air.flow=0.37*channel*(0.32+0.68*salt)
            }
            if floor.isFinite && contact.structure != 1 {
                let deck=sample(p)
                if deck.structure==1 && floor<deck.h-landscapeDepth {
                    air.rain*=0.18
                    air.wind*=0.55
                }
            }
        case "GOOS","VALL","MOKI","NABR":
            // Height is relative to the 1,500 m datum. A camera 300 m
            // above the water cannot hear the river through the lip.
            let y=contact.h
            let channel=fade(streamDistance(p,level:y),162)
            let junipers=fade(376-y,213)*fade(p.y+10090,12900)
            let green=max(0.76*channel,junipers)
            let openRim=fade(7410-p.y,3480)*fade(24-y,143)
            let cliff=fade(simd_distance(p,[147,44]),1220)*fade(380-y,280)
            let walls=reflection(at:p,level:y)
            let roof=flightSpace(p,eye:y+1.65+altitude).roof.isFinite
            let sheltered=roof ? flight:0
            air.rain=1-0.81*sheltered
            air.echo=flight*max(roof ? 0.94:0,walls)
            air.flow=0.47*channel
            air.shore=0.15*channel*channel
            air.leaves=(0.068+0.95*green)*flight
            let speed=1.03+0.49*openRim+0.52*cliff-0.54*green-0.73*walls-0.34*sheltered
            air.wind=1.54+(max(0.12,speed)-1.54)*flight
        case "AMPH":
            // Ponderosa on the western plateau, open air over the breaks.
            let woods=fade(84-contact.h,143)*fade(p.x+120,470)
            air.leaves=0.14+woods*1.08*flight
            air.wind=1.36-0.87*woods*flight
        case "HOGB","LCYN","BURR":
            // All three maps share a frame. Keep the ears on the actual
            // channel as the kart crosses a bridge or the camera gains height.
            let y=contact.h
            let stream=fade(streamDistance(p,level:y),108)
            let lower=simd_distance(SIMD3(p.x,y,p.y),[-16977,-176.6,5054])
            let upper=simd_distance(SIMD3(p.x,y,p.y),[-19756,-62.2,2178])
            let spray=max(fade(lower,171),fade(upper,121))
            air.flow=max(0.32*stream,0.73*spray)
            air.shore=0.16*spray
            let camp=fade(simd_distance(p,[422,-5137]),132)
            let walls=reflection(at:p,level:y)
            air.echo=walls*flight
            let ridge=fade(simd_distance(p,[-16497,4887]),909)
            let trees=max(stream,fade(simd_distance(p,[-17532,-2922]),1440))
            air.leaves=(0.084+1.03*trees)*flight
            let open=1.01+0.58*ridge-0.38*trees-0.54*camp-0.79*walls
            air.wind=1.54+(max(0.16,open)-1.54)*flight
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

    /// Late reflections from opposing walls. Cliffs on just one side
    /// (the Hogback, Fold and overlooks) keep an open sound. The little
    /// walk-in Singing Canyon grotto is narrower than the height grid.
    func reflection(at p: Point, level: Double) -> Double {
        let sierra=manifest.code=="KICA" || manifest.code=="TIOG"
        guard canyonCountry || sierra || manifest.code=="HOGB" || manifest.code=="LCYN" || manifest.code=="BURR",
              level.isFinite else { return 0 }
        let land=area(p)
        func side(_ delta: Point) -> Double {
            let near=land.earth(p+delta*24).height-level
            let far=land.earth(p+delta*68).height-level
            return max(0,min(1,max((near-5)/18,(far-13)/39)))
        }
        var pair=0.0
        for dir:Point in [[1,0],[0,1],[0.7071,0.7071],[0.7071,-0.7071]] {
            pair=max(pair,min(side(dir),side(-dir)))
        }
        if canyonCountry || sierra { return 0.64*pair }
        let a=Point(-6476,1119), ray=Point(-48,-61)
        let u=min(1,max(0,simd_dot(p-a,ray)/simd_length_squared(ray)))
        let gap=simd_distance(p,a+ray*u)
        let room=max(0,min(1,(16-gap)/11,(level+151)/8,(-121-level)/9))
        return max(0.46*pair,room*room*(3-2*room))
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
