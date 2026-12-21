import MetalKit
import simd

/// Frozen render data for one race tick. The first four lanes mirror
/// pickups.gd's brass pin, ground locator, camera halo and catch illustration.
struct RaceItemsFrame {
    struct Pin {
        var right, up, back, center: V4
    }
    struct Mark {
        var center, right, up, color: V4
    }
    private static let inks: [V3] = [
        V3(0.37,2.2,0.962), V3(1.91,1.05,2.71), V3(0.18,1.37,2.87),
        V3(3.56,0.89,0.16), V3(1.94,0.891,0.256), V3(1.37,1.37,3.41), V3(3.32,1.42,0.149)
    ]
    var pins = [Pin]()
    var marks = [Mark]()
    var domes = [Mark]()
    private var bases = [Int: Matrix]()

    private func smooth(_ lo: Float, _ hi: Float, _ x: Float) -> Float {
        let t = min(1, max(0, (x - lo) / (hi - lo)))
        return t * t * (3 - 2 * t)
    }
    private func xyz(_ p: V4) -> V3 { V3(p.x,p.y,p.z) }

    private mutating func sprite(_ k: Float, _ p: V3, _ size: Float, _ c: V3,
                                 _ alpha: Float, _ phase: Float = 0, _ value: Float = 0) {
        guard alpha > 0.001, size > 0.001 else { return }
        marks.append(Mark(center: V4(p,k), right: V4(0,0,0,size), up: V4(phase,value,0,0), color: V4(c,alpha)))
    }
    private mutating func ring(_ p: V3, _ right: V3, _ back: V3, _ c: V3,
                               _ alpha: Float, _ phase: Float, _ pulse: Float) {
        marks.append(Mark(center: V4(p,0), right: V4(right,phase), up: V4(back,pulse), color: V4(c,alpha)))
    }

