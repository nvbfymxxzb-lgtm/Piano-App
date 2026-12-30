import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool touch`: the touch lessons in the terminal.
///   touch lessons            every lesson as the learner reads it, with every outcome's sentence
///   touch limits             the drafts, with where each comes from
///   touch bars [-v]          the songs with two bars for each touch
///   touch test-piece <file>  the owner's ten minutes, as MusicXML; touch read <diagnostics.json> prints what was played
///   touch pictures <folder>  yours and the one to aim for, as SVG, for good, bad and uneven playing
enum Touch {
    static func run(_ args: [String], pack: ContentPack) throws -> Bool {
        let touch = try TouchPack.load()
        switch args.first {
        case "lessons": lessons(touch)
        case "limits":
            print(TouchLimits.areDrafts ? "All drafts, not yet set from the real piano." : "Set from the real piano.")
            for (name, l) in TouchLimits.all { print("\(name): \(l.value) \(l.unit)\n    \(l.means)\n    \(l.from)") }
            print(TouchLimits.pedalRule)
        case "bars":
            for kind in TouchLesson.Kind.allCases {
                let found = pack.songs.compactMap { s in TouchBars.find(kind, in: s).map { (s, $0) } }
                print("\(kind.rawValue): \(found.count) of \(pack.songs.count) songs")
                if args.contains("-v") { for (s, b) in found { print("    \(s.id): bars \(s.score.measures[b.bars.lowerBound].number)–\(s.score.measures[b.bars.upperBound].number), \(b.hand.rawValue)") } }
            }
            let none = pack.songs.filter { s in !TouchLesson.Kind.allCases.contains { TouchBars.find($0, in: s) != nil } }
            print("no fitting bars at all: \(none.count)")
        case "pictures":
            guard args.count > 1 else { print("usage: pianotool touch pictures <folder>"); return false }
            let folder = URL(fileURLWithPath: args[1])
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for lesson in touch.lessons {
                for turn in lesson.turns {
                    for (name, events) in samples(turn) {
                        guard let pair = TouchPicture.pair(turn.goal, task: turn.task, events: events) else { continue }
                        let line = TouchWords.sentence(TouchJudge.judge(turn.goal, task: turn.task, events: events), turn: turn, shared: touch.shared)
                        try svg(pair, line: line).write(to: folder.appendingPathComponent("\(turn.goal.rawValue)-\(name).svg"), atomically: true, encoding: .utf8)
                    }
                }
            }
        case "test-piece":
            guard args.count > 1 else { print("usage: pianotool touch test-piece <file.musicxml>"); return false }
            try TouchTest.musicXML(touch).write(toFile: args[1], atomically: true, encoding: .utf8)
        case "read":
            guard args.count > 1 else { print("usage: pianotool touch read <diagnostics.json>"); return false }
            let bundle = try DiagnosticsBundle.decode(Data(contentsOf: URL(fileURLWithPath: args[1])))
            var found = false
            for r in bundle.recordings {
                guard let trace = try? bundle.trace(r), trace.header.scoreSnapshot?.title == TouchTest.title else { continue }
                if let refusal = TouchTest.refusal(trace) { print(refusal) }
                let tries = TouchTest.read(trace, pack: touch)
                guard !tries.isEmpty else { continue }
                found = true
                print("\nA recording of the touch test, \(tries.count) tries\(TouchTest.report(tries))")
            }
            if !found { print("No finished touch test in this file.") }
            return found
        default: print("usage: pianotool touch lessons | limits | bars [-v] | pictures <folder> | test-piece <file> | read <diagnostics.json>"); return false
        }
        return true
    }

    /// The version not to aim for, and a hand-made slip on one note.
    static func samples(_ turn: TouchLesson.Turn) -> [(String, [PerformanceEvent])] {
        var slip = TouchVersion(turn.goal, task: turn.task, good: true, beatUs: 700_000)
        for i in slip.keys.indices {
            let s = slip.keys[i].step
            switch turn.goal {
            case .even: if s >= 3 { slip.keys[i].onUs += 260_000; slip.keys[i].offUs += 260_000 } else if s == 2 { slip.keys[i].offUs += 260_000 }
            case .joined: if s == 2 { slip.keys[i].offUs -= 220_000 }
            case .short: if s == 7 { slip.keys[i].offUs += 330_000 }
            case .grow: if s == 3 { slip.keys[i].velocity -= 28 }
            case .lean: if s == 1 { slip.keys[i].velocity += 26 }
            case .tune: if slip.keys[i].hand == .left { slip.keys[i].velocity += 27 }
            case .together: if s == 2 && slip.keys[i].hand == .right { slip.keys[i].onUs -= 110_000 }
            case .pedal: break
            }
        }
        if turn.goal == .pedal && slip.pedal.count > 6 { slip.pedal.remove(at: 3); slip.pedal.remove(at: 3) }
        let met = TouchVersion(turn.goal, task: turn.task, good: true, beatUs: 620_000, loudness: 62)
        return [("other", TouchVersion(turn.goal, task: turn.task, good: false).events), ("slip", slip.events), ("met", met.events)]
    }

    static func lessons(_ pack: TouchPack) {
        for l in pack.lessons {
            print("\n════ \(l.title) · about \(l.minutes) min\n\(l.line)")
            for t in l.turns {
                print("\n  \(t.listen.ask)  [\(pack.shared.first)] [\(pack.shared.second)]   (it is the \(t.listen.goodFirst ? "first" : "second"))")
                print("    found:  \(t.listen.found)\n    not:    \(t.listen.other)")
                print("  \(t.how)\n    \(pack.shared.moveLabel): \(t.move)\n  \(t.play)\n  \(t.ask)  [\(pack.shared.yes)] [\(pack.shared.no)]")
                print("    met:    \(t.met)")
                for (k, s) in t.notYet.sorted(by: { $0.key < $1.key }) { print("    \(k): \(s)") }
            }
            print("  \(l.bars)")
        }
        print("\nShared"); for (k, s) in pack.shared.cannotTell.sorted(by: { $0.key < $1.key }) { print("    \(k): \(s)") }
    }

    /// Both pictures side by side.
    static func svg(_ pair: (mine: TouchPicture, aim: TouchPicture), line: String) -> String {
        let w = pair.mine.width + pair.aim.width + 30, h = pair.mine.height + 56
        func text(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;") }
        return """
        <svg xmlns='http://www.w3.org/2000/svg' width='\(Int(w))' height='\(Int(h))' font-family='-apple-system, Helvetica, Arial'>
        <defs><pattern id='h' width='6' height='6' patternUnits='userSpaceOnUse' patternTransform='rotate(45)'><rect width='6' height='6' fill='white' fill-opacity='.55'/><rect width='2' height='6' fill='#8a3b00'/></pattern></defs>
        <rect width='100%' height='100%' fill='#f2f2f7'/>
        \([(pair.mine, 10.0), (pair.aim, pair.mine.width + 20)].map { "<g transform='translate(\($1),10)'>\(draw($0))</g>" }.joined(separator: "\n"))
        <text x='24' y='\(h - 16)' font-size='17' fill='#222'>\(text(line))</text>
        </svg>

        """
    }

    static func draw(_ p: TouchPicture) -> String {
        func n(_ v: Double) -> String { String(format: "%.1f", v) }
        func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rest: String) -> String { "<rect x='\(n(x))' y='\(n(y))' width='\(n(max(w, 0)))' height='\(n(max(h, 0)))' \(rest)/>" }
        var out = rect(0, 0, p.width, p.height, "rx='12' fill='white'")
        for b in p.blocks {
            let c = HandPreview.colours(b.hand)
            switch b.kind {
            case .key: out += rect(b.x, b.y, b.width, b.height, "rx='3' fill='\(c.ink)' stroke='white' stroke-width='1'")
            case .ringing: out += rect(b.x, b.y, b.width, b.height, "fill='\(c.deep)'")
            case .pedal: out += rect(b.x, b.y, b.width, b.height, "rx='3' fill='#555'")
            }
        }
        for l in p.lines {
            let style: String
            switch l.kind {
            case .floor: style = "stroke='#999' stroke-width='1.5'"
            case .level: style = "stroke='#444' stroke-width='1.2' stroke-dasharray='5 4'"
            case .apart: style = "stroke='#444' stroke-width='1' stroke-dasharray='2 3'"
            }
            if l.kind == .level { out += "<line x1='\(n(l.x1))' y1='\(n(l.y1))' x2='\(n(l.x2))' y2='\(n(l.y2))' stroke='white' stroke-width='3'/>" }
            out += "<line x1='\(n(l.x1))' y1='\(n(l.y1))' x2='\(n(l.x2))' y2='\(n(l.y2))' \(style)/>"
        }
        for z in p.zones { out += rect(z.x, z.y, z.width, z.height, "fill='url(#h)' stroke='#8a3b00' stroke-width='1.5'") }
        for w in p.words {
            switch w.kind {
            case .title: out += "<text x='\(n(w.x))' y='\(n(w.y + 5))' font-size='15' font-weight='700' fill='#222'>\(w.text)</text>"
            case .lane: out += "<text x='\(n(w.x))' y='\(n(w.y + 4))' font-size='12' fill='#555'>\(w.text)</text>"
            case .name: out += "<text x='\(n(w.x))' y='\(n(w.y + 4))' font-size='13' text-anchor='middle' fill='#222'>\(w.text)</text>"
            case .mark:
                let width = Double(w.text.count) * 6.9 + 12
                out += rect(w.x - width / 2, w.y - 9, width, 18, "rx='5' fill='white' stroke='#8a3b00' stroke-width='1.5'")
                out += "<text x='\(n(w.x))' y='\(n(w.y + 4.5))' font-size='12.5' font-weight='700' text-anchor='middle' fill='#8a3b00'>\(w.text)</text>"
            }
        }
        return out
    }
}
