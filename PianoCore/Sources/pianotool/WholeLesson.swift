import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool whole-lesson`: today's lesson as one (docs/WHOLE-LESSON.md), played by made-up learners.
enum WholeLesson {
    /// `whole-lesson [learner] [song-id] [-days=n]` prints the lessons; without a learner every one is counted and every
    /// song asked for once. `whole-lesson rungs` prints the warm-ups. `whole-lesson speed`: how long
    /// today's card and the making of a lesson take on this computer. `-part=2/4`: a part of the count, to run side by side.
    /// `whole-lesson reading [folder]`: the new bars of a week at each step of reading, and their files for the browser test.
    static func run(_ args: [String], songs: [SongEntry]) -> Bool {
        if args.contains("rungs") { return rungs(songs) }
        if let at = args.firstIndex(of: "reading") { return reading(args.dropFirst(at + 1).first) }
        if args.contains("speed") { return speed(songs) }
        let days = args.first { $0.hasPrefix("-days=") }.flatMap { Int($0.dropFirst(6)) }
        let song = songs.first { args.contains($0.id) }?.id, plans = WholeTrial.Plans()
        if let learner = WholeLearner.allCases.first(where: { args.contains($0.rawValue) }) {
            // As the count plays it, when it names a learner, a song and a broken rule: `-counted`.
            let place = args.contains("-counted") ? songs.firstIndex { $0.id == song } : nil
            let t = place.map { WholeTrial(learner, songs: songs, song: song, days: days ?? 6, seed: UInt64($0 + 11), plans: plans) }
                ?? WholeTrial(learner, songs: songs, song: song, days: days ?? 7, plans: plans)
            show(t)
            for f in t.faults { print("BROKEN \(f)") }
            return t.faults.isEmpty
        }
        let part = args.first { $0.hasPrefix("-part=") }.map { $0.dropFirst(6).split(separator: "/").compactMap { Int($0) } } ?? [1, 1]
        func isMine(_ n: Int) -> Bool { n % max(1, part.last ?? 1) == (part.first ?? 1) - 1 }
        var trials: [(String, WholeTrial)] = []
        print("learner    lessons  asked/used min  songs begun, steps ticked  warm-ups done  looked back  rhythm/ear/reading  known  sentences  broken")
        func add(_ name: String, _ t: WholeTrial, _ row: Bool = true) {
            trials.append((name, t))
            if row { print(line(name, [t])) }
            for f in t.faults.prefix(8) { print("  BROKEN \(f)") }
        }
        for (n, l) in WholeLearner.allCases.enumerated() where isMine(n) { add(l.rawValue, WholeTrial(l, songs: songs, days: days ?? 28, plans: plans)) }
        var each: [WholeTrial] = []
        // `-every`: every song with each of the four; without it one of them, by its place among the songs.
        let four: [WholeLearner] = [.ordinary, .weakLeft, .mixed, .uneven]
        for (n, s) in songs.enumerated() where isMine(n) {
            for l in args.contains("-every") ? four : [four[n % 4]] {
                let t = WholeTrial(l, songs: songs, song: s.id, days: 6, seed: UInt64(n + 11), plans: plans)
                each.append(t); add(s.id, t, false)
            }
        }
        print(line("each song", each))
        let faults = trials.reduce(0) { $0 + $1.1.faults.count }
        print("\n\(trials.count) learners, \(trials.reduce(0) { $0 + $1.1.days.count }) lessons, \(trials.reduce(0) { $0 + $1.1.sentences }) sentences read, \(faults) broken rules")
        return faults == 0
    }

    private static func reading(_ folder: String?) -> Bool {
        if let folder { try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
        for step in 1...SightReading.steps {
            print("\nStep \(step) of \(SightReading.steps), " + ["reading level 1", "reading level 2", "reading level 2, with new keys", "reading level 2, with new keys and dotted notes", "reading level 3, with chords", "reading level 4"][step - 1])
            for day in 1...7 {
                guard let p = SightReading.piece(day: "2027-01-0\(day)", step: step, short: true) else { return false }
                func line(_ h: Hand) -> String {
                    (0..<p.entry.score.measures.count).map { bar in
                        let own = Dictionary(grouping: p.entry.score.notes.filter { $0.isAttack && $0.hand == h && $0.measureIndex == bar }) { $0.onset.doubleValue }
                        return own.keys.sorted().map { at in own[at]!.sorted { $0.midi < $1.midi }.map { "\($0.pitch)" }.joined(separator: "+") }.joined(separator: " ")
                    }.joined(separator: " | ")
                }
                print("  \(p.keyName), \(p.time)\n     \(line(.right))\n     \(line(.left))")
                guard let folder else { continue }
                do {
                    try Data(p.entry.notation(chordNames: false, fingering: true).utf8).write(to: URL(fileURLWithPath: "\(folder)/\(p.entry.id).musicxml"))
                    let keys = p.entry.score.timeline(passage: p.entry.score.wholePassage).attacks.map(\.matchKey)
                    try JSONEncoder().encode(Set(keys).sorted()).write(to: URL(fileURLWithPath: "\(folder)/\(p.entry.id).keys.json"))
                } catch { print("\(error)"); return false }
            }
        }
        return true
    }

    /// The card is worked out on the main thread, each time the Songs page is drawn; the lesson beside it, once.
    private static func speed(_ songs: [SongEntry]) -> Bool {
        func ms(_ work: () -> Void) -> Double { let from = DispatchTime.now().uptimeNanoseconds; work(); return Double(DispatchTime.now().uptimeNanoseconds - from) / 1_000_000 }
        func say(_ name: String, _ t: Double) { print("\(name): \((t * 10).rounded() / 10) ms") }
        let full = WholeTrial(.finished, songs: songs, days: 3).kept, now = WholeTrial.start.addingTimeInterval(4 * 86_400)
        for (name, p) in [("nothing played yet", AppProgress()), ("every song finished", full)] {
            say("today's card, \(name), the mean of 50", ms { for _ in 0..<50 { _ = WholeOffer.make(songs: songs, progress: p, now: now) } } / 50)
            say("the lesson, \(name), no song's lessons made before", ms { _ = WholeLessonSession(length: .twenty, songs: songs, progress: p, saved: p.wholeLesson, now: now) })
        }
        let each = songs.map { s in (s.id, ms { _ = WholeLessonSession(length: .twenty, song: s.id, songs: songs, progress: AppProgress(), saved: WholeLessonProgress(), now: now) }) }.sorted { $0.1 > $1.1 }
        for (id, t) in each.prefix(3) { say("the lesson with \(id), the slowest songs", t) }
        return true
    }

    private static func line(_ name: String, _ all: [WholeTrial]) -> String {
        func pad(_ s: String, _ n: Int) -> String { s.padding(toLength: max(n, s.count + 1), withPad: " ", startingAt: 0) }
        let days = all.flatMap(\.days)
        func parts(_ test: (WholeEntry) -> Bool) -> Int { days.filter { $0.entries.contains(where: test) }.count }
        let used = days.map(\.seconds).reduce(0, +) / 60 / Double(max(1, days.count)), asked = days.map { Double($0.length.rawValue) }.reduce(0, +) / Double(max(1, days.count))
        let most = days.map { $0.seconds / 60 }.max() ?? 0
        return pad(name, 11) + pad("\(days.count)", 9) + pad(String(format: "%.0f / %.1f (most %.1f)", asked, used, most), 24)
            + pad("\(all.map { Set($0.days.compactMap(\.goal)).count }.reduce(0, +)), \(days.reduce(0) { $0 + $1.ticks.count })", 14)
            + pad("\(all.map { t in WarmUpRung.all.filter { t.saved.isDone($0) }.count }.reduce(0, +))", 10)
            + pad("\(parts { $0.moment.part == .stayed })", 9)
            + pad("\(parts { if case .rhythm = $0.moment.now { return true }; return false })/\(parts { if case .ear = $0.moment.now { return true }; return false })/\(parts { if case .reading = $0.moment.now { return true }; return false })", 11)
            + pad("\(parts { if case .known = $0.moment.now { return true }; return false })", 7) + pad("\(all.reduce(0) { $0 + $1.sentences })", 8) + "\(all.reduce(0) { $0 + $1.faults.count })"
    }

    /// The part of the lesson as the screen would name it.
    private static func name(_ p: WholePart) -> String {
        switch p {
        case .warmUp: return "WARM UP"
        case .stayed: return "WHAT STAYED"
        case .song: return "THE SONG"
        case .reading: return "READING"
        case .minute: return "A MINUTE OF SOMETHING ELSE"
        case .known: return "SOMETHING YOU KNOW"
        }
    }

    static func show(_ t: WholeTrial) {
        print("A made-up learner (simulated, nobody at a piano): \(t.learner.words)")
        for d in t.days {
            let goal = t.songs.first { $0.id == d.goal }
            print("\n════ Day \(d.number), \(d.length.rawValue) minutes")
            var part: WholePart?
            for (i, e) in d.entries.enumerated() {
                let m = e.moment
                func clock(_ s: Double) -> String { String(format: "%2d:%02d", Int(s) / 60, Int(s) % 60) }
                if m.part != part { part = m.part; if !m.over.isEmpty { print("       “\(m.over)”") }; print("\n  ── \(part.map(name) ?? "")"); if !m.intro.isEmpty { print("       “\(m.intro)”") } }
                else { for s in [m.over, m.intro] where !s.isEmpty { print("       “\(s)”") } }
                var said = [m.line, m.why].filter { !$0.isEmpty }, how = ""
                if case .lead(let n) = m.now {
                    switch n {
                    case .card(_, let why): said = ["(a card to read) " + why]
                    case .find(_, let why): said = ["(find it on the keys) " + why]
                    case .memory(_, let why): said = ["(from memory) " + why]
                    case .turn(let turn): said = [turn.demos.isEmpty ? "" : "(the app plays it first)", turn.line, turn.why].filter { !$0.isEmpty }
                    case .end(let end): said = ["(the lesson's end)"] + ([end.why] + end.lines).filter { !$0.isEmpty }
                    }
                }
                switch e.did {
                case .played(let passed, let slips, let graded): how = !graded ? "not counted" : slips == 0 ? (passed ? "no slips" : "off the beat") : "\(slips) slip\(slips == 1 ? "" : "s")\(passed ? ", passed" : "")"
                case .heard(let yes): how = yes ? "the notes" : "other notes"
                case .went: how = "done"
                case .skipped: how = "passed over"
                case .stopped: how = "left"
                }
                if let tick = d.ticks[i] { how += "   ✓ \(goal?.steps.first { $0.id == tick }?.title ?? tick)" }
                print("  \(clock(e.at))  " + said.joined(separator: "\n         "))
                print("           → \(how)")
            }
            if let end = d.end, case .end(let e) = end.now { print("\n  ── THE END\n  \([end.over, end.line, e.time].filter { !$0.isEmpty }.joined(separator: " "))"); for l in e.lines { print("  · \(l)") } }
        }
    }

    /// The warm-ups that grow, with their notes and fingers, in each key they come in.
    static func rungs(_ songs: [SongEntry]) -> Bool {
        for r in WarmUpRung.all {
            print("\n\(r.number). \(r.title)\(r.touchLesson.map { " (the touch lesson “\($0)”)" } ?? ", \(r.bpm) beats a minute, \(r.days) days from memory")")
            var had: Set<String> = []
            for key in ([nil] + songs.map { Optional($0) }).flatMap({ s in r.keysOffered(s) }) where had.insert(key.name).inserted {
                guard let e = r.entry(in: key) else { continue }
                if had.count == 1 { print("   " + r.what(in: key)) }
                for h in [Hand.right, .left] {
                    let notes = Dictionary(grouping: e.score.notes.filter { $0.isAttack && $0.hand == h }) { [$0.measureIndex, Int($0.onset.doubleValue * 64)] }
                    let line = notes.keys.sorted { ($0[0], $0[1]) < ($1[0], $1[1]) }.map { k in notes[k]!.sorted { $0.midi < $1.midi }.map { "\($0.pitch)/\($0.finger.map(String.init) ?? "?")" }.joined(separator: "+") }
                    print("   \(key.name.padding(toLength: 9, withPad: " ", startingAt: 0)) \(h == .right ? "right" : "left ")  \(line.joined(separator: " "))")
                }
            }
        }
        return true
    }
}
