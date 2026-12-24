import XCTest
@testable import MusicModel
import ScoreImport
@testable import PracticeEngine
@testable import Curriculum
@testable import TheoryKit

/// Every place that shows a finger number says the same one (docs/FINGERING.md, "One finger number everywhere"): the
/// music (read back from the page's own file), the key and the drawn hand on it, the hand-position hints and the hint
/// strip, for every note, each hand size, both hands and each hand alone (`FingerNumbersCheck`). December 2026: 75
/// notes had one number on the music and another on the key, and 82 had none.
///
/// A failure here is a new disagreement: fix the rule it comes from (`FingeringRules`, `ChordFingers`, `HandGuide`,
/// tools/draft_fingerings.py), not the note.
final class FingerNumbersAgreeTests: XCTestCase {
    /// The notes with no finger number anywhere, by name (bar as printed, then note start in the bar), and why. Each is a question for a teacher
    /// (docs/TEACHER-AUDIT.md). The learner sees the key's letter alone.
    static let gaps: [String: String] = [
        "traumerei 6.4 right A4": "G4 A4 A5: wider than the hand with a finger on each key; the thumb on G and A together, or G for the left hand",
        "traumerei 22.3 right G4": "F4 G4 D5 A5, a tenth with two keys inside, rolled: the left hand may take the F and G",
        "traumerei 22.3 right D5": "the same chord",
        "clair-de-lune 17.1 left D♯2": "E♭1 E♭2 B♭2, an octave and a fifth: the hand jumps up from the low E♭, or the pedal holds it",
    ]

    static let pack = ContentPack.loadBundled()
    static let hands = [HandSelection.both, .right, .left]

    private static func name(_ piece: SongEntry, _ row: FingerNumbersCheck.Row) -> String {
        "\(piece.id) \(row.bar).\(row.group) \(row.attack.hand.rawValue) \(MIDINote.name(row.attack.midi))"
    }

    private static func text(_ row: FingerNumbersCheck.Row) -> String {
        func n(_ f: Int?) -> String { f.map(String.init) ?? "none" }
        return "music \(n(row.music)), key \(n(row.keyboard)), hint \(n(row.hint)), strip \(n(row.strip))"
    }

    /// Runs `body` for each index, several at a time, and gives the results in order.
    private static func inParallel<T: Sendable>(_ count: Int, _ body: @Sendable (Int) -> T) -> [T] {
        let lock = NSLock()
        nonisolated(unsafe) var out: [Int: T] = [:]
        DispatchQueue.concurrentPerform(iterations: count) { i in
            let value = body(i)
            lock.withLock { out[i] = value }
        }
        return (0..<count).map { out[$0]! }
    }

    func testEveryPlaceShowsTheSameNumberInEverySongAndWarmUp() {
        let pieces = Self.pack.songs.flatMap { [$0, WarmUp.entry(for: $0)] }
        let jobs = pieces.flatMap { p in HandSize.allCases.map { (p, $0) } }
        let found = Self.inParallel(jobs.count) { i -> (notes: Int, differ: [String], gaps: Set<String>) in
            let (piece, size) = jobs[i]
            let check = FingerNumbersCheck(piece: piece, size: size)
            var notes = 0, differ: [String] = [], gaps: Set<String> = [], gapIds: Set<String> = []
            for selection in Self.hands {
                for row in check.rows(selection: selection) {
                    notes += 1
                    if row.differs { differ.append("\(Self.name(piece, row)) (\(size), \(selection)): \(Self.text(row))") }
                    guard row.isGap else { continue }
                    // Named by its place among both hands' notes; one hand alone counts fewer.
                    if selection == .both { gaps.insert(Self.name(piece, row)); gapIds.insert(row.attack.id) }
                    else if !gapIds.contains(row.attack.id) { differ.append("\(Self.name(piece, row)) (\(size), \(selection)): a number only with both hands") }
                }
            }
            return (notes, differ, gaps)
        }
        let differ = found.flatMap(\.differ)
        XCTAssertGreaterThan(found.reduce(0) { $0 + $1.notes }, 100_000)
        XCTAssertEqual(differ.count, 0, "places that disagree: \(differ.prefix(10).joined(separator: "\n"))")
        for size in HandSize.allCases {
            let mine = zip(jobs, found).filter { $0.0.1 == size }.reduce(into: Set<String>()) { $0.formUnion($1.1.gaps) }
            XCTAssertEqual(mine.subtracting(Self.gaps.keys).sorted(), [], "\(size): notes that lost their number")
            XCTAssertEqual(Set(Self.gaps.keys).subtracting(mine).sorted(), [], "\(size): these have a number now; take them off the list")
        }
    }

