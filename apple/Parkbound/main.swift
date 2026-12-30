import AppKit
import MetalKit

if let i = CommandLine.arguments.firstIndex(of:"--freestyle-trailer"), CommandLine.arguments.indices.contains(i+1) {
    do { try FreestyleTrailer.capture(output:URL(fileURLWithPath:CommandLine.arguments[i+1]),proof:CommandLine.arguments.contains("--proof")) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--freestyle-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try FreestyleVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1]),film:CommandLine.arguments.contains("--film")) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--desert-film"), CommandLine.arguments.indices.contains(i+1) {
    do {
        try DesertReel.record(URL(fileURLWithPath:CommandLine.arguments[i+1]),
                              root:URL(fileURLWithPath:FileManager.default.currentDirectoryPath))
    } catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--roam-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try RoamCapture.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--region-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try RegionVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1]),film:CommandLine.arguments.contains("--film")) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--flight-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try GameView.verifyFlight(output:URL(fileURLWithPath:CommandLine.arguments[i+1]),movie:CommandLine.arguments.contains("--film")) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--visit-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try VisitVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--split-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try SplitVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1]),movie:CommandLine.arguments.contains("--film")) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--race-movie"), CommandLine.arguments.indices.contains(i+1) {
    do { try RaceMovie.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--menu-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try MenuVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--race-smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try RaceVerification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of:"--smoke"), CommandLine.arguments.indices.contains(i+1) {
    do { try Verification.run(output:URL(fileURLWithPath:CommandLine.arguments[i+1])) }
    catch { FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8)); exit(1) }
    exit(0)
}
let app = NSApplication.shared
let delegate = Application()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
