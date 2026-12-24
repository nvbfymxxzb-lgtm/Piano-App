import Foundation
import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The fingering rules of docs/FINGERING.md, checked on the chord table and on every song's suggested fingers.
/// Automated checks of a draft: they say the fingering follows the rules, not that a teacher has approved it.
final class FingeringRulesTests: XCTestCase {
    // MARK: Chords

    func testTriadsAndSeventhChordsGetTheUsualFingersInEveryKey() {
        // Lowest note first. Right: root, first and second inversion; left the same.
        let triadRight = [[1, 3, 5], [1, 2, 5], [1, 3, 5]], triadLeft = [[5, 3, 1], [5, 3, 1], [5, 2, 1]]
        let seventhRight = [[1, 2, 3, 5], [1, 2, 4, 5], [1, 2, 3, 5], [1, 2, 4, 5]]
        let seventhLeft = [[5, 3, 2, 1], [5, 3, 2, 1], [5, 3, 2, 1], [5, 4, 2, 1]]
        for root in 0..<12 {
            for (shape, right, left) in [([0, 4, 7], triadRight, triadLeft), ([0, 3, 7], triadRight, triadLeft),
                                         ([0, 4, 7, 10], seventhRight, seventhLeft)] {
                let base = shape.map { 60 + root + $0 }
                for inversion in shape.indices {
                    let chord = (Array(base[inversion...]) + base[..<inversion].map { $0 + 12 }).sorted()
                    XCTAssertEqual(FingeringRules.chordFingers(chord, hand: .right), right[inversion], "right \(chord)")
                    XCTAssertEqual(FingeringRules.chordFingers(chord, hand: .left), left[inversion], "left \(chord)")
                }
            }
        }
    }

    func testIntervalsAndClusters() {
        XCTAssertEqual(FingeringRules.chordFingers([48, 55], hand: .left), [5, 1], "an open fifth in the bass")
        XCTAssertEqual(FingeringRules.chordFingers([60, 72], hand: .right), [1, 5], "an octave")
        XCTAssertEqual(FingeringRules.chordFingers([60, 64], hand: .right), [1, 3], "a third, thumb and middle finger")
        XCTAssertEqual(FingeringRules.chordFingers([60, 62, 64], hand: .right), [1, 2, 3], "a cluster: neighbouring fingers")
        XCTAssertNil(FingeringRules.chordFingers([48, 65], hand: .left), "an eleventh is wider than any hand")
        XCTAssertNil(FingeringRules.chordFingers([60], hand: .right))
    }

    func testChordFingersAreInReachForEveryPair() {
        for chord in [[60, 64, 67], [62, 66, 69, 72], [55, 59, 62, 65], [61, 65, 68]] {
            for hand in [Hand.right, .left] {
                let fingers = try? XCTUnwrap(FingeringRules.chordFingers(chord, hand: hand))
                guard let fingers else { continue }
                for i in chord.indices { for j in chord.indices where j > i {
                    XCTAssertTrue(FingeringRules.withinReach(finger: fingers[i], midi: chord[i], finger: fingers[j], midi: chord[j], hand: hand))
                } }
            }
        }
    }

