import Foundation
import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Difficulty
@testable import Curriculum

/// "Learn the hard parts first": the parts the app picks before a hard song. Automated checks that every song gets a
/// short breakdown, that each pick is where it says and its sentence is true of the notes, and that the picks do not
/// change by accident (`Fixtures/hard-parts-lock.txt`). Whether they are the parts a teacher would pick is not
/// checked: they are drafts worked out from the notes.
final class HardPartsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    static let plans: [String: HardPartsPlan] = Dictionary(uniqueKeysWithValues: pack.songs.map { ($0.id, HardParts.plan(for: $0)) })
    var pack: ContentPack { Self.pack }

    func strikes(_ score: Score, _ hand: Hand, in range: ClosedRange<Int>) -> [[Int]] {
        var byMoment: [String: [Int]] = [:], order: [String] = []
        for n in score.notes where n.isAttack && n.hand == hand && range.contains(n.measureIndex) {
            let key = "\(n.measureIndex)|\(n.onset)"
            if byMoment[key] == nil { order.append(key) }
            byMoment[key, default: []].append(n.midi)
        }
        // In playing order (a piece in two voices lists one voice's notes before the other's).
        let at = Dictionary(score.notes.map { ("\($0.measureIndex)|\($0.onset)", ($0.measureIndex, $0.onset)) }, uniquingKeysWith: { a, _ in a })
        return order.sorted { at[$0]! < at[$1]! }.map { Array(Set(byMoment[$0]!)).sorted() }
    }

    // MARK: Every song

    /// Every song gets a short breakdown: at least its hardest bars, never more than a handful of parts, the joining
    /// last, and every stage inside the piece (or its drill) with a hand that plays there.
    func testEverySongHasAShortBreakdown() throws {
        var kinds: [HardPart.Kind: Int] = [:]
        for song in pack.songs {
            let plan = try XCTUnwrap(Self.plans[song.id])
            let at = song.id
            XCTAssertFalse(plan.parts.isEmpty, at)
            XCTAssertEqual(plan.parts.last?.kind, .join, "\(at): joining comes last")
            XCTAssertTrue(plan.parts.contains { $0.kind == .passage }, "\(at): the hardest bars are always there")
            XCTAssertLessThanOrEqual(plan.parts.count - 1, HardParts.maxParts(level: song.hintLevel), at)   // Velvet Hour, level 2, keeps the four it had at 3
            XCTAssertLessThanOrEqual(plan.minutes, 30, "\(at): short enough to do before the song")
            XCTAssertEqual(Set(plan.parts.map(\.id)).count, plan.parts.count, "\(at): ids are unique")
            let stageIds = plan.stages.map(\.id)
            XCTAssertEqual(Set(stageIds).count, stageIds.count, "\(at): stage ids are unique")
            for part in plan.parts {
                kinds[part.kind, default: 0] += 1
                XCTAssertTrue(0 <= part.first && part.first <= part.last && part.last < song.score.measures.count, "\(at) \(part.id)")
                XCTAssertFalse(part.stages.isEmpty, "\(at) \(part.id)")
                let drill = HardParts.drillEntry(for: part, in: song)
                XCTAssertEqual(drill == nil, part.drill.isEmpty, "\(at) \(part.id)")
                for stage in part.stages {
                    XCTAssertTrue(stage.id.hasPrefix(part.id + "#"), "\(at) \(stage.id)")
                    XCTAssertFalse(stage.title.isEmpty || stage.detail.isEmpty, "\(at) \(stage.id)")
                    XCTAssertTrue((1...3).contains(stage.minutes), "\(at) \(stage.id)")
                    let score = stage.source == .piece ? song.score : try XCTUnwrap(drill?.score, "\(at) \(stage.id)")
                    XCTAssertTrue(0 <= stage.first && stage.first <= stage.last && stage.last < score.measures.count, "\(at) \(stage.id)")
                    if stage.mode == .wait { XCTAssertEqual(stage.tempoPercent, 100, "\(at) \(stage.id)") }
                    else { XCTAssertTrue((50...100).contains(stage.tempoPercent), "\(at) \(stage.id)") }
                    for hand in [Hand.right, .left] where stage.hand == .both || stage.hand == (hand == .right ? .right : .left) {
                        XCTAssertFalse(strikes(score, hand, in: stage.first...stage.last).isEmpty, "\(at) \(stage.id): the \(hand) hand plays there")
                    }
                }
            }
        }
        // Across the songs every kind of part is found somewhere.
        for kind in HardPart.Kind.allCases { XCTAssertGreaterThan(kinds[kind] ?? 0, 0, "\(kind)") }
    }

    /// Each part's sentence is one plain sentence, and what it claims is true of the notes.
    func testEveryReasonIsOneSentenceAndTrue() {
        for song in pack.songs {
            for part in Self.plans[song.id]!.parts {
                let at = "\(song.id) \(part.id)"
                XCTAssertTrue(part.why.hasSuffix("."), at)
                XCTAssertEqual(part.why.filter { $0 == "." }.count, 1, "\(at): one sentence")
                XCTAssertLessThanOrEqual(part.why.count, 200, at)
                XCTAssertTrue(part.why.first!.isUppercase, at)
                XCTAssertFalse(part.why.lowercased().contains("teacher"), at)
                switch part.kind {
                case .chord: checkChord(part, song, at)
                case .jump: checkJump(part, song, at)
                default: break
                }
            }
        }
    }

    private func checkChord(_ part: HardPart, _ song: SongEntry, _ at: String) {
        let hand: Hand = part.hand == .left ? .left : .right
        let keys = part.keys[0].map(\.pitch.midi)
        XCTAssertTrue(strikes(song.score, hand, in: part.first...part.last).contains(keys), "\(at): the chord is struck there")
        XCTAssertTrue(part.keys[0].allSatisfy { $0.finger != nil }, "\(at): every key has a finger")
        XCTAssertEqual(Set(part.keys[0].compactMap(\.finger)).count, keys.count, "\(at): one finger per key")
        let blacks = keys.filter { [1, 3, 6, 8, 10].contains($0 % 12) }.count
        let words = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5]
        if let (word, n) = words.first(where: { part.why.lowercased().contains("\($0.key) black key") }) { XCTAssertEqual(blacks, n, "\(at): \(word)") }
        else if part.why.contains("black key") { XCTFail("\(at): black keys said without a count") }
        if part.why.hasPrefix("Four notes") { XCTAssertEqual(keys.count, 4, at) }
        if part.why.contains("whole octave") { XCTAssertEqual(keys.last! - keys.first!, 12, at) }
        if part.why.contains("wider than an octave") { XCTAssertGreaterThan(keys.last! - keys.first!, 12, at) }
        // The drill: the chord four times, then (with a change) the chord and its neighbour taking turns.
        XCTAssertEqual(Array(part.drill.prefix(4)), Array(repeating: part.keys[0], count: 4), at)
        XCTAssertTrue(part.drill.count == 4 || part.drill.count == 8, at)
    }

    private func checkJump(_ part: HardPart, _ song: SongEntry, _ at: String) {
        let hand: Hand = part.hand == .left ? .left : .right
        let from = part.keys[0].map(\.pitch.midi), to = part.keys[1].map(\.pitch.midi)
        let line = strikes(song.score, hand, in: part.first...part.last)
        XCTAssertTrue(zip(line, line.dropFirst()).contains { $0 == from && $1 == to }, "\(at): the jump is played there, one after the other")
        let travel = abs(Double(from.first! + from.last!) / 2 - Double(to.first! + to.last!) / 2)
        XCTAssertGreaterThanOrEqual(travel, 11.5, "\(at): at least an octave")
        XCTAssertGreaterThan(max(from.last!, to.last!) - min(from.first!, to.first!), 12, "\(at): too far for one stretch")
        XCTAssertEqual(part.drill, [part.keys[0], part.keys[1], part.keys[0], part.keys[1], part.keys[0], part.keys[1], part.keys[0], part.keys[1]], at)
    }

    /// Worked out the same way every time: the same notes give the same parts, words and stages.
    func testThePicksAreTheSameEveryTime() {
        for song in pack.songs.prefix(12) { XCTAssertEqual(HardParts.plan(for: song), Self.plans[song.id], song.id) }
    }

    /// The songs whose level moved on 30 December 2026, and their old level: every part and every stage is what the old
    /// level gives. `testThePicksMatchTheLock` holds all the songs to the picks from before the move.
    func testSongsWhoseLevelMovedKeepTheirHardParts() throws {
        let was = ["musette-in-d": 5, "burgmuller-arabesque": 5, "fur-elise-complete": 5,
                   "late-bus-swing": 3, "fur-elise": 5, "uneven-ground": 6, "iron-hooves": 5, "velvet-hour": 3]
        for (id, level) in was {
            let now = try XCTUnwrap(pack.songs.first { $0.id == id }, id)
            XCTAssertNotEqual(now.level, level, id)
            var before = now
            before.ownHintLevel = nil; before.level = level
            for size in [HandSize.average, .smaller] {
                XCTAssertEqual(HardParts.plan(for: now, handSize: size), HardParts.plan(for: before, handSize: size), id)
            }
        }
        let locked = try String(contentsOf: Self.lockURL, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix(" ") }.map(String.init)
        XCTAssertEqual(Set(locked), Set(pack.songs.map(\.id)), "the lock holds every song")
    }

    // MARK: The lock

    static var lockURL: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/hard-parts-lock.txt")
    }

    /// One block per song: each part's id and sentence, and its stages.
    static func current() -> String {
        var lines: [String] = []
        for song in pack.songs.sorted(by: { $0.id < $1.id }) {
            lines.append("\(song.id)")
            for part in plans[song.id]!.parts {
                lines.append("  \(part.id) — \(part.title). \(part.why)")
                lines.append("    " + part.stages.map { "\($0.id.split(separator: "#").last!) \($0.source.rawValue) \($0.first)-\($0.last) \($0.hand.rawValue) \($0.kind == .tap ? "tap" : $0.mode.rawValue) \($0.tempoPercent)" }.joined(separator: "; "))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A player's ticks are saved by part and stage id, so the picks must not change by accident. After a deliberate
    /// change: `UPDATE_HARD_PARTS_LOCK=1 swift test --filter HardPartsTests/testThePicksMatchTheLock`, and say why in
    /// the pull request.
    func testThePicksMatchTheLock() throws {
        let now = Self.current()
        if ProcessInfo.processInfo.environment["UPDATE_HARD_PARTS_LOCK"] == "1" {
            try now.write(to: Self.lockURL, atomically: true, encoding: .utf8)
            return
        }
        let locked = try String(contentsOf: Self.lockURL, encoding: .utf8)
        let a = locked.split(separator: "\n"), b = now.split(separator: "\n")
        for (i, (x, y)) in zip(a, b).enumerated() where x != y {
            XCTFail("hard-parts-lock.txt line \(i + 1) changed:\n  was: \(x)\n  now: \(y)")
            return
        }
        XCTAssertEqual(a.count, b.count, "hard-parts-lock.txt has a different number of lines")
    }

    // MARK: Each kind, on small pieces

    func song(_ score: Score, level: Int = 4) -> SongEntry { SongEntry(id: "t", origin: .bundled, level: level, score: score) }

    func testAnInvertedFourNoteChordIsPickedWithItsChange() throws {
        let score = try tiny("C5:q D5 E5 F5 | G5:w | C5:q D5 E5 F5 | G5:w",
                             "C3:w | [F3 G3 B3 D4]:h C3 | [F3 G3 B3 D4]:h C3 | C3:w")
        let plan = HardParts.plan(for: song(score))
        let chord = try XCTUnwrap(plan.parts.first { $0.kind == .chord })
        XCTAssertEqual(chord.keys[0].map(\.pitch.midi), [53, 55, 59, 62])
        XCTAssertEqual(chord.hand, .left)
        XCTAssertTrue(chord.title.hasPrefix("G dominant seventh chord"), chord.title)
        XCTAssertTrue(chord.why.hasPrefix("Four notes at once"), chord.why)
        XCTAssertTrue(chord.why.contains("third inversion"), chord.why)
        XCTAssertEqual(chord.stages.map { $0.id.split(separator: "#").last! }, ["hold", "change", "music"])
        // The change: from the bass C into the chord and back, as in the piece.
        XCTAssertEqual(chord.drill.count, 8)
        XCTAssertEqual(chord.drill[4].map(\.pitch.midi), [48])
        XCTAssertEqual(chord.stages.last?.mode, .rhythm)
        XCTAssertEqual(chord.stages.last?.tempoPercent, 100, "every part ends at full speed (the owner, 15 December)")
    }

    func testPlainTriadsAreNotHardChords() throws {
        let score = try tiny("C5:q D5 E5 F5 | G5:w | E5:q D5 C5 D5 | C5:w", "[C3 E3 G3]:w | [C3 E3 G3]:w | [C3 E3 G3]:w | [C3 E3 G3]:w")
        XCTAssertFalse(HardParts.plan(for: song(score)).parts.contains { $0.kind == .chord })
    }

    func testAStrideJumpIsFoundAndAnOctaveStretchIsNot() throws {
        let stride = try tiny("C5:h D5 | E5:h D5 | C5:h D5 | C5:w",
                              "C2:q [E3 G3 C4] G1 [E3 G3 C4] | C2:q [E3 G3 C4] G1 [E3 G3 C4] | C2:q [E3 G3 C4] G1 [E3 G3 C4] | C2:w")
        let jump = try XCTUnwrap(HardParts.plan(for: song(stride)).parts.first { $0.kind == .jump })
        XCTAssertEqual(jump.hand, .left)
        XCTAssertEqual(jump.keys[0].map(\.pitch.midi), [36])
        XCTAssertEqual(jump.keys[1].map(\.pitch.midi), [52, 55, 60])
        XCTAssertTrue(jump.why.contains("leaps up"), jump.why)
        XCTAssertTrue(jump.why.contains("in a quarter note"), jump.why)
        XCTAssertEqual(jump.stages.map { $0.id.split(separator: "#").last! }, ["land", "slow", "fast"])

        // An octave played 5 then 1 is a stretch the hand covers without moving.
        let octaves = try tiny("C5:e C4 C5 C4 C5 C4 C5 C4 | C5:e C4 C5 C4 C5 C4 C5 C4", "C3:w | C3:w")
        XCTAssertFalse(HardParts.plan(for: song(octaves)).parts.contains { $0.kind == .jump })
    }

    func testSyncopationIsATrickyRhythmAndPlainEighthsAreNot() throws {
        // Short–long–short (the long note over the half beat) and an off-beat note tied over the bar.
        let synco = try tiny("C5:s D5:e C5:s E5:s F5:e E5:s G5:s A5:e G5:s C5:e C5:e~ | C5:q D5 E5 F5 | G5:w | C5:w",
                             "C3:q G3 C3 G3 | C3:q G3 C3 G3 | C3:w | C3:w", time: "4/4")
        let rhythm = try XCTUnwrap(HardParts.plan(for: song(synco)).parts.first { $0.kind == .rhythm })
        XCTAssertEqual(rhythm.first, 0)
        XCTAssertTrue(rhythm.why.contains("syncopation"), rhythm.why)
        XCTAssertEqual(rhythm.stages.first?.kind, .tap)
        XCTAssertEqual(rhythm.stages.map(\.hand), [.right, .right])

        let plain = try tiny("C5:e D5 E5 F5 G5 A5 B5 C6 | C6:q B5 A5 G5 | C5:e D5 E5 F5 G5:h | C5:w", "C3:w | G2:w | C3:w | C3:w")
        XCTAssertFalse(HardParts.plan(for: song(plain)).parts.contains { $0.kind == .rhythm })
    }

    func testAnEvenRunOfTripletsIsNotATrickyRhythm() throws {
        let run = try tiny("C5:et D5 E5 F5 G5 A5 B5 C6 D6 E6 F6 G6 | C6:w", "C3:q G3 C3 G3 | C3:w")
        XCTAssertFalse(HardParts.plan(for: song(run)).parts.contains { $0.kind == .rhythm })
        // Triplets against the other hand's eighths are two against three.
        let against = try tiny("C5:et D5 E5 F5 G5 A5 B5 C6 D6 E6 F6 G6 | C6:w", "C3:e G3 C3 G3 C3 G3 C3 G3 | C3:w")
        let rhythm = try XCTUnwrap(HardParts.plan(for: song(against)).parts.first { $0.kind == .rhythm })
        XCTAssertTrue(rhythm.why.contains("Triplets"), rhythm.why)
    }

    func testPassagesTakeHandsSeparatelyThenTogetherThenUpToSpeed() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "minuet-in-g" })
        let passage = try XCTUnwrap(Self.plans[song.id]!.parts.first { $0.kind == .passage })
        XCTAssertEqual(passage.stages.map(\.hand), [.right, .left, .both, .both, .both])
        XCTAssertEqual(passage.stages.map(\.mode), [.wait, .wait, .wait, .rhythm, .rhythm])
        XCTAssertEqual(passage.stages.map(\.tempoPercent), [100, 100, 100, 60, 100])
        XCTAssertLessThanOrEqual(passage.last - passage.first, 1, "one or two bars")
    }

    /// The second passage is never a repeat of the first's music, nor in the same phrase.
    func testTwoPassagesAreDifferentMusic() {
        for song in pack.songs {
            let passages = Self.plans[song.id]!.parts.filter { $0.kind == .passage }
            guard passages.count == 2 else { continue }
            let a = passages[0], b = passages[1]
            XCTAssertFalse((a.first...a.last).overlaps(b.first...b.last), song.id)
            let phrase: (Int) -> Int? = { m in song.phrases.firstIndex { $0.contains(m) } }
            XCTAssertTrue(Set((a.first...a.last).compactMap(phrase)).isDisjoint(with: (b.first...b.last).compactMap(phrase)), song.id)
            func bar(_ m: Int) -> [String] {
                song.score.notes.filter { $0.measureIndex == m && $0.isAttack }.map { "\($0.onset)/\($0.midi)/\($0.hand)" }.sorted()
            }
            for x in a.first...a.last { for y in b.first...b.last { XCTAssertNotEqual(bar(x), bar(y), "\(song.id): bars \(x) and \(y) are the same music") } }
        }
    }

    // MARK: Named songs (the owner's examples)

    func testFurEliseCompleteIncludesTheArpeggioAndTheDiminishedChord() throws {
        let plan = try XCTUnwrap(Self.plans["fur-elise-complete"])
        let chord = try XCTUnwrap(plan.parts.first { $0.kind == .chord })
        XCTAssertEqual(chord.keys[0].map(\.pitch.name), ["E", "G", "A♯", "C♯"])
        XCTAssertTrue(plan.parts.contains { $0.kind == .passage && (77...81).contains($0.first) }, "the three-octave arpeggio")
    }

    func testTheEntertainerIncludesTheStrideAndTheSyncopation() throws {
        let plan = try XCTUnwrap(Self.plans["the-entertainer"])
        let jump = try XCTUnwrap(plan.parts.first { $0.kind == .jump })
        XCTAssertEqual(jump.hand, .left)
        XCTAssertTrue(jump.why.contains("all through the piece"), jump.why)
        let rhythm = try XCTUnwrap(plan.parts.first { $0.kind == .rhythm })
        XCTAssertLessThan(rhythm.first, 16, "met in the first strain")
        XCTAssertTrue(rhythm.why.contains("syncopation"), rhythm.why)
    }

    // MARK: Drills

    func testAChordDrillIsTheChordAsHalfNotesWithItsFingers() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "the-entertainer" })
        let chord = try XCTUnwrap(Self.plans[song.id]!.parts.first { $0.kind == .chord })
        let drill = try XCTUnwrap(HardParts.drillEntry(for: chord, in: song))
        XCTAssertEqual(drill.score.measures.count, chord.drill.count / 2)
        XCTAssertTrue(drill.score.notes.allSatisfy { $0.hand == .left && $0.staff == 2 && $0.duration == Rational(1, 2) })
        let first = drill.score.notes.filter { $0.measureIndex == 0 && $0.onset == .zero }.sorted { $0.midi < $1.midi }
        XCTAssertEqual(first.map(\.midi), chord.keys[0].map(\.pitch.midi))
        XCTAssertEqual(first.map(\.finger), chord.keys[0].map(\.finger))
        XCTAssertEqual(drill.score.measures.first?.keyFifths, song.score.measures[chord.first].keyFifths)
        XCTAssertTrue(drill.id.hasPrefix("hardparts-the-entertainer-"))
        XCTAssertFalse(drill.id.contains("|"), "a plain id for saving recordings under")
        XCTAssertTrue(MusicXMLWriter.write(drill.score).contains("<fingering>"))
        XCTAssertTrue(drill.chordNames.isEmpty, "no chord names over a drill: the part's title names the chord")
        XCTAssertFalse(drill.notation(chordNames: true, fingering: true).contains("<harmony"))
    }

    // MARK: Done

    func report(_ result: AttemptResult, mode: PracticeMode) -> AttemptReport {
        AttemptReport(mode: mode, evaluations: [], scoredCount: 8, matchedCount: 8, missedCount: 0, extraCount: 0, wrongCount: 0,
                      onTimeCount: 8, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    func testAStageIsDoneByAPassOfExactlyItsBarsHandAndMode() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "the-entertainer" })
        let plan = try XCTUnwrap(Self.plans[song.id])
        let chord = try XCTUnwrap(plan.parts.first { $0.kind == .chord })
        let hold = chord.stages[0], music = chord.stages[2]
        let drillId = try XCTUnwrap(HardParts.drillEntry(for: chord, in: song)).id
        func spec(_ s: HardPartStage, song id: String, hand: HandSelection? = nil, mode: PracticeMode? = nil, tempo: Int? = nil, first: Int? = nil) -> AttemptSpec {
            AttemptSpec(songId: id, firstMeasure: first ?? s.first, lastMeasure: s.last, hand: hand ?? s.hand, mode: mode ?? s.mode,
                        tempoPercent: tempo ?? s.tempoPercent, helpLevel: "some")
        }
        func credit(_ s: HardPartStage, _ r: AttemptResult, _ sp: AttemptSpec) -> HardPartCredit? {
            HardParts.credit(s, part: chord, song: song, report: report(r, mode: sp.mode), spec: sp)
        }
        XCTAssertEqual(credit(hold, .pass, spec(hold, song: drillId)), .full)
        XCTAssertNil(credit(hold, .fail, spec(hold, song: drillId)))
        XCTAssertNil(credit(hold, .inconclusive, spec(hold, song: drillId)))
        XCTAssertNil(credit(hold, .pass, spec(hold, song: song.id)), "the drill, not the piece")
        XCTAssertNil(credit(hold, .pass, spec(hold, song: drillId, hand: .both)))
        XCTAssertEqual(music.tempoPercent, 100)
        XCTAssertEqual(credit(music, .pass, spec(music, song: song.id)), .full)
        XCTAssertEqual(credit(music, .pass, spec(music, song: song.id, tempo: 110)), .full, "faster counts")
        XCTAssertNil(credit(music, .pass, spec(music, song: song.id, mode: .wait)))
        XCTAssertNil(credit(music, .pass, spec(music, song: song.id, first: music.first - 1)))
        let tap = try XCTUnwrap(plan.parts.first { $0.kind == .rhythm }?.stages.first)
        XCTAssertEqual(HardParts.creditTap(tap, report: report(.pass, mode: .rhythm), tempoPercent: tap.tempoPercent), .full)
        XCTAssertNil(HardParts.creditTap(tap, report: report(.fail, mode: .rhythm), tempoPercent: tap.tempoPercent))
        XCTAssertNil(credit(tap, .pass, spec(tap, song: song.id)), "a tap is done on the tap screen")
    }

    /// The owner's "full speed, with an option to go slower": a pass slower than the step asks still ticks it, said
    /// as "done at 80%", down to `slowestTick`; below that it is practice only. Wait for me has no speed to go below.
    func testASlowerPassTicksTheStepAtItsSpeed() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "the-entertainer" })
        let passage = try XCTUnwrap(Self.plans[song.id]!.parts.first { $0.kind == .passage })
        let fast = try XCTUnwrap(passage.stages.last)
        XCTAssertEqual(fast.tempoPercent, 100)
        func at(_ tempo: Int) -> HardPartCredit? {
            HardParts.credit(fast, part: passage, song: song, report: report(.pass, mode: .rhythm),
                             spec: AttemptSpec(songId: song.id, firstMeasure: fast.first, lastMeasure: fast.last, hand: fast.hand,
                                               mode: .rhythm, tempoPercent: tempo, helpLevel: "some"))
        }
        XCTAssertEqual(at(100), .full)
        XCTAssertEqual(at(80), .slower(percent: 80))
        XCTAssertEqual(at(HardParts.slowestTick), .slower(percent: HardParts.slowestTick))
        XCTAssertNil(at(HardParts.slowestTick - 5))
        let tap = try XCTUnwrap(Self.plans[song.id]!.parts.first { $0.kind == .rhythm }?.stages.first)
        XCTAssertEqual(HardParts.creditTap(tap, report: report(.pass, mode: .rhythm), tempoPercent: 60), .slower(percent: 60))

        // Saved: the best so far is kept.
        var progress = AppProgress()
        XCTAssertTrue(progress.markHardPartStage(songId: song.id, stage: fast, credit: .slower(percent: 70)))
        XCTAssertTrue(progress.markHardPartStage(songId: song.id, stage: fast, credit: .slower(percent: 85)))
        XCTAssertFalse(progress.markHardPartStage(songId: song.id, stage: fast, credit: .slower(percent: 75)), "a slower one never replaces a faster")
        XCTAssertEqual(progress.hardPartsDone[song.id], ["\(fast.id)@85"])
        XCTAssertEqual(HardParts.stageCredit(fast, done: progress.hardPartsDone[song.id]!), .slower(percent: 85))
        XCTAssertTrue(progress.markHardPartStage(songId: song.id, stage: fast, credit: .full))
        XCTAssertEqual(progress.hardPartsDone[song.id], [fast.id], "full speed replaces the slower tick")
        XCTAssertFalse(progress.markHardPartStage(songId: song.id, stage: fast, credit: .slower(percent: 90)))

        // A part done with one step slower is ticked, "done at" the slowest of them.
        var done = Set(passage.stages.map(\.id))
        XCTAssertEqual(HardParts.partCredit(passage, done: done), .full)
        done.remove(fast.id); done.insert(HardParts.savedId(fast, .slower(percent: 80)))
        XCTAssertEqual(HardParts.partCredit(passage, done: done), .slower(percent: 80))
        XCTAssertTrue(HardParts.isDone(passage, done: done))
        XCTAssertNil(HardParts.nextStage(passage, done: done))
    }

    func testEveryPartEndsAtFullSpeed() {
        for song in pack.songs {
            for part in Self.plans[song.id]!.parts {
                guard let last = part.stages.last else { continue }
                XCTAssertEqual(last.mode, .rhythm, "\(song.id) \(part.id)")
                XCTAssertEqual(last.tempoPercent, 100, "\(song.id) \(part.id)")
            }
        }
    }

    func testAPartIsTickedWhenEveryStageIsDone() throws {
        let part = try XCTUnwrap(Self.plans["the-entertainer"]?.parts.first)
        var done: Set<String> = []
        for stage in part.stages {
            XCTAssertFalse(HardParts.isDone(part, done: done))
            XCTAssertEqual(HardParts.nextStage(part, done: done), stage)
            done.insert(HardParts.savedId(stage, .full))
        }
        XCTAssertTrue(HardParts.isDone(part, done: done))
        XCTAssertEqual(HardParts.partCredit(part, done: done), .full)
        XCTAssertNil(HardParts.nextStage(part, done: done))
    }

    // MARK: Progress and offering

    func testTicksAreSavedApartFromTheSongAndOldFilesStillLoad() throws {
        var progress = AppProgress()
        let stage = try XCTUnwrap(Self.plans["the-entertainer"]?.parts.first?.stages.first)
        progress.markHardPartStage(songId: "the-entertainer", stage: stage, credit: .full)
        progress.markHardPartsOffered(songId: "the-entertainer")
        let data = try JSONEncoder().encode(progress)
        let back = try JSONDecoder().decode(AppProgress.self, from: data)
        XCTAssertEqual(back.hardPartsDone["the-entertainer"], [stage.id])
        XCTAssertEqual(back.hardPartsOffered, ["the-entertainer"])
        XCTAssertTrue(back.songs.isEmpty, "no song progress is made")
        let old = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1,"songs":{}}"#.utf8))
        XCTAssertTrue(old.hardPartsDone.isEmpty)
        XCTAssertTrue(old.hardPartsOffered.isEmpty)
    }

    func testOfferedBeforeASongAboveThePlayersLevelUntilItsStepsStart() throws {
        let hard = try XCTUnwrap(pack.songs.first { $0.id == "the-entertainer" })
        let easy = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let plan = try XCTUnwrap(Self.plans[hard.id])
        var progress = AppProgress()
        var odeProgress = SongProgress(songId: easy.id)
        odeProgress.completedSteps = ["listen"]
        progress.songs[easy.id] = odeProgress
        XCTAssertEqual(HardParts.playerLevel(progress: progress, songs: pack.songs), easy.level)
        XCTAssertTrue(HardParts.offerBeforeStarting(hard, plan: plan, progress: progress, songs: pack.songs))
        // Not for a song at or below the player's level.
        XCTAssertFalse(HardParts.offerBeforeStarting(easy, plan: Self.plans[easy.id]!, progress: AppProgress(), songs: pack.songs))
        // Not once the song's own steps have started.
        var started = progress
        var hp = SongProgress(songId: hard.id); hp.completedSteps = ["listen"]
        started.songs[hard.id] = hp
        XCTAssertFalse(HardParts.offerBeforeStarting(hard, plan: plan, progress: started, songs: pack.songs))
        // Once only: after it was offered (taken or skipped), not again for that song.
        var offered = progress
        offered.markHardPartsOffered(songId: hard.id)
        XCTAssertFalse(HardParts.offerBeforeStarting(hard, plan: plan, progress: offered, songs: pack.songs))
        // Not once every part is done.
        var finished = progress
        finished.hardPartsDone[hard.id] = Set(plan.stages.map(\.id))
        XCTAssertFalse(HardParts.offerBeforeStarting(hard, plan: plan, progress: finished, songs: pack.songs))
    }

    func testAChordLearnedInAnotherSongIsFamiliar() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "october-steps" })
        let chord = try XCTUnwrap(Self.plans[song.id]!.parts.first { $0.kind == .chord })
        var progress = AppProgress()
        progress.hardPartsDone[song.id] = Set(chord.stages.map(\.id))
        let familiar = HardParts.familiarChords(progress: progress, except: "another-song")
        XCTAssertEqual(familiar, ["D7"])
        XCTAssertTrue(HardParts.familiarChords(progress: progress, except: song.id).isEmpty, "its own song does not count")
        // Done slower counts too: the chord is learned.
        progress.hardPartsDone[song.id] = Set(chord.stages.map { HardParts.savedId($0, $0.mode == .rhythm ? .slower(percent: 70) : .full) })
        XCTAssertEqual(HardParts.familiarChords(progress: progress, except: "another-song"), ["D7"])
        // A chord only partly practised is not familiar yet.
        progress.hardPartsDone[song.id] = [chord.stages[0].id]
        XCTAssertTrue(HardParts.familiarChords(progress: progress, except: "another-song").isEmpty)
        // Familiar chords weigh less: the plan for the same song no longer has to start with D7.
        let again = HardParts.plan(for: song, familiarChords: ["D7"])
        XCTAssertNotEqual(again.parts.first { $0.kind == .chord }?.keys.first, chord.keys.first)
    }
}
