import SwiftUI
import PianoCore

/// Today's whole lesson opened by `-uiScreen whole[:<minutes>][@<day>]` for the cloud build's pictures and scripted lessons.
/// `@3`: the third day, after two days' lessons played by a made-up learner through the real grader. No effect in normal use.
struct WholeLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String
    @State private var isReady = false

    var body: some View {
        if isReady { WholeLessonView(app: app) } else { Color.paper.task { await prepare() } }
    }

    private func prepare() async {
        let bits = page.split(separator: "@", omittingEmptySubsequences: false).map(String.init)
        var p = AppProgress()
        if bits.count > 1, let day = Int(bits[1]), day > 1 {
            let songs = app.songs, start = Date().addingTimeInterval(-86_400 * Double(day - 1))
            p = await Task.detached { WholeTrial(.ordinary, songs: songs, days: day - 1, start: start) }.value.kept
        }
        p.settings = app.progress.settings
        p.chordSongs = app.progress.chordSongs
        p.wholeLesson.minutes = bits.first.flatMap(Int.init)
        app.progress = p
        isReady = true
    }
}

/// Plays a whole lesson through the same path as a real piano, by the buttons a learner has: `whole-<who>-<stop>`, with
/// `-2` for the second time there. Who: `right`, every note right; `slip`, a wrong key in bar 3 twice;
/// `left`, one in bar 4, also in time.
/// Stop: open, warmup, memory, between, stayed, song, reading, minute, end. Then a tap in the list of the parts: `-at.<part>` begins
/// there, `-to.<part>` goes there after the first run of the song (`whole-right-end-1-at.song-to.minute`), and
/// `-rung.<id>` takes that warm-up from the list of them all.
/// After 130 seconds it writes where it stands ("late"), so that the log says why.
/// Used only by the cloud build, which checks what was asked and saved.
final class WholeRobot {
    private weak var model: WholeLessonModel?
    private let script: String, who: String, stop: String, nth: Int, begins: WholePart?, jump: WholePart?, rung: WarmUpRung?, from = Date()
    private var player: LeadRobot?, screen = -1, ticks = 0, met = 0, metOn = "", hasJumped = false, rhythms = 0
    private var seen: [String] = [], leaks: Set<String> = []

    init(_ model: WholeLessonModel, _ script: String) {
        self.model = model; self.script = script
        let bits = script.split(separator: "-").map(String.init)
        who = bits.count > 1 ? bits[1] : "right"
        stop = bits.count > 2 ? bits[2] : "end"
        nth = bits.count > 3 ? Int(bits[3]) ?? 1 : 1
        func part(_ word: String) -> WholePart? { bits.dropFirst(4).first { $0.hasPrefix(word) }.flatMap { WholePart(rawValue: String($0.dropFirst(word.count))) } }
        begins = part("at."); jump = part("to.")
        rung = bits.first { $0.hasPrefix("rung.") }.flatMap { b in WarmUpRung.all.first { $0.id == b.dropFirst(5) } }
    }