    mutating func update(race: RaceSession, eye: V3, surface: RacePickupSurface, seat: Int = 0) {
        pins.removeAll(keepingCapacity: true)
        marks.removeAll(keepingCapacity: true)
        domes.removeAll(keepingCapacity: true)
        guard race.rules == .full, race.karts.indices.contains(seat) else { return }
        let player = race.karts[seat]
        let t = Float(race.raceTime)
        let blue = V3(0.583,2.167,2.27)
        for gate in race.pickups {
            let ahead = Float(race.route.gap(gate.station - player.station))
            if race.route.isStage && (ahead < -2.6 || ahead >= 77) { continue }
            let age = Float(gate.age)
            if (ahead <= -7 && age > 0.52) || ahead > 81 || simd_distance_squared(gate.position,eye) > 10000 { continue }
            if bases[gate.id] == nil { bases[gate.id] = surface.frame(at: gate.position, facing: gate.model) }
            let base = bases[gate.id] ?? gate.model
            let x = xyz(base.columns.0), y = xyz(base.columns.1), z = xyz(base.columns.2)
            let foot = xyz(base.columns.3)
            let phase = t + Float(gate.lane * 0.086 + gate.station * 0.12)
            let pulse = min(1,max(0,age / 0.15))
            if ahead > -7 {
                ring(foot + y * 0.038, x * 1.06, z * 1.06, blue, smooth(0,1,pulse), phase, pulse)
            }
            let appear = 0.68 + 0.32 * smooth(0.15,0.245,age)
            let size = (appear + 0.154 * sin(.pi * appear)) * smooth(-0.75,1.15,ahead) * (1 - smooth(52,77,ahead))
            if gate.ready && size > 0.001 {
                let lift = 1.13 + 0.094 * sin(phase * 3.66) + 0.22 * sin(appear * .pi)
                let center = foot + y * lift
                let yaw = 0.28 * sin(phase * 2.66) + 0.74 * (1 - appear)
                pins.append(Pin(right: V4(x,size), up: V4(y,yaw), back: V4(z,phase), center: V4(center,7)))
                sprite(1,center,1.34 * size,blue,0.85,phase)
            }
            if let award = gate.award, age >= 0, age < 0.52,
               let kart = race.karts.first(where: { $0.driver == gate.owner && $0.visible }) {
                let ink = Self.inks[award.rawValue]
                let start = foot + y * 1.14, target = kart.position + simd_normalize(xyz(kart.model.columns.1)) * 1.59
                let u = min(1,age / 0.30), v = age / 0.52
                let s = sin(.pi * u), flip = smooth(0,0.48,u)
                if u < 1 {
                    let point = start + (target-start) * (1-pow(1-u,2.6)) + V3(0,0.89*s,0)
                    let span = 0.724 * (0.78 + 0.14*s) * (1 - smooth(0.61,1,u))
                    sprite(3,point,1.78 * span,ink,0.43)
                    sprite(4,point,span,V3(repeating:1),0.99,flip,flip < 0.5 ? 7 : Float(award.rawValue))
                }
                for j in 0..<(kart.driver == race.driver ? 14 : 8) {
                    let a = Float(j) * 2.399 + Float(award.rawValue) * 1.3
                    let r = (0.69 + 0.32*sin(Float(j)*32.1)) * (1-pow(1-v,4))
                    let p = target + xyz(kart.model.columns.0) * (cos(a) * r * (0.62/1.62))
                    let q = p + V3(0,sin(a)*r + 0.39*sin(v * .pi) - v*v,0)
                    sprite(2,q,0.071 + 0.072*sin(v * .pi),ink,min(1,(1-v)*1.89),a + 3.1*v)
                }
            }
        }
        for e in race.effects where simd_distance_squared(e.position,eye) < 115 * 115 {
            let age = Float(e.age), duration = Float(e.duration)
            guard age >= 0, age < duration else { continue }
            let x = simd_normalize(xyz(e.model.columns.0)), y = simd_normalize(xyz(e.model.columns.1))
            let z = simd_normalize(xyz(e.model.columns.2))
            let ink = Self.inks[e.kind.rawValue]
            let p = e.position, opacity = min(1,(duration-age)*5)
            if e.trail {
                let w = 1 - age / duration
                sprite(3,p + y*(0.09 + 0.16*age),0.36,ink,0.46*w)
                sprite(2,p + y*(0.15 + 0.23*age),0.105,ink,0.92*w,age*7)
                continue
            }
            switch e.kind {
            case .canopy:
                let center = p + y * 0.931
                let energy = opacity * (e.owner == race.driver ? 0.65 : 0.78)
                domes.append(Mark(center: V4(center,1.652), right: V4(x,t), up: V4(y,0), color: V4(ink,energy)))
                ring(p + y * 0.057,x * 1.49,z * 1.49,ink,energy,t,1)
                for j in 0..<8 {
                    let a = Float(j)*2.3999+t*1.76, h = cos(a*1.2+Float(j)*5.17)*1.017
                    let q = center + (x*cos(a) + z*sin(a)) * sqrt(1.458*1.458-h*h) + y*h
                    sprite(2,q,0.114,V3(1.71,1.91,0.975),energy,a)
                }
            case .firefly, .aurora:
                let color = e.kind == .firefly ? V3(2.22,1.37,0.18) : V3(0.184,1.92,2.67)
                for j in 0..<14 {
                    let angle = 0.13 + Float(j)*0.47, spin = 1.32*angle + t*3.92
                    let r = 1.07 + 0.147*sin(spin*1.62)
                    let q = p + (x*sin(spin)+z*cos(spin))*r + y*(0.82+0.48*sin(angle+t*3.13))
                    sprite(3,q,0.299,color,0.48*opacity)
                    sprite(2,q,0.082,color,0.89*opacity,spin*0.4)
                }
            case .gust, .sun:
                let v = age / duration
                let span = e.kind == .gust ? 0.64 + 3.81*v : 0.65+1.62*v
                ring(p + y * 0.085,x*span,z*span,ink,opacity*(1-v),t,1)
                for j in 0..<15 {
                    let angle = Float(j)*2.3999 + 3.11*v
                    let q = p + (x*sin(angle)+z*cos(angle))*span + y*(0.19+v*(0.67+0.54*cos(angle*3)))
                    sprite(2,q,0.071+0.062*sin(v * .pi),ink,opacity*(1-v),angle+v*9)
                }
            case .stone, .weed:
                let radius: Float = e.kind == .stone ? 0.244 : 0.493
                let center = p + y * (radius + 0.04)
                sprite(3,center,1.28,ink,0.44*opacity)
                sprite(5,center,radius,ink,opacity,age,Float(e.kind.rawValue))
                for j in 1...4 {
                    let point = center + z*(0.42*Float(j))
                    sprite(3,point,radius*(1.51-0.25*Float(j)),ink,(0.62-0.118*Float(j))*opacity)
                }
            }
        }
    }
}

