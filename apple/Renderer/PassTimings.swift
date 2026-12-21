import Metal
import QuartzCore

/// Timestamp diagnostics for the serial --race-smoke --profile path only.
/// Each frame must be complete before this buffer is recycled. Vertex work
/// can overlap other passes, so stage durations should not be summed.
final class PassTimings {
    enum Pass:Int, CaseIterable { case landscape, karts, scene, light, film }
    private let device:MTLDevice
    private let buffer:MTLCounterSampleBuffer
    private let start:Double
    private let gpu:MTLTimestamp
    private var used=[Pass]()
    private var values=[[UInt64]](repeating:[],count:Pass.allCases.count*2)

    init(device:MTLDevice) throws {
        guard device.supportsCounterSampling(.atStageBoundary),
              let clock=device.counterSets?.first(where:{ $0.name==MTLCommonCounterSet.timestamp.rawValue }) else {
            throw ParkContentError.invalid("Metal stage timestamps unavailable")
        }
        let spec=MTLCounterSampleBufferDescriptor()
        spec.counterSet=clock
        spec.storageMode = .shared
        spec.sampleCount=Pass.allCases.count*4
        self.device=device
        buffer=try device.makeCounterSampleBuffer(descriptor:spec)
        start=CACurrentMediaTime()
        gpu=device.sampleTimestamps().gpu
    }

    func mark(_ pass:Pass,_ descriptor:MTLRenderPassDescriptor) throws {
        guard let times=descriptor.sampleBufferAttachments[0] else {
            throw ParkContentError.invalid("Cannot time \(pass)")
        }
        let i=pass.rawValue*4
        times.sampleBuffer=buffer
        times.startOfVertexSampleIndex=i
        times.endOfVertexSampleIndex=i+1
        times.startOfFragmentSampleIndex=i+2
        times.endOfFragmentSampleIndex=i+3
        used.append(pass)
    }

    func finish(measure:Bool) throws {
        defer { used.removeAll(keepingCapacity:true) }
        guard measure else { return }
        let range=0..<Pass.allCases.count*4
        guard let data=try buffer.resolveCounterRange(range),
              data.count==range.count*MemoryLayout<MTLCounterResultTimestamp>.stride else {
            throw ParkContentError.invalid("Missing Metal timestamps")
        }
        try data.withUnsafeBytes { raw in
            let times=raw.bindMemory(to:MTLCounterResultTimestamp.self)
            for pass in used {
                for k in 0..<2 {
                    let i=pass.rawValue*4+k*2
                    let a=times[i].timestamp, b=times[i+1].timestamp
                    guard b>=a && b != UInt64.max else { throw ParkContentError.invalid("Invalid \(pass) timing") }
                    values[i/2].append(b-a)
                }
            }
        }
    }

    func report(_ code:String) throws {
        let end=device.sampleTimestamps().gpu
        guard end>gpu else { throw ParkContentError.invalid("Metal clock did not advance") }
        let scale=1000*(CACurrentMediaTime()-start)/Double(end-gpu)
        for pass in Pass.allCases {
            let vertex=values[pass.rawValue*2].sorted(),fragment=values[pass.rawValue*2+1].sorted()
            if vertex.isEmpty { continue }
            print(String(format:"%@ • %@ • %d frames • vertex p50 %.2f ms • fragment p50 %.2f p95 %.2f ms",
                         code,String(describing:pass),vertex.count,Double(vertex[vertex.count/2])*scale,
                         Double(fragment[fragment.count/2])*scale,Double(fragment[fragment.count*95/100])*scale))
        }
    }
}
