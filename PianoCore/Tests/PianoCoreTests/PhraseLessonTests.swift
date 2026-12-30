import XCTest
import Foundation
@testable import Curriculum
import MusicModel
import PracticeEngine
import ScoreImport

/// The unit "Shaping a phrase" (P8). Its wording, with a source for each piece of advice: docs/technique/PHRASE-LESSONS.md.
final class PhraseLessonTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private let ids = ["p8.1", "p8.2", "p8.3"]

    private func exercises(_ id: String) throws -> [(block: LessonBlock, song: SongEntry)] {
        try XCTUnwrap(Self.pack.lesson(id)).blocks.filter { $0.type == .phrase }.map { b in
            (b, try XCTUnwrap(b.inlineSong ?? Self.pack.songs.first { $0.id == b.songId }))
        }
    }

    func testTheUnitComesAfterP7AndIsADraft() throws {
        let units = Self.pack.units(in: .pianoTechnique)
        let p7 = try XCTUnwrap(units.firstIndex { $0.id == "P7" })
        XCTAssertEqual(units[p7 + 1].id, "P8")
        XCTAssertEqual(units[p7 + 1].lessons.map(\.id), ids)
        for (l, minutes) in zip(units[p7 + 1].lessons, [8, 8, 9]) {
            XCTAssertEqual(l.minutes, minutes); XCTAssertEqual(l.reviewState, .draft)
            XCTAssertTrue(l.blocks.first?.text?.contains("not reviewed by a piano teacher") == true)
            XCTAssertEqual(LessonScoring.requiredTasks(l).count, l.id == "p8.1" ? 4 : 3)
            XCTAssertFalse(l.blocks.contains { $0.text?.lowercased().contains("measure") == true })
        }
    }

    func testTheNineExercises() throws {
        // The app says the hand after the name: "Play The same hill, left hand".
        for song in Self.pack.lessons.filter({ $0.id.hasPrefix("p8.") }).flatMap({ $0.blocks.compactMap(\.inlineSong) }) { XCTAssertFalse(song.title.contains(" hand"), song.title) }
        let tempos: [[Double]] = [[60, 63, 70], [60, 60, 72], [60, 63, 66]]
        let hands: [[HandSelection]] = [[.right, .right, .right], [.right, .left, .right], [.both, .both, .both]]
        for (i, id) in ids.enumerated() {
            let all = try exercises(id)
            XCTAssertEqual(all.count, 3)
            for (j, (b, song)) in all.enumerated() {
                let s = song.score, hand = try XCTUnwrap(b.hand), m = try XCTUnwrap(b.measures), percent = b.tempoPercent ?? 100
                XCTAssertEqual(hand, hands[i][j]); XCTAssertEqual(b.phraseMode, j == 0 ? .wait : .rhythm)
                XCTAssertEqual(Double(s.baseTempo) * Double(percent) / 100, tempos[i][j], accuracy: 0.01, song.title)
                let t = s.timeline(passage: s.passage(measures: m[0], m[1]), tempoPercent: percent)
                if b.songId == nil {
                    XCTAssertEqual(song.level, i == 2 ? 4 : 3)
                    XCTAssertEqual(song.intent, MusicalIntent(melody: i == 2 ? .right : nil, touch: .mixed, dynamics: .shaped))
                    XCTAssertTrue(s.warnings.isEmpty && s.unscoredMeasures.isEmpty, song.title)
                    XCTAssertEqual(t.attacks.count, t.attacks(for: hand).count)
                    for size in HandSize.allCases {
                        for row in FingerNumbersCheck(piece: song, size: size).rows(selection: hand) {
                            XCTAssertFalse(row.differs || row.isGap, song.title)
                            XCTAssertEqual(row.music, row.attack.finger, "\(song.title), bar \(row.bar)")
                        }
                    }
                }
                // Played with the shape Listen has, each curve joined and its last note let go early: a pass, and no advice against it.
                let loud = ListenLoudness.written(b.loudness, score: s, first: m[0], last: m[1]), struck = t.attacks(for: hand)
                var events: [PerformanceEvent] = []
                for a in struck {
                    var up = a.timeUs + Int64(Double(a.durationUs) * (a.slur == .end ? 0.7 : 1.02))
                    if let again = struck.first(where: { $0.midi == a.midi && $0.timeUs > a.timeUs }) { up = min(up, again.timeUs - 20_000) }
                    events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: ListenLoudness.velocity(a, written: loud), timeUs: a.timeUs))
                    events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, timeUs: up))
                }
                events.sort { $0.timeUs < $1.timeUs }
                for k in events.indices { events[k].seq = Int64(k) }
                var session = WaitModeSession(timeline: t, hand: hand)
                for e in events { _ = session.handle(e) }
                for report in [session.report(), RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)] {
                    XCTAssertEqual(report.result, .pass, "\(song.title), \(report.mode)")
                    let technique = TechniqueMetrics.measure(timeline: t, report: report, events: events, intent: song.intent)
                    XCTAssertNil(TechniqueMetrics.cue(for: technique, intent: song.intent, bothHands: hand == .both)?.message, "\(song.title), \(report.mode)")
                }
            }
        }
    }

    /// Listen plays what the words beside it say: the loudest note is the named peak, every last note is softer, and the left
    /// hand stays under the tune's softest note. A count that does not fit the notes gives no shape at all, and fails here.
    func testListenHasTheShapeTheWordsName() throws {
        // Each exercise's peak: the bar as printed, and the key.
        let peaks = [["2 G4", "1 G4", "2 G4"], ["2 G4", "2 G3", "3 D5"], ["1 G4", "3 G4", "4 D5"]]
        for (i, id) in ids.enumerated() {
            for (j, (b, song)) in try exercises(id).enumerated() {
                let m = try XCTUnwrap(b.measures)
                let loud = ListenLoudness.written(b.loudness, score: song.score, first: m[0], last: m[1])
                let t = song.score.timeline(passage: song.score.passage(measures: m[0], m[1]), tempoPercent: 100), attacks = t.attacks(for: try XCTUnwrap(b.hand))
                XCTAssertFalse(attacks.isEmpty)
                XCTAssertTrue(attacks.allSatisfy { loud[$0.noteId] != nil }, "\(song.title): a note without its loudness")
                XCTAssertTrue(loud.values.allSatisfy { (36...100).contains($0) }, song.title)
                let tune = attacks.filter { $0.hand == (j == 1 && i == 1 ? .left : .right) }
                let v = tune.map { ListenLoudness.velocity($0, written: loud) }
                let top = try XCTUnwrap(tune.max { loud[$0.noteId]! < loud[$1.noteId]! })
                XCTAssertEqual("\(song.score.measures[top.measureIndex].number) \(MIDINote.name(top.midi))", peaks[i][j], song.title)
                XCTAssertEqual(v.filter { $0 == v.max()! }.count, b.songId == "ode-to-joy" ? 2 : 1, song.title)
                XCTAssertLessThan(v.last!, v.first!+5, song.title); XCTAssertLessThan(v.last!, v.max()! - 25, song.title)
                if i == 2 {
                    let left = attacks.filter { $0.hand == .left }.map { ListenLoudness.velocity($0, written: loud) }
                    XCTAssertLessThan(left.max()!, v.min()!, song.title)
                }
                // One peak in lesson 2: it only grows, then only fades.
                if i == 1 {
                    let k = v.firstIndex(of: v.max()!)!
                    XCTAssertEqual(Array(v[...k]), v[...k].sorted()); XCTAssertEqual(Array(v[k...]), v[k...].sorted(by: >))
                }
            }
        }
        var broken = Self.pack
        let u = try XCTUnwrap(broken.units.firstIndex { $0.id == "P8" }), at = try XCTUnwrap(broken.units[u].lessons[1].blocks.firstIndex { $0.loudness != nil })
        XCTAssertFalse(broken.validate().contains { $0.message.contains("loudness") })
        broken.units[u].lessons[1].blocks[at].loudness!["right"]!.removeLast()
        XCTAssertTrue(broken.validate().contains { $0.message.contains("loudness") })
    }

    /// Each phrase has one curve, on the page as well.
    func testTheCurvesCoverThePhrases() throws {
        let wanted = [["C4 – C4"], ["E4 – D4", "D4 – C4"], ["C4 – C4"], ["C3 – C3"], ["G4 – G4"], ["E4 – D4", "D4 – C4"], ["E4 – C4", "C3 – C3"]]
        let songs = try ids.flatMap { try exercises($0) }.compactMap(\.block.inlineSong)
        XCTAssertEqual(songs.count, wanted.count)
        for (song, w) in zip(songs, wanted) {
            XCTAssertEqual(curves(song.score.notes), w, song.title)
            let xml = song.notation(chordNames: false, fingering: true, handSize: HandSize.allCases[0])
            XCTAssertEqual(curves(try ScoreImporter.importXML(Data(xml.utf8)).score.notes), w, song.title)
        }
    }

    private func curves(_ notes: [ScoreNote]) -> [String] {
        [Hand.right, .left].flatMap { hand -> [String] in
            var out: [String] = [], from: String?
            for n in notes.filter({ $0.hand == hand }).sorted(by: { ($0.measureIndex, $0.onset) < ($1.measureIndex, $1.onset) }) {
                if n.slur == .start { from = MIDINote.name(n.midi) }
                if n.slur == .end { out.append("\(from ?? "open") – \(MIDINote.name(n.midi))"); from = nil }
            }
            return out + (from == nil ? [] : ["open"])
        }
    }

    /// The owner reads the lessons in docs/technique/PHRASE-LESSONS.md, part 1: it must say what the app says, word for word.
    /// Every lesson named in the first line stands in quotation marks, and is there.
    func testTheFirstLineQuotesTheLessonsItNames() throws {
        let titles = Set(try Self.pack.lessons.map(\.title) + TouchPack.load().lessons.map(\.title))
        for id in ids {
            let line = try XCTUnwrap(Self.pack.lesson(id)?.blocks.first?.text)
            let quoted = line.components(separatedBy: "“").dropFirst().compactMap { $0.components(separatedBy: "”").first }
            XCTAssertFalse(quoted.isEmpty, line)
            for t in quoted { XCTAssertTrue(titles.contains(t), t) }
        }
    }

    func testThePageTheOwnerReadsIsExact() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../docs/technique/PHRASE-LESSONS.md").standardized
        let page = try String(contentsOf: file, encoding: .utf8)
        let part = try XCTUnwrap(page.components(separatedBy: "\n## 2. ").first?.components(separatedBy: "\n## 1. ").last)
        for (id, section) in zip(ids, part.components(separatedBy: "\n### S").dropFirst()) {
            let l = try XCTUnwrap(Self.pack.lesson(id))
            XCTAssertTrue(section.contains(l.title) && section.contains("*\(l.summary)*"), id)
            let quoted = section.components(separatedBy: "\n").filter { $0.hasPrefix("> ") }.map { $0.dropFirst(2).replacingOccurrences(of: "*", with: "") }
            var said = l.blocks.flatMap { b -> [String] in
                if let e = b.exercise { return ["Question. " + e.prompt, (e.options ?? []).joined(separator: " · "), "Answer: " + (e.explanation ?? "")] }
                return b.type == .text ? [b.text ?? ""] : []
            }
            said += ["Sources, as the lesson lists them:"] + (l.sources ?? []).map { "- " + $0 }
            XCTAssertEqual(quoted, said, id)
        }
    }
}
