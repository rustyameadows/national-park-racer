import Foundation

/// Soft shade under the distant junipers and pines along Loop Road.
/// Use one draw per tree from the last mesh tier in grand_canyon/botany.py.
/// A separate channel for each range keeps the hillside clear once a stand
/// passes out of view. Both directions of the road use the same ground frame.
enum CinderShade {
    static let width = 6144, rows = 2560
    static let west: Float = -11008, north: Float = 8192
    static let pitch: Float = 2.5

    static func field(_ objects: Data, _ batches: Data) throws -> Data {
        let error = ParkContentError.invalid("Loop Road canopy")
        guard !objects.isEmpty, objects.count % 64 == 0, !batches.isEmpty, batches.count % 52 == 0 else {
            throw error
        }
        var bytes = Data(count: width*rows*2)
        try bytes.withUnsafeMutableBytes { out in
            let map = out.bindMemory(to: UInt8.self)
            try objects.withUnsafeBytes { source in
                let v = source.bindMemory(to: Float.self)
                try batches.withUnsafeBytes { raw in
                    let groups = raw.bindMemory(to: Float.self)
                    for j in stride(from: 0, to: groups.count, by: 13) {
                        let channel: Int
                        switch (groups[j+11],groups[j+12]) {
                        case (167,761): channel = 0
                        case (161,1140),(188,1270): channel = 1
                        default: continue
                        }
                        guard let start=Int(exactly:groups[j+2]), let count=Int(exactly:groups[j+3]),
                              start >= 0, count > 0, start <= v.count/16-count else { throw error }
                        for i in start..<(start+count) {
                            let a=i*16
                            let x=(v[a+3]-west)/pitch-0.5, z=(v[a+11]-north)/pitch-0.5
                            let scale=hypot(v[a],v[a+8])
                            guard x.isFinite, z.isFinite, scale.isFinite else { throw error }
                            guard x >= -0.5, z >= -0.5, x < Float(width)-0.5, z < Float(rows)-0.5 else { continue }
                            // The narrowest crown still covers the nearest ground texel.
                            let radius=min(3.9,max(1.12,scale*(channel==0 ? 1.4 : 1.95)))
                            stamp(map,x,z,radius,channel)
                        }
                    }
                }
            }
        }
        return bytes
    }

    private static func stamp(_ map: UnsafeMutableBufferPointer<UInt8>, _ x: Float, _ z: Float,
                              _ radius: Float, _ channel: Int) {
        let inverse=1/(radius*radius)
        let col=Int(x), row=Int(z), half=Int(radius)+1
        for b in max(0,row-half)...min(rows-1,row+half) {
            let dz=Float(b)-z
            for a in max(0,col-half)...min(width-1,col+half) {
                let dx=Float(a)-x
                let f=1-(dx*dx+dz*dz)*inverse
                if f > 0 {
                    let index=2*(b*width+a)+channel
                    let shade=UInt8((255*f*(0.38+0.62*f)).rounded())
                    map[index]=max(map[index],shade)
                }
            }
        }
    }
}
