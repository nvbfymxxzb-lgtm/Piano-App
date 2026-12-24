import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool finger-numbers`: where two places show different finger numbers for a note, and the notes with none, over
/// every song and warm-up, each hand size, both hands and each hand alone (`FingerNumbersCheck`).
enum FingerNumbersReport {
    private struct Tally {
        var notes = 0, differ = 0, gaps = 0, oneSided = 0, hints = 0, strips = 0
        var lines: [String] = []
        var text: String { "\(differ) differ, \(gaps) with no number, \(oneSided) numbered in one place only, \(hints) hints and \(strips) strip lines differ" }
        var clean: Bool { differ + gaps + oneSided + hints + strips == 0 }
        static func + (a: Tally, b: Tally) -> Tally {
            Tally(notes: a.notes + b.notes, differ: a.differ + b.differ, gaps: a.gaps + b.gaps, oneSided: a.oneSided + b.oneSided,
                  hints: a.hints + b.hints, strips: a.strips + b.strips, lines: a.lines + b.lines)
        }
    }

    private static func tally(_ check: FingerNumbersCheck, _ id: String, _ size: HandSize, _ selection: HandSelection) -> Tally {
        var t = Tally()
        for r in check.rows(selection: selection) {
            t.notes += 1
            var kinds: [String] = []
            if let m = r.music, let k = r.keyboard, m != k { t.differ += 1; kinds.append("DIFFER") }
            else if r.isGap { t.gaps += 1; kinds.append("NONE") }
            else if r.music == nil || r.keyboard == nil { t.oneSided += 1; kinds.append("ONE PLACE") }
            let shown = r.keyboard ?? r.music
            if let h = r.hint, h != shown { t.hints += 1; kinds.append("HINT") }
            if let s = r.strip, s != shown { t.strips += 1; kinds.append("STRIP") }
            guard !kinds.isEmpty else { continue }
            func n(_ f: Int?) -> String { f.map(String.init) ?? "-" }
            t.lines.append("\(size) \(selection) \(id) bar \(r.bar + 1).\(r.group) \(r.attack.hand) \(MIDINote.name(r.attack.midi)) "
                + "music \(n(r.music)) key \(n(r.keyboard)) hint \(n(r.hint)) strip \(n(r.strip)) " + kinds.joined(separator: " "))
        }
        return t
    }

    static func run(_ songs: [SongEntry], verbose: Bool) {
        let pieces = songs.flatMap { [$0, WarmUp.entry(for: $0)] }
        let selections = [HandSelection.both, .right, .left]
        for size in HandSize.allCases {
            let lock = NSLock()
            nonisolated(unsafe) var found: [[Tally]] = Array(repeating: [], count: pieces.count)
            DispatchQueue.concurrentPerform(iterations: pieces.count) { i in
                let check = FingerNumbersCheck(piece: pieces[i], size: size)
                let mine = selections.map { tally(check, pieces[i].id, size, $0) }
                lock.withLock { found[i] = mine }
            }
            for (s, selection) in selections.enumerated() {
                let all = found.map { $0[s] }.reduce(Tally(), +)
                print("\(size) \(selection): \(all.notes) notes, \(all.text)")
                for (i, piece) in pieces.enumerated() where !found[i][s].clean { print("    \(piece.id): \(found[i][s].text)") }
                if verbose { all.lines.forEach { print($0) } }
            }
        }
    }
}

/// Every note group of each hand, one per line, for study: bar.group time hand keys/written/suggested/drawn/dur
enum FingerNumbersDump {
    static func run(_ songs: [SongEntry]) {
        for song in songs {
            for piece in [song, WarmUp.entry(for: song)] {
                let rows = FingerNumbersCheck(piece: piece).rows()
                var i = 0
                while i < rows.count {
                    var j = i
                    while j < rows.count, rows[j].attack.timeUs == rows[i].attack.timeUs { j += 1 }
                    for hand in [Hand.right, .left] {
                        let mine = rows[i..<j].filter { $0.attack.hand == hand }
                        guard !mine.isEmpty else { continue }
                        print("\(piece.id)\t\(piece.level)\t\(rows[i].bar + 1).\(rows[i].group)\t\(rows[i].attack.timeUs)\t\(hand == .right ? "R" : "L")\t" + mine.map {
                            "\($0.attack.midi):\($0.attack.finger.map(String.init) ?? "-"):\($0.music.map(String.init) ?? "-"):\($0.keyboard.map(String.init) ?? "-"):\($0.attack.durationUs):\($0.attack.noteId)" }.joined(separator: " "))
                    }
                    i = j
                }
            }
        }
    }
}
