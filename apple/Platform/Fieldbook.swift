import Foundation
import Observation
import simd

@MainActor @Observable final class Fieldbook {
    enum Page: Int, CaseIterable {
        case album, map, cases, assignments
        var title: String { ["Postcards","Photo map","Lost & Found","Assignments"][rawValue] }
    }
    let session: ExploreSession
    let live: Postmark
    private weak var visit: VisitCamera?
    private let folder: URL
    @ObservationIgnored var onClose: () -> Void = {}
    @ObservationIgnored var onConditions: (Int,Int) -> Void = { _,_ in }
    private(set) var page = Page.album
    @ObservationIgnored var onPin: (SIMD2<Double>,String) -> Void = { _,_ in }
    private(set) var assignment = 0
    private(set) var jobs = [PhotoAssignment]()
    var job:PhotoAssignment? { jobs.indices.contains(assignment) ? jobs[assignment]:nil }
    func chooseAssignment(_ i:Int) { if jobs.indices.contains(i) { assignment = i } }
    private(set) var photos = [FieldPhoto]()
    private(set) var index = 0
    private(set) var caseIndex = 0
    private(set) var flipped = false
    private(set) var loading = true
    private(set) var message = ""
    private var zoomIndex = 0
    var zoom: Double { [1.0,3,12,45,140,380][zoomIndex] }
    var selected: FieldPhoto? { photos.indices.contains(index) ? photos[index]:nil }
    var cases: [ExploreSession.RangerCase] { session.hasRangerCases ? session.letters : [] }
    var currentCase: ExploreSession.RangerCase? { cases.indices.contains(caseIndex) ? cases[caseIndex]:nil }
    var carried: Bool { session.caseFile.carried.contains(caseIndex) }
    var solved: Bool { session.caseFile.solved.contains(caseIndex) }
    var tracking: Bool {
        guard let job = currentCase, !solved else { return false }
        return session.target == (carried ? ExploreSession.desk:job.site)
    }
    var parkName: String { session.ground.ridge == nil ? session.homeStop.park : session.homeStop.title }

    var locationTitle: String {
        session.ground.district?.locationTitle ?? parkName+"   /   National Park"
    }

    init(visit:VisitCamera, folder:URL? = nil) {
        self.visit = visit
        self.folder = folder ?? Postcard.folder
        session = visit.fieldSession
        live = visit.postmark()
    }
    func load() async {
        let root = folder, park = live.park, atlas = session.atlas
        loading = true
        defer { loading = false }
        do {
            let (items,requests) = try await Task.detached(priority:.userInitiated) {
                let files = try FieldPhoto.album(in:root,park:park)
                return (files,PhotoAssignment.evaluate(files,atlas:atlas))
            }.value
            guard !Task.isCancelled else { return }
            let last = selected?.id
            photos = items
            jobs = requests
            index = items.firstIndex { $0.id == last } ?? 0
        } catch {
            jobs = PhotoAssignment.evaluate(photos,atlas:atlas)
            message = "Couldn’t open the Postcards folder."
        }
    }
    func showCases() { show(.cases) }
    func show(_ next:Page) {
        page = next
        flipped = false
        message = ""
    }
    func select(_ i:Int) {
        guard photos.indices.contains(i) else { return }
        index = i
        flipped = false
        message = ""
    }
    func selectCase(_ i:Int) {
        guard cases.indices.contains(i) else { return }
        caseIndex = i
        message = ""
    }
    private func usePhoto() {
        guard let stamp = selected?.stamp else { return }
        guard visit?.returnToShot(stamp) == true else {
            message = "The saved view is outside the available terrain."
            return
        }
        onConditions(stamp.time,stamp.weather)
        onClose()
    }
    private func favorite() {
        guard var next = selected else { return }
        next.stamp.favorite.toggle()
        do {
            try next.stamp.save(beside:next.url)
            photos[index] = next
            jobs = PhotoAssignment.evaluate(photos,atlas:session.atlas)
        } catch { message = "Couldn’t update that postcard." }
    }
    private func follow(_ travel: Bool) {
        guard currentCase != nil, !solved else { return }
        if visit?.searchCase(caseIndex,travel:travel) == true { onClose() }
        else { message = session.mapError.isEmpty ? "No safe approach. Try tracking the case.":session.mapError }
    }
    func input(_ key:PadKey) {
        let delta = key == .left || key == .up || key == .lb ? -1:1
        if page == .assignments {
            switch key {
            case .up,.down:
                if !jobs.isEmpty { chooseAssignment((assignment+delta+jobs.count)%jobs.count) }
                return
            case .accept:
                if let match = job?.matches.first { select(match); show(.album) }
                else if let job, let id=job.stop, let stop=session.atlas?.stops.first(where:{ $0.i==id }) {
                    onPin(stop.point,stop.name)
                } else if job?.id == "again" && !photos.isEmpty { show(.album) }
                else { onClose() }
                return
            case .west,.north: return
            default: break
            }
        }
        switch key {
        case .back,.menu: onClose()
        case .left,.right,.lb,.rb:
            let count = Page.allCases.count
            show(Page.allCases[(page.rawValue+delta+count)%count])
        case .up,.down:
            if page == .cases {
                if !cases.isEmpty { selectCase((caseIndex+delta+cases.count)%cases.count) }
            } else if !photos.isEmpty { select((index+delta+photos.count)%photos.count) }
        case .accept: if page == .cases { follow(false) } else { usePhoto() }
        case .west:
            if page == .cases { session.revealClue(caseIndex) }
            else if selected != nil { page = .album; flipped.toggle() }
        case .north: if page == .cases { follow(true) } else { favorite() }
        case .lt,.rt:
            let maximum = session.atlas != nil ? 5:2
            zoomIndex = max(0,min(maximum,zoomIndex+(key == .lt ? -1:1)))
        case .r3: zoomIndex = 0
        case .map: show(page == .map ? .album:.map)
        case .l3: break
        }
    }
}
