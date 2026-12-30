import SwiftUI

/// Command references live here so a player can learn a device once, then
/// drive with an unobstructed view. Keep the device's actual button legends.
struct SunsetControls:View {
    let state:Dashboard
    private struct BindingRow {
        let name,keyboard,controller:String
        init(_ name:String,_ keyboard:String,_ controller:String) {
            self.name=name; self.keyboard=keyboard; self.controller=controller
        }
    }
    private var pad:PadKind { state.padName==nil ? .xbox:state.padKind }
    private var shoulders:String { pad.leftShoulder+" / "+pad.shoulder }
    private var entries:[BindingRow] {
        let compact=pad.isCompact
        let confirm=pad.confirm(swapped:state.trip.swap), cancel=pad.cancel(swapped:state.trip.swap)
        let stick=compact ? "D-pad":"Left stick"
        return switch state.controlsPage {
        case .driving: [
            .init("Accelerate / brake, then reverse","W / S",compact ? "A / B or ↑ / ↓" : pad.confirm(swapped:false)+" / "+pad.cancel(swapped:false)),
            .init("Steer","A / D",compact ? "D-pad ← →":"Left stick or D-pad"),
            .init("Drift in a race","Hold Space",pad.shoulder),
            .init("Jump / trick in the air","Hold / tap Space","Either shoulder"),
            .init("Use item","E",pad.leftShoulder),
            .init("Boost","Shift",compact ? "Y":pad.triggers+" or "+pad.north),
            .init("Look around / center","Drag or arrows / R",compact ? "X + D-pad on foot / Select + B":"Right stick / R3"),
            .init("View / look back","Z / hold X",compact ? "Select + X / hold X":"D-pad ↑ / hold "+pad.west),
            .init("Map / pause","M / P or Esc",pad.view+" / "+pad.start),
            .init("Night / weather","N / F","Pause → Light or Weather"),
            .init("Auto drive / guide","G",compact ? "Select + Y":"D-pad ↓")
        ]
        case .explore: [
            .init("Step out / get in","V",compact ? "Select + A":"L3"),
            .init("Free camera","Tab",compact ? "Select + hold X":"Hold D-pad ↑"),
            .init("Move on foot or in flight","W A S D",compact ? "D-pad":"Left stick"),
            .init("Rise / descend","E / Q",pad.shoulder+" / "+pad.leftShoulder),
            .init("Fly faster","Shift",compact ? "L + R":pad.triggers),
            .init("Pin / land / return","Space / Enter / Tab",pad.north+" / "+pad.confirm(swapped:false)+" / "+pad.cancel(swapped:false)),
            .init("Mouse look / zoom","C / wheel or ±",compact ? "X + D-pad / Select + X or Y":"Right stick / ↑ ↓ in flight"),
            .init("Lost & Found","L",compact ? "Select + hold Y":"Hold D-pad ↓"),
            .init("Track / start nearby in journal","Enter / I",pad.confirm(swapped:false)+" / "+pad.west),
            .init("Return to trail / undo travel","T / U",compact ? "On map, ← / Select + A":"On map, ← / L3"),
            .init("Postcard","O",pad.west+" in flight, tour or pause")
        ]
        case .travel: [
            .init("Road trips from Explore","Y",pad.view),
            .init("Change destination / visit mode","← → / ↑ ↓","← → / ↑ ↓"),
            .init("Choose a starting point","[ / ]",shoulders),
            .init("Open on the map","M",pad.west),
            .init("Switch travel tabs","Q / E",shoulders),
            .init("Choose a stop / change trip","↑ ↓ / ← →","↑ ↓ / ← →"),
            .init("Race / explore a stop","X / Y",pad.west+" / "+pad.north),
            .init("Atlas stops / guides","↑ ↓ / ← →","D-pad ↑ ↓ / ← →"),
            .init("Pan / zoom the atlas","WASD / wheel",compact ? "X + D-pad / L or R":"Left stick / right stick"),
            .init("Find me / whole park","R / Home",compact ? "Select + A / B":"L3 / R3"),
            .init("Change park","H on the map","Pause → Change park")
        ]
        case .replay: [
            .init("Explore activities","Y","Pause → Explore activities"),
            .init("Open replay","[","Explore activities → Replay"),
            .init("Scrub / zoom","← → / ↑ ↓","D-pad ← → / ↑ ↓"),
            .init("Play / freeze frame","Space",pad.north),
            .init("Orbit / switch camera","Drag / C",compact ? "X + D-pad / Select + B":"Right stick / R3"),
            .init("Fly the replay camera","WASD / Q or E",stick+" / "+pad.triggers),
            .init("Mark start / retry","M / ]",pad.shoulder+" / "+pad.leftShoulder),
            .init("Take a photo","O",pad.west),
            .init("Drive from this frame / cancel","Enter / Esc",confirm+" / "+cancel),
            .init("Replay an action in the studio","Space",compact ? "Select + A":"L3"),
            .init("Change driver / gesture in studio","← → / E",shoulders+" / "+confirm)
        ]
        case .players: [
            .init("Choose split screen","2 at the desk","Race setup → Split screen"),
            .init("Change driver","A D / ← →",stick+" ← →"),
            .init("Ready up / start race","Space or Enter / Enter",confirm+" / "+pad.start),
            .init("Swap controllers","Tab",pad.north),
            .init("Auto gas in the lobby","T / I",pad.west),
            .init("Accelerate / brake","W S / ↑ ↓",confirm+" / "+cancel),
            .init("Drift","Space / ,",pad.shoulder),
            .init("Use item","E / slash",pad.leftShoulder),
            .init("Boost","Shift / .",compact ? "Y":pad.north),
            .init("Pause the race","P or Esc",pad.start),
            .init("Resume with a keyboard","Resume after disconnect","Reconnect, then Resume")
        ]
        }
    }

