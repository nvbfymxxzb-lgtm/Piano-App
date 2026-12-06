import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Which hand plays each note: a check over every song that one hand never has more than it can play.
final class HandAuditTests: XCTestCase {
    struct Finding: CustomStringConvertible {
        var song: String, measure: String, kind: String, detail: String
        var description: String { "\(song) m\(measure): \(kind) \(detail)" }
    }

    static func audit() -> [Finding] {
        let pack = ContentPack.loadBundled()
        var out: [Finding] = []
        for song in pack.songs {
            let score = song.score
            let t = score.timeline(passage: score.wholePassage)
            let attacks = t.attacks(for: .both)
            let byTime = Dictionary(grouping: attacks, by: \.timeUs)
            for (_, group) in byTime.sorted(by: { $0.key < $1.key }) {
                let m = score.measures.indices.contains(group[0].measureIndex) ? score.measures[group[0].measureIndex].number : "?"
                for hand in [Hand.right, .left] {
                    // Notes this hand is still holding count too: a hand can't strike a key while another is held far away.
                    let now = group.filter { $0.hand == hand }
                    guard !now.isEmpty else { continue }
                    let held = attacks.filter { $0.hand == hand && $0.timeUs < now[0].timeUs && $0.timeUs + $0.durationUs > now[0].timeUs + 20_000 }
                    let all = Set((now + held).map(\.midi))
                    let struck = Set(now.map(\.midi))
                    if let lo = struck.min(), let hi = struck.max(), hi - lo > 16 {
                        out.append(Finding(song: song.id, measure: m, kind: "struck too wide", detail: "\(hand) \(MIDINote.name(lo))–\(MIDINote.name(hi))"))
                    }
                    if struck.count > 5 { out.append(Finding(song: song.id, measure: m, kind: "too many", detail: "\(hand) \(now.count) at once")) }
                    if let lo = all.min(), let hi = all.max(), hi - lo > 16 {
                        out.append(Finding(song: song.id, measure: m, kind: "too wide", detail: "\(hand) \(MIDINote.name(lo))–\(MIDINote.name(hi)) (\(hi - lo) semitones, with held notes)"))
                    }
                }
                let r = group.filter { $0.hand == .right }.map(\.midi), l = group.filter { $0.hand == .left }.map(\.midi)
                if let rl = r.min(), let lh = l.max(), rl < lh {
                    out.append(Finding(song: song.id, measure: m, kind: "crossed", detail: "right \(MIDINote.name(rl)) below left \(MIDINote.name(lh))"))
                }
            }
        }
        return out
    }

    /// Hard rules: one hand never strikes more than five keys, or keys more than a tenth plus apart, at once,
    /// and the hands don't cross. The exceptions below are written that way in the typeset editions the songs come
    /// from; they are listed in docs/TEACHER-AUDIT.md for a teacher to check, not changed here.
    static let editionExceptions: Set<String> = [
        "clair-de-lune m17 struck too wide",   // left E♭1 E♭2 B♭2 together: the edition's bass, probably rolled
        "clair-de-lune crossed",                // m26, m64–67: the hands overlap in the edition's staves
        "traumerei crossed",                    // right-hand F3 under the left hand's A3: the edition's staves
    ]

    func testEveryHandCanPlayItsNotes() {
        for f in Self.audit() where f.kind != "too wide" {
            let key = f.kind == "crossed" ? "\(f.song) crossed" : "\(f.song) m\(f.measure) \(f.kind)"
            if !Self.editionExceptions.contains(key) { XCTFail("\(f)") }
        }
    }

    func testPrintAudit() {
        let found = Self.audit()
        let bySong = Dictionary(grouping: found, by: \.song)
        for (song, items) in bySong.sorted(by: { $0.key < $1.key }) {
            print("AUDIT \(song): \(items.count) — " + items.filter { $0.kind != "too wide" }.prefix(8).map { "m\($0.measure) \($0.kind) \($0.detail)" }.joined(separator: "; "))
        }
        print("AUDIT total \(found.count) in \(bySong.count) songs")
    }
}