@MainActor
final class RaceItems {
    private let pin: RaceBatch
    private let surface: RacePickupSurface
    private let atlas: MTLTexture
    private let metal, sprite, dome: MTLRenderPipelineState
    private let solid, translucent: MTLDepthStencilState
    private var frame = RaceItemsFrame()

    init(device: MTLDevice, library: MTLLibrary, landscape: RaceLandscape, samples:Int = 1) throws {
        pin = landscape.pin
        surface = RacePickupSurface(landscape)
        atlas = try MTKTextureLoader(device: device).newTexture(URL: landscape.icons,
            options: [.SRGB: true, .generateMipmaps: true, .origin: MTKTextureLoader.Origin.topLeft])
        guard atlas.width == 2048, atlas.height == 256 else { throw ParkContentError.invalid("Bad badge atlas") }
        func pipeline(_ vertex: String, _ fragment: String, alpha: Bool) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.rasterSampleCount = samples
            p.label = vertex
            p.vertexFunction = library.makeFunction(name: vertex)
            p.fragmentFunction = library.makeFunction(name: fragment)
            p.depthAttachmentPixelFormat = .depth32Float
            let color = p.colorAttachments[0]!
            color.pixelFormat = .rgba16Float
            if alpha {
                color.isBlendingEnabled = true
                color.writeMask = [.red,.green,.blue]
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            }
            return try device.makeRenderPipelineState(descriptor: p)
        }
        func state(write: Bool) throws -> MTLDepthStencilState {
            let test = MTLDepthStencilDescriptor()
            test.depthCompareFunction = .greater
            test.isDepthWriteEnabled = write
            guard let result = device.makeDepthStencilState(descriptor: test)
            else { throw ParkContentError.invalid("Race item depth state") }
            return result
        }
        solid = try state(write: true)
        translucent = try state(write: false)
        metal = try pipeline("racePinVertex","racePinFragment",alpha: false)
        sprite = try pipeline("raceMarkVertex","raceMarkFragment",alpha: true)
        dome = try pipeline("raceDomeVertex","raceDomeFragment",alpha: true)
    }

    func draw(_ encoder: MTLRenderCommandEncoder, race: RaceSession, eye: V3, vertices: MTLBuffer, indices: MTLBuffer, seat: Int = 0) {
        guard race.rules == .full else { return }
        frame.update(race: race, eye: eye, surface: surface,seat:seat)
        guard !frame.pins.isEmpty || !frame.marks.isEmpty || !frame.domes.isEmpty else { return }
        encoder.pushDebugGroup("Trail badges and powers")
        encoder.setCullMode(.none)
        encoder.setFragmentTexture(atlas, index: 12)
        // Metal saves these bytes in the command buffer. No shared memory
        // is mutated while an earlier frame is still executing.
        func batches<T>(_ values: [T], draw: (Int) -> Void) {
            let stride = MemoryLayout<T>.stride
            let maxCount = 4096 / stride
            values.withUnsafeBytes { raw in
                guard let bytes = raw.baseAddress else { return }
                var first = 0
                while first < values.count {
                    let count = min(values.count-first,maxCount)
                    encoder.setVertexBytes(bytes.advanced(by: first * stride), length: count * stride, index: 6)
                    draw(count)
                    first += count
                }
            }
        }
        if !frame.pins.isEmpty {
            encoder.setVertexBuffer(vertices, offset: 0, index: 0)
            encoder.setRenderPipelineState(metal)
            encoder.setDepthStencilState(solid)
            batches(frame.pins) { count in
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: pin.count, indexType: .uint32,
                    indexBuffer: indices, indexBufferOffset: pin.start * 4, instanceCount: count,
                    baseVertex: pin.base, baseInstance: 0)
            }
        }
        encoder.setDepthStencilState(translucent)
        if !frame.domes.isEmpty {
            encoder.setRenderPipelineState(dome)
            batches(frame.domes) { count in
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 24*12*6, instanceCount: count)
            }
        }
        if !frame.marks.isEmpty {
            encoder.setRenderPipelineState(sprite)
            batches(frame.marks) { count in
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: count)
            }
        }
        encoder.popDebugGroup()
    }
}