    /// Passages, as the app starts them: every step of every song, in the hand it is practised with. A note has the
    /// number it has in the whole piece, wherever the passage starts. The list may grow by no gap.
    func testAPassageShowsTheWholePiecesNumbers() {
        let songs = Self.pack.songs
        let jobs = songs.flatMap { p in HandSize.allCases.map { (p, $0) } }
        let found = Self.inParallel(jobs.count) { i -> (passages: Int, wrong: [String]) in
            let (song, size) = jobs[i]
            let check = FingerNumbersCheck(piece: song, size: size)
            struct Place: Hashable { var from: Int; var to: Int; var hand: HandSelection }
            var places = Set(song.steps.map { Place(from: $0.firstMeasure, to: $0.lastMeasure, hand: $0.hand) })
            // And one bar by itself, here and there: nothing before it to steady the hand.
            for bar in stride(from: 1, to: song.score.measures.count, by: 7) { places.insert(Place(from: bar, to: bar, hand: .both)) }
            var wrong: [String] = []
            for place in places {
                for row in check.rows(selection: place.hand, measures: place.from...place.to) {
                    let gap = row.isGap && check.page[row.attack.noteId] == nil
                    if row.differs || row.music != check.page[row.attack.noteId] || (gap && !Self.isKnownGap(song.id, row)) {
                        wrong.append("\(Self.name(song, row)) (\(size), bars \(place.from + 1) to \(place.to + 1), \(place.hand)): \(Self.text(row))")
                    }
                }
            }
            return (places.count, wrong)
        }
        let wrong = found.flatMap(\.wrong)
        XCTAssertGreaterThan(found.reduce(0) { $0 + $1.passages }, 1000)
        XCTAssertEqual(wrong.count, 0, "\(wrong.prefix(10).joined(separator: "\n"))")
    }

    /// Whether a note is one of `gaps`, in a passage too, where it may be counted from another start.
    private static func isKnownGap(_ id: String, _ row: FingerNumbersCheck.Row) -> Bool {
        gaps.keys.contains { $0.hasPrefix("\(id) \(row.bar).") && $0.hasSuffix(" \(row.attack.hand.rawValue) \(MIDINote.name(row.attack.midi))") }
    }

    /// The few bars drawn outside the practice page (Today's lesson; a rhythm to tap and one hand change use the same
    /// `numberedScore`): every note has the number the page shows, and none where it shows none. December 2026: a chord
    /// there had no number, or one of its three.
    func testTheLessonsMusicShowsThePagesNumbers() {
        struct Place: Hashable { var bar: Int; var onset: Rational; var midi: Int }
        @Sendable func byPlace(_ notes: [ScoreNote], from bar: Int, _ finger: (ScoreNote) -> Int?) -> [Place: Set<Int?>] {
            notes.reduce(into: [:]) { $0[Place(bar: $1.measureIndex - bar, onset: $1.onset, midi: $1.midi), default: []].insert(finger($1)) }
        }
        let jobs = Self.pack.songs.flatMap { p in HandSize.allCases.map { (p, $0) } }
        let found = Self.inParallel(jobs.count) { i -> (panels: Int, wrong: [String]) in
            let (song, size) = jobs[i]
            let page = FingerNumbersCheck(piece: song, size: size).page
            let score = song.numberedScore(handSize: size)
            var wrong = score.notes.filter { $0.isAttack && $0.finger != page[$0.id] }.map { "\(song.id) \($0.id) (\(size))" }
            var seen: Set<String> = []
            for step in song.steps where step.kind != .listen && seen.insert("\(step.firstMeasure) \(step.lastMeasure) \(step.hand)").inserted {
                guard let music = PlanMusic(step, in: score, width: 730, height: 256, zooms: 0.9...1.6) else { wrong.append("\(song.id) \(step.id): no music"); continue }
                let bars = step.firstMeasure..<(step.firstMeasure + music.bars)
                let expected = song.score.notes.filter { n in
                    n.isAttack && bars.contains(n.measureIndex) && (step.hand == .both || n.hand == (step.hand == .right ? .right : .left))
                }
                if expected.isEmpty { continue }   // the hand rests in all of them (the Gymnopédie's opening)
                guard let read = try? ScoreImporter.importXML(Data(music.xml.utf8)).score else { wrong.append("\(song.id) \(step.id): not read back"); continue }
                let shown = byPlace(read.notes.filter(\.isAttack), from: 0) { $0.finger }
                if shown != byPlace(expected, from: step.firstMeasure, { page[$0.id] }) { wrong.append("\(song.id) \(step.id) (\(size))") }
            }
            return (seen.count, wrong)
        }
        let wrong = found.flatMap(\.wrong)
        XCTAssertGreaterThan(found.reduce(0) { $0 + $1.panels }, 1000)
        XCTAssertEqual(wrong.count, 0, "\(wrong.prefix(10).joined(separator: "\n"))")
    }

