import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool teach`: "Teach me this song" in the terminal.
enum Teach {
    /// Each phrase's bars, hand by hand: what is struck when, with the fingers the music shows.
    static func printNotes(_ song: SongEntry) {
        let score = ChordFingers.filled(song.score)
        print("\(song.title) [\(song.id)] level \(song.level), \(score.measures.count) bars, \(song.origin)")
        for (i, r) in song.phrases.enumerated() {
            print("Phrase \(i + 1)")
            for m in r {
                let bar = score.measures[m]
                for hand in [Hand.right, .left] {
                    let notes = score.notes.filter { $0.measureIndex == m && $0.hand == hand && !$0.isGrace && $0.isAttack }
                    let times = Dictionary(grouping: notes, by: \.onset).sorted { $0.key < $1.key }
                    let line = times.map { at, ns in
                        "\(at.n)/\(at.d):" + ns.sorted { $0.midi < $1.midi }.map { $0.pitch.description + ($0.finger.map { "(\($0))" } ?? "") }.joined(separator: "+")
                    }.joined(separator: " ")
                    print("  \(hand == .right ? "\(bar.number)" : "") \t\(hand == .right ? "R" : "L") \(line)")
                }
            }
        }
    }
}

extension Teach {
    /// A text file of chords, each way it can be played.
    static func fromChords(_ file: String) throws -> [SongEntry] {
        let url = URL(fileURLWithPath: file)
        var sheet = ChordSheet(name: url.deletingPathExtension().lastPathComponent, beats: .four, speed: 80)
        sheet.add(ChordText.read(try String(contentsOf: url, encoding: .utf8), beats: .four), to: nil)
        return ChordWay.allCases.compactMap { sheet.preview($0) }
    }

    /// Every sentence against the notes, by code that shares nothing with what made it.
    static func check(_ songs: [SongEntry], printing: Bool) -> Bool {
        var faults = 0, lines = 0, slowest = (0.0, "")
        for s in songs {
            let t = Date()
            guard let plan = TeachPlan.make(s) else { continue }
            let took = Date().timeIntervalSince(t)
            if took > slowest.0 { slowest = (took, s.id) }
            if printing { printPlan(s) }
            lines += plan.lines.count
            for f in TeachCheck.faults(plan, s) { print("FAULT \(s.id) \(f)"); faults += 1 }
        }
        print("\n\(songs.count) songs, \(lines) sentences, \(faults) faults; longest to work out: \(slowest.1), \(Int(slowest.0 * 1000)) ms")
        return faults == 0
    }

    static func printPlan(_ song: SongEntry) {
        guard let plan = TeachPlan.make(song) else { print("\(song.title): nothing to teach"); return }
        print("\n════ \(song.title) [\(song.id)], level \(song.level), in \(plan.lessons.count) lesson\(plan.lessons.count == 1 ? "" : "s")")
        print(plan.intro)
        for l in plan.map { print("  • \(l.full)") }
        printWays(plan, TeachMeWords.names(song))
        for lesson in plan.lessons {
            print("\nLesson \(lesson.number) · \(lesson.title) · about \(lesson.minutes) min\n  \(lesson.summary)")
            if let h = lesson.hardLine { print("  \(h.text)") }
            for (i, s) in lesson.steps.enumerated() {
                print("  \(i + 1). \(s.title)\(s.songStep.map { "  [\($0)]" } ?? "")\(s.kind == .play ? "" : "  (\(s.id))")")
                if let c = s.card {
                    print("       \(c.hand.map { $0 == .left ? "Left hand" : "Right hand" } ?? "Both hands"): \(c.title.text)")
                    for l in c.lines { print("       \(l.text)") }
                    if let t = c.trick { print("       The trick: \(t.text)") }
                    if let t = c.move { print("       The way: \(t.text)") }
                    print("       [\(strip(c.strip, song))]")
                }
                if let l = s.line { print("       \(l.text)") }
                if !s.drill.isEmpty { print("       \(s.drill.map { $0.map { "\($0.pitch.description)(\($0.finger.map(String.init) ?? "–"))" }.joined(separator: " ") }.joined(separator: " | "))") }
            }
        }
    }

    /// "How the hands move", as the song's page has it.
    static func printWays(_ plan: TeachPlan, _ names: ([Int]) -> String) {
        print("\nHow the hands move")
        for h in [Hand.left, .right] {
            for p in plan.ways[h] ?? [] { print("  \(h == .left ? "L" : "R") \(names(p.bars)): \(p.line.text)\(p.route.map { $0.marks.isEmpty ? "" : "  [\($0.marks.map(\.key.name).joined(separator: " → "))]" } ?? "")") }
        }
    }

    /// `teach <song-id> -way <file.svg>`: the pictures of the hands' ways, as the app draws them.
    static func wayPictures(_ song: SongEntry, room: Double = 420) -> String {
        guard let plan = TeachPlan.make(song) else { return "" }
        var out = "", y = 10.0
        for h in [Hand.left, .right] {
            for p in plan.ways[h] ?? [] {
                out += "<text x='10' y='\(y + 16)' font-size='13' fill='#333'>\(p.line.full)</text>\n"
                y += 26
                guard let r = p.route, let pic = TeachRoutePicture(r, room: room) else { continue }
                let color = h == .left ? "#2f5fd0" : "#c2410c"
                func box(_ b: TeachRoutePicture.Box, _ fill: String) -> String { "<rect x='\(b.x)' y='\(b.y)' width='\(b.width)' height='\(b.height)' rx='2' fill='\(b.isPlace ? color : fill)' stroke='#888'/>" }
                out += "<g transform='translate(10,\(y))'>"
                for t in pic.threads { out += "<line x1='\(t.x1)' y1='\(t.y1)' x2='\(t.x2)' y2='\(t.y2)' stroke='\(color)' stroke-dasharray='2 4' opacity='0.5'/>" }
                for b in pic.whites { out += box(b, "white") }
                for b in pic.blacks { out += box(b, "#222") }
                for b in pic.whites + pic.blacks where !b.fingers.isEmpty { out += "<text x='\(b.x + b.width / 2)' y='\(pic.height - 4)' font-size='15' font-weight='700' fill='\(color)' text-anchor='middle'>\(b.fingers)</text>" }
                for a in pic.arrows {
                    let d = ((a.x2 - a.x1) * (a.x2 - a.x1) + (a.y2 - a.y1) * (a.y2 - a.y1)).squareRoot(), ux = (a.x2 - a.x1) / d, uy = (a.y2 - a.y1) / d
                    out += "<path d='M\(a.x1) \(a.y1)L\(a.x2) \(a.y2)M\(a.x2 - 7 * ux - 4 * uy) \(a.y2 - 7 * uy + 4 * ux)L\(a.x2) \(a.y2)L\(a.x2 - 7 * ux + 4 * uy) \(a.y2 - 7 * uy - 4 * ux)' stroke='\(color)' stroke-width='2' fill='none'/>"
                }
                for (i, d) in pic.discs.enumerated() {
                    out += "<circle cx='\(d.x)' cy='\(d.y)' r='\(d.radius)' fill='\(color)'/><text x='\(d.x)' y='\(d.y + 5)' font-size='14' font-weight='700' fill='white' text-anchor='middle'>\(d.name)</text>"
                    if pic.isNamed(i) { out += "<text x='0' y='\(d.y + 4)' font-size='12' fill='#555'>bar \(song.score.measures[d.bar].number)</text>" }
                }
                out += "</g>\n"
                y += pic.height + 18
            }
        }
        return "<svg xmlns='http://www.w3.org/2000/svg' width='900' height='\(Int(y + 10))' font-family='Helvetica, Arial'><rect width='100%' height='100%' fill='#f7f4ee'/>\n\(out)</svg>\n"
    }

    static func strip(_ cells: [TeachCell], _ song: SongEntry) -> String {
        var out = "", bar = -1
        for c in cells { out += c.bar == bar ? " " : (bar < 0 ? "" : " · "); out += c.label; bar = c.bar }
        return out
    }
}
