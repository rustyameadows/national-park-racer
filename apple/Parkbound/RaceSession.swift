import Foundation
import simd

enum RaceMode: Equatable, Sendable { case race, watch, timeTrial }
enum RaceRules: Int, CaseIterable, Sendable { case full, boosts, driving }

enum RaceItem: Int, CaseIterable, Sendable {
    case canopy, firefly, gust, stone, weed, aurora, sun

    var name: String {
        ["Canopy", "Firefly Trail", "Gust", "Stone Skipper", "Tumbleweed", "Aurora Run", "Sunburst"][rawValue]
    }
    var sound: String {
        ["canopy", "firefly", "gust", "stone", "weed", "aurora", "sun"][rawValue]
    }
}

struct RacePickup {
    let id: Int
    let station, lane: Double
    let position: SIMD3<Float>
    let model: simd_float4x4
    var ready = true
    var age = 100.0
    var owner = -1
    var award: RaceItem?
}

struct RaceEffect {
    let kind: RaceItem
    let position: SIMD3<Float>
    let model: simd_float4x4
    let age, duration: Double
    let owner: Int
    let trail: Bool
}

struct RaceHUD {
    var remainingMetres: Double?
    var section: String?
    var isStage: Bool { remainingMetres != nil }
    var lap = 1, place = 1, total = 1, boosts = 1, countdown = 3
    var elapsed = 0.0, drift = 0.0, boost = 0.0, progress = 0.0, speed = 0.0
    var finished = false, watching = false, usedAutomatic = false
    var laps = [Double]()
    var bank = 1.0, drafting = false, driftLevel = 0, go = false
    var bestLap: Double? { laps.min() }
    var nextTurn = 0.0, gear = 1, kph = 0.0
    var rules: RaceRules = .boosts
    var item: RaceItem?, effect: RaceItem?
    var effectLeft = 0.0, effectDuration = 0.0
    var target: Int?
    var pickups = 0, uses = 0, hits = 0, blocks = 0, stunned = false
}

struct RaceKart {
    let driver: Int
    let position: SIMD3<Float>
    let model: simd_float4x4
    let pose: PBPose
    let heading: Float
    let station: Double
    let lane: Double
    let speed: Double
    let visible: Bool
    let path: Int

    /// The physical heading excludes an item's spin, which is baked into
    /// the model. Blend them separately so a hit never whips the camera.
    fileprivate func interpolated(from old: RaceKart, fraction t: Double) -> RaceKart {
        guard old.driver == driver, old.visible == visible else { return self }
        let a = Float(t)
        let p = old.position + (position - old.position) * a
        func mix(_ x: Double, _ y: Double) -> Double { x + (y-x)*t }
        func rotation(_ m: simd_float4x4) -> simd_quatf {
            let (x,y,z,_) = m.columns
            let r = simd_float3x3(SIMD3(x.x,x.y,x.z),SIMD3(y.x,y.y,y.z),SIMD3(z.x,z.y,z.z))
            return simd_quatf(r * (1 / castScale))
        }
        let q = simd_slerp(rotation(old.model),rotation(model),a)
        let (x,y,z) = simd_float3x3(q).columns
        let m = simd_float4x4(SIMD4(x*castScale,0),SIMD4(y*castScale,0),SIMD4(z*castScale,0),SIMD4(p,1))
        let yaw = old.heading + remainder(heading-old.heading,2 * .pi)*a
        let prior = old.pose
        // Event flags and integer counters stay on the simulation clock.
        var frame = pose
        frame.x = Double(p.x); frame.y = Double(p.y); frame.z = Double(p.z)
        frame.heading = Double(yaw)
        frame.pitch = mix(prior.pitch,pose.pitch)
        frame.roll = mix(prior.roll,pose.roll)
        frame.speed = mix(old.speed,speed)
        frame.steer = mix(prior.steer,pose.steer)
        frame.charge = mix(prior.charge,pose.charge)
        frame.lift = mix(prior.lift,pose.lift)
        frame.floorY = mix(prior.floorY,pose.floorY)
        frame.distance = mix(old.station,station)
        frame.spinDistance = mix(prior.spinDistance,pose.spinDistance)
        frame.verticalSpeed = mix(prior.verticalSpeed,pose.verticalSpeed)
        return RaceKart(driver:driver,position:p,model:m,pose:frame,heading:yaw,station:frame.distance,
                        lane:mix(old.lane,lane),speed:frame.speed,visible:visible,path:path)
    }
}

// All physics, AI decisions, contacts and checkpoint tests use the same clock.
// Rendering can sample more or less frequently without resampling controls mid-tick.
private let tick = 1.0 / 60.0
private let castScale: Float = 1.62 / 0.62
private let countdownTicks = 171
private let nose = 1.21
private let laneLimit = 4.28
private let boostDuration = 1.38

// In a steady turn the original 60 Hz follow camera trails the kart by
// dt / (exp(9.5 * dt) - 1) seconds. Keep that angle, but integrate the
// heading between the two poses so a 30 Hz draw doesn't cut the corner.
// Explore and player-controlled orbit use their own unchanged inputs.
struct RacePan {
    private static let rate = 120 * expm1(9.5 / 60.0)
    private var heading: Double
    private var velocity = 0.0

    init(_ yaw: Float) { heading = Double(yaw) }

    mutating func advance(_ yaw: Float, to next: Double, dt: Double) -> Float {
        guard dt.isFinite, dt > 0 else { return yaw }
        let rate = Self.rate
        let error = remainder(heading - Double(yaw), 2 * .pi)
        let turn = remainder(next - heading, 2 * .pi)
        heading = next
        // Exact critically damped response to a linear change in heading.
        // Unwrap both angles locally so crossing ±π takes the short way.
        let z = rate * dt
        let decay = exp(-z)
        let response = -expm1(-z) - z * decay
        let step = error * response + velocity * dt * decay
            + turn * (1 + decay + 2 * expm1(-z) / z)
        velocity = ((1 - z) * velocity + rate * z * error) * decay + turn * response / dt
        return Float(remainder(Double(yaw) + step, 2 * .pi))
    }
}

// Apply the impulse to the lens only. The race, the boost meter and the
// exhaust react on the original tick. The exact critically damped response
// avoids a single-frame zoom when boosts chain or a collision cuts speed.
private struct ChaseLens {
    private static let rate = 22.0
    private static let decay = exp(-rate * tick)
    private var previous = 0.0, value = 0.0, velocity = 0.0

    mutating func advance(speed: Double, boost: Double) {
        let target = min(0.095, speed * 0.002) + boost * 0.025
        previous = value
        let delta = value - target
        let travel = (velocity + Self.rate * delta) * tick
        value = target + (delta + travel) * Self.decay
        velocity = (velocity - Self.rate * travel) * Self.decay
    }

    func sample(_ fraction: Double) -> Float {
        Float(previous + (value - previous) * fraction)
    }
}
private let grid = [4, 2, 3, 0, 1, 5, 6, 7, 8, 9, 10, 11]

private func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(high, max(low, value))
}

