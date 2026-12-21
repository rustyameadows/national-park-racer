import Foundation

/// The regional atlas packs roads in RG, slope in B and sun visibility in A.
/// The shadow sweep shears rays from the western edge of a moving strip.
/// Its phase used to jump by a fraction of a cell each time the strip moved.
/// Preserve the already drawn visibility of overlapping land, at full grid
/// resolution. No frame colours, geometry or driving data participate.
enum SurveyLight {
    static func carry(_ current:Data, from previous:Data, east:Int, south:Int) -> Data {
        let side=1536, span=512
        guard current.count==side*side*4, previous.count==current.count,
              (-512...512).contains(east), (-512...512).contains(south),
              east.isMultiple(of:32), south.isMultiple(of:32) else { return current }
        var result=current
        previous.withUnsafeBytes { src in
            result.withUnsafeMutableBytes { dst in
                let old=src.bindMemory(to:UInt8.self), next=dst.bindMemory(to:UInt8.self)
                for (step,base) in [(8,0),(32,span)] {
                    let u=east/step, v=south/step
                    let shift=(u+v*side)*4
                    let left=max(0,-u), right=min(span,span-u)
                    for y in max(0,-v)..<min(span,span-v) {
                        let row=(base+y)*side
                        let border=min(y+v,span-1-y-v)
                        for x in left..<right {
                            let k=(row+x)*4+3, j=k+shift
                            // Keep newly arrived high-resolution relief. Fade
                            // out the previous strip along its outer 16 cells.
                            if old[j]==next[k] || old[j-1] != next[k-1] { continue }
                            let weight=min(16,border,x+u,span-1-x-u)
                            next[k]=UInt8((Int(old[j])*weight+Int(next[k])*(16-weight)+8)>>4)
                        }
                    }
                }
            }
        }
        return result
    }
}