    /// The song generator and the app use one table.
    func testSpanTableMatchesTheSongGenerator() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("tools/draft_fingerings.py"), encoding: .utf8)
        let row = try NSRegularExpression(pattern: #"\((\d), (\d)\): \((-?\d+), (-?\d+), (-?\d+), (-?\d+), (-?\d+), (-?\d+)\)"#)
        var count = 0
        for m in row.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
            let v = (1...8).map { Int(source[Range(m.range(at: $0), in: source)!])! }
            let s = try XCTUnwrap(FingeringRules.spans(v[0], v[1]))
            XCTAssertEqual([s.minPrac, s.minComf, s.minRel, s.maxRel, s.maxComf, s.maxPrac], Array(v[2...]), "\(v[0])-\(v[1])")
            count += 1
        }
        XCTAssertEqual(count, 10)
    }

    // MARK: Every song

    /// One line of single notes: a staff and voice, chords left out (they take the chord table). `leftHand[i]` is true
    /// when, between notes i-1 and i, the left hand left a bass note to strike a chord above it (a waltz or stride
    /// bass), or either hand struck other keys at two moments or more after the first note was over (the line rests while
    /// the hand plays another voice): the two notes are not played from one hand position, as in the generator.
    struct Line {
        var song: String; var level: Int; var hand: Hand; var notes: [ScoreNote]; var measures: [String]
        var leftHand: [Bool]
    }

    static func lines() -> [Line] {
        var out: [Line] = []
        for song in ContentPack.loadBundled().songs {
            let score = song.score
            var byVoice: [String: [(position: Rational, note: ScoreNote, measure: String)]] = [:]
            var struck: [Hand: [Rational: Set<Int>]] = [:]     // every attack of each hand, all voices
            var offset = Rational(0)
            let notesByMeasure = Dictionary(grouping: score.notes, by: \.measureIndex)
            for m in score.measures {
                let here = notesByMeasure[m.index] ?? []
                let groups = Dictionary(grouping: here.filter { !$0.isGrace }, by: { "\($0.staff)/\($0.voice)/\($0.onset)" })
                for n in here where n.isAttack && !n.isGrace { struck[n.hand, default: [:]][offset + n.onset, default: []].insert(n.midi) }
                for n in here where n.isAttack && groups["\(n.staff)/\(n.voice)/\(n.onset)"]?.count == 1 {
                    byVoice["\(n.staff)/\(n.voice)", default: []].append((offset + n.onset, n, m.number))
                }
                offset = offset + m.length
            }
            for (_, seq) in byVoice {
                let sorted = seq.sorted { $0.position < $1.position }
                let hand = sorted[0].note.hand
                let times = (struck[hand] ?? [:]).keys.sorted()
                let leftHand = sorted.indices.map { i -> Bool in
                    guard i > 0 else { return false }
                    let before = sorted[i - 1], over = before.position + before.note.duration
                    if times.filter({ $0 >= over && $0 < sorted[i].position }).count > 1 { return true }
                    guard hand == .left else { return false }
                    guard let next = times.first(where: { $0 > before.position }), next < sorted[i].position,
                          let chord = struck[hand]?[next], chord.count >= 2 else { return false }
                    return chord.min()! >= before.note.midi + 3
                }
                out.append(Line(song: song.id, level: song.level, hand: hand,
                                notes: sorted.map(\.note), measures: sorted.map(\.measure), leftHand: leftHand))
            }
        }
        return out
    }

    static func isBlack(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(midi % 12) }

    /// The guide's hard rules (docs/FINGERING.md). Returns the broken ones, as "song mBar: what".
    static func hardRuleBreaks() -> [String] {
        var out: [String] = []
        for line in lines() {
            let notes = line.notes
            for (i, n) in notes.enumerated() {
                guard let f = n.finger else { continue }
                let at = "\(line.song) m\(line.measures[i]) \(line.hand)"
                if line.level <= 3 && f == 1 && isBlack(n.midi) { out.append("\(at): thumb on a black key (levels 1-3)") }
                guard i > 0, !line.leftHand[i], let e = notes[i - 1].finger else { continue }
                let p = notes[i - 1].midi, step = abs(n.midi - p)
                if p == n.midi {
                    if line.level <= 3 && e != f { out.append("\(at): a repeated note changes finger (levels 1-3)") }
                } else if e == f {
                    if step <= 2 { out.append("\(at): one finger plays a step") }
                } else if !FingeringRules.withinReach(finger: e, midi: p, finger: f, midi: n.midi, hand: line.hand) {
                    // From level 4 a longer finger may cross over a shorter one on a step (3 over 4, 4 over 5),
                    // never a shorter over a longer (5 over 4).
                    let length = [0, 0, 2, 3, 2, 1]
                    let longCrossing = line.level >= 4 && e != 1 && f != 1 && step <= 2 && length[f] > length[e]
                    if step < 7 && !longCrossing { out.append("\(at): fingers \(e) and \(f) cannot reach \(step) semitones") }
                }
            }
        }
        return out
    }

    func testEverySongFollowsTheHardFingeringRules() {
        for problem in Self.hardRuleBreaks() { XCTFail(problem) }
    }

    func testBassNotesUnderChordsTakeTheOuterFinger() {
        // A left-hand bass note with a chord above it next (waltz, stride, Gymnopédie) is played with finger 5, or 4
        // where 5 would be on a black key or a step from the last bass note, so the hand moves in toward the chord.
        var others: [String] = []
        var count = 0
        for song in ContentPack.loadBundled().songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks.filter { $0.hand == .left }
            let groups = Dictionary(grouping: attacks, by: \.timeUs).sorted { $0.key < $1.key }
            for (i, group) in groups.enumerated().dropLast() {
                let next = Set(groups[i + 1].value.map(\.midi))
                guard Set(group.value.map(\.midi)).count == 1, let a = group.value.first, let f = a.finger,
                      next.count >= 2, next.min()! >= a.midi + 3 else { continue }
                // Over a lower key that is still held (Solace's left hand), it is not the bass: that key has the 5.
                if attacks.contains(where: { $0.midi < a.midi && $0.timeUs < a.timeUs && $0.timeUs + $0.durationUs > a.timeUs }) { continue }
                count += 1
                if f < 4 { others.append("\(song.id) m\(a.measureIndex) \(MIDINote.name(a.midi)) finger \(f)") }
            }
        }
        // The rest are mostly black keys, where a long finger is the better choice (rule 11).
        print("bass notes under chords: \(count), not on 4 or 5: \(others.count): \(others.prefix(5))")
        XCTAssertGreaterThan(count, 100)
        XCTAssertLessThanOrEqual(Double(others.count), Double(count) * 0.1, "most bass notes under chords take 5 or 4")
    }

    /// The draft generator fingers the lines through the chords by the same rule (tools/draft_fingerings.py, which has the
    /// same list in tools/test_draft_fingerings.py).
    func testChordCostsMatchTheDraftGenerator() {
        let costs: [([Int], [Int], Hand, Double?, Double?)] = [
            ([60, 64, 67], [1, 3, 5], .right, 0, 0),
            ([75, 81, 84, 87], [1, 2, 4, 5], .right, 11.125, 7),
            ([75, 81, 84, 87], [1, 3, 4, 5], .right, 12, 10),
            ([69, 64, 57], [1, 2, 5], .left, 3.5, 3.5),
            ([69, 64, 57], [1, 3, 5], .left, 11.5, 11.5),
            ([66, 72, 78], [1, 2, 5], .right, 8.125, 4),
            ([60, 48, 36], [1, 3, 5], .left, nil, nil),
        ]
        for (keys, fingers, hand, cost, rolled) in costs {
            XCTAssertEqual(FingeringRules.cost(notes: keys, fingers: fingers, hand: hand), cost, "\(keys) \(fingers)")
            XCTAssertEqual(FingeringRules.cost(notes: keys, fingers: fingers, hand: hand, rolled: true), rolled, "\(keys) \(fingers)")
        }
    }

    func testEveryChordTheHandCanReachGetsChordFingers() {
        // A chord within a tenth (what HandAuditTests allows) is drawn with fingers from the span rules,
        // except where the practical spans are narrower than that rule.
        var missing: [String] = []
        for song in ContentPack.loadBundled().songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            for hand in [Hand.right, .left] {
                for (_, group) in Dictionary(grouping: attacks.filter { $0.hand == hand }, by: \.timeUs) {
                    let midis = Array(Set(group.map(\.midi))).sorted()
                    guard midis.count >= 2, midis.count <= 5, midis.last! - midis.first! <= 15 else { continue }
                    if FingeringRules.chordFingers(midis, hand: hand) == nil { missing.append("\(song.id) \(hand) \(midis)") }
                }
            }
        }
        // Träumerei: the edition's right hand holds G4 and A4 under the melody's A5. That needs an octave between
        // fingers 2 and 5, beyond the table's practical span; a teacher may give the G to the left hand
        // (docs/TEACHER-AUDIT.md). The drawn hand puts the outer notes on the outer fingers there.
        XCTAssertEqual(Set(missing), ["traumerei right [67, 69, 81]"], "chords with no fitting fingers")
    }
}