private func ease(_ low: Double, _ high: Double, _ value: Double) -> Double {
    let t = clamp((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)
}

private func approach(_ value: Double, _ target: Double, _ rate: Double) -> Double {
    value + clamp(target - value, -rate * tick, rate * tick)
}

// Top speed, acceleration, steering bite and drift charge in cast order.
private let tune: [SIMD4<Double>] = [
    .init(1, 1, 1, 1), .init(0.982, 1.16, 1.07, 0.992), .init(1.027, 0.89, 0.94, 1.018),
    .init(0.984, 1.075, 1.09, 1.03), .init(1.007, 0.952, 1.014, 1.045), .init(1.033, 0.885, 0.958, 0.94),
    .init(0.994, 1.045, 1.10, 1.01), .init(0.987, 1.015, 1, 1.14), .init(0.978, 1.13, 0.975, 1.105),
    .init(0.999, 1.09, 0.976, 1.065), .init(1.005, 0.995, 1.055, 0.975), .init(1.021, 0.955, 0.98, 0.935)
]

private struct Controls {
    var gas = 0.0, brake = 0.0, steer = 0.0
    var slide = false, hop = false, burst = false
    var reverse = false
    var targetLane: Double?
    var following = false
    var fork = false
}

/// A held control and a queued edge have different lifetimes. Each local
/// seat keeps both so a sub-tick tap survives a 120 Hz render frame.
private struct SeatInput {
    var input = PBInput()
    var hop = false, boost = false, item = false
    private var reverseTime = 0.0
    var boostUntil = -1.0, itemUntil = -1.0

    mutating func sample(_ next: PBInput) {
        if input.jump == 0 && (next.jumpPressed != 0 || next.jump != 0) { hop = true }
        if next.boostPressed != 0 || (next.boost != 0 && input.boost == 0) { boost = true }
        if next.itemPressed != 0 { item = true }
        input = next
    }

    mutating func consume(keepBoost: Bool = false) {
        hop = false
        item = false
        if !keepBoost { boost = false }
    }

    mutating func controls(speed: Double) -> Controls {
        let brake = input.brake.isFinite ? clamp(input.brake, 0, 1) : 0
        let gas = input.throttle.isFinite ? clamp(input.throttle, 0, 1) : 0
        let steer = input.steer.isFinite ? clamp(input.steer, -1, 1) : 0
        let selecting = input.brakeOnly == 0 && gas == 0 && brake > 0.05 && speed <= 0.12
        reverseTime = selecting ? reverseTime + tick : 0
        let reverse = selecting && (speed < -0.02 || reverseTime >= 0.22)
        return Controls(gas: brake > 0 ? 0 : gas, brake: brake, steer: steer,
                        slide: input.jump != 0, hop: hop, burst: boost, reverse: reverse)
    }
}

private struct RaceGrip {
    let friction: Double
    let cornerLoss: Double

    init(damp: Double = 0, frost: Double = 0, grit: Double = 0) {
        let wet = damp.isFinite ? clamp(damp, 0, 1) : 0
        let snow = frost.isFinite ? clamp(frost, 0, 1) : 0
        let dust = grit.isFinite ? clamp(grit, 0, 1) : 0
        friction = 1 - 0.16 * wet - 0.31 * snow - 0.06 * dust
        cornerLoss = 0.05 * wet + 0.115 * snow
    }
}

private struct Transmission {
    private static let up = [12.0, 23, 33, 41, 47.3]
    private static let down = [10.0, 21, 30.85, 39.05]
    private static let pull = [13.1, 10.35, 7.52, 4.87, 3.16]
    private static let end = [11.62, 8.42, 5.96, 3.85, 1.96]
    var gear = 0, shift = 0.0, upshift = false
    var draft = 0.0, exit = 0.0

    mutating func power(_ speed: Double, tune: SIMD4<Double>, airborne: Bool) -> Double {
        shift = max(0, shift - tick)
        if shift <= 0 && !airborne {
            if gear < 4 && speed >= Self.up[gear] {
                gear += 1
                upshift = true
                shift = 0.19
            } else if gear > 0 && speed < Self.down[gear - 1] {
                gear -= 1
                upshift = false
                shift = 0.19
            }
        }
        let low = gear == 0 ? 0 : Self.up[gear - 1]
        let revs = clamp((speed - low) / (Self.up[gear] - low), 0, 1)
        let wind = Self.pull[gear] + (Self.end[gear] - Self.pull[gear]) * revs
        let response = tune.y + (1 + (tune.x - 1) * 2.1 - tune.y) * ease(23, 45, speed)
        return wind * response * (1 - (upshift ? 0.31 : 0.12) * sin(.pi * shift / 0.19))
    }

    mutating func slipstream(_ following: Bool, clear: Bool) -> Double {
        if !clear {
            exit = 0
            draft = approach(draft, 0, 4)
        } else if following {
            exit = 0.74 * draft
            draft = approach(draft, 1, 1.34)
        } else if exit > 0 {
            exit -= tick
        } else {
            draft = approach(draft, 0, 0.585)
        }
        return ease(0, 1, draft)
    }
}

private struct Car {
    let driver: Int, gridSlot: Int
    var badge = BadgeState()
    var station: Double, lane: Double, intention: Double
    var speed = 0.0, lateral = 0.0, turnIn = 0.0, slip = 0.0, steer = 0.0
    var spin = 0.0, hop = 0.0, lift = 0.0, cooldown = 0.0, landing = 0.0
    var drift = 0.0, side = 0.0, work = 0.0, pending = 0.0, straightTime = 0.0
    var stage = 0, kickLevel = 0, kick = 0.0, boost = 0.0, bank = 1.0
    var boostStrength: Double { min(1, max(boost / boostDuration, kick / 1.06)) }
    var loaded = 0.0, quality = 1.0, engine = 0.0, impact = 0.0
    var gearbox = Transmission()
    var nextMark = 0, lapStart = 0.0, finish = Double.infinity
    var laps = [Double]()
    var ai = Controls(), nextDecision = 0, commitUntil = 0, passLane = 0.0
    var path = 0, rampLift = 0.0

    init(driver: Int, slot: Int, back: Bool) {
        self.driver = driver
        gridSlot = slot
        station = -4.2 - 3.4 * Double(slot / 2) - (back ? 1.25 : 0)
        lane = slot.isMultiple(of: 2) ? -1.9 : 1.9
        intention = lane
    }

    mutating func score(from previous: Double, route: RaceRoute, time: Double) {
        let line = route.length * Double(nextMark) / 8
        let old = previous + nose, now = station + nose
        guard old < line, now >= line else { return }
        defer { nextMark += 1 }
        guard nextMark.isMultiple(of: 8) else { return }
        let crossing = time - tick + tick * (line - old) / (now - old)
        if nextMark > 0 {
            laps.append(crossing - lapStart)
            if laps.count == route.lapCount { finish = crossing }
        }
        lapStart = crossing
    }

    mutating func propulsion(_ input: Controls, bend: Double, loose: Double, setup: SIMD4<Double>,
                             powered: Bool, now: Double) {
        boost = max(0, boost - tick)
        kick = max(0, kick - tick)
        cooldown = max(0, cooldown - tick)
        landing = max(0, landing - 4 * tick)
        if powered && input.burst && bank >= 1 {
            bank -= 1
            boost += boostDuration
            badge.spent = now
        }
        if input.hop && cooldown == 0 && speed > 4 && hop == 0 && path != 2 {
            lift = 3.34
            cooldown = 0.67
        }
        if !input.slide || speed <= 7 || path == 2 {
            side = 0
        } else if side == 0 {
            if input.targetLane != nil { side = bend < 0 ? -1 : 1 }
            else if abs(input.steer) > 0.11 { side = input.steer < 0 ? -1 : 1 }
        }
        let sliding = side != 0
        drift = approach(drift, sliding ? 1 : 0, sliding ? 4.95 : 3.83)
        guard powered, badge.aurora <= now, badge.stagger <= now else {
            stage = 0
            work = 0
            pending = 0
            kick = 0
            return
        }
        straightTime += tick
        if straightTime > 0.34 { work = 0; stage = 0 }
        if loose > 0.18 || impact > 0.22 || speed < 7 {
            stage = 0
            work = 0
            pending = 0
        } else if !sliding {
            if stage > 0 && hop < 0.02 && input.brake == 0 {
                kick = [0.36, 0.68, 1.06][stage - 1]
                kickLevel = stage
            }
            bank = min(3, bank + pending)
            pending = 0
            work = 0
            stage = 0
        } else if side * bend > 0.19 && hop < 0.02 {
            straightTime = 0
            let turn = abs(bend), rate = setup.w * ease(7, 17, speed)
            work += tick * rate * (0.67 + 0.53 * ease(0.19, 0.85, turn))
            if stage < 3 && work >= [0.29, 0.69, 1.16][stage] { stage += 1 }
            if turn > 0.32 && boost == 0 {
                let credit = (1.09 + 0.20 * ease(0.87, 1, turn)) * rate * turn
                pending += tick * credit * (0.48 + 0.52 * ease(0.32, 0.94, turn))
            }
        }
        if input.brake > 0 { kick = 0 }
        if boost == 0 && hop < 0.02 && rampLift == 0 && bank < 3 {
            if input.gas >= 0.999 && loose < 0.14 && impact < 0.22 {
                bank += tick * ease(5, 16, speed) / [5.5, 8.0, 12.0][Int(bank)]
            }
            if input.following && !sliding && speed > 5 && input.brake < 0.5 { bank += tick * 0.263 }
            bank = min(3, bank)
        }
    }

    mutating func drive(_ input: Controls, route: RaceRoute, time: Double, rules: RaceRules, weather: RaceGrip) {
        let now = time - Double(countdownTicks) * tick
        let guided = badge.aurora > now, stunned = badge.stagger > now, blown = badge.blown > now
        let setup = tune[driver], bend = route.bend(station + 3, path: path)
        var loose = ease(3.31, 4.95, abs(lane))
        let corner = abs(bend)
        let start = route.wrapped(station)
        let sample = route.branch(station, path: path)
        var width = TunnelLog.lane(route,station,laneLimit), line = route.limit(station + 1)
        if let sample {
            let gps = Double(sample[4])
            width += ((path == 1 ? 2.5 : 2.29) - width) * ease(0, 24, start - route.branches[path - 1].start)
            loose = ease(1.96, 2.7, abs(lane))
            if path == 1 {
                line = 29.4
                loose = max(loose, 0.19 + 0.81 * ease(630, 644, gps) * (1 - ease(681, 690, gps)))
            } else if gps < 977 {
                line = 42
            }
        }
        propulsion(input, bend: bend, loose: loose, setup: setup, powered: rules != .driving, now: now)
        let tow = gearbox.slipstream(input.following, clear: speed > 8 && input.brake < 0.1 && loose < 0.26)
        let straight = ease(22, 40.5, line)
        let apex = ease(0.16, 0.82, corner)
        let bite = 0.31 * (setup.z - 1) + 0.23 * (setup.y - 1)
        let bias = (setup.x - 1) * straight * (1 - apex) + bite * apex
        let top = 47.3 * setup.x
        let cruise = min(top, line * (1.02 + (47.3 / 40.5 - 1.02) * straight) * (1 + bias))
        let limit = cruise * (1 - weather.cornerLoss * corner)
        let push = ease(0.99, 1.47, speed / max(9, limit)) * corner
        let scrub = ease(2.8, 7.2, abs(lateral)) * (1 - drift * 0.49)
        let fit = (1 - 0.82 * ease(0.55, 3.25, abs(lane - bend * 1.97))) * (1 - scrub * 0.85) * (1 - loose)
        quality = approach(quality, fit, fit < quality ? 4.4 : 2.35)
        let clean = loose < 0.18 && impact < 0.22 && scrub < 0.78
        let load = clean ? ease(0.90, 0.995, input.gas) * ease(10, 24, speed) : 0
        loaded = approach(loaded, load, load > loaded ? 0.54 : 4.8)
        let flowing = loaded * (0.42 + 0.58 * quality)
        let allowance = (0.75 + 4.85 * quality + 1.28 * drift * quality + 3.45 * flowing) * (1 - straight)
        let out = 2.75 * flowing * (1 - straight) * ease(0.12, 0.75, corner)
        let carry = max(out, min(allowance, max(0, speed - limit) * (0.90 + 0.069 * flowing)))
        let attack = tow * ease(0.81, 0.995, input.gas)
        let kickSpeed = kick > 0 ? [4.3, 6.7, 9.25][kickLevel - 1] : 0
        var burst = max(kickSpeed, badge.wake > now ? 4.45 : 0)
        if badge.firefly > now { burst = max(burst, 8.8) }
        if badge.gust > now { burst = max(burst, 8.4) }
        if boost > 0 { burst = 10.35 + min(burst * 0.19, 1.65) }
        if guided { burst = 26 }
        if stunned { burst = 0 }
        let shelter = attack * (3.95 - 0.94 * apex) * (1 - 0.80 * ease(0, 10.35, burst))
        let pace = min(top - limit, carry + drift * (0.32 + 1.86 * corner)) + shelter
        let gravity = Double(route.facing(station, path: path).columns.2.y) * 13.4
        let cap = min(burst, line * (guided ? 0.72 : 0.236) + 1.2)
        let target = (limit + pace + cap) * (1 - loose * (guided ? 0.08 : boost > 0 ? 0.14 : 0.32)) + gravity * 0.36
        engine = approach(engine, input.gas, input.gas > engine ? 5.9 * setup.y : 11)
        var pull = gearbox.power(speed, tune: setup, airborne: hop > 0) + out * 0.83
        pull += attack * 2.13 * ease(15, 32, speed)
        let roll = -3.92 - 0.265 * max(0, speed)
        let drag = roll * (1 - ease(0.1, 0.89, input.gas)) * ease(0, 16, speed)
        var force = input.gas > 0 ? drag + (pull - drag) * engine : roll
        if burst > 0 {
            let surge = pull + 7.9 + 10.7 * ease(22, 40, speed)
            let response = boost > 0 ? sqrt(setup.y) : kick > 0 ? 0.44 + 0.122 * Double(kickLevel) : 0.9
            force = max(force, guided ? 50 : surge * response)
        } else if input.gas > 0 && input.gas < 1 {
            let cruise = target * (1 - (0.42 + 0.13 * straight) * (1 - input.gas))
            force = min(force, max(roll, (cruise - speed) * 3))
        }
        if stunned { force = min(force, -1.8) }
        if blown { force = min(force, 2.8) }
        if input.brake > 0 { force = roll + (-40 - roll) * input.brake }
        force = min(force, max(-35, (target - speed) * (burst > 0 ? 5.35 : 2.45 + 0.70 * apex)))
        if rampLift > 0 {
            force = 0
        } else if hop > 0 {
            force = gravity
        } else {
            force *= clamp(1.055 - 0.145 * corner - 0.32 * loose - 0.11 * push, 0.48, 1)
            force *= weather.friction + (1 - weather.friction) * (force < 0 ? 0.20 : 0.43)
            force += gravity - (scrub * 2.95 + (1 - quality) * corner * 4.8) * ease(13, 36, speed)
        }
        let backing = input.reverse && input.brake > 0 && path != 2 && hop <= 0.001
        if speed < 0 || (backing && speed <= 0.12) {
            let grip = max(0.27, (1 - 0.43 * loose - 0.19 * drift) * weather.friction)
            speed = approach(speed, backing ? -4.9 * input.brake : 0, backing ? 8.8 * grip : 14)
        } else if speed < 0.02 && input.gas == 0 && burst == 0 { speed = 0 }
        else { speed = clamp(speed + force * tick, 0, 73) }
        impact = max(0, impact - tick)
        let rolloff = speed < 0 ? ease(0, 4.9, -speed) : ease(0, 7.5, speed)
        var desired: Double
        if let aim = input.targetLane {
            intention = approach(intention, aim, 7.2)
            desired = clamp((intention - lane) * 3.6, -6.38, 6.38)
            desired -= bend * (0.32 + drift * 0.8 + loose + push * 1.6)
        } else {
            let lock = 8.9 - 1.9 * ease(14, 41, speed)
            desired = input.steer * (0.74 + 0.26 * abs(input.steer)) * lock * (1 - 0.23 * drift)
            desired += drift * side * (1.79 + 2.8 * input.brake)
            desired -= bend * (2.78 - 1.25 * drift + push * 2.5 + 1.03 * (1 - weather.friction))
        }
        if speed < 0 { desired = input.steer * min(2.35, -speed * 0.65) }
        if stunned { desired *= 0.14 }
        if blown { desired *= 0.35 }
        turnIn += (desired * setup.z * rolloff - turnIn) * tick * (14 + 4 * input.brake - 3.3 * drift) * setup.z
        let grip = max(0.27, (1 - 0.43 * loose - 0.19 * drift) * weather.friction)
            * (hop > 0 ? 0.1 : blown ? 0.21 : stunned ? 0.38 : 1)
        let transfer = rampLift > 0 ? clamp(-lateral * 3.5 + input.steer * 5, -6, 6)
                                    : clamp((turnIn - lateral) * 9.7, -25, 25) * grip
        lateral = clamp(lateral + tick * transfer, -10, 10)
        lane += lateral * tick
        if abs(lane) > width {
            let edge = lane > 0 ? 1.0 : -1.0
            lane = edge * width
            if lateral * edge > 0 { lateral *= -0.24; speed *= 0.994 }
        }
        let yaw = clamp(atan2(lateral, max(speed, 9)), -0.49, 0.49) * (speed < 0 ? -1 : 1)
        let breakaway = bend * (0.055 + 0.35 * drift + 0.065 * loose + 0.13 * push) + drift * side * 0.13
        slip += ((yaw + breakaway) * rolloff - slip) * tick * (10 - drift * 3.1)
        slip = clamp(slip, -0.59, 0.59)
        let wheel = clamp(bend * 0.59 + turnIn * 0.065 - (slip - yaw) * 2.7, -1, 1)
        steer += (wheel * rolloff - steer) * 0.246
        spin += speed * tick
        let ratio: Double
        if let sample {
            ratio = max(0.22, Double(sample[5]) * clamp(1 - lane * Double(sample[6]), 0.68, 1.3))
        } else {
            ratio = route.ratio(station, lane: lane)
        }
        let delta = (speed < 0 ? -tick : tick) * sqrt(max(0, speed * speed - 0.78 * lateral * lateral)) / ratio
        station += delta
        if route.isStage && station < -27 {
            station = -27
            speed = max(0,speed)
        }
        if !guided && path == 0 && lane < -0.65 && (input.targetLane == nil || input.fork) {
            for (index, fork) in route.branches.enumerated() where start <= fork.start && start + delta > fork.start {
                let gust = time.truncatingRemainder(dividingBy: 4) < 3.1
                let ready = rules == .driving ? speed >= clamp(route.limit(fork.start) * 1.04, 23, 37.5)
                                              : boost > 0 && speed > 17
                if index == 0 || (gust && ready) { path = index + 1 }
            }
        }
        if path != 0 {
            if let next = route.branch(station, path: path) {
                // jump.dat already includes the airborne arc in its surveyed Y.
                // Report wheel clearance separately without adding it twice.
                let flying = path == 2 && next[4] >= 926 && next[4] < 969
                if rampLift > 0 && !flying {
                    landing = 1
                    if rules != .driving { bank = min(3, bank + 0.65) }
                }
                rampLift = flying ? Double(next[7]) : 0
            } else {
                path = 0
                rampLift = 0
            }
        }
        if lift != 0 || hop > 0 {
            hop += tick * (lift - 12.9 * tick)
            lift -= tick * 25.8
            if hop <= 0 {
                landing = clamp(-lift / 6, 0.2, 1)
                hop = 0
                lift = 0
            }
        }
    }
}

/// Slot zero is the camera car in all modes. Taking over changes only the
/// control source, preserving its speed, lane, momentum, laps and traffic.
final class RaceSession {
    let route: RaceRoute
    let driver: Int
    let secondDriver: Int?
    var isSplit: Bool { secondDriver != nil }
    var complete: Bool { field[0].finish.isFinite && (!isSplit || field[1].finish.isFinite) }
    var raceTime: Double { presenting ? max(0,elapsed - tick + residual) : elapsed }
    let difficulty: Int
    let backRow: Bool
    private(set) var rules: RaceRules
    var touring = false
    private var automatic = [Bool]()
    // A player can hand over one seat, then take it back before the line.
    // Keep that history separate from the current controller and auto gas.
    private var usedAutomatic = [Bool]()
    private(set) var mode: RaceMode
    private(set) var hud = RaceHUD()
    private(set) var secondHUD: RaceHUD?
    private(set) var karts = [RaceKart]()
    private var priorKarts = [RaceKart]()
    private var renderBuffer = [RaceKart]()
    private var presenting = false
    private(set) var pickups = [RacePickup]()
    private(set) var effects = [RaceEffect]()
    private var seats = [SeatInput]()
    private var lenses = [ChaseLens]()
    private var weather = RaceGrip()
    private let itemSeed: UInt64?
    private var rolls = [RollingItem]()
    private var trails = [Wake]()
    private var shotNumber = 0

    // Independent trigger edges can spend a charge while the other trigger
    // remains held. The boolean queue collapses simultaneous presses.
    func requestBoost(seat: Int = 0) {
        guard isHuman(seat), rules != .driving, !field[seat].finish.isFinite else { return }
        seats[seat].boost = true
    }

    func useItem(seat: Int = 0) {
        guard isHuman(seat), rules == .full, !field[seat].finish.isFinite, field[seat].badge.item != nil else { return }
        seats[seat].item = true
    }

    func setWeather(damp: Double, frost: Double, grit: Double) {
        weather = RaceGrip(damp: damp, frost: frost, grit: grit)
    }

    private func isHuman(_ index: Int) -> Bool {
        seats.indices.contains(index) && !automatic[index]
    }
    var standings: [Int] {
        field.sorted { a, b in
            if a.finish != b.finish { return a.finish < b.finish }
            if !a.finish.isFinite && a.station != b.station { return a.station > b.station }
            return a.gridSlot < b.gridSlot
        }.map(\.driver)
    }
    private var field = [Car]()
    private var decisions = [Controls]()
    private var previous = [Double]()
    private var ticks = 0, residual = 0.0

    // Interpolate each seat's lens at the same instant as its kart. A
    // second draw, a pause or a dropped display frame cannot advance it.
    func chaseFieldOfView(seat: Int, aspect: Float) -> Float {
        let alpha = presenting ? clamp(residual / tick, 0, 1) : 1
        return 0.83 + lenses[seat].sample(alpha) + min(0.33, max(0, 1.34 - aspect) * 0.44)
    }

    /// Call once around a live draw, including both seats and both cameras.
    /// Display one tick behind the clock so even a zero-tick frame has two
    /// known endpoints. Rendering never predicts inputs or advances physics.
    func beginPresentation() {
        guard !presenting, !complete, ticks > countdownTicks, priorKarts.count == karts.count else { return }
        let alpha = clamp(residual / tick,0,1)
        renderBuffer.removeAll(keepingCapacity:true)
        for i in karts.indices {
            renderBuffer.append(karts[i].interpolated(from:priorKarts[i],fraction:alpha))
        }
        swap(&karts,&renderBuffer)
        presenting = true
    }
    func endPresentation() {
        guard presenting else { return }
        swap(&karts,&renderBuffer)
        presenting = false
    }

    init(code: String, driver: Int = 0, mode: RaceMode = .race, difficulty: Int = 1,
         backRow: Bool = false, routes: URL? = nil, itemSeed: UInt64? = nil, rules: RaceRules = .boosts,
         secondDriver: Int? = nil) throws {
        self.route = try RaceRoute(code: code, routes: routes)
        let first = min(11, max(0, driver))
        self.driver = first
        self.secondDriver = secondDriver.map {
            let chosen = min(11, max(0, $0))
            return chosen == first ? (first + 1) % 12 : chosen
        }
        self.mode = secondDriver == nil ? mode : .race
        touring = self.mode == .watch
        self.difficulty = min(2, max(0, difficulty))
        self.backRow = backRow
        self.rules = rules
        self.itemSeed = itemSeed
        reset()
    }

    /// A normal replay leaves Watch, while F2 retains the current pilot.
    /// A solo time trial and a split grid retain their original field sizes.
    func reset(watching: Bool? = nil) {
        endPresentation()
        priorKarts.removeAll(keepingCapacity:true)
        if let watching, !isSplit && mode != .timeTrial {
            mode = watching ? .watch : .race
            touring = watching
        }
        ticks = 0
        residual = 0
        var slots = mode == .timeTrial ? [0] : grid
        if backRow && mode != .timeTrial { slots.swapAt(0, 11) }
        var drivers = slots.indices.map { (driver + $0) % 12 }
        if let secondDriver, let second = drivers.firstIndex(of: secondDriver),
           let adjacent = slots.firstIndex(of: slots[0] ^ 1) {
            // Human seats always occupy field indices 0 and 1. Preserve all
            // twelve driver IDs and put the pair on opposite sides of one row.
            drivers.swapAt(1, second)
            slots.swapAt(1, adjacent)
        }
        field = slots.enumerated().map { i, position in
            Car(driver: drivers[i], slot: position, back: backRow && (i == 0 || (isSplit && i == 1)) && slots.count > 1)
        }
        decisions = Array(repeating: Controls(), count: field.count)
        previous = Array(repeating: 0, count: field.count)
        seats = Array(repeating: SeatInput(), count: isSplit ? 2 : 1)
        lenses = Array(repeating: ChaseLens(), count: seats.count)
        automatic = Array(repeating: mode == .watch, count: seats.count)
        usedAutomatic = automatic
        resetItems()
        release()
        publish()
    }

    func release() {
        for i in seats.indices {
            seats[i] = SeatInput()
            if isHuman(i) && !field[i].finish.isFinite {
                field[i].side = 0
                field[i].stage = 0
                field[i].work = 0
                field[i].pending = 0
            }
        }
    }

    func takeOver() {
        guard hud.watching else { return }
        toggleAutomatic()
    }

    /// G and D-pad Down transfer only this seat, even in a local race.
    func toggleAutomatic(seat: Int = 0) {
        guard seats.indices.contains(seat), !field[seat].finish.isFinite else { return }
        automatic[seat].toggle()
        if automatic[seat] { usedAutomatic[seat]=true }
        if !isSplit && mode != .timeTrial { mode = automatic[seat] ? .watch : .race }
        let held = seats[seat].input
        seats[seat] = SeatInput()
        // Changing a pilot does not physically release a held shoulder or
        // trigger. Discard queued taps but keep the preceding held state.
        seats[seat].input = held
        field[seat].nextDecision = ticks
        field[seat].side = 0
        field[seat].stage = 0
        field[seat].pending = 0
        field[seat].work = 0
        publish()
    }

    /// The paused I/X shortcut changes the board without restarting the race.
    /// Keep banked and active boosts, draw streams and already crossed rows.
    func toggleItems() {
        guard rules != .driving else { return }
        rules = rules == .full ? .boosts : .full
        for i in seats.indices {
            seats[i].item = false
            seats[i].itemUntil = -1
        }
        for i in field.indices {
            let pending = field[i].badge.paused
            if pending > 0 { field[i].boost = pending }
            field[i].badge.clearBoard()
        }
        resetItems(newRace: false)
        publish()
    }

    @discardableResult
    func step(_ seconds: Double, _ input: PBInput = PBInput(), second: PBInput = PBInput()) -> RaceHUD {
        endPresentation()
        guard !complete, seconds.isFinite, seconds >= 0 else { return hud }
        for i in seats.indices where !field[i].finish.isFinite {
            seats[i].sample(i == 0 ? input : second)
        }
        residual += min(seconds, 0.1)
        var stepped = false
        while residual + 1e-12 >= tick {
            residual = max(0, residual - tick)
            if residual + 1e-12 < tick && ticks >= countdownTicks {
                // On a catch-up frame the previous *draw* isn't the previous
                // tick. Capture the penultimate tick before advancing again.
                if stepped {
                    priorKarts.removeAll(keepingCapacity:true)
                    for i in field.indices {
                        priorKarts.append(renderKart(field[i],player:seats.indices.contains(i)))
                    }
                } else { swap(&priorKarts,&karts) }
            }
            ticks += 1
            stepped = true
            if ticks <= countdownTicks {
                for i in seats.indices { seats[i].consume(keepBoost: ticks >= countdownTicks - 12) }
                continue
            }
            advance()
            for i in seats.indices {
                lenses[i].advance(speed: field[i].speed, boost: field[i].boostStrength)
                seats[i].consume()
            }
            if complete { break }
        }
        if stepped { publish() }
        return hud
    }

    private var elapsed: Double { Double(max(0, ticks - countdownTicks)) * tick }

    /// Only closed circuits have lapped traffic across a seam.
    private func gap(_ a: Car, _ b: Car) -> Double {
        route.gap(b.station-a.station)
    }

    /// All cars plan from the same pre-tick snapshot. Different reaction times,
    /// apex lines and passing choices depend on the driver and track alone.
    private func plan(_ slot: Int, leader: Int?, ahead: Double) -> Controls {
        let car = field[slot], who = car.driver, d = car.station, v = car.speed
        let level = slot == 0 ? 1 : difficulty
        let bend = route.bend(d + 1.5, path: car.path)
        let near = route.bend(d + clamp(v * 0.32, 4, 13), path: car.path)
        let far = route.bend(d + clamp(v * 0.88, 11, 31), path: car.path)
        let phase = Double(who), rhythm = sin(d * 0.019 + phase * 4.57)
        let caution = level == 2 ? 0.014 * Double(who % 3) : (level == 0 ? 0.62 : 0.16) + 0.041 * Double(who % 4)
        let entry = ease(0.28, 0.79, max(abs(near), abs(far)))
        let wave = 0.5 + 0.5 * rhythm
        var gas = 1 - entry * 0.49 * caution
        if slot == 0 {
            gas = 1
        } else if level == 0 {
            gas *= 0.69 + 0.027 * Double(who % 4) + 0.06 * wave
            if v > 32.8 + 0.86 * Double(who % 4) && entry > 0.1 { gas *= 0.66 }
        } else if level == 1 {
            let pace = [3, 5].contains(slot) ? 0.89 : [2, 8, 11].contains(slot) ? 0.74 : 0.803
            gas *= pace + 0.014 * Double(who % 3) + 0.071 * wave
        } else {
            gas *= 0.957 + 0.012 * Double(who % 4) + 0.02 * wave
        }
        gas = clamp(gas, 0.45, 1)
        if d < 0 { gas = max(gas, 0.81 + 0.063 * Double(level)) }
        var aim = near * (1.08 + 0.77 * Double(level)) - far * 0.61
        aim += (0.48 + caution) * sin(d * 0.031 + phase * 2.73)
        if level == 2 { aim = near * 2.88 + bend * 0.48 + 0.26 * sin(d * 0.031 + phase * 2.73) }
        if d < 9 { aim = car.gridSlot.isMultiple(of: 2) ? -1.9 : 1.9 }
        let trigger = (level == 2 ? 0.35 : 0.396) + 0.45 * caution - (car.ai.slide ? 0.066 : 0)
        let slide = v > 7 && abs(bend) > trigger && near * bend > 0 && abs(car.lane) < 3.65
        var brake = 0.0
        if let leader {
            let front = field[leader]
            let closing = v - front.speed
            let building = car.gearbox.draft < 0.72 && closing < 2.1 && v > 18 && ahead > 4.65
            if building && ahead < 13 { aim += (front.lane - aim) * 0.81 }
            else if ahead < clamp(4.85 + closing * 0.88, 4, 16) && ticks >= car.commitUntil {
                let left = front.lane - 2.38, right = front.lane + 2.38
                func cost(_ candidate: Double) -> Double {
                    var price = abs(aim - candidate) + 0.22 * abs(car.lane - candidate)
                    if abs(candidate) > 3.3 { price += 15 }
                    for j in field.indices where j != slot && j != leader && !field[j].finish.isFinite && field[j].path == car.path {
                        let traffic = field[j]
                        let distance = gap(car, traffic) + (traffic.speed - v) * 0.35
                        if abs(distance) < 6 {
                            price += max(0, 2.1 - abs(traffic.lane - candidate)) * 4
                        }
                    }
                    return price
                }
                field[slot].passLane = clamp(cost(left) < cost(right) ? left : right, -3.25, 3.25)
                field[slot].commitUntil = ticks + 29
            }
            if v > 6 && ahead < 3.6 + max(0, closing) * 0.28 {
                if closing > 4 { brake = 0.54 }
                if closing > 0.1 { gas = 0 }
            }
        }
        if ticks < field[slot].commitUntil { aim = field[slot].passLane }
        if rules == .full && car.path == 0 && ticks >= field[slot].commitUntil {
            if car.badge.item == nil { aim = supplyLane(car, aim: aim) }
            if let threat = danger(slot), level > 0 && car.badge.canopy <= elapsed {
                let sign = car.lane < threat.lane ? -1.0 : 1.0
                let avoid = threat.lane + sign * 2.24
                aim = abs(avoid) <= 3.45 ? avoid : threat.lane - sign * 2.24
            }
        }
        let reaction = 0.5 + 0.5 * sin(phase * 4.73 + d * 0.047)
        let delay = (0.06 + 0.043 * Double(who % 5) + 0.038 * reaction) * (1.45 - 0.4 * Double(level))
        if slot != 0 && elapsed < delay { gas = 0 }
        let delayTicks = Int(9 - 2.7 * Double(level) + Double(who % 3) + 2.6 * reaction)
        field[slot].nextDecision = ticks + delayTicks
        let opening = slot == 0 ? 0.0 : 0.4 + Double(who % 5) * 0.48 + Double(2 - level) * 0.6
        var burst = elapsed > opening && car.bank >= 1 && car.boost == 0 && gas > 0.65
            && abs(far) < 0.51 && abs(bend) < 0.39 && ahead > 4.8
        var fork = false
        if car.path != 0 {
            aim = near * 0.54
            burst = false
        } else if !route.branches.isEmpty {
            let position = route.wrapped(d), approach = clamp(v * 1.74, 46, 85)
            let explorer = slot != 0 && (who + car.laps.count).isMultiple(of: 4)
            let sand = route.branches[0].start - position
            let jump = route.branches[1].start - position
            if explorer && jump > 0 && jump < 122 { burst = false }
            if sand >= 0 && sand < approach {
                fork = explorer
                aim = fork ? -2.18 : 1.94
            } else if jump >= 0 && jump < approach {
                let eta = jump / max(v, 15)
                let gust = (Double(ticks) * tick + eta).truncatingRemainder(dividingBy: 4) < 3.1
                fork = explorer && gust && (rules == .driving || car.bank >= 1 || car.boost > eta)
                aim = fork ? -2.18 : 1.94
                if fork && jump < min(16, v * 0.71 + 2) && car.boost == 0 { burst = true }
            }
        }
        return Controls(gas: gas, brake: brake, slide: slide, burst: burst,
                        targetLane: clamp(aim, -3.3, 3.3), fork: fork)
    }

    private func advance() {
        if rules == .full { tickBadges() }
        for i in field.indices where !field[i].finish.isFinite {
            let car = field[i]
            var leader: Int?
            var ahead = Double.infinity
            for j in field.indices where j != i && !field[j].finish.isFinite && field[j].path == car.path {
                let other = field[j]
                let distance = gap(car, other)
                if distance > 0 && distance < ahead && abs(other.lane - car.lane) < 1.72 {
                    ahead = distance
                    leader = j
                }
            }
            let following = ahead > 2.25 && ahead < 12 && car.speed > 8
            if isHuman(i) {
                decisions[i] = seats[i].controls(speed: car.speed)
            } else {
                if ticks >= car.nextDecision {
                    let choice = plan(i, leader: leader, ahead: ahead)
                    field[i].ai = choice
                }
                decisions[i] = field[i].ai
                field[i].ai.burst = false
            }
            decisions[i].following = following
            if car.badge.aurora > elapsed {
                var guide = decisions[i]
                guideRun(i, controls: &guide)
                decisions[i] = guide
            } else if car.badge.stagger > elapsed {
                decisions[i] = Controls()
            }
            previous[i] = car.station
        }
        for i in field.indices where !field[i].finish.isFinite {
            field[i].drive(decisions[i], route: route, time: Double(ticks) * tick, rules: rules, weather: weather)
        }
        for i in field.indices where !field[i].finish.isFinite {
            for j in (i + 1)..<field.count where !field[j].finish.isFinite { contact(i, j) }
        }
        if rules == .full { collectItems() }
        // Resolve the entire field before assigning a photo-finish place.
        for i in field.indices where !field[i].finish.isFinite {
            field[i].score(from: previous[i], route: route, time: elapsed)
        }
    }

    /// Combined rounded kart hulls in the lateral/longitudinal plane. The
    /// same separation and velocity impulse applies to player and opponent.
    private func contact(_ i: Int, _ j: Int) {
        let a = field[i], b = field[j]
        var longitudinal = gap(a, b)
        var lateral = b.lane - a.lane
        if a.path != b.path {
            // Two different centerlines can occupy the same road at a fork
            // or merge. Test the physical separation there, never a phantom
            // collision with a kart on the other side of the shortcut.
            guard abs(longitudinal) < 20 else { return }
            let frame = route.facing(a.station, path: a.path)
            let right = route.facing(b.station, path: b.path).columns.0
            let origin = route.axis(a.station, path: a.path) + frame.columns.0 * Float(a.lane)
            let delta = route.axis(b.station, path: b.path) + right * Float(b.lane) - origin
            guard abs(simd_dot(frame.columns.1, delta)) < 1 else { return }
            longitudinal = -Double(simd_dot(frame.columns.2, delta))
            lateral = Double(simd_dot(frame.columns.0, delta))
        }
        guard abs(longitudinal) < 2.38 else { return }
        guard abs(lateral) < 1.65 else { return }
        let x = lateral - clamp(lateral, -0.4, 0.4)
        let z = longitudinal - clamp(longitudinal, -1.13, 1.13)
        let distance = sqrt(x * x + z * z)
        guard distance < 1.25 else { return }
        let nx = distance > 0.0001 ? x / distance : (lateral >= 0 ? 1.0 : -1.0)
        let nz = distance > 0.0001 ? z / distance : 0
        let separation = (1.25 - distance) * 0.5
        let closing = (field[i].lateral - field[j].lateral) * nx + (field[i].speed - field[j].speed) * nz
        let impulse = max(0, closing) * 0.53
        for k in [i, j] {
            let sign = k == i ? -1.0 : 1.0
            let width=TunnelLog.lane(route,field[k].station,laneLimit)
            field[k].lane = clamp(field[k].lane + sign * separation * nx, -width, width)
            field[k].station += sign * separation * nz
            let resistance = field[k].badge.aurora > elapsed ? 0.12 : field[k].badge.canopy > elapsed ? 0.37 : 1
            field[k].lateral = clamp(field[k].lateral + sign * impulse * nx * resistance, -10, 10)
            field[k].speed = clamp(field[k].speed + sign * impulse * nz * resistance, field[k].speed < 0 ? -4.9 : 0, 73)
            field[k].impact = max(field[k].impact, 0.39 * ease(2.7, 9, closing) * resistance)
        }
    }

    private func renderKart(_ car: Car, player: Bool) -> RaceKart {
        let basis = route.facing(car.station, path: car.path)
        // The exported road has a small crown above the centerline survey.
        let crown: Float = car.path == 0 ? 0.014 : 0.04
        let ground = route.axis(car.station, path: car.path) + basis.columns.0 * Float(car.lane) + basis.columns.1 * crown
        let position = ground + basis.columns.1 * Float(car.hop)
        let orientation = basis * simd_float3x3(simd_quatf(angle: -Float(car.slip), axis: SIMD3(0, 1, 0)))
        let (right, up, back) = orientation.columns
        let heading = atan2(-back.x, back.z)
        // The extracted cast is expressed in Explore units (0.62 / 1.62).
        let scale = castScale
        let spin = Float(car.badge.spin(elapsed))
        let chassis = spin == 0 ? orientation : orientation * simd_float3x3(simd_quatf(angle: spin, axis: SIMD3(0, 1, 0)))
        let model = simd_float4x4(SIMD4(chassis.columns.0 * scale, 0), SIMD4(chassis.columns.1 * scale, 0),
                                  SIMD4(chassis.columns.2 * scale, 0), SIMD4(position, 1))
        var pose = PBPose()
        pose.x = Double(position.x)
        pose.y = Double(position.y)
        pose.z = Double(position.z)
        pose.heading = Double(heading)
        pose.pitch = asin(clamp(-Double(back.y), -1, 1))
        pose.roll = atan2(Double(right.y), Double(up.y))
        pose.speed = car.speed
        pose.steer = car.steer
        pose.charge = min(1, car.work / 1.16)
        pose.lift = car.hop + car.rampLift
        pose.floorY = Double(ground.y) - car.rampLift
        pose.distance = car.station
        pose.spinDistance = car.spin
        pose.verticalSpeed = car.lift
        pose.landing = car.landing
        pose.ticks = UInt64(ticks)
        pose.airborne = pose.lift > 0 ? 1 : 0
        let powered = max(car.badge.aurora, car.badge.gust, car.badge.firefly, car.badge.wake) > elapsed
        pose.boosting = car.boost > 0 || car.kick > 0 || powered ? 1 : 0
        pose.charging = car.side != 0 ? 1 : 0
        return RaceKart(driver: car.driver, position: position, model: model, pose: pose, heading: heading,
                        station: car.station, lane: car.lane, speed: car.speed, visible: (player && !isSplit) || !car.finish.isFinite,
                        path: car.path)
    }

    private func publish() {
        endPresentation()
        karts.removeAll(keepingCapacity: true)
        for i in field.indices { karts.append(renderKart(field[i], player: seats.indices.contains(i))) }
        hud = readout(0)
        secondHUD = isSplit ? readout(1) : nil
        if rules == .full { publishEffects() }
    }

    private func readout(_ seat: Int) -> RaceHUD {
        var hud = RaceHUD()
        hud.rules = rules
        let player = field[seat]
        let badge = player.badge
        let finished = player.finish.isFinite
        hud.item = badge.item
        hud.target = !finished && badge.item == .stone ? stoneTarget(seat).map { field[$0].driver } : nil
        hud.pickups = badge.pickups
        hud.uses = badge.uses
        hud.hits = badge.hits
        hud.blocks = badge.blocks
        hud.stunned = !finished && (elapsed < badge.stagger || elapsed < badge.blown)
        let active = finished ? nil : badge.active(elapsed)
        hud.effect = active?.0
        hud.effectLeft = active?.1 ?? 0
        hud.effectDuration = active?.2 ?? 0
        let ahead = field.count { other in
            if finished {
                return other.finish < player.finish || (other.finish == player.finish && other.gridSlot < player.gridSlot)
            }
            return other.finish.isFinite || other.station > player.station
                || (other.station == player.station && other.gridSlot < player.gridSlot)
        }
        hud.place = ahead + 1
        hud.total = field.count
        hud.lap = min(route.lapCount, player.laps.count + 1)
        hud.section = route.sector(player.station)
        hud.remainingMetres = route.isStage ? (finished ? 0:route.remaining(player.station)) : nil
        hud.laps = player.laps
        hud.finished = finished
        hud.elapsed = finished ? player.finish : elapsed
        hud.watching = automatic[seat]
        hud.usedAutomatic = usedAutomatic[seat]
        hud.countdown = max(0, (countdownTicks - ticks + 59) / 60)
        hud.go = ticks >= countdownTicks && ticks < countdownTicks + 45
        hud.progress = finished ? 1 : route.wrapped(max(0, player.station + nose)) / route.length
        hud.speed = player.speed
        hud.kph = abs(player.speed) * 3.6 / route.scale
        hud.gear = player.gearbox.gear + 1
        hud.nextTurn = route.bend(player.station + clamp(player.speed * 0.7, 10, 30), path: player.path)
        hud.drift = player.drift
        hud.driftLevel = player.stage
        hud.drafting = player.gearbox.draft > 0.12
        hud.boost = player.boostStrength
        hud.bank = player.bank
        hud.boosts = Int(player.bank)
        return hud
    }
}

// MARK: - Mystery pins, independent draws and live badge effects

// Fractions from route.gd, bryce/route.gd and each atlas profile.dat's rows.
// Stored with the rules so playing a race never requires the full terrain pack.
private let supplyRows: [String: [Double]] = [
    "ABBT":[0.045, 0.33, 0.635, 0.844],
    "AKAK":[0.044, 0.229, 0.384, 0.604, 0.857],
    "HILO":[0.043, 0.201, 0.362, 0.541, 0.718, 0.907],
    "EBEY":[0.053, 0.218, 0.375, 0.463, 0.591, 0.784, 0.904],
    "MEND":[0.050, 0.200, 0.320, 0.512, 0.729, 0.893],
    "JOTR": [0.083, 0.185, 0.279, 0.357, 0.537, 0.611, 0.764, 0.875, 0.962],
    "BRCA": [0.02545, 0.09678, 0.15603, 0.19111, 0.25726, 0.32542, 0.38898, 0.46060, 0.53782,
             0.60900, 0.68493, 0.75712, 0.82298, 0.87719, 0.90567, 0.94377, 0.98648],
    "YOSE": [0.07109, 0.198803, 0.325268, 0.442005, 0.566475, 0.697431, 0.80893, 0.94238],
    "OLYM": [0.069538, 0.2, 0.326154, 0.457846, 0.566154, 0.682154, 0.803077, 0.933538],
    "ROMO": [0.076506, 0.211667, 0.358304, 0.496334, 0.65636, 0.788652, 0.933376],
    "WHSA": [0.065995, 0.175186, 0.283897, 0.406527, 0.523158, 0.62323, 0.723302, 0.830094, 0.946724],
    "GRSM": [0.070581, 0.161666, 0.257716, 0.363264, 0.433412, 0.53529, 0.604792, 0.694367, 0.777034,
             0.87071, 0.951651],
    "YELL": [0.073304, 0.174839, 0.297177, 0.413076, 0.510896, 0.643883, 0.735513, 0.841753, 0.949232],
    "ACAD": [0.039264, 0.099129, 0.153187, 0.221208, 0.276787, 0.336237, 0.393613, 0.453477, 0.509609,
             0.572653, 0.638048, 0.702751, 0.76704, 0.834509, 0.900041, 0.96751],
    "REDW": [0.063277, 0.17674, 0.281911, 0.362863, 0.458433, 0.561641, 0.662448, 0.752564, 0.850753,
             0.954397],
    "MORA": [0.095372, 0.252454, 0.373773, 0.510168, 0.685835, 0.785414, 0.915147],
    "LAVO": [0.052227, 0.144454, 0.231441, 0.311965, 0.390218, 0.4669, 0.560175, 0.626026, 0.706201,
             0.782707, 0.870917, 0.964541],
    "SUCR": [0.070438, 0.184969, 0.319745, 0.417083, 0.554354, 0.698835, 0.841098, 0.953411],
]

private struct BadgeState {
    var item: RaceItem?
    var used: RaceItem?
    var row = 0, pickups = 0, uses = 0, hits = 0, blocks = 0
    var caught = -100.0, usedAt = -100.0, spent = -100.0
    var canopy = 0.0, firefly = 0.0, gust = 0.0, wake = 0.0, lastTrail = -100.0
    var gustTargets = 0
    var aurora = 0.0, runStart = 0.0, nextRun = 0.0, paused = 0.0
    var stagger = 0.0, tagged = 0.0, spinSide = 0.0, blown = 0.0, protected = 0.0
    var random: UInt64 = 0
    private var last: RaceItem?
    private var repeats = 0, dry = 0

    mutating func clearBoard() {
        item = nil
        used = nil
        caught = -100
        usedAt = -100
        lastTrail = -100
        canopy = 0
        firefly = 0
        gust = 0
        wake = 0
        gustTargets = 0
        aurora = 0
        paused = 0
        stagger = 0
        tagged = 0
        blown = 0
        protected = 0
        dry = 0
    }

    /// A separate deterministic stream per seat. Missing a row does not
    /// change anyone else's draws. New races choose a fresh seed by default.
    private mutating func drawUnit() -> Double {
        random = random &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(random >> 11) / 9_007_199_254_740_992
    }

    mutating func collect(place: Int, gap: Double, bank: Double, now: Double) -> RaceItem {
        let eligible = place > 6 && now >= nextRun
        let deep = eligible && gap >= 65
        var odds = 0.0
        if eligible {
            odds = (place >= 10 ? 0.075 : 0.015) * ease(0, 18, gap)
            odds += ease(13, 87, gap) * (place <= 8 ? 0.44 : 0.61)
            if deep && dry >= 2 { odds = 1 }
        }
        var result = RaceItem.aurora
        if drawUnit() >= odds {
            var weights: [Double]
            switch place {
            case 1: weights = [54, 3, 10, 0, 28, 0, 5]
            case 2...3: weights = [34, 10, 16, 16, 15, 0, 9]
            case 4...6: weights = [23, 19, 22, 17, 7, 0, 12]
            case 7...9: weights = [14, 28, 26, 14, 3, 0, 15]
            default: weights = [8, 43, 29, 8, 0, 0, 12]
            }
            if bank >= 2 {
                let spare = 0.025 + 0.355 * (1 - ease(5, 15, now - spent))
                weights[RaceItem.sun.rawValue] *= 0.54 + (spare - 0.54) * ease(2, 3, bank)
            }
            if let last { weights[last.rawValue] *= repeats == 1 ? 0.32 : 0 }
            var roll = drawUnit() * weights.reduce(0, +)
            for kind in RaceItem.allCases {
                roll -= weights[kind.rawValue]
                if roll < 0 { result = kind; break }
            }
        }
        dry = deep && result != .aurora ? dry + 1 : 0
        repeats = last == result ? repeats + 1 : 1
        last = result
        item = result
        caught = now
        pickups += 1
        return result
    }

    func spin(_ time: Double) -> Double {
        guard time < stagger else { return 0 }
        let t = clamp((time - tagged) / max(tick, stagger - tagged), 0, 1)
        return spinSide * (2 * .pi) * (0.41 * t + 0.59 * ease(0, 1, t))
    }

    func active(_ time: Double) -> (RaceItem, Double, Double)? {
        if aurora > time { return (.aurora, aurora - time, aurora - runStart) }
        if gust > time { return (.gust, gust - time, 0.67) }
        if firefly > time { return (.firefly, firefly - time, 2.35) }
        if canopy > time { return (.canopy, canopy - time, 4.1) }
        if let used, [.stone, .weed, .sun].contains(used) {
            let duration = used == .sun ? 0.5 : 0.4
            if usedAt + duration > time { return (used, usedAt + duration - time, duration) }
        }
        return nil
    }
}

private struct RollingItem {
    let kind: RaceItem
    let owner: Int
    let born: Double
    var station, lane, velocity, pace: Double
    var path: Int
    var target: Int?
    var bounced = false
    var duration: Double { kind == .stone ? 2.15 : 4.3 }
}

private struct Wake {
    let owner: Int
    let born: Double
    let model: simd_float4x4
    var position: SIMD3<Float> { SIMD3(model.columns.3.x, model.columns.3.y, model.columns.3.z) }
}

private extension RaceSession {
    func itemMatrix(_ station: Double, lane: Double, path: Int = 0) -> simd_float4x4 {
        let basis = route.facing(station, path: path)
        var point = route.axis(station, path: path) + basis.columns.0 * Float(lane) + basis.columns.1 * 0.014
        if let height = route.stageHeight(point) { point.y = height }
        return simd_float4x4(SIMD4(basis.columns.0, 0), SIMD4(basis.columns.1, 0),
                             SIMD4(basis.columns.2, 0), SIMD4(point, 1))
    }

    func resetItems(newRace: Bool = true) {
        effects.removeAll(keepingCapacity: true)
        pickups.removeAll(keepingCapacity: true)
        rolls.removeAll(keepingCapacity: true)
        trails.removeAll(keepingCapacity: true)
        shotNumber = 0
        if rules == .driving {
            for i in field.indices { field[i].bank = 0 }
        }
        guard rules == .full else { return }
        if newRace || field[0].badge.random == 0 {
            let seed = itemSeed ?? UInt64.random(in: .min ... .max)
            for i in field.indices {
                field[i].badge.random = seed &+ (UInt64(i + 1) &* 0x9e37_79b9_7f4a_7c15)
            }
        }
        let rows = route.stage?.rows ?? supplyRows[route.code] ?? []
        if !newRace && !rows.isEmpty {
            for i in field.indices {
                let s = field[i].station / route.length
                let passed = route.isStage ? rows.count { $0 <= s } :
                    Int(floor(s)) * rows.count + rows.count { $0 <= s - floor(s) }
                field[i].badge.row = max(field[i].badge.row, passed)
            }
        }
        for fraction in rows {
            let station = fraction * route.length
            for lane in [-3.48, -1.16, 1.16, 3.48] {
                let model = itemMatrix(station, lane: lane)
                let p = model.columns.3
                pickups.append(RacePickup(id: pickups.count, station: station, lane: lane,
                                          position: SIMD3(p.x, p.y, p.z), model: model))
            }
        }
    }

    /// Sort by interpolated time within this tick. Each car takes the nearest
    /// available lane it can reach, leaving the other lanes for the field.
    func collectItems() {
        let count = pickups.count / 4
        guard count > 0 else { return }
        var order = [(Double, Int, Int)]()
        for i in field.indices where !field[i].finish.isFinite {
            let car = field[i], row = car.badge.row
            if route.isStage && row >= count { continue }
            let first = (row % count) * 4
            let line = Double(row / count) * route.length + pickups[first].station
            guard car.station >= line else { continue }
            field[i].badge.row += 1
            guard previous[i] < line, car.badge.item == nil, car.path == 0,
                  car.hop + car.rampLift < 0.85, car.badge.aurora <= elapsed else { continue }
            order.append(((line - previous[i]) / (car.station - previous[i]), i, first))
        }
        guard !order.isEmpty else { return }
        order.sort { $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 < $1.0 }
        let stations = field.map(\.station).sorted()
        for (_, i, first) in order {
            let car = field[i]
            var nearest = 1.6, pin: Int?
            for j in first..<(first + 4) where pickups[j].ready {
                let distance = abs(car.lane - pickups[j].lane)
                if distance < nearest { nearest = distance; pin = j }
            }
            guard let pin else { continue }
            let place = 1 + stations.count { $0 > car.station + 0.01 }
            let gap = max(0, stations[stations.count / 2] - car.station)
            let prize = field[i].badge.collect(place: place, gap: gap, bank: car.bank, now: elapsed)
            pickups[pin].owner = car.driver
            pickups[pin].award = prize
            pickups[pin].age = 0
            pickups[pin].ready = false
        }
    }

    func stoneTarget(_ i: Int) -> Int? {
        var target: Int?, best = Double.infinity
        let car = field[i]
        for j in field.indices where j != i && !field[j].finish.isFinite && field[j].path == car.path {
            let distance = gap(car, field[j]), lateral = abs(car.lane - field[j].lane)
            guard (0.7...57).contains(distance), lateral <= min(6.8, 1.65 + 0.29 * distance) else { continue }
            let cost = distance + 1.22 * lateral
            if cost < best { target = j; best = cost }
        }
        return target
    }

    /// Aim for a free pin at the expected crossing time. Rivals more than
    /// nine ticks ahead can take the same lane without costing us the pin.
    func supplyLane(_ car: Car, aim: Double) -> Double {
        let count = pickups.count / 4
        guard count > 0 else { return aim }
        let row = car.badge.row, first = (row % count) * 4
        if route.isStage && row >= count { return aim }
        let distance = Double(row / count) * route.length + pickups[first].station - car.station
        guard (0...33).contains(distance) else { return aim }
        var best = aim, price = Double.infinity
        for j in first..<(first + 4) {
            let pin = pickups[j]
            guard pin.age + distance / max(7, car.speed) >= 0.15 else { continue }
            var cost = 0.56 * abs(pin.lane - car.lane) + 0.38 * abs(pin.lane - aim)
            for rival in field where !rival.finish.isFinite && rival.path == 0 {
                let ahead = gap(car, rival)
                if ahead > 0 && ahead < min(distance, 0.15 * car.speed) && abs(pin.lane - rival.lane) < 1.3 {
                    cost += 2
                }
            }
            if cost < price { price = cost; best = pin.lane }
        }
        return aim + (best - aim) * 0.92 * (1 - ease(19, 33, distance))
    }

    func danger(_ i: Int) -> (kind: RaceItem, lane: Double)? {
        let car = field[i]
        var soon = 1.1, result: (RaceItem, Double)?
        for roll in rolls where roll.owner != i && roll.path == car.path {
            let closing = car.speed - roll.pace
            guard abs(closing) > 1 else { continue }
            let eta = route.gap(roll.station - car.station) / closing
            let lane = roll.lane + roll.velocity * eta
            if eta >= 0 && eta < soon && abs(lane - car.lane) <= 2.44 {
                soon = eta
                result = (roll.kind, lane)
            }
        }
        return result
    }

    func shouldUse(_ i: Int, item: RaceItem) -> Bool {
        let car = field[i]
        let age = elapsed - car.badge.caught
        if age >= 0.16, let threat = danger(i), item == .canopy || (item == .gust && threat.kind == .weed) {
            return true
        }
        let delay = i == 0 ? 0.52 : 0.96 - 0.25 * Double(difficulty) + 0.04 * Double(i % 4)
        guard age >= delay else { return false }
        if age > 2.66 { return true }
        switch item {
        case .canopy: return age > 1.48
        case .aurora, .firefly: return abs(route.bend(car.station, path: car.path)) < 0.5 && car.boost == 0
        case .sun: return car.bank < 1.6
        case .stone, .gust, .weed:
            if item == .stone && age > 1.4 && stoneTarget(i) != nil { return true }
            return field.indices.contains { j in
                guard i != j, field[j].path == car.path, !field[j].finish.isFinite else { return false }
                let distance = gap(car, field[j]), width = abs(car.lane - field[j].lane)
                if item == .weed { return distance < -2 && distance > -14 && width < 1.74 }
                return distance > 0.7 && distance < (item == .gust ? 16 : 22) && width < 2.6
            }
        }
    }

    func activate(_ i: Int, item: RaceItem) {
        let car = field[i], now = elapsed
        guard car.badge.aurora <= now, car.badge.stagger <= now else { return }
        if item == .sun && car.bank >= 3 { return }
        if (item == .stone || item == .weed) && car.hop + car.rampLift > 0.03 { return }
        field[i].badge.item = nil
        field[i].badge.used = item
        field[i].badge.usedAt = now
        field[i].badge.uses += 1
        switch item {
        case .canopy: field[i].badge.canopy = now + 4.1
        case .firefly: field[i].badge.firefly = now + 2.35
        case .gust:
            field[i].badge.gust = now + 0.67
            field[i].badge.gustTargets = 0
        case .sun: field[i].bank = min(3, car.bank + 2)
        case .aurora:
            let meters = field.map(\.station).sorted()
            let ahead = meters.count { $0 > car.station + 0.01 }
            let distance = max(0, meters[meters.count / 2] - car.station)
            let duration = clamp(1.45 + 0.16 * Double(ahead - 4) + distance / 19, 1.1, 14.5)
            field[i].badge.runStart = now
            field[i].badge.aurora = now + duration
            field[i].badge.nextRun = now + duration + 13
            field[i].badge.stagger = now
            field[i].badge.blown = now
            field[i].badge.paused = car.boost
            field[i].boost = 0
        case .stone, .weed:
            let fast = item == .stone, target = fast ? stoneTarget(i) : nil
            let station = car.station + (fast ? 1.62 : -1.88)
            var velocity = fast ? clamp(24 * sin(car.slip) + 0.39 * car.lateral, -12, 12)
                                : 1.25 * cos(2.58 * Double(shotNumber))
            if let target {
                let distance = route.ahead(field[target].station - station)
                velocity = clamp((field[target].lane - car.lane) * 37 / max(5, distance), -11, 11)
            }
            shotNumber += 1
            rolls.append(RollingItem(kind: item, owner: i, born: now, station: station, lane: car.lane,
                                     velocity: velocity, pace: fast ? max(62, car.speed + 31) : 3.2,
                                     path: car.path, target: target))
        }
    }
}

private extension RaceSession {
    func ward(_ i: Int) -> Bool {
        if field[i].badge.protected > elapsed || field[i].badge.aurora > elapsed { return true }
        guard field[i].badge.canopy > elapsed else { return false }
        field[i].badge.canopy = elapsed
        field[i].badge.blocks += 1
        return true
    }

    func hit(_ i: Int, by owner: Int, item: RaceItem, side: Double) {
        guard !ward(i) else { return }
        field[owner].badge.hits += 1
        if item == .gust {
            field[i].lateral = clamp(field[i].lateral + side * 5.9, -8, 8)
            field[i].speed *= 0.83
            field[i].badge.blown = elapsed + 0.37
            field[i].badge.protected = elapsed + 1.14
            field[i].impact = 0.42
        } else {
            field[i].badge.tagged = elapsed
            field[i].badge.stagger = elapsed + (item == .stone ? 0.72 : 0.56)
            field[i].badge.protected = elapsed + 2
            field[i].badge.spinSide = side
            field[i].speed *= item == .stone ? 0.48 : 0.58
            field[i].lateral = clamp(field[i].lateral + side * 3.6, -8, 8)
            field[i].impact = 0.54
            field[i].kick = 0
        }
    }

    func gust(_ i: Int) {
        let car = field[i]
        let radius = 17.8 * min(1, (elapsed - car.badge.usedAt + 0.014) / 0.31)
        func swept(_ station: Double, _ lane: Double) -> Bool {
            let d = route.ahead(station - car.station)
            return d > 0.25 && d < radius && abs(lane - car.lane) < 1.5 + 0.28 * d
        }
        for j in field.indices where j != i && !field[j].finish.isFinite && field[j].path == car.path {
            guard car.badge.gustTargets & (1 << j) == 0, swept(field[j].station, field[j].lane) else { continue }
            field[i].badge.gustTargets |= 1 << j
            hit(j, by: i, item: .gust, side: field[j].lane >= car.lane ? 1 : -1)
        }
        rolls.removeAll { $0.kind == .weed && $0.path == car.path && swept($0.station, $0.lane) }
    }

    /// Lead a selected target until the last five units. A late change of
    /// lane or a well-timed hop can still clear the swept projectile.
    func advanceRoll(_ object: inout RollingItem) -> Bool {
        guard elapsed - object.born <= object.duration else { return false }
        if let target = object.target {
            let car = field[target], distance = route.ahead(car.station - object.station)
            if distance < 5 || distance > 65 || car.finish.isFinite || car.path != object.path {
                object.target = nil
            } else {
                let eta = clamp(distance / max(12, object.pace - car.speed), 0.12, 1.15)
                let lane = clamp(car.lane + car.lateral * min(eta, 0.2), -4.1, 4.1)
                object.velocity = approach(object.velocity, clamp((lane - object.lane) / eta, -10, 10), 34)
            }
        }
        let previous = itemMatrix(object.station, lane: object.lane, path: object.path).columns.3
        let ratio: Double
        if let sample = route.branch(object.station, path: object.path) {
            if object.path == 2 && sample[4] >= 926 && sample[4] < 969 { return false }
            ratio = max(0.22, Double(sample[5]) * clamp(1 - object.lane * Double(sample[6]), 0.68, 1.3))
        } else {
            object.path = 0
            ratio = route.ratio(object.station, lane: object.lane)
        }
        object.station += tick * object.pace / ratio
        if route.isStage && (object.station < -27 || object.station > route.length) { return false }
        object.lane += tick * object.velocity
        let edge = object.path == 0 ? 4.85 : 3.02
        if abs(object.lane) > edge {
            guard !object.bounced && object.kind == .stone else { return false }
            object.bounced = true
            object.target = nil
            object.velocity *= -1
            object.lane = object.lane > 0 ? edge : -edge
        }
        let next = itemMatrix(object.station, lane: object.lane, path: object.path).columns.3
        let segment = next - previous
        for j in field.indices where j != object.owner && !field[j].finish.isFinite {
            let car = field[j]
            guard car.path == object.path, car.hop + car.rampLift <= 0.155,
                  abs(route.gap(car.station - object.station)) < 4 else { continue }
            let model = itemMatrix(car.station, lane: car.lane, path: car.path)
            let entering = model.columns.3 - previous
            let t = min(1, max(0, simd_dot(entering, segment) / max(0.000001, simd_length_squared(segment))))
            let local = simd_transpose(model) * (segment * t - entering)
            guard abs(local.y) <= 0.85, abs(local.z) <= 1.58,
                  abs(local.x) <= (object.kind == .stone ? 1.41 : 1.55) else { continue }
            hit(j, by: object.owner, item: object.kind, side: local.x >= 0 ? -1 : 1)
            return false
        }
        return true
    }

    func tickBadges() {
        for pin in pickups.indices where pickups[pin].age < 100 {
            pickups[pin].age += tick
            pickups[pin].ready = pickups[pin].age + 1e-9 >= 0.15
        }
        trails.removeAll { elapsed - $0.born > 1.15 }
        for i in field.indices where !field[i].finish.isFinite {
            let car = field[i]
            let manual = isHuman(i)
            if car.badge.aurora > elapsed {
                if manual && seats[i].input.brake > 0.1 {
                    field[i].badge.aurora = elapsed
                    field[i].badge.nextRun = elapsed + 13
                } else if elapsed - car.badge.runStart > 0.83 && car.badge.aurora - elapsed > 0.33
                            && (field.count { $0.station > car.station }) <= 5 {
                    field[i].badge.aurora = elapsed + 0.32
                    field[i].badge.nextRun = elapsed + 13.32
                }
            }
            if field[i].badge.aurora <= elapsed && car.badge.paused > 0 {
                field[i].boost = car.badge.paused
                field[i].badge.paused = 0
            }
            if manual {
                // A late press during a spin or hop is intentional. Retain
                // only that edge, not a held control, across the lockout.
                let locked = max(field[i].badge.aurora, car.badge.stagger) > elapsed
                if locked && seats[i].boost && car.bank >= 1 { seats[i].boostUntil = elapsed + 0.21 }
                if !locked && seats[i].boostUntil >= elapsed {
                    seats[i].boost = true
                    seats[i].boostUntil = -1
                }
                if let item = car.badge.item {
                    let grounded = (item != .stone && item != .weed) || car.hop + car.rampLift <= 0.03
                    if seats[i].item && (locked || !grounded) && (item != .sun || car.bank < 3 || seats[i].boost) {
                        seats[i].itemUntil = elapsed + 0.25
                    }
                    if !locked && grounded && seats[i].itemUntil >= elapsed {
                        seats[i].item = true
                        seats[i].itemUntil = -1
                    }
                }
                // The original spends a stored cell before activating the
                // badge. This also permits a simultaneous full-bank Sunburst.
                if !locked && seats[i].boost && car.bank >= 1 {
                    field[i].bank -= 1
                    field[i].boost += boostDuration
                    field[i].badge.spent = elapsed
                }
                seats[i].boost = false
            }
            if let item = car.badge.item, manual ? seats[i].item : shouldUse(i, item: item) {
                activate(i, item: item)
            }
        }
        for i in field.indices where !field[i].finish.isFinite {
            let car = field[i]
            if car.badge.gust > elapsed { gust(i) }
            if car.hop + car.rampLift > 0.04 { continue }
            if car.badge.firefly > elapsed && elapsed - car.badge.lastTrail > 0.054 {
                let matrix = itemMatrix(car.station - 0.74, lane: car.lane, path: car.path)
                trails.append(Wake(owner: i, born: elapsed, model: matrix))
                field[i].badge.lastTrail = elapsed
            }
            if !trails.isEmpty && car.badge.wake < elapsed + 0.62 {
                let point = itemMatrix(car.station, lane: car.lane, path: car.path).columns.3
                let xyz = SIMD3(point.x, point.y, point.z)
                if trails.contains(where: { $0.owner != i && simd_distance_squared(xyz, $0.position) <= 2.55 }) {
                    field[i].badge.wake = elapsed + 0.75
                }
            }
        }
        for index in rolls.indices.reversed() {
            var roll = rolls[index]
            if advanceRoll(&roll) { rolls[index] = roll }
            else { rolls.remove(at: index) }
        }
    }

    func guideRun(_ i: Int, controls: inout Controls) {
        let car = field[i]
        var aim = clamp(route.bend(car.station + 3, path: car.path) * 1.22 + controls.steer * 1.25, -2.45, 2.45)
        var ahead = 20.0
        var leader: Int?
        for j in field.indices where j != i && !field[j].finish.isFinite && car.path == field[j].path {
            let distance = gap(car, field[j])
            if distance > 0 && distance < ahead && abs(field[j].lane - aim) < 2.19 {
                ahead = distance
                leader = j
            }
        }
        if let leader {
            let x = field[leader].lane
            let right = abs(x) < 0.65 ? car.lane >= 0 : x < 0
            aim = clamp(x + (right ? 2.66 : -2.66), -2.95, 2.95)
        }
        controls = Controls(gas: 1, targetLane: car.path == 0 ? aim : clamp(aim, -1.23, 1.23))
    }

    func publishEffects() {
        effects.removeAll(keepingCapacity: true)
        func append(_ kind: RaceItem, _ model: simd_float4x4, owner: Int, age: Double, duration: Double, trail: Bool = false) {
            let p = model.columns.3
            effects.append(RaceEffect(kind: kind, position: SIMD3(p.x, p.y, p.z), model: model,
                                      age: max(0, age), duration: duration, owner: field[owner].driver, trail: trail))
        }
        for i in field.indices where !field[i].finish.isFinite {
            let car = field[i], kit = car.badge
            guard max(kit.canopy, kit.firefly, kit.aurora, kit.gust, kit.usedAt + 0.5) > elapsed else { continue }
            let matrix = itemMatrix(car.station, lane: car.lane, path: car.path)
            if kit.canopy > elapsed { append(.canopy, matrix, owner: i, age: elapsed + 4.1 - kit.canopy, duration: 4.1) }
            if kit.firefly > elapsed { append(.firefly, matrix, owner: i, age: elapsed + 2.35 - kit.firefly, duration: 2.35) }
            if kit.gust > elapsed { append(.gust, matrix, owner: i, age: elapsed + 0.67 - kit.gust, duration: 0.67) }
            if kit.aurora > elapsed {
                append(.aurora, matrix, owner: i, age: elapsed - kit.runStart, duration: kit.aurora - kit.runStart)
            }
            if kit.used == .sun && kit.usedAt + 0.5 > elapsed {
                append(.sun, matrix, owner: i, age: elapsed - kit.usedAt, duration: 0.5)
            }
        }
        for roll in rolls {
            let matrix = itemMatrix(roll.station, lane: roll.lane, path: roll.path)
            append(roll.kind, matrix, owner: roll.owner, age: elapsed - roll.born, duration: roll.duration)
        }
        for trail in trails {
            append(.firefly, trail.model, owner: trail.owner, age: elapsed - trail.born, duration: 1.15, trail: true)
        }
    }
}

// MARK: - First-lap automatic camera cuts

/// The authored Godot cameras use a vertical field of view in degrees.
struct RaceScenic {
    let eye, target: SIMD3<Float>
    let fov: Float

    // Survey metres in the common Cedar Mesa frame. Follow the centreline
    // through a shot, or hold a line between two fixed points at a landmark.
    // Film the bridges *from* the canyon. The race stays on Bridge View Drive.
    private struct Rail {
        let start, end: Double
        let a, b, aim: SIMD3<Float>
        let fov: Float
        let fixed: Bool
        init(_ start: Double, _ end: Double, _ a: SIMD3<Float>, _ b: SIMD3<Float>,
             _ aim: SIMD3<Float>, _ fov: Float, fixed: Bool = false) {
            self.start=start
            self.end=end
            self.a=a
            self.b=b
            self.aim=aim
            self.fov=fov
            self.fixed=fixed
        }
        func shot(_ t: Double, _ scale: Float, center: SIMD3<Float> = .zero) -> RaceScenic {
            let f=Float(ease(start,end,t))
            let base=fixed ? SIMD3<Float>.zero:center
            return RaceScenic(eye:base+(a+(b-a)*f)*scale, target:base+aim*scale, fov:fov)
        }
    }
    private static let passes: [String: [Rail]] = [
        // Survey distance and local vertical datum per district. Hold
        // the tunnel from the shoulder as the field passes through.
        "SEQU": [
            Rail(707,815,SIMD3(1.83,2.83,-7.95),SIMD3(4.2,3.32,-7.31),SIMD3(0,0.87,0),56),
            Rail(3724,3858,SIMD3(7,3.82,5.8),SIMD3(6.2,4.11,8.16),SIMD3(0,1.16,0),59),
            Rail(6708,6812,SIMD3(138.4,-52.8,978),SIMD3(148,-53.3,971.9),SIMD3(159.54,-53.76,968.15),54,fixed:true)
        ],
        "KICA": [
            Rail(983,1127,SIMD3(-3,11,14),SIMD3(8,9,11),SIMD3(0,1,0),51),
            Rail(2765,2907,SIMD3(17,7,-6),SIMD3(7,6,-14),SIMD3(0,2,0),51),
            Rail(8655,8771,SIMD3(-21,11,2),SIMD3(-7,14,15),SIMD3(2,1,0),47)
        ],
        "TIOG": [
            Rail(2138,2326,SIMD3(-33,12,-16),SIMD3(8,23,-29),SIMD3(2,3,1),45),
            Rail(4538,4680,SIMD3(26,12,16),SIMD3(30,23,-3),SIMD3(0,1,2),46),
            Rail(13697,13860,SIMD3(-27,17,-15),SIMD3(-34,8,-9),SIMD3(1,4,-1),43)
        ],
        // The lake level and the dam use the same local datum as the
        // highway. A fixed rail holds the distant shoreline while a
        // relative one follows the kart onto the low bridge.
        "DIAB": [
            Rail(129,274,SIMD3(-1793,-207,-808),SIMD3(-1766,-221,-839),SIMD3(-1569,-253,-824),50,fixed:true),
            Rail(4385,4513,SIMD3(-29,15,-29),SIMD3(-36,8,-27),SIMD3(3,6,-1),49),
            Rail(6589,6767,SIMD3(891,-184,-409),SIMD3(923,-188,-410),SIMD3(412,-14,1265),38,fixed:true)
        ],
        "DECP": [
            Rail(3583,3699,SIMD3(-38,20,21),SIMD3(-46,14,24),SIMD3(-2,2,-2),47),
            Rail(3855,4038,SIMD3(-112,31,-31),SIMD3(-79,11,26),SIMD3(3,1,-1),39),
            Rail(5702,5842,SIMD3(-17,11,22),SIMD3(-6,16,32),SIMD3(-3,1,2),49)
        ],
        "EBEY": [
            Rail(1015,1184,SIMD3(23,9,12),SIMD3(36,16,-3),SIMD3(0,2,1),43),
            Rail(2697,2845,SIMD3(-13,17,-14),SIMD3(-4,27,-26),SIMD3(3,2,3),50),
            Rail(3430,3592,SIMD3(-21,13,14),SIMD3(-31,8,19),SIMD3(2,1,-2),43)
        ],
        "GOOS": [
            Rail(153,296,SIMD3(18,8,35),SIMD3(-17,18,29),SIMD3(-5,1,1),46),
            Rail(2871,3024,SIMD3(24,12,-31),SIMD3(17,29,-54),SIMD3(-4,-3,6),52),
            Rail(3531,3700,SIMD3(32,23,-18),SIMD3(57,38,-3),SIMD3(-7,-6,4),55)
        ],
        "VALL": [
            Rail(86,234,SIMD3(43,10,-12),SIMD3(36,6,-17),SIMD3(-8,10,2),51),
            Rail(8187,8369,SIMD3(-31,8,-4),SIMD3(-27,4,11),SIMD3(6,2,-1),43),
            Rail(13284,13475,SIMD3(32,3,9),SIMD3(46,8,11),SIMD3(-21,5,-5),33)
        ],
        "MOKI": [
            Rail(1156,1328,SIMD3(15,8,26),SIMD3(31,23,35),SIMD3(-5,2,3),48),
            Rail(2974,3147,SIMD3(207,341,288),SIMD3(205,351,267),SIMD3(645,237,564),39,fixed:true)
        ],
        "NABR": [
            Rail(864,1018,SIMD3(-6656,305,-37657),SIMD3(-6668,297,-37668),SIMD3(-6757,296,-37674),47,fixed:true),
            Rail(5440,5610,SIMD3(-8467,226,-35955),SIMD3(-8479,231,-35963),SIMD3(-8472,250,-35899),58,fixed:true),
            Rail(8597,8767,SIMD3(-6941,341,-34015),SIMD3(-6960,344,-34026),SIMD3(-6954,325,-33932),37,fixed:true)
        ]
    ]
    private static let arrivals: [String: Rail] = [
        "SEQU": Rail(1.36,3.07,SIMD3(137.3,-53.46,981.3),SIMD3(146.2,-53.93,972.9),SIMD3(159.54,-53.67,968.15),51),
        "KICA": Rail(1.36,3.07,SIMD3(3659,-205.6,-15),SIMD3(3674,-206.8,-24),SIMD3(3901,68,-1710),56),
        "TIOG": Rail(1.36,3.07,SIMD3(-3980,-380,1240),SIMD3(-3938,-383,1234),SIMD3(-2102,-118,385),42),
        "DIAB": Rail(1.36,3.07,SIMD3(903,-174,-427),SIMD3(923,-188,-410),SIMD3(412,-14,1265),38),
        "DECP": Rail(1.36,3.07,SIMD3(-910,8,-564),SIMD3(-883,8,-560),SIMD3(-696,28,-520),50),
        "EBEY": Rail(1.36,3.07,SIMD3(709,35,5309),SIMD3(717,34.5,5307),SIMD3(721,37.6,5273),30),
        "GOOS": Rail(1.36,3.07,SIMD3(1251,44,11283),SIMD3(1225,66,11295),SIMD3(638,-215,12169),52),
        "VALL": Rail(1.36,3.07,SIMD3(2027,91,801),SIMD3(2008,96,793),SIMD3(199,284,234),22),
        "MOKI": Rail(1.36,3.07,SIMD3(569,418,313),SIMD3(519,421,285),SIMD3(-56,231,229),47),
        "NABR": Rail(1.36,3.07,SIMD3(-6972,317,-33858),SIMD3(-6962,315,-33869),SIMD3(-6954,326,-33932),43)
    ]

    static func hasArrival(_ code: String) -> Bool { arrivals[code] != nil }

    static func arrival(_ route: RaceRoute, _ seconds: Double) -> RaceScenic? {
        guard let camera=arrivals[route.code], seconds>=camera.start else { return nil }
        return camera.shot(seconds,Float(route.scale))
    }

    private struct Overlook {
        let start, end: Double
        let look: SIMD3<Float>
        let distance, height, aim, fov: Float
        init(_ start: Double, _ end: Double, _ x: Float, _ z: Float, _ distance: Float,
             _ height: Float, _ aim: Float, _ fov: Float) {
            self.start = start
            self.end = end
            self.look = SIMD3(x, 0, z)
            self.distance = distance
            self.height = height
            self.aim = aim
            self.fov = fov
        }
    }

    private static let overlooks: [String: Overlook] = [
        "YOSE": .init(1070, 1277, -0.51, -0.86, 23, 2.93, 7.4, 58),
        "MORA": .init(432, 600, -0.167, -0.986, 116, 49, 48, 56),
        "ROMO": .init(665, 794, -0.69, 0.72, 34, 14, 4, 48),
        "LAVO": .init(959, 1127, 0.54, 0.84, 41, 17, 4, 49),
        "ACAD": .init(842, 991, 0.59, 0.81, 54, 22, 5, 51),
        "WHSA": .init(550, 746, -0.77, 0.64, 49, 17, 3, 50),
        "YELL": .init(378, 552, -0.55, 0.83, 44, 22, 1, 52),
        "SUCR": .init(385, 525, 0.77, -0.64, 35, 12, 3, 46)
    ]

    /// Joshua Tree and Bryce marquees use GPS chainage, while the regional
    /// overlooks use road distance. Keep angles and timing in those units.
    static func shot(_ route: RaceRoute, _ d: Double, path: Int, anchor: SIMD3<Float>, continuous: Bool = false) -> RaceScenic? {
        guard d >= 0 && d < route.length else { return nil }
        let up = SIMD3<Float>(0, 1, 0)
        let gps = route.surveyMetres(at:d,continuous:continuous || route.code=="EBEY")
        func cut(_ eye: SIMD3<Float>, _ target: SIMD3<Float>, _ fov: Float) -> RaceScenic {
            RaceScenic(eye: eye, target: target, fov: fov)
        }
        func geo(_ e: Double, _ n: Double, _ h: Double) -> SIMD3<Float> {
            let p = route.code == "JOTR" ? SIMD3(e - 576500, h - 1270, 3764100 - n)
                                         : SIMD3(e - 397100, h - 2300, 4164500 - n)
            return SIMD3<Float>(p * route.scale)
        }
        if route.code == "JOTR" {
            if gps > 306 && gps < 394 {
                let f = ease(306, 394, gps)
                return cut(geo(576697 - 47*f, 3764097 + 28*f, 1314 - 21*f), anchor + up * Float(19 - 11*f), 45)
            }
            if gps > 574 && gps < 652 {
                let f = ease(574, 652, gps)
                let cap = geo(576428, 3764233, 1276)
                return cut(geo(576471 - 19*f, 3764210 - 11*f, 1305 + 6*f), anchor + (cap-anchor)*0.37, 41)
            }
            if gps > 929 && gps < 972 && path == 2 {
                let f = (gps - 929) / 43
                return cut(geo(576364 + 21*f, 3764045 - 13*f, 1291 + f), anchor + up*1.35, 33)
            }
            if gps > 1110 && gps < 1182 {
                let f = ease(1110, 1182, gps)
                return cut(geo(576606 - 12*f, 3763995 + 21*f, 1296 + 11*f), anchor + up*4, 26)
            }
            return nil
        }
        if route.code == "BRCA" {
            if gps > 218 && gps < 287 {
                let f = ease(218, 287, gps), cap = geo(397198.5, 4164598.5, 2393.2)
                return cut(geo(397132 + 9*f, 4164649 - 27*f, 2416 - 9*f), cap + (anchor-cap)*0.395, 47)
            }
            if gps > 386 && gps < 457 {
                let f = ease(386, 457, gps), cap = geo(397198, 4164506, 2376)
                return cut(geo(397181 + 14*f, 4164533 - 6*f, 2418 - 5*f), cap + (anchor-cap)*0.26, 39)
            }
            if gps > 651 && gps < 700 {
                let f = ease(635, 702, gps)
                return cut(geo(397299 + 2.9*f, 4164371 - 1.9*f, 2322.3 + 1.9*f), geo(397299, 4164391, 2327.4 - 2*f), 60)
            }
            if gps > 1195 && gps < 1312 {
                let f = ease(1195, 1312, gps)
                return cut(geo(397306 - 54*f, 4163998 + 65*f, 2349 - 16*f), anchor + up*22, 55)
            }
            if gps > 1600 && gps < 1667 {
                let f = ease(1600, 1667, gps)
                return cut(route.point(route.chain(1616 + f*23), lane: 0.3, y: 4),
                           route.point(route.chain(1653), lane: -3, y: 11 + 17*f), 70)
            }
            if gps > 1772 && gps < 1970 {
                let f = ease(1772, 1970, gps), cap = geo(397107, 4164504, 2376)
                return cut(geo(397109 + 2*f, 4164538 - 20*f, 2426 + 4*f), cap + (anchor-cap)*0.42, 41)
            }
            return nil
        }
        // Hold the axis on the surveyed road instead of the kart. A slide,
        // boost or a pass must not swing a long-lens camera. These are
        // Watch cuts only, never a change to player steering or chase.
        let metres=d/route.scale
        let scale=Float(route.scale)
        let center=route.point(d)
        if route.code=="MOKI", (3848.0..<3997.0).contains(gps) {
            // The upper rise is nearly the same value as the gravel.
            // Look back along the approach with the drop beyond it.
            let t=ease(3848,3997,gps)
            let eye=route.point(d+(15+10*t)*route.scale,lane:-2,y:(4+4*t)*route.scale)
            return cut(eye,center+up*1.6*scale,48)
        }
        if let rails=passes[route.code] {
            return rails.first { ($0.start..<$0.end).contains(gps) }?.shot(gps,scale,center:center)
        }
        // Track the line across the Escalante. Fall away from the crest,
        // leaving enough room for the road to read on both sides.
        if route.code=="HOGB" {
            if (554.0..<679.0).contains(metres) {
                let f=Float(ease(554,679,metres))
                let eye=center+SIMD3(-19-12*f,8+14*f,-32+14*f)*scale
                return cut(eye,center+SIMD3(2,1.8,0)*scale,42)
            }
            if (8013.0..<8177.0).contains(metres) {
                let f=Float(ease(8013,8177,metres))
                let eye=center+SIMD3(-18+45*f,9+21*f,46+9*f)*scale
                return cut(eye,route.point(d+17*route.scale)+up*scale*1.7,39+6*f)
            }
        }
        if route.code=="LCYN" {
            if (846.0..<979.0).contains(metres) {
                let f=Float(ease(846,979,metres))
                // Float along the stream bed. Aim around the narrowing
                // bend instead of crossing into the trees on the bank.
                let back=route.point(d-28*route.scale)
                let eye=back+SIMD3(-4-5*f,17-9*f,-1)*scale
                return cut(eye,route.point(d+11*route.scale)+up*(3.9+2*f)*scale,52)
            }
            if (6911.0..<7054.0).contains(metres) {
                let f=Float(ease(6911,7054,metres))
                let eye=route.point(d+25*route.scale)+SIMD3(-3,5+6*f,-5)*scale
                return cut(eye,center+up*scale*3.1,45)
            }
        }
        if route.code=="BURR" {
            if (3598.0..<3736.0).contains(metres) {
                let f=Float(ease(3598,3736,metres))
                let eye=center+SIMD3(-35+11*f,10+23*f,14+25*f)*scale
                return cut(eye,center+SIMD3(13,2-9*f,-12)*scale,44)
            }
            if (4063.0..<4185.0).contains(metres) {
                // Cross the uphill shoulder looking down the Fold. The
                // opposite wall projects past the DEM at the first turn.
                let f=Float(ease(4063,4185,metres))
                let eye=SIMD3<Float>(17606-20*f,-119+21*f,2784-26*f)*scale
                return cut(eye,center+SIMD3(2,3,0)*scale,41+2*f)
            }
            if (4786.0..<4908.0).contains(metres) {
                let f=Float(ease(4786,4908,metres))
                let eye=SIMD3<Float>(17768+22*f,-196+7*f,2740+38*f)*scale
                return cut(eye,center+SIMD3(2,2,0)*scale,49)
            }
        }
        if route.code=="MEND", (778.0..<914.0).contains(metres) {
            let f=Float(ease(778,914,metres))
            let center=route.point(d)
            return cut(center+SIMD3(36-17*f,19+10*f,-33)*scale,
                       center+SIMD3(-6,3,9)*scale,43)
        }
        if route.code=="PSUR", (1754.0..<1897.0).contains(metres) {
            let f=Float(ease(1754,1897,metres))
            let eye=SIMD3<Float>(-597-33*f,103+6*f,-2796+83*f)*scale
            let aim=route.point(d+15*route.scale)-up*(5+11*f)*scale
            return cut(eye,aim,38+6*f)
        }
        if route.code=="LEOC", (7558.0..<7688.0).contains(metres) {
            let f=Float(ease(7558,7688,metres))
            let center=route.point(d)
            return cut(center+SIMD3(32+16*f,22+12*f,-28+5*f)*scale,
                       center+SIMD3(-8,1.4,7)*scale,44)
        }
        if let shot = overlooks[route.code], d > shot.start && d < shot.end {
            let f = Float(ease(shot.start, shot.end, d)), side = simd_cross(shot.look, up)
            var eye = anchor - shot.look * shot.distance
            eye += up * (shot.height + (1-f)*4.5) + side * (5-f*10)
            return cut(eye, anchor + up*shot.aim, shot.fov)
        }
        let start = ["GRSM": 767.0, "REDW": 442, "OLYM": 606][route.code] ?? route.length * 0.68
        if d > start && d < start + 108 {
            return cut(route.point(d - 7.6, lane: -0.5, y: 1.68), anchor + up*2.08 - route.frame(d).columns.2*1.7, 55)
        }
        if d > route.length*0.845 && d < route.length*0.845 + 80 {
            return cut(route.point(d + 7.1, lane: 2.87, y: 1.49), anchor + up*0.96, 39.5)
        }
        return nil
    }
}

extension RaceSession {
    var scenic: RaceScenic? {
        guard !isSplit, touring, hud.watching, hud.laps.isEmpty, !hud.finished, let kart = karts.first else { return nil }
        return RaceScenic.shot(route, kart.station, path: kart.path, anchor: kart.position, continuous:presenting)
    }
}
