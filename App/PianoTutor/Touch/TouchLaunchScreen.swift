import SwiftUI
import PianoCore

/// `-uiScreen touch:joined` opens a touch lesson for the cloud build's pictures, `touch:joined@ode-to-joy` as from that song.
/// No effect in normal use.
struct TouchLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String

    var body: some View {
        let bits = page.split(separator: "@").map(String.init)
        if let pack = TouchLessons.pack, let kind = TouchLesson.Kind(rawValue: bits.first ?? ""), let lesson = pack.lesson(kind) {
            NavigationStack { TouchLessonView(app: app, pack: pack, lesson: lesson, song: bits.count > 1 ? app.song(bits[1]) : nil) }
        }
    }
}

/// Plays a touch lesson through the same path as a real piano: `touch-<who>-<stop>`, with `-2` for the second time there.
/// Who: `good`, every try as asked; `slip`, the first try with one plain slip; `nopedal`, no pedal arrives.
/// Stop: listen, play, ask, result, bars, done.
@MainActor
final class TouchRobot {
    private weak var model: TouchLessonModel?
    private let app: AppModel
    private let script: String, who: String, stop: String, nth: Int
    private var ticks = 0, tries = 0, results = 0, played = false, last: TouchSession.Now?, seen: [String] = []

    init(_ model: TouchLessonModel, _ app: AppModel, _ script: String) {
        self.model = model; self.app = app; self.script = script
        let bits = script.split(separator: "-").map(String.init)
        who = bits.count > 1 ? bits[1] : "good"
        stop = bits.count > 2 ? bits[2] : "done"
        nth = bits.count > 3 ? Int(bits[3]) ?? 1 : 1
    }

    func tick() {
        guard let m = model else { return }
        let s = m.session
        if last != s.now {
            last = s.now; ticks = 0; played = false
            if s.now == .result { results += 1; seen.append(s.result?.line ?? "") }
        }
        ticks += 1
        if isThere(m, s) { if ticks > 3 { return write(m, s) } } else { act(m, s) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.tick() }
    }

    private func isThere(_ m: TouchLessonModel, _ s: TouchSession) -> Bool {
        switch s.now {
        case .listen: return stop == "listen" && m.sound == .second
        case .play: return stop == "play" && m.run.step == 2
        case .ask: return stop == "ask"
        case .result: return stop == "result" && results == nth
        case .bars: return stop == "bars"
        case .done: return stop == "done" || stop == "bars"
        case .listened, .how: return false
        }
    }

    private func act(_ m: TouchLessonModel, _ s: TouchSession) {
        guard ticks > 2 else { return }
        switch s.now {
        case .listen:
            if m.heardBoth { m.answer(first: s.turn.listen.goodFirst) } else if m.sound == nil { m.hearTheTwo() }
        case .listened, .how, .bars: m.goOn()
        case .play:
            guard !played else { return }
            played = true; tries += 1
            perform(s.turn)
        case .ask: m.judged(yes: s.result?.outcome == .met)
        case .result: m.goOn()
        case .done: break
        }
    }

    private func perform(_ turn: TouchLesson.Turn) {
        var v = TouchVersion(turn.goal, task: turn.task, good: true, beatUs: 600_000)
        if who == "slip", tries == 1 {
            if turn.goal == .joined {
                for i in v.keys.indices where v.keys[i].step == 2 { v.keys[i].offUs -= 240_000 }
            } else { v = TouchVersion(turn.goal, task: turn.task, good: false, beatUs: 600_000) }
        }
        var events = v.events.filter { who != "nopedal" || $0.type != .pedal }
        // Two steps, and the hands rest: the picture shows the third one due.
        if stop == "play" { events = events.filter { $0.timeUs < 1_150_000 }; model?.isHeld = true }
        let start = Clock.nowUs + 200_000
        for e in events {
            let us = start + e.timeUs
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(e.timeUs) / 1_000_000) { [app] in
                let m: MIDIDecoder.Message?
                switch e.type {
                case .noteOn: m = MIDIDecoder.decode(status: 0x90, data1: UInt8(clamping: e.pitch ?? 60), data2: UInt8(clamping: e.velocity ?? 64))
                case .noteOff: m = MIDIDecoder.decode(status: 0x80, data1: UInt8(clamping: e.pitch ?? 60), data2: 0)
                default: m = MIDIDecoder.decode(status: 0xB0, data1: 64, data2: UInt8(clamping: e.pedalValue ?? 0))
                }
                // The moment it was meant for: a stall of the simulator does not make the playing uneven.
                if let m { app.receive(m, timeUs: us) }
            }
        }
    }

    private func write(_ m: TouchLessonModel, _ s: TouchSession) {
        let saved = app.progress.touch[s.lesson.id]
        app.writeAutoPlayResult(["script": script, "now": "\(s.now)".split(separator: "(").first.map(String.init) ?? "", "lesson": s.lesson.kind.rawValue,
                                 "line": s.line, "next": s.result?.next ?? "", "results": seen, "inARow": s.inARow, "step": m.run.step ?? -1,
                                 "finished": saved?.times ?? 0, "day": saved?.day != nil, "bars": m.song?.id ?? "", "songsSaved": app.progress.songs.count])
    }
}