    /// The easier versions (the tune alone, the tune and a bass) leave notes out of what is due. The others keep their numbers.
    func testEasierVersionsKeepTheirNumbers() {
        var checked = 0
        for song in Self.pack.songs {
            guard let easier = EasierVersions.make(for: song) else { continue }
            for size in HandSize.allCases {
                let check = FingerNumbersCheck(piece: song, size: size)
                for step in easier.steps {
                    let rows = check.rows(selection: step.learningStep.hand, kept: Set(step.keptNoteIds))
                    XCTAssertFalse(rows.isEmpty)
                    checked += rows.count
                    let wrong = rows.filter { $0.differs || $0.isGap }.map { "\(Self.name(song, $0)) (\(step.id), \(size)): \(Self.text($0))" }
                    XCTAssertEqual(wrong.count, 0, "\(wrong.prefix(10))")
                }
            }
        }
        XCTAssertGreaterThan(checked, 1000)
    }

    /// The hard parts' drills: the drill page agrees with itself, and shows each chord with the fingers it has in the
    /// piece at this hand size.
    func testTheHardPartsDrillsUseThePiecesFingers() {
        var drills = 0
        for song in Self.pack.songs {
            for size in HandSize.allCases {
                let plan = HardParts.plan(for: song, handSize: size)
                guard plan.parts.contains(where: { !$0.drill.isEmpty }) else { continue }
                // What the piece's music shows for each strike of each hand, by bar.
                let page = FingerNumbersCheck(piece: song, size: size).page
                var strikes: [Hand: [(bar: Int, keys: [Int: Int?])]] = [:]
                for hand in [Hand.right, .left] {
                    let mine = Dictionary(grouping: song.score.notes.filter { $0.isAttack && $0.hand == hand }) {
                        ScorePosition(measureIndex: $0.measureIndex, onset: $0.onset)
                    }
                    strikes[hand] = mine.map { at, notes in
                        (at.measureIndex, Dictionary(notes.map { ($0.midi, page[$0.id]) }, uniquingKeysWith: { a, _ in a }))
                    }
                }
                for part in plan.parts {
                    guard let drill = HardParts.drillEntry(for: part, in: song) else { continue }
                    drills += 1
                    for row in FingerNumbersCheck(piece: drill, size: size).rows() where row.differs || row.isGap {
                        XCTFail("\(Self.name(drill, row)) (\(size)): \(Self.text(row))")
                    }
                    for keys in Set(part.drill) {
                        let shown = Dictionary(keys.map { ($0.pitch.midi, $0.finger) }, uniquingKeysWith: { a, _ in a })
                        let inPiece = strikes[part.hand == .left ? .left : .right]!.filter { (part.first...part.last).contains($0.bar) }
                        XCTAssertTrue(inPiece.contains { $0.keys == shown }, "\(song.id) \(part.id) (\(size)): \(shown) is not in bars \(part.first + 1) to \(part.last + 1)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(drills, 50)
    }

    /// The small pieces the app makes itself: the lessons' patterns, and sight reading (whose single notes have no
    /// numbers from level 4 up, on purpose: none on the music, so none on the key).
    func testThePiecesTheAppMakesAgree() {
        let patterns: [SongEntry] = Self.pack.lessons.flatMap(\.blocks).compactMap(\.inlineSong)
        XCTAssertGreaterThan(patterns.count, 3)
        var pieces = patterns
        for level in 1...6 {
            for day in 1...6 { if let p = SightReading.piece(day: "2026-12-0\(day)", level: level, variant: day % 3) { pieces.append(p.entry) } }
        }
        XCTAssertGreaterThan(pieces.count, 20)
        for piece in pieces {
            for size in HandSize.allCases {
                let check = FingerNumbersCheck(piece: piece, size: size)
                for selection in Self.hands {
                    let pattern = piece.id.hasPrefix("lesson-pattern-")
                    let wrong = check.rows(selection: selection).filter { $0.differs || (pattern && $0.isGap) }
                    XCTAssertEqual(wrong.count, 0, "\(wrong.prefix(4).map { "\(Self.name(piece, $0)) (\(size), \(selection)): \(Self.text($0))" })")
                }
            }
        }
    }
}
