import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool lead`: the lessons the app leads (docs/THE-APP-LEADS.md), played by made-up learners through the real grader.
enum Lead {
    static func run(_ songs: [SongEntry], learners: [LeadLearner.Kind], days: Int?, printing: Bool) -> Bool {
        var faults = 0
        if !printing { print("song                         lessons  steps" + learners.map { String($0.rawValue.prefix(9)).padding(toLength: 16, withPad: " ", startingAt: 0) }.reduce("  ") { $0 + $1 }) }
        var goes: [LeadLearner.Kind: Int] = [:], listed = 0, again: [LeadLearner.Kind: (goes: Int, open: Int, minutes: Double, led: Double)] = [:]
        for song in songs {
            guard let plan = LeadPlan.make(song) else { continue }
            var row = "\(song.id.prefix(28).padding(toLength: 28, withPad: " ", startingAt: 0)) \(String(plan.lessons.count).padding(toLength: 7, withPad: " ", startingAt: 0))"
            for (i, k) in learners.enumerated() {
                let t = LeadTrial(song, plan: plan, k, mostDays: days ?? 200)
                if i == 0 { row += "  \(String(t.listed).padding(toLength: 6, withPad: " ", startingAt: 0))"; listed += t.listed }
                goes[k, default: 0] += t.goes
                if !printing { let l = LeadTrial.list(song, plan: plan, k); again[k, default: (0, 0, 0, 0)].goes += l.goes; again[k]!.open += l.open; again[k]!.minutes += l.minutes; again[k]!.led += t.days.reduce(0) { $0 + $1.seconds } / 60 }
                let open = plan.lessons.filter { !t.progress.isDone($0, in: plan, settled: plan.needs.settled(t.done)) }.count
                row += "\(t.goes) in \(t.days.count)d\(open > 0 ? " (\(open))" : "")".padding(toLength: 16, withPad: " ", startingAt: 0)
                if printing { show(t, k, song) }
                for f in t.faults.prefix(5) { print("BROKEN \(song.id) \(k.rawValue) \(f)"); faults += 1 }
            }
            if !printing { print(row) }
        }
        if !printing { print("\nAll songs: \(listed) turns in today's step lists. " + learners.map { "\($0.words): \(goes[$0] ?? 0)" }.joined(separator: "; "))
            print("The same learner with the list, each step again until it passes (ten times at most): " + learners.map { "\($0.rawValue) \(again[$0]?.goes ?? 0), \(Int(again[$0]?.minutes ?? 0)) min, never passed \(again[$0]?.open ?? 0); led \(Int(again[$0]?.led ?? 0)) min with every My turn and card" }.joined(separator: "; ")) }
        print("\n\(songs.count) songs, \(faults) broken rules")
        return faults == 0
    }

    static func show(_ t: LeadTrial, _ kind: LeadLearner.Kind, _ song: SongEntry) {
        print("\n════ \(song.title), a made-up learner: \(kind.words)")
        for d in t.days {
            var lesson = 0
            print("\n── \(d.name), about \(Int((d.seconds / 60).rounded())) minutes")
            for (i, e) in d.entries.enumerated() {
                if e.lesson != lesson, let l = t.plan.lessons.first(where: { $0.number == e.lesson }) { lesson = e.lesson; print("\nLESSON \(l.number) · \(l.title)\n  \(l.summary)") }
                switch e.now {
                case .card(let c, let why):
                    print("\n  CARD   \(why)")
                    if let c = c.teach?.card { print("         \(c.hand.map { $0 == .left ? "Left hand" : "Right hand" } ?? "Both hands"): " + c.allLines.map { $0.text }.joined(separator: " / ")) }
                case .find(let c, let why): print("\n  FIND   \(why) \(c.teach?.title ?? "")")
                case .memory(_, let why): print("\n  FROM MEMORY   \(why)")
                case .turn(let turn):
                    print("")
                    if !turn.demos.isEmpty { print("  MY TURN    " + turn.demos.map { "\(t.plan.bars($0.bars)), \($0.hand.rawValue), \($0.percent)%" }.joined(separator: "; then ")) }
                    print("  \(turn.ask.isGraded ? "YOUR TURN " : turn.ask.kind == .free ? "FOR YOU   " : "YOUR TURN ") \(turn.line)")
                    if !turn.why.isEmpty { print("             \(turn.why)") }
                    let help = Dictionary(grouping: turn.help, by: \.value).sorted { $0.key < $1.key }.map { "\($0.key.words): \(t.plan.bars(Array(Set($0.value.map(\.key.bar))).sorted()))" }
                    if turn.ask.isGraded { print("             [\(help.count == 1 ? help[0].components(separatedBy: ":")[0] : help.joined(separator: "; "))]") }
                    if let r = e.result {
                        let how = r.isRight ? "right" : r.isOffBeat ? "right keys, off the beat" : "slips: " + r.slips.sorted { $0.key < $1.key }.map { "\(t.plan.bars($0.key...$0.key))\($0.value > 1 ? " ×\($0.value)" : "")" }.joined(separator: ", ") + (r.passed ? " (passed)" : "")
                        print("             → \(how)\(d.ticks[i].map { "   ✓ \($0)" } ?? "")")
                    }
                case .end(let end):
                    print("\n  THE END    " + ((end.why.isEmpty ? [] : [end.why]) + end.lines).joined(separator: "\n             "))
                    print("             \(end.reason == .long ? "Go on" : end.next.map { "Go on: lesson \($0.number)" } ?? (end.isAll ? "Every lesson is done" : ""))  |  Done for today")
                }
            }
        }
        print("\n\(t.goes) times through; every step of today's list once: \(t.listed)")
    }
}