    var body:some View {
        let rows=entries
        VStack(spacing:14) {
            HStack(spacing:13) {
                SunsetIcon("gamecontroller.fill",40)
                Text("Controls").font(Sunset.action(43))
                Spacer()
                ForEach(Dashboard.ControlPage.allCases,id:\.rawValue) { chapter in
                    SunsetCommand(title:chapter.title,primary:chapter==state.controlsPage,size:17) {
                        state.controlsPage=chapter
                    }
                }
            }.frame(height:65)
            HStack(spacing:0) {
                SunsetLabel(text:"Action",size:16).frame(width:390,alignment:.leading)
                SunsetLabel(text:state.controlsPage == .players ? "Keyboard · P1 / P2":"Keyboard",size:16)
                    .frame(width:280,alignment:.leading)
                SunsetLabel(text:state.padName == nil ? "Controller":pad.title,size:16)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,22)
            VStack(spacing:0) {
                ForEach(rows.indices,id:\.self) { i in
                    let row=rows[i]
                    HStack(spacing:0) {
                        Text(row.name).frame(width:390,alignment:.leading)
                        Text(row.keyboard).foregroundStyle(Sunset.apricot).frame(width:280,alignment:.leading)
                        Text(row.controller).frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(.horizontal,22).frame(height:38)
                        .background(Sunset.birch.opacity(i.isMultiple(of:2) ? 0.07:0.022))
                        .accessibilityElement(children:.combine)
                }
            }.clipShape(RoundedRectangle(cornerRadius:15)).lineLimit(1).minimumScaleFactor(0.74)
            Spacer(minLength:0)
            HStack(spacing:14) {
                SunsetActionRow(state:state,index:0,title:"Test controller",icon:"gamecontroller.fill").frame(width:295)
                SunsetActionRow(state:state,index:1,title:"Item guide",icon:"sparkles").frame(width:237)
                SunsetActionRow(state:state,index:2,title:"Back",icon:"arrow.uturn.left").frame(width:188)
                Spacer()
                SunsetPrompt(key:state.pad ? shoulders:"Tab",title:"Change page",size:16)
            }
        }.padding(.horizontal,60).padding(.vertical,32)
    }
}
