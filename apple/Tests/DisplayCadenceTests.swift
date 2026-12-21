@main struct DisplayCadenceTests {
    static func main() {
        func feed(_ clock:inout DisplayCadence,_ ms:Double,_ n:Int=30)->[Int] {
            (0..<n).compactMap { _ in clock.observe(ms) }
        }
        var uhd=DisplayCadence(pixels:3840*2160,maximumRefresh:120)
        precondition(uhd.rate==30)
        precondition(feed(&uhd,.nan).isEmpty && feed(&uhd,0).isEmpty)
        precondition(feed(&uhd,29,90).isEmpty)
        precondition(feed(&uhd,18).isEmpty && uhd.rate==30)
        precondition(feed(&uhd,18)==[40])
        precondition(feed(&uhd,22,90).isEmpty && uhd.rate==40)
        precondition(feed(&uhd,12,60)==[60])
        precondition(feed(&uhd,120,3).isEmpty && feed(&uhd,13,27).isEmpty)
        precondition(feed(&uhd,20)==[40])
        precondition(feed(&uhd,29)==[30])
        precondition(feed(&uhd,10).isEmpty && feed(&uhd,22).isEmpty)
        precondition(feed(&uhd,10).isEmpty && feed(&uhd,10)==[60])
        for hz in [0,60,75,90,144] {
            var external=DisplayCadence(pixels:2560*1440,maximumRefresh:hz)
            precondition(external.rate==60)
            precondition(feed(&external,19)==[30])
            precondition(feed(&external,16,120).isEmpty && external.rate==30)
            precondition(feed(&external,11,60)==[60])
        }
        print("PASS • Native frame rates, busy views, faster hardware, hysteresis and display refresh")
    }
}
