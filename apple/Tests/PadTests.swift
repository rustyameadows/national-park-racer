import Foundation
import GameController

@main struct PadTests {
    @MainActor static func main() {
        var edges = PadEdges()
        var input = PadReading()
        input.keys = [.accept]
        precondition(edges.sample(input,at:0,menu:true).isEmpty)
        input = PadReading()
        precondition(edges.sample(input,at:0.01,menu:true).isEmpty)
        input.keys = [.accept]
        precondition(edges.sample(input,at:0.02,menu:true) == [.accept])
        precondition(edges.sample(input,at:0.03,menu:true).isEmpty)
        edges.release()
        precondition(edges.sample(input,at:0.04,menu:false).isEmpty)
        input = PadReading()
        _ = edges.sample(input,at:0.1,menu:true)
        input.left.x = 0.93
        precondition(edges.sample(input,at:0.15,menu:true) == [.right])
        precondition(edges.sample(input,at:0.46,menu:true).isEmpty)
        precondition(edges.sample(input,at:0.55,menu:true) == [.right])
        precondition(edges.sample(input,at:1.26,menu:false).isEmpty)
        precondition(PadReading.axis(-1,zone:0.14) == -1 && PadReading.axis(0.12,zone:0.14) == 0)
        precondition(PadKind("DualSense Wireless Controller") == .ps5 && PadKind("Xbox") == .xbox)
        precondition(PadKind("Nintendo Switch Pro Controller") == .nintendo)
        // Exercise the actual Game Controller reader using Apple's mutable
        // gamepad snapshot, including simultaneous steering, gas and drift.
        let snapshot = GCController.withExtendedGamepad()
        guard let native = snapshot.extendedGamepad else { fatalError("Missing extended layout") }
        native.buttonA.setValue(1)
        native.leftThumbstick.setValueForXAxis(-0.76, yAxis:0.05)
        native.rightThumbstick.setValueForXAxis(0.14, yAxis:1)
        native.rightShoulder.setValue(1)
        native.rightTrigger.setValue(0.82)
        let normal = PadReading(native,swap:false,zone:0.14)
        precondition(normal.keys == [.accept,.rb,.rt])
        precondition(normal.left.x < -0.7 && normal.left.y == 0 && normal.right.y == 1)
        let swapped = PadReading(native,swap:true,zone:0.14)
        precondition(swapped.keys == [.back,.rb,.rt])
        native.buttonA.setValue(0)
        native.buttonB.setValue(1)
        native.dpad.setValueForXAxis(1,yAxis:0)
        native.buttonMenu.setValue(1)
        let menu = PadReading(native,swap:true,zone:0.14)
        precondition(menu.keys.isSuperset(of:[.accept,.right,.menu]))
        let pad = GamePad()
        _ = pad.discover()
        print("PASS • neutral gate, latched confirm, menu repeat, stick dead zone, pad layouts. Connected gamepad: \(pad.name ?? "none").")
    }
}
