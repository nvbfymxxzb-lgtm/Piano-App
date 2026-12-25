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
        print("\n════ \(song.title) [\(song.id)], level \(song.level), in \(plan.lessons.count) lesson\(plan.lessons.count == 1 ? "" : "s"), \(plan.lessons.reduce(0) { $0 + $1.minutes }) min")
        print(plan.intro)
        for l in plan.map { print("  • \(l.hand.map { $0 == .left ? "Left hand: " : "Right hand: " } ?? "")\(l.text)") }
        for lesson in plan.lessons {
            print("\nLesson \(lesson.number) · \(lesson.title) · about \(lesson.minutes) min\n  \(lesson.summary)")
            if let h = lesson.hardLine { print("  \(h.text)") }
            for (i, s) in lesson.steps.enumerated() {
                print("  \(i + 1). \(s.title)\(s.songStep.map { "  [\($0)]" } ?? "")\(s.kind == .play ? "" : "  (\(s.id))")")
                if let c = s.card {
                    print("       \(c.hand.map { $0 == .left ? "Left hand" : "Right hand" } ?? "Both hands"): \(c.title.text)")
                    for l in c.lines { print("       \(l.text)") }
                    if let t = c.trick { print("       The trick: \(t.text)") }
                    print("       [\(strip(c.strip, song))]")
                }
                if let l = s.line { print("       \(l.text)") }
                if !s.drill.isEmpty { print("       \(s.drill.map { $0.map { "\($0.pitch.description)(\($0.finger.map(String.init) ?? "–"))" }.joined(separator: " ") }.joined(separator: " | "))") }
            }
        }
    }

    static func strip(_ cells: [TeachCell], _ song: SongEntry) -> String {
        var out = "", bar = -1
        for c in cells { out += c.bar == bar ? " " : (bar < 0 ? "" : " · "); out += c.label; bar = c.bar }
        return out
    }
}
