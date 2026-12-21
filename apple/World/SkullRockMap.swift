import CoreGraphics
import Foundation

/// Static north-up base map. One pixel spans one metre, with a half-pixel
/// offset to sample at the centre of each cell. Live pins are a UI overlay.
enum SkullRockMap {
    nonisolated static func image(ground: SkullRockGround) -> CGImage? {
        guard ground.district == nil else { return nil } // The whole district uses one regional atlas.
        let width = Int(SkullRockGround.width), height = Int(SkullRockGround.depth)
        let size = width * height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes = context.data?.bindMemory(to: UInt8.self, capacity: size * 4)
        else { return nil }

        var bed = [Float](repeating: 0, count: size)
        var relief = bed
        for j in 0..<height {
            let z = SkullRockGround.north + Double(j) + 0.5
            for i in 0..<width {
                let x = SkullRockGround.west + Double(i) + 0.5
                let index = j * width + i
                let y = ground.altitude(x: x, z: z)
                bed[index] = Float(y)
                relief[index] = Float(max(y, ground.top(x: x, z: z) ?? y))
            }
        }

        for j in 0..<height {
            let north = max(0, j - 1) * width, south = min(height - 1, j + 1) * width
            for i in 0..<width {
                let p = j * width + i
                let west = max(0, i - 1) + j * width, east = min(width - 1, i + 1) + j * width
                let dx = (relief[east] - relief[west]) * 0.5
                let dz = (relief[south + i] - relief[north + i]) * 0.5
                // Northwest light on the actual rock crowns, a much gentler
                // elevation tint and contour strokes on the underlying sand.
                let rock = min(1, (relief[p] - bed[p]) * 1.5)
                let light = (0.85 * dx + 0.55 * dz) / (1 + dx * dx + dz * dz).squareRoot()
                let slope = abs(bed[east] - bed[west]) + abs(bed[south + i] - bed[north + i])
                let contour = (bed[p] / 5).rounded()
                let distance = abs(bed[p] - contour * 5)
                let line = max(0, 1 - distance / max(0.015, slope * 0.55))
                let ink: Float = Int(contour).isMultiple(of: 5) ? 28 : 16
                let tint = min(15, max(-16, (bed[p] - 50) * 0.3))
                let shade = light * 51 + tint - line * ink * (1 - rock)
                bytes[p * 4] = UInt8(clamping: Int(224 + shade - rock * 24))
                bytes[p * 4 + 1] = UInt8(clamping: Int(195 + shade - rock * 35))
                bytes[p * 4 + 2] = UInt8(clamping: Int(149 + shade - rock * 29))
                bytes[p * 4 + 3] = 255
            }
        }

        if let routes = ground.routes {
            // Convert the source's local east/south metres to Core Graphics.
            context.translateBy(x: 1056, y: CGFloat(height) - 320)
            context.scaleBy(x: 1, y: -1)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            func trace(_ lines: [[[Double]]], _ width: CGFloat, _ ink: CGColor) {
                context.beginPath()
                for line in lines {
                    guard let first = line.first else { continue }
                    context.move(to: CGPoint(x: first[0], y: first[1]))
                    for pair in line.dropFirst() {
                        context.addLine(to: CGPoint(x: pair[0], y: pair[1]))
                    }
                }
                context.setLineWidth(width)
                context.setStrokeColor(ink)
                context.strokePath()
            }
            let cream = CGColor(red: 1, green: 0.956, blue: 0.813, alpha: 1)
            let umber = CGColor(red: 0.405, green: 0.311, blue: 0.225, alpha: 0.94)
            let ochre = CGColor(red: 0.651, green: 0.344, blue: 0.133, alpha: 1)
            let roads = [routes.road] + routes.camp
            trace(roads, 8.2, umber)
            trace(roads, 5.6, cream)
            let paths = [routes.walk] + routes.spurs
            trace(paths, 3.7, cream)
            context.setLineDash(phase: 0, lengths: [3, 3])
            trace(paths, 1.8, ochre)
            context.setLineDash(phase: 0, lengths: [])
            trace([routes.loop, routes.approach], 6.2, cream)
            trace([routes.loop, routes.approach], 3.4, ochre)
        }
        return context.makeImage()
    }
}

// Region.base and tile pages carry differenced elevations with a separate
// land-cover channel. Keep the production relief palette and contour spacing.
extension SkullRockMap {
    static func relief(_ data:Data,width:Int,height:Int,step:Double)->CGImage? {
        let n = width*height, stride = data.count/n
        guard n*stride==data.count, (3...4).contains(stride),
              let space = CGColorSpace(name:CGColorSpace.sRGB),
              let box = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                                  space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let out = box.data?.bindMemory(to:UInt8.self,capacity:n*4) else { return nil }
        var elevations = [Double](repeating:0,count:n)
        var h:UInt16 = 0
        for j in 0..<n {
            if j%width==0 { h=0 }
            let i = j*stride
            h &+= UInt16(data[i]) | UInt16(data[i+1])<<8
            elevations[j] = Double(h)/12-128
        }
        for j in 0..<height {
            for i in 0..<width {
                let k = j*width+i, h = elevations[k], kind = data[k*stride+2]
                let ink:SIMD3<Double>
                if kind==80 { ink = [116,182,186] }
                else if kind==70 { ink = [242,245,234] }
                else if kind==10 { ink = [184,190,131] }
                else if h>1550 { ink = [226,185,134] }
                else if h>1040 { ink = [236,204,158] }
                else if h>500 { ink = [241,219,176] }
                else { ink = [245,231,201] }
                let dx = (elevations[i<width-1 ? k+1:k]-elevations[i>0 ? k-1:k])/step
                let dz = (elevations[j<height-1 ? k+width:k]-elevations[j>0 ? k-width:k])/step
                let slope = sqrt(1+(dx*dx+dz*dz)*1.12)
                let stripe = step>16 && h.truncatingRemainder(dividingBy:240)<min(60,(abs(dx)+abs(dz))*step*0.2)
                let tint = (1.02+dx*0.44+dz*0.31)/slope*0.74+0.27-(stripe ? 0.08:0)
                let gain = kind==80 ? 1:max(0.66,min(1.16,tint))
                for c in 0..<3 { out[k*4+c] = UInt8(clamping:Int((ink[c]*gain+Double(c-1)*18*(1-gain)).rounded())) }
                out[k*4+3] = 255
            }
        }
        return box.makeImage()
    }
}
