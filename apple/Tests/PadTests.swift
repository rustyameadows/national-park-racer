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
        pad.attach(snapshot,index:0)
        // Invoke the installed callbacks directly so duration and scheduling
        // of a synthetic controller press do not depend on this host's run loop.
        func tap(_ button: GCControllerButtonInput) {
            guard let callback = button.pressedChangedHandler else { fatalError("Missing action callback") }
            callback(button, 1, true)
            callback(button, 0, false)
        }
        tap(native.leftShoulder)
        tap(native.rightShoulder)
        tap(native.buttonY)
        precondition(pad.takeTaps([]) == [.lb,.rb,.north] && pad.takeTaps([]).isEmpty)
        tap(native.leftShoulder)
        precondition(pad.takeTaps([.lb]).isEmpty)
        tap(native.leftShoulder)
        precondition(pad.takeTaps([]).isEmpty)
        tap(native.buttonY)
        pad.attach(nil,index:0)
        precondition(pad.takeTaps([]).isEmpty && native.buttonY.pressedChangedHandler == nil)
        print("PASS • sub-frame shoulder and boost taps, no duplicate edges or taps after disconnect")
        // Reproduce the Zero 2 in Mac (A + Start) mode. The hardware's
        // printed A/B/X/Y arrive as Apple's B/A/Y/X on the DS4 profile.
        precondition(PadKind("DualShock 4 Wireless Controller") == .ps4)
        precondition(PadKind("8BitDo Zero 2 gamepad") == .zero2)
        precondition(!PadKind("8BitDo Pro 2").isCompact)
        let small = GCController.withExtendedGamepad()
        guard let gc = small.extendedGamepad else { fatalError("Missing compact test pad") }
        pad.attach(small,index:0)
        pad.choose(.zero2)
        precondition(pad.kind == .zero2 && !pad.canVibrate && !pad.savesLayout)
        func sample() -> PadReading { pad.read(swap:false,zone:0) }
        for (key,button) in [(PadKey.accept,gc.buttonB),(.back,gc.buttonA),(.west,gc.buttonY),
                             (.north,gc.buttonX),(.lb,gc.leftShoulder),(.rb,gc.rightShoulder),(.menu,gc.buttonMenu)] {
            button.setValue(1)
            precondition(sample().keys == [key])
            button.setValue(0)
        }
        if let select = gc.buttonOptions {
            select.setValue(1)
            precondition(sample().keys == [.map])
            select.setValue(0)
        }
        _ = pad.takeTaps([])
        tap(gc.buttonX)
        precondition(pad.takeTaps([]) == [.north] && gc.buttonY.pressedChangedHandler == nil)
        gc.leftThumbstick.setValueForXAxis(-0.004,yAxis:0.004)
        precondition(!sample().active)
        for source in [gc.leftThumbstick,gc.dpad,gc.rightThumbstick] {
            source.setValueForXAxis(1,yAxis:-1)
            let digital = sample()
            precondition(digital.keys == [.right,.down] && digital.left == .zero && digital.right == .zero)
            let driving = pad.compact.route(digital,in:.drive)
            precondition(driving.left == SIMD2(1,-1) && driving.keys.isEmpty)
            source.setValueForXAxis(0,yAxis:0)
            precondition(!sample().active)
        }
        gc.dpad.setValueForXAxis(0,yAxis:1)
        gc.leftThumbstick.setValueForXAxis(0,yAxis:1)
        precondition(sample().keys == [.up])
        gc.leftThumbstick.setValueForXAxis(0,yAxis:-1)
        precondition(!sample().active)
        gc.dpad.setValueForXAxis(0,yAxis:0)
        gc.leftThumbstick.setValueForXAxis(0,yAxis:0)
        pad.choose(.dpad)
        gc.buttonA.setValue(1)
        precondition(sample().keys == [.accept])
        gc.buttonA.setValue(0)
        pad.choose(.automatic)
        gc.leftThumbstick.setValueForXAxis(0.75,yAxis:0.9)
        precondition(!pad.kind.isCompact && sample().left.x == 0.75 && sample().keys.isEmpty)
        pad.attach(nil,index:0)
        print("PASS • Zero 2 printed labels, all three direction reports, diagonals, alternate ABXY and reset. Options snapshot: \(gc.buttonOptions != nil).")
        // The Pro 3 advertised as a Switch Pro reports its printed A, B,
        // X, Y directly on macOS. East-A artwork must not swap the inputs.
        precondition(PadKind("Pro Controller") == .nintendo)
        precondition(PadKind("Switch Pro Controller Pro Controller") == .nintendo)
        precondition(PadKind("Switch 2 Pro Controller") == .switch2)
        precondition(PadKind("8BitDo Pro 3 Bluetooth Gamepad") == .pro3)
        precondition(PadKind("8BitDo SN30 Pro") == .bitdo)
        precondition(PadKind.pro3.eastA && PadKind.pro3.defaultButtons(reportedAs:.nintendo) == .direct)
        precondition(PadKind.nintendo.defaultButtons(reportedAs:.nintendo) == .direct)
        precondition(PadKind.pro3.leftTrigger == "L2" && PadKind.pro3.start == "Start")
        precondition(PadKind.zero2.defaultButtons(reportedAs:.ps4) == .swapped)
        precondition(Set(PadLayout.allCases.compactMap(\.model)) == Set(PadKind.allCases))
        precondition(PadLayout.automatic.moved(.down).moved(.down) == .pro3)
        for layout in PadLayout.allCases { precondition(layout.moved(.right).moved(.left) == layout) }
        pad.attach(small,index:0)
        pad.choose(.pro3)
        precondition(pad.kind == .pro3 && !pad.kind.isCompact && pad.name == "8BitDo Pro 3")
        gc.rightThumbstick.setValueForXAxis(-0.52,yAxis:0.49)
        gc.rightTrigger.setValue(0.73)
        precondition(sample().left.x == 0.75 && sample().right.x == -0.52 && sample().triggers.y == 0.73)
        gc.leftThumbstick.setValueForXAxis(0,yAxis:0)
        gc.rightThumbstick.setValueForXAxis(0,yAxis:0)
        gc.rightTrigger.setValue(0)
        for (key,signal) in zip(FaceMap.keys,FaceButton.allCases) {
            let button = signal.button(on:gc)
            button.setValue(1)
            precondition(sample().keys == [key])
            button.setValue(0)
        }
        var match = ButtonMatch()
        precondition(match.take([.accept,.back],using:pad.faces) == nil && match.inputs.isEmpty)
        precondition(match.take([.back],using:pad.faces) == nil && match.inputs == [.b])
        precondition(match.take([.back],using:pad.faces) == nil && !match.warning.isEmpty)
        precondition(match.take([.accept],using:pad.faces) == nil && match.warning.isEmpty)
        precondition(match.take([.north],using:pad.faces) == nil && pad.faces == .direct)
        let result = match.take([.west],using:pad.faces)
        precondition(result == .swapped)
        pad.choose(.pro3,match:result)
        tap(gc.buttonX)
        precondition(pad.takeTaps([]) == [.north] && gc.buttonY.pressedChangedHandler == nil)
        var repeated = ButtonMatch()
        var second:FaceMap?
        for key in FaceMap.keys { second = repeated.take([key],using:pad.faces) }
        precondition(second == result)
        // Cover every possible rearrangement, including a new boost callback.
        var count = 0
        for a in FaceButton.allCases {
            for b in FaceButton.allCases {
                for x in FaceButton.allCases {
                    for y in FaceButton.allCases {
                        let order = [a,b,x,y]
                        let map = FaceMap(order.map(\.rawValue).joined())
                        if Set(order).count != 4 { precondition(map == nil); continue }
                        pad.choose(.pro3,match:map)
                        for (key,button) in zip(FaceMap.keys,order) {
                            button.button(on:gc).setValue(1)
                            precondition(sample().keys == [key])
                            button.button(on:gc).setValue(0)
                        }
                        _ = pad.takeTaps([])
                        tap(y.button(on:gc))
                        precondition(pad.takeTaps([]) == [.north])
                        count += 1
                    }
                }
            }
        }
        precondition(count == 24 && FaceMap("ABXYA") == nil && FaceMap("AB?Y") == nil)
        pad.choose(.automatic)
        precondition(pad.faces == .direct && pad.preference.match == nil)
        pad.attach(nil,index:0)
        let suite = "Parkbound.pads.test."+UUID().uuidString
        guard let defaults = UserDefaults(suiteName:suite) else { fatalError("Missing isolated preferences") }
        defer { defaults.removePersistentDomain(forName:suite) }
        let saved = PadPreference(layout:.pro3,match:.swapped)
        saved.save("pad.one",to:defaults)
        precondition(PadPreference.load("pad.one",from:defaults) == saved)
        precondition(PadPreference.load("pad.two",from:defaults) == PadPreference())
        defaults.set("BBAA",forKey:"pad.one.buttons")
        precondition(PadPreference.load("pad.one",from:defaults) == PadPreference(layout:.pro3))
        PadPreference().save("pad.one",to:defaults)
        precondition(defaults.object(forKey:"pad.one") == nil && defaults.object(forKey:"pad.one.buttons") == nil)
        print("PASS • Pro 3 full controls, all 24 face arrangements, rematched taps, isolated saved layouts and reset")

        var mapping = CompactInput()
        func press(_ keys:Set<PadKey>,_ mode:CompactInput.Context = .drive) -> PadReading {
            var p = PadReading()
            p.keys = keys
            return mapping.route(p,in:mode)
        }
        precondition(press([.map]).keys.isEmpty && press([]).keys == [.map] && press([]).keys.isEmpty)
        for (button,key) in [(PadKey.accept,PadKey.l3),(.back,.r3),(.north,.down),(.west,.up),(.lb,.lt),(.rb,.rt)] {
            precondition(press([.map]).keys.isEmpty)
            let held = press([.map,button])
            precondition(held.keys == [key])
            precondition(held.triggers.x == (button == .lb ? 1:0) && held.triggers.y == (button == .rb ? 1:0))
            precondition(press([button]).keys.isEmpty && press([]).keys.isEmpty)
            precondition(press([.map,button]).keys == [key])
            precondition(press([.map]).keys.isEmpty && press([]).keys.isEmpty)
        }
        precondition(press([.accept]).keys == [.accept])
        precondition(press([.accept,.map]).keys == [.accept])
        precondition(press([.accept]).keys == [.accept,.map])
        _ = press([])
        let fast = press([.lb,.rb,.up],.flight)
        precondition(fast.triggers.y == 1 && fast.left == SIMD2(0,1))
        _ = press([],.flight)
        for mode in [CompactInput.Context.walk,.flight,.map] {
            precondition(press([.west],mode).keys.isEmpty)
            for _ in 0..<45 {
                let aim = press([.west,.right,.up],mode)
                precondition(aim.keys.isEmpty)
                precondition(aim.left == (mode == .map ? SIMD2(1,1):.zero))
                precondition(aim.right == (mode == .map ? .zero:SIMD2(1,1)))
            }
            precondition(press([.west],mode).keys.isEmpty && press([],mode).keys.isEmpty)
            precondition(press([.west],mode).keys.isEmpty && press([],mode).keys == [.west])
            precondition(press([],mode).keys.isEmpty)
        }
        _ = press([.west,.left],.map)
        precondition(!press([.left],.map).active && !press([.left],.map).active)
        _ = press([],.map)
        precondition(press([.left],.map).keys == [.left])
        precondition(press([.map],.buttons).keys == [.map] && !press([],.panel).active)
        _ = press([.map,.west])
        mapping.cancel(holding:[.map,.west])
        precondition(!press([.map,.west],.flight).active && !press([.west],.flight).active && !press([],.flight).active)
        print("PASS • compact tap, hold, shortcut release order, look, pan, postcard and transition gate")
        _ = pad.discover()
        print("PASS • neutral gate, latched confirm, menu repeat, stick dead zone, pad layouts. Connected gamepad: \(pad.name ?? "none").")
    }
}
