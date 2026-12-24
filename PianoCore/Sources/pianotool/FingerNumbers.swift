import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool finger-numbers`: where two places show different finger numbers for a note, and the notes with none, over
/// every song and warm-up, each hand size, both hands and each hand alone (`FingerNumbersCheck`). Then, song by song, the
/// keys one hand has down at once with numbers it cannot have there (`heldPairs`; -v lists them).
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
            t.lines.append("\(size) \(selection) \(id) bar \(r.bar).\(r.group) \(r.attack.hand) \(MIDINote.name(r.attack.midi)) "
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
        print("keys held together that these fingers cannot hold (average hand):")
        for song in songs {
            let pairs = FingerNumbersCheck(piece: song).heldPairs()
            guard !pairs.isEmpty else { continue }
            let kinds = FingerNumbersCheck.HeldPair.Kind.allCases.map { k in "\(pairs.filter { $0.kind == k }.count) \(k.rawValue)" }
            print("    \(song.id): \(kinds.joined(separator: ", ")); \(pairs.filter(\.together).count) of them struck together")
            if verbose { pairs.forEach { print("        " + $0.text) } }
        }
    }
}