    func tick() {
        guard let m = model else { return }
        if screen != m.screen { screen = m.screen; ticks = 0; player = nil }
        ticks += 1
        let (name, there) = place(m)
        if !name.isEmpty, seen.last != name { seen.append(name) }
        if there {
            let key = "\(screen) \(m.session?.log.count ?? 0)"
            if metOn != key { metOn = key; met += 1; ticks = 1 }
            if met >= nth {
                // The music has to be drawn, and the picture to stand still.
                if ticks >= (stop == "open" ? 5 : 12) { return write(m) }
                return again()
            }
        }
        if Date().timeIntervalSince(from) > 130 { return write(m, late: true) }
        act(m)
        again()
    }
    private func again() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { self.tick() } }

    /// Where the lesson is, in a word, and whether that is the place to stop.
    private func place(_ m: WholeLessonModel) -> (String, Bool) {
        switch m.stage {
        case .gap: return ("", false)
        case .opening: return ("open", stop == "open" && m.session != nil)
        case .between(let b): return ("between: \(b.over) | \(b.intro)", stop == "between")
        case .rhythm(let e, let bpm): return ("rhythm \(e.id) \(bpm)", stop == "minute")
        case .ear(let level, let index): return ("ear \(level + 1).\(index + 1)", stop == "minute")
        case .touch(let l): return ("touch \(l.id)", false)
        case .end(let e): return ("end: \(e.lines.joined(separator: " "))", true)
        case .practice(let turn):
            guard let v = m.practice, v.wholeTurn != nil, let look = v.leadLook, !v.drawingMusic else { return ("", false) }
            let part = m.session?.here, name = "\(part?.rawValue ?? "") \(turn.song.id) \(look.line)"
            let playing = v.phase == .playing, waits = look.stage == .wait
            switch stop {
            case "warmup": return (name, part == .warmUp && !turn.isFromMemory && playing)
            case "memory": return (name, part == .warmUp && turn.isFromMemory && playing)
            case "stayed": return (name, part == .stayed && waits)
            case "song": return (name, part == .song && waits)
            case "reading": return (name, part == .reading && waits)
            case "minute": return (name, part == .minute && waits)
            default: return (name, false)
            }
        }
    }

    private func act(_ m: WholeLessonModel) {
        switch m.stage {
        case .opening: if ticks > 5, m.session != nil { if let rung { m.open(rung) } else if let begins { m.go(to: begins) } else { m.start() } }
        case .between: if ticks == 6 { m.goOn() }
        case .practice(let turn):
            guard let v = m.practice, v.wholeTurn != nil else { return }
            if let jump, !hasJumped, m.session?.here == .song, m.session?.log.contains(where: { if $0.moment.part == .song, case .played = $0.did { return true }; return false }) == true { hasJumped = true; return m.go(to: jump) }
            if player == nil { player = LeadRobot(v, "lead-\(who)") }
            player?.play()
            leaks.formUnion(player?.foundLeaks ?? [])
            // From memory nothing on the screen may name a key or point at one.
            if turn.isFromMemory, v.phase != .demo, v.keyMarks.values.contains(.expected) || !v.drawnHands.parts.isEmpty || !v.handCues.isEmpty { leaks.insert("memory") }
        // A rhythm and a melody are played by their own screens; a touch lesson is passed over, and so is a second rhythm.
        case .touch: if ticks >= 6, ticks % 6 == 0 { m.skipPart() }
        case .rhythm:
            // One go at it is enough for a scripted lesson.
            if ticks == 1 { rhythms += 1 }
            if rhythms > 1, ticks == 6 { m.skipPart() }
        case .gap, .ear, .end: break
        }
    }

    private func write(_ m: WholeLessonModel, late: Bool = false) {
        let p = m.app.progress, s = m.session, v = m.practice
        var stands: [String: Any] = [:]
        if late {
            stands["ticks"] = ticks
            stands["moving"] = m.isMoving
            if let v {
                stands["drawing"] = v.drawingMusic
                stands["askedAgain"] = v.notation.drawResent
                stands["phase"] = "\(v.phase)"
                stands["shape"] = v.leadRun.hold?.at ?? -1
                if let look = v.leadLook { stands["stage"] = "\(look.stage)" }
            }
        }
        var out: [String: Any] = ["script": script, "late": late, "stands": stands, "seen": seen, "leaks": leaks.sorted()]
        out["line"] = s?.placeLine ?? ""
        out["parts"] = s?.rows.map { "\($0.part.rawValue): \($0.what)" } ?? []
        out["over"] = s?.saved.ended.map(\.rawValue).sorted() ?? []
        out["madeInMs"] = m.madeInMs
        if case .end(let e) = m.stage { out["rest"] = e.rest ?? "" }
        out["sameSaved"] = p.wholeLesson == s?.saved
        out["ticks"] = s?.goal.map { p.songs[$0.id]?.completedSteps.sorted() ?? [] } ?? []
        out["songsSaved"] = p.songs.count
        out["read"] = s.map { p.sightReadingDays.contains($0.today) } ?? false
        out["readingKept"] = p.reading.hasBegun
        out["rungDays"] = p.wholeLesson.rungs.mapValues { $0.days.count }
        m.app.writeAutoPlayResult(out)
    }
}
