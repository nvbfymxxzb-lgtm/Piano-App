import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Audit finding 11: a recording names its song's notes by hash, kept once per song version beside the recordings,
/// instead of carrying a full copy. Old recordings, with the notes inside, still load and replay exactly.
final class RecordingSizeTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    static func song(_ id: String) -> SongEntry { pack.songs.first { $0.id == id }! }

    private func tempStore() -> TraceStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rec11-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return TraceStore(folder: folder)
    }

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    /// A graded run of the whole song (both hands, a wrong key and a late note), as the app records it.
    private func run(_ id: String, mode: PracticeMode = .rhythm, tempo: Int = 100, slip: Int = 0) -> TraceDraft {
        let song = Self.song(id)
        let t = song.score.timeline(passage: song.score.wholePassage, tempoPercent: tempo)
        var events = play(t)
        // A wrong key above every note of the song (so its nearest note is never a tie: see Evaluator's `nearest`), then
        // the right keys; and one late note.
        let ons = events.indices.filter { events[$0].type == .noteOn }
        let at = events[ons[3 + slip]].timeUs
        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 108, velocity: 70, timeUs: at - 30_000))
        events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: 108, velocity: 0, timeUs: at - 10_000))
        events[ons[9 + slip]].timeUs += 90_000
        events = renumber(events)
        var tol = Tolerances(); tol.calibrationOffsetUs = 8_000
        let report: AttemptReport
        if mode == .wait {
            var s = WaitModeSession(timeline: t, hand: .both, tolerances: tol)
            for e in events { _ = s.handle(e) }
            report = s.report()
        } else {
            report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, tolerances: tol)
        }
        return TraceDraft(songId: id, passage: t.passage, hand: .both, mode: mode, tempoPercent: tempo, inputName: "FP-30X",
                          tolerances: tol, helpLevel: "full", score: song.score, originalReport: report, source: .bleMidi,
                          intent: song.intent, events: events)
    }

    private func size(_ url: URL) throws -> Int { try FileManager.default.attributesOfItem(atPath: url.path)[.size] as! Int }

    // MARK: Old recordings

    /// Two recordings saved by the app's code before this change (commit 963c03f, version 2, the notes inside), of
    /// simulated runs of Ode to Joy: they must load and grade again exactly as they were graded.
    func testOldFormatFixturesReplayExactly() throws {
        for name in ["old-recording-ode-to-joy-rhythm.jsonl", "old-recording-ode-to-joy-wait.jsonl"] {
            let text = String(decoding: try fixture(name), as: UTF8.self)
            let trace = try PerformanceTrace(jsonLines: text)
            XCTAssertEqual(trace.header.traceVersion, 2, name)
            XCTAssertNotNil(trace.header.scoreSnapshot, "\(name) carries its own notes")
            let outcome = try XCTUnwrap(Replay.run(trace, fallbackScore: nil), name)
            XCTAssertEqual(outcome.matchesOriginal, true, "\(name) grades again exactly as it was graded")
            XCTAssertTrue(outcome.usedRecordedScore)
            XCTAssertTrue(outcome.limitations.isEmpty, "\(outcome.limitations)")
            XCTAssertEqual(outcome.report.result, trace.header.originalResult)

            // The same file in a store, beside new recordings of the same song, still loads with its own notes.
            let store = tempStore()
            try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
            let old = store.folder.appendingPathComponent("ode-to-joy__20261201-100000-000.jsonl")
            try Data(text.utf8).write(to: old)
            for i in 0..<3 { try store.save(run("ode-to-joy", slip: i).make(), songId: "ode-to-joy", at: base.addingTimeInterval(Double(i))) }
            let loaded = try store.load(old)
            XCTAssertEqual(loaded, trace, "an old recording is read exactly as written")
            XCTAssertEqual(Replay.run(loaded, fallbackScore: nil)?.matchesOriginal, true)
        }
    }

    // MARK: New recordings

    func testNewRecordingsPointToOneSharedCopyAndReplayExactly() throws {
        for (id, mode) in [("ode-to-joy", PracticeMode.rhythm), ("ode-to-joy", .wait), ("the-entertainer", .rhythm), ("the-entertainer", .wait)] {
            let store = tempStore()
            let draft = run(id, mode: mode, tempo: mode == .wait ? 100 : 80)
            let made = draft.make()
            let url = try store.save(made, songId: id, at: base)
            let text = try String(contentsOf: url, encoding: .utf8)
            let raw = try PerformanceTrace(jsonLines: text)
            XCTAssertNil(raw.header.scoreSnapshot, "the file does not carry the notes")
            XCTAssertEqual(raw.header.scoreHash, Replay.hash(Self.song(id).score))
            XCTAssertEqual(raw.header.traceVersion, 3)
            XCTAssertEqual(store.scoreFiles(songId: id).count, 1)

            let loaded = try store.load(url)
            XCTAssertEqual(loaded, made, "loading puts the very same notes back")
            let outcome = try XCTUnwrap(Replay.run(loaded, fallbackScore: nil))
            XCTAssertEqual(outcome.matchesOriginal, true, "\(id) \(mode)")
            XCTAssertTrue(outcome.usedRecordedScore)
            XCTAssertTrue(outcome.limitations.isEmpty)
            XCTAssertEqual(outcome.report, Replay.run(made, fallbackScore: nil)?.report)
        }
    }

    /// Sizes before and after, for the record (printed in the test log). Before: the file as the old code wrote it.
    func testRecordingsAreSmall() throws {
        for id in ["the-entertainer", "ode-to-joy"] {
            let store = tempStore()
            let made = run(id).make()
            let before = try made.jsonLines().utf8.count
            let url = try store.save(made, songId: id, at: base)
            let after = try size(url)
            let shared = try size(store.scoreFiles(songId: id)[0])
            print("RECORDING-SIZE \(id): before \(before) bytes; after \(after) bytes per recording, plus \(shared) bytes once per song version")
            XCTAssertLessThan(after, before - shared + 2_000, "the notes are no longer in the recording")
            // Ten recordings of one song version: one shared copy.
            for i in 1..<TraceStore.keepPerSong { try store.save(run(id, slip: i).make(), songId: id, at: base.addingTimeInterval(Double(i))) }
            XCTAssertEqual(store.files(songId: id).count, TraceStore.keepPerSong)
            XCTAssertEqual(store.scoreFiles(songId: id).count, 1)
        }
    }

    func testDraftMakesTheSameRecordingAsBuildingItDirectly() throws {
        let draft = run("ode-to-joy")
        let direct = PerformanceTrace(header: TraceHeader(songId: draft.songId, passage: draft.passage, hand: draft.hand, mode: draft.mode,
                                                          tempoPercent: draft.tempoPercent, inputName: draft.inputName, tolerances: draft.tolerances,
                                                          helpLevel: draft.helpLevel, score: draft.score, originalReport: draft.report,
                                                          source: draft.source, intent: draft.intent, keptNoteIds: draft.keptNoteIds),
                                      events: draft.events)
        XCTAssertEqual(draft.make(), direct)
        XCTAssertEqual(try draft.make().jsonLines(), try direct.jsonLines())
    }

    // MARK: Clean-up

    func testACopyNoRecordingUsesIsRemoved() throws {
        let store = tempStore()
        let a = try tiny("C4:q D4 E4 F4"), b = try tiny("C4:q D4 E4 G4")
        func save(_ s: Score, _ i: Int, protecting: Set<String> = []) throws -> URL {
            let t = s.timeline(passage: s.wholePassage)
            let report = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(t))
            return try store.save(TraceDraft(songId: "x", passage: t.passage, hand: .right, mode: .rhythm, tempoPercent: 100, score: s,
                                             originalReport: report, events: play(t)).make(),
                                  songId: "x", at: base.addingTimeInterval(Double(i)), protecting: protecting)
        }
        _ = try save(a, 0)
        _ = try save(a, 1)
        XCTAssertEqual(store.scoreFiles(songId: "x").count, 1)
        _ = try save(b, 2)
        XCTAssertEqual(store.scoreFiles(songId: "x").count, 2, "both versions are still used")
        for i in 3..<(3 + TraceStore.keepPerSong) { _ = try save(b, i) }
        XCTAssertEqual(store.scoreFiles(songId: "x").map { $0.lastPathComponent }, ["x__\(Replay.hash(b)).json"],
                       "once the last recording of the old version is gone, so is its copy of the notes")

        // A recording flagged as graded wrongly is never pruned, and keeps its notes.
        let flagged = try save(a, 100)
        for i in 101..<(101 + TraceStore.keepPerSong + 2) { _ = try save(b, i, protecting: [flagged.lastPathComponent]) }
        XCTAssertEqual(store.scoreFiles(songId: "x").count, 2)
        XCTAssertEqual(Replay.run(try store.load(flagged), fallbackScore: nil)?.matchesOriginal, true)

        // A copy left behind by a save cut short (the notes written, the recording not) goes at the next save.
        let stray = store.scoresFolder.appendingPathComponent("x__0123456789abcdef.json")
        try Data(try Replay.canonical(a)).write(to: stray)
        _ = try save(b, 200, protecting: [flagged.lastPathComponent])
        XCTAssertFalse(FileManager.default.fileExists(atPath: stray.path))
        XCTAssertEqual(store.scoreFiles(songId: "x").count, 2)
    }

    func testCopiesBelongToTheNameTheyWereSavedUnder() throws {
        // An easier version's recordings are saved under their own name and keep their own copy.
        let store = tempStore()
        let draft = run("ode-to-joy")
        _ = try store.save(draft.make(), songId: "ode-to-joy", at: base)
        let easier = try store.save(draft.make(), songId: "ode-to-joy.easier", at: base)
        XCTAssertEqual(store.scoreFiles(songId: "ode-to-joy").count, 1)
        XCTAssertEqual(store.scoreFiles(songId: "ode-to-joy.easier").count, 1)
        XCTAssertEqual(Replay.run(try store.load(easier), fallbackScore: nil)?.matchesOriginal, true)
        // Pruning one name's recordings never touches the other's notes.
        for i in 1...(TraceStore.keepPerSong + 1) {
            _ = try store.save(run("the-entertainer").make(), songId: "ode-to-joy", at: base.addingTimeInterval(Double(i)))
        }
        XCTAssertEqual(store.scoreFiles(songId: "ode-to-joy.easier").count, 1)
        XCTAssertEqual(store.scoreFiles(songId: "ode-to-joy").count, 1)
    }

    func testAMissingOrAlteredCopyIsSaidAndTheMatchingSongStillReplaysExactly() throws {
        let store = tempStore()
        let made = run("ode-to-joy").make()
        let url = try store.save(made, songId: "ode-to-joy", at: base)
        let copy = store.scoreFiles(songId: "ode-to-joy")[0]

        // Altered: the hash no longer matches, so the copy is not used.
        try Data(try Replay.canonical(try tiny("C4:w"))).write(to: copy)
        XCTAssertNil(try store.load(url).header.scoreSnapshot)
        try FileManager.default.removeItem(at: copy)
        let loaded = try store.load(url)
        XCTAssertNil(loaded.header.scoreSnapshot)
        XCTAssertNil(Replay.run(loaded, fallbackScore: nil), "nothing to grade against")

        // The song as it is today, when its hash is the recorded one, is the recorded song.
        let same = try XCTUnwrap(Replay.run(loaded, fallbackScore: Self.song("ode-to-joy").score))
        XCTAssertTrue(same.usedRecordedScore)
        XCTAssertEqual(same.matchesOriginal, true)
        XCTAssertTrue(same.limitations.isEmpty)

        // Another version of the song: graded, and labelled.
        let other = try XCTUnwrap(Replay.run(loaded, fallbackScore: try tiny("E4:q E4 F4 G4 | G4 F4 E4 D4")))
        XCTAssertFalse(other.usedRecordedScore)
        XCTAssertTrue(other.limitations.contains { $0.contains("could not be found") }, "\(other.limitations)")
    }

    // MARK: Diagnostics

    func testDiagnosticsCarryEachCopyOnceAndReplayBothFormats() throws {
        let store = tempStore()
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try fixture("old-recording-ode-to-joy-wait.jsonl").write(to: store.folder.appendingPathComponent("ode-to-joy__20261201-100000-000.jsonl"))
        for i in 0..<3 { try store.save(run("ode-to-joy", slip: i).make(), songId: "ode-to-joy", at: base.addingTimeInterval(Double(i))) }
        try store.save(run("the-entertainer", mode: .wait).make(), songId: "the-entertainer", at: base)

        let bundle = DiagnosticsBundle.collect(from: store, createdAt: base, appVersion: "t", device: "d", system: "s",
                                               midiInputs: [], midiOutputs: [], settings: AppSettings())
        XCTAssertEqual(bundle.format, 2)
        XCTAssertEqual(bundle.recordings.count, 5)
        XCTAssertEqual(bundle.scores?.count, 2, "one copy per song version, not one per recording")
        let back = try DiagnosticsBundle.decode(try bundle.encoded())
        XCTAssertEqual(back, bundle)
        for recording in back.recordings {
            let trace = try back.trace(recording)
            XCTAssertNotNil(trace.header.scoreSnapshot, recording.fileName)
            XCTAssertEqual(Replay.run(trace, fallbackScore: nil)?.matchesOriginal, true, recording.fileName)
        }

        // A format-1 file (before this change: no "scores", the notes inside each recording) still reads and replays.
        let oldText = String(decoding: try fixture("old-recording-ode-to-joy-rhythm.jsonl"), as: UTF8.self)
        var old = DiagnosticsBundle(createdAt: base, appVersion: "t", device: "d", system: "s", midiInputs: [], midiOutputs: [],
                                    settings: AppSettings(), recordings: [.init(fileName: "ode-to-joy__20261201-100000-000.jsonl", jsonLines: oldText)])
        old.format = 1
        var json = try JSONSerialization.jsonObject(with: try old.encoded()) as! [String: Any]
        XCTAssertNil(json["scores"])
        json["format"] = 1
        let decoded = try DiagnosticsBundle.decode(try JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(Replay.run(try decoded.trace(decoded.recordings[0]), fallbackScore: nil)?.matchesOriginal, true)
    }
}
