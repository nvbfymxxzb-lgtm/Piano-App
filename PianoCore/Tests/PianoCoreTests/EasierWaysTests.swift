import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Difficulty
@testable import Curriculum

/// Easier ways in (UX plan Phase 4): melody only, melody and bass, taken from the song's own notes.
final class EasierWaysTests: XCTestCase {
    static var pack: ContentPack { ContentTests.pack }
    static func song(_ id: String) -> SongEntry { pack.songs.first { $0.id == id }! }

    // MARK: Simplifier on small scores

    func testMelodyIsTheTopNoteAtEachOnset() throws {
        let score = try tiny("[C4 E4 G4]:q/1 D4/2 [E4 C5]:h", "C3:h G2")
        let line = Simplifier.melodyLine(score, hand: .right)
        XCTAssertEqual(line.map(\.midi), [67, 62, 72])
        let part = Simplifier.melodyOnly(score, melodyHand: .right)
        XCTAssertEqual(part.keptAttackCount, 3)
        XCTAssertEqual(part.droppedSameHand, 3, "C4 and E4 of the first chord, E4 of the last")
        XCTAssertEqual(part.droppedOtherHand, 2)
        XCTAssertEqual(part.droppedCount, 5)
        XCTAssertEqual(part.droppedDescription(melodyHand: .right, bassKept: false), "left hand and inner chord notes")
    }

    func testKeptNotesAreTheOriginalNotesUnchanged() throws {
        let score = try tiny("[C4 E4 G4]:q/1 D4/2 [E4 C5]:h/5 | G4:w~ | G4:h E4:q/3 C4", "C3:h G2 | C3:w | C3:q E3 G3 C3")
        for part in [Simplifier.melodyOnly(score, melodyHand: .right), Simplifier.melodyAndBass(score, melodyHand: .right)] {
            // Every kept id is a note of the score, and the score itself is untouched (nothing invented, moved or re-fingered).
            let byId = Dictionary(uniqueKeysWithValues: score.notes.map { ($0.id, $0) })
            XCTAssertTrue(part.keptNoteIds.allSatisfy { byId[$0] != nil })
            let timeline = score.timeline(passage: score.wholePassage).keeping(noteIds: part.keptNoteIds)
            let original = score.timeline(passage: score.wholePassage)
            for a in timeline.attacks {
                let o = original.attacks.first { $0.id == a.id }!
                XCTAssertEqual(a, o, "a kept note keeps its pitch, time, length and finger")
            }
            XCTAssertEqual(timeline.attacks.count + timeline.droppedAttacks.count, original.attacks.count)
            XCTAssertEqual(timeline.totalUs, original.totalUs)
            XCTAssertEqual(timeline.beatTimesUs, original.beatTimesUs)
        }
        // The tied G4 keeps its continuation, so it sounds its full written length.
        let melody = Simplifier.melodyOnly(score, melodyHand: .right)
        let tied = score.notes.filter { $0.midi == 67 && $0.hand == .right && $0.measureIndex >= 1 }
        XCTAssertFalse(tied.isEmpty)
        XCTAssertTrue(tied.allSatisfy { melody.keptNoteIds.contains($0.id) })
    }

    func testBassIsTheLowestNoteOnBeatOneOrElseTheEarliest() throws {
        // Measure 1: a chord on beat 1 (lowest wins). Measure 2: nothing on beat 1, the earliest notes start on beat 2.
        let score = try tiny("C5:w | C5:w | C5:w", "[C3 G3]:h E3 | r:q [D3 F2]:q A2:h | r:w")
        let bass = Simplifier.bassNotes(score, hand: .left)
        XCTAssertEqual(bass.map(\.midi), [48, 41])
        XCTAssertEqual(bass.map(\.measureIndex), [0, 1], "a measure where the hand rests gets no bass note")
        let part = Simplifier.melodyAndBass(score, melodyHand: .right)
        XCTAssertEqual(part.keptAttackCount, 5)
        XCTAssertEqual(part.droppedOtherHand, 4)
        XCTAssertEqual(part.droppedDescription(melodyHand: .right, bassKept: true), "the rest of the left hand")
    }

    func testDroppedKeysNeverIncludeAKeptKey() throws {
        let score = try tiny("[C4 E4 G4]:h G4", "C3:h G2")
        let part = Simplifier.melodyOnly(score, melodyHand: .right)
        let kept = Set(score.notes.filter { part.keptNoteIds.contains($0.id) }.map(\.matchKey))
        XCTAssertTrue(kept.isDisjoint(with: part.droppedMatchKeys))
        XCTAssertEqual(Set(part.droppedMatchKeys).count, part.droppedMatchKeys.count)
    }

    func testLeftOutNotesSharingAChordWithKeptNotesAreCounted() throws {
        // C4 and E4 sit in one chord shape with the kept G4; the left hand is a chord shape of its own.
        let score = try tiny("[C4 E4 G4]:h G4", "C3:h G2")
        let melody = Simplifier.melodyOnly(score, melodyHand: .right)
        XCTAssertEqual(melody.droppedSharingChord, 2)
        // With the bass kept, G2 (beat 3) is alone; C3 is kept. Still the two right-hand notes.
        XCTAssertEqual(Simplifier.melodyAndBass(score, melodyHand: .right).droppedSharingChord, 2)
        let lh = try tiny("C5:w", "[C3 G3]:w")
        XCTAssertEqual(Simplifier.melodyAndBass(lh, melodyHand: .right).droppedSharingChord, 1, "G3 drawn with the kept C3")
        XCTAssertEqual(Simplifier.melodyOnly(lh, melodyHand: .right).droppedSharingChord, 0)
    }

    func testRealSongsSayWhichLeftOutNotesMayStayBlack() {
        for id in EasierVersions.candidateIds {
            guard let v = EasierVersions.make(for: Self.song(id)) else { continue }
            for s in v.steps {
                XCTAssertLessThanOrEqual(s.part.droppedSharingChord, s.part.droppedCount, id)
                XCTAssertEqual(s.blackText == nil, s.part.droppedSharingChord == 0, id)
                print("EASY \(id) \(s.id): left out \(s.part.droppedCount), sharing a chord \(s.part.droppedSharingChord), level \(s.estimatedLevel)")
            }
        }
    }

    func testEasierVersionsAreQuickToWorkOut() {
        let songs = EasierVersions.candidateIds.map { Self.song($0) }
        let begin = Date()
        for song in songs { _ = EasierVersions.make(for: song) }
        let seconds = Date().timeIntervalSince(begin)
        print("EASY all seven candidates worked out in \(Int(seconds * 1000)) ms (debug build)")
        XCTAssertLessThan(seconds, 5, "a generous bound for a debug build on a shared machine")
    }

    // MARK: Grading: grey notes are neither mistakes nor credit

    func easyTimeline() throws -> (Score, PassageTimeline) {
        let score = try tiny("[C4 E4 G4]:q D4 E4 F4", "C3:h G2")
        let part = Simplifier.melodyOnly(score, melodyHand: .right)
        return (score, score.timeline(passage: score.wholePassage).keeping(noteIds: part.keptNoteIds))
    }

    func testWaitModeSetsAsideGreyNotes() throws {
        let (_, t) = try easyTimeline()
        var w = WaitModeSession(timeline: t, hand: .right)
        XCTAssertEqual(w.groups.count, 4)
        XCTAssertEqual(w.handle(.noteOn(60, at: 0, seq: 1)), .leftOut(midi: 60), "a grey chord note is set aside")
        XCTAssertEqual(w.handle(.noteOn(48, at: 1, seq: 2)), .leftOut(midi: 48), "a grey left-hand note is set aside")
        _ = w.handle(.noteOn(67, at: 2, seq: 3)); _ = w.handle(.noteOn(62, at: 3, seq: 4))
        _ = w.handle(.noteOn(64, at: 4, seq: 5)); _ = w.handle(.noteOn(65, at: 5, seq: 6))
        let r = w.report()
        XCTAssertEqual(r.result, .pass)
        XCTAssertTrue(r.isErrorFree, "playing grey notes is not a mistake")
        XCTAssertEqual(r.scoredCount, 4, "grey notes earn no credit")
        XCTAssertEqual(r.matchedCount, 4)
        XCTAssertEqual(r.excludedCount, 0)
        XCTAssertEqual(r.evaluations.filter { $0.excludedReason == .leftOut }.count, 2)
    }

    func testWaitModeGreyNotesAloneDoNotPass() throws {
        let (_, t) = try easyTimeline()
        var w = WaitModeSession(timeline: t, hand: .both)
        for (i, p) in [60, 64, 48].enumerated() { _ = w.handle(.noteOn(p, at: Int64(i), seq: Int64(i + 1))) }
        let r = w.report()
        XCTAssertEqual(r.result, .fail)
        XCTAssertEqual(r.matchedCount, 0)
        XCTAssertEqual(r.missedCount, 4)
        XCTAssertEqual(r.wrongCount, 0)
    }

    func testRhythmModeSetsAsideGreyNotes() throws {
        let (score, t) = try easyTimeline()
        let full = score.timeline(passage: score.wholePassage)
        // The whole written piece, every hand: the grey notes are set aside, the tune passes cleanly.
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(full, hand: .both))
        XCTAssertEqual(r.result, .pass)
        XCTAssertTrue(r.isErrorFree)
        XCTAssertEqual(r.extraCount, 0)
        XCTAssertEqual(r.wrongCount, 0)
        XCTAssertEqual(r.scoredCount, 4)
        XCTAssertEqual(r.evaluations.filter { $0.excludedReason == .leftOut }.count, full.attacks.count - 4)
        // Only the grey notes: every tune note is missed, none is "wrong", nothing extra.
        let greyOnly = renumber(full.attacks.filter { a in !t.attacks.contains { $0.id == a.id } }
            .map { PerformanceEvent.noteOn($0.midi, at: $0.timeUs) })
        let g = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: greyOnly)
        XCTAssertEqual(g.result, .fail)
        XCTAssertEqual(g.missedCount, 4)
        XCTAssertEqual(g.wrongCount, 0)
        XCTAssertEqual(g.extraCount, 0)
        XCTAssertEqual(g.matchedCount, 0)
    }

    func testAnEasierRunReplaysToTheSameGrade() throws {
        let (score, t) = try easyTimeline()
        let kept = Simplifier.melodyOnly(score, melodyHand: .right).keptNoteIds.sorted()
        let events = play(score.timeline(passage: score.wholePassage), hand: .both)
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: events)
        let header = TraceHeader(songId: "x", passage: score.wholePassage, hand: .right, mode: .rhythm, tempoPercent: 100,
                                 tolerances: Tolerances(), score: score, originalReport: report, keptNoteIds: kept)
        let trace = try PerformanceTrace(jsonLines: PerformanceTrace(header: header, events: events).jsonLines())
        XCTAssertEqual(trace.header.keptNoteIds, kept)
        XCTAssertEqual(Replay.run(trace, fallbackScore: nil)?.matchesOriginal, true)
    }

    // MARK: Ordinary steps are graded exactly as before

    func testOrdinaryPassagesHaveNoGreyNotes() throws {
        let score = Self.song("ode-to-joy").score
        let t = score.timeline(passage: score.wholePassage)
        XCTAssertTrue(t.droppedAttacks.isEmpty)
        XCTAssertTrue(t.collapsedToOnsets(hand: .right).droppedAttacks.isEmpty)
        // An ordinary recording header has no kept-notes field at all.
        let header = TraceHeader(songId: "ode-to-joy", passage: score.wholePassage, hand: .both, mode: .wait, tempoPercent: 100)
        let json = String(decoding: try JSONEncoder().encode(header), as: UTF8.self)
        XCTAssertFalse(json.contains("keptNoteIds"))
    }

    /// Reports of ordinary runs, pinned to the hashes the grader produced before easier versions existed (commit 6d3bd23).
    /// Graded with the eval-1 pass rule those hashes were made with (eval-2 changed only the pass rule, so a slip or two
    /// in In time now passes: `EvaluatorTests.SlipRuleTests`).
    func testOrdinaryReportsAreByteIdentical() throws {
        XCTAssertEqual(Self.ordinaryReportHashes(), Self.pinnedOrdinaryHashes)
    }

    static let pinnedOrdinaryHashes = [
        "e373b17383521b25", "4d238e4ecd89b055", "7c64d49b6b902ab0", "e77b6b3ca4031637", "5b0fc0def254ac6e", "9149629351c2d378",
        "4dde640929ea0dd4", "ae9dfc41967d2c13", "d7442c1c1b5859ad", "a1994f761fae49b4", "652bd0f0972d56e7", "b155d78019c316df",
        "91aee8a148d13913", "6ff5c56f4ca2a700", "7f633d3b4f35caee", "d04141dcd7ca296b", "3ed95927a529e143", "1d1a8188cd165575",
    ]

    /// A fixed set of ordinary performances with a wrong note, an extra note and other-hand notes, in both modes.
    static func ordinaryReportHashes() -> [String] {
        var out: [String] = []
        for id in ["ode-to-joy", "minuet-in-g-complete", "fur-elise"] {
            let score = song(id).score
            let t = score.timeline(passage: score.passage(measures: 0, 3), tempoPercent: 80)
            for hand in HandSelection.allCases {
                var events = play(t, hand: .both)
                if let i = events.firstIndex(where: { $0.type == .noteOn }) { events[i].pitch = 100 }
                events.append(.noteOn(30, at: t.totalUs / 2))
                events = renumber(events)
                out.append(Replay.hash(RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events, grader: "eval-1")))
                // Wait mode: only the practised hand, so no wrong note is equally far from two chord notes
                // (that tie is broken by Set order, which differs between runs, before and after this feature).
                var mine = play(t, hand: hand)
                mine.insert(.noteOn(100, at: 0), at: 0)
                mine.append(.noteOn(30, at: t.totalUs / 2))
                var w = WaitModeSession(timeline: t, hand: hand)
                for e in renumber(mine) { _ = w.handle(e) }
                out.append(Replay.hash(w.report(grader: "eval-1")))
            }
        }
        return out
    }

    // MARK: The melody check on the real songs

    /// Which of the seven candidates pass. A song that fails is left out of the feature; the limits are not loosened.
    func testMelodyCheckOnTheCandidates() {
        var passed: [String] = [], failed: [String: [String]] = [:]
        for id in EasierVersions.candidateIds {
            let song = Self.song(id)
            let problems = EasierVersions.problems(for: song)
            if problems.isEmpty { passed.append(id) } else { failed[id] = problems }
        }
        XCTAssertEqual(passed, ["fur-elise", "minuet-in-g-complete", "grieg-mountain-king", "greensleeves", "brahms-lullaby"])
        // The Entertainer: in the trio the right hand holds chords on top while an inner voice moves, so too much
        // of the top-note line is inner-voice notes.
        XCTAssertEqual(failed["the-entertainer"]?.first?.contains("inner-voice"), true)
        // Gymnopédie No. 1: the left hand plays alone in the opening measures, which the check reads as the tune
        // possibly being in the left hand there.
        XCTAssertEqual(failed["gymnopedie-1"]?.first?.contains("only the left hand plays"), true)
        XCTAssertEqual(failed.count, 2)
    }

    func testPassingSongsMeetEveryPartOfTheCheck() {
        for id in EasierVersions.candidateIds {
            let song = Self.song(id)
            guard let versions = EasierVersions.make(for: song) else { continue }
            let r = versions.melodyCheck
            // (a) The melody hand is marked, and it is the hand used.
            XCTAssertEqual(song.intent.melody, .right, id)
            XCTAssertEqual(versions.melodyHand, .right, id)
            XCTAssertEqual(versions.steps[0].learningStep.hand, .right, id)
            // (b) Every onset of the melody hand has a note in the line.
            XCTAssertEqual(r.uncoveredOnsets, 0, id)
            let onsets = Set(song.score.notes.filter { $0.hand == .right && $0.isAttack }.map { "\($0.measureIndex):\($0.onset)" })
            XCTAssertEqual(r.lineNotes, onsets.count, id)
            // (c) Not dominated by inner voices or wide leaps, and the melody hand never drops out for long.
            XCTAssertLessThanOrEqual(Double(r.innerVoiceNotes), MelodyCheck.innerVoiceLimit * Double(r.lineNotes), id)
            XCTAssertLessThanOrEqual(Double(r.leaps), MelodyCheck.leapLimit * Double(max(r.lineNotes - 1, 1)), id)
            XCTAssertLessThanOrEqual(Double(r.silentMeasures), MelodyCheck.silentMeasureLimit * Double(song.score.measures.count), id)
            // The melody step keeps exactly the line, the bass step adds one note per measure at most.
            XCTAssertEqual(versions.steps[0].part.keptAttackCount, r.lineNotes, id)
            XCTAssertLessThanOrEqual(versions.steps[1].part.keptAttackCount - r.lineNotes, song.score.measures.count, id)
        }
    }

    func testCheckRefusesSongsWithoutMelodyData() throws {
        let score = try tiny("C4:q D4 E4 F4", "C3:w")
        XCTAssertFalse(MelodyCheck.run(score, intent: .unknown).passed)
        XCTAssertFalse(MelodyCheck.run(score, intent: MusicalIntent(melody: MusicalIntent.Melody.none)).passed)
        XCTAssertFalse(MelodyCheck.run(score, intent: MusicalIntent(melody: .left)).passed)
        XCTAssertTrue(MelodyCheck.run(score, intent: MusicalIntent(melody: .right)).passed)
        // Only the seven chosen songs are considered.
        XCTAssertNil(EasierVersions.make(for: Self.song("ode-to-joy")))
    }

    func testCheckFlagsAnInnerVoiceLine() throws {
        // A held top note with a moving voice underneath: the top-note line is the inner voice.
        let score = try tiny("C5:w | C5:w", "C3:w | C3:w", rh2: "E4:q F4 G4 A4 | E4:q F4 G4 A4")
        let r = MelodyCheck.run(score, intent: MusicalIntent(melody: .right))
        XCTAssertGreaterThan(r.innerVoiceNotes, 0)
        XCTAssertFalse(r.passed)
    }

    func testCheckFlagsLeaps() throws {
        let score = try tiny("C4:q C6 C4 C6 | C4 C6 C4 C6", "C3:w | C3:w")
        let r = MelodyCheck.run(score, intent: MusicalIntent(melody: .right))
        XCTAssertEqual(r.leaps, 7)
        XCTAssertFalse(r.passed)
    }

    func testEligibleStepsDescribeThemselvesHonestly() {
        for id in EasierVersions.candidateIds {
            guard let v = EasierVersions.make(for: Self.song(id)) else { continue }
            XCTAssertEqual(v.steps.map(\.id), ["easy.melody", "easy.bass"])
            XCTAssertEqual(v.steps.map(\.number), [1, 2])
            XCTAssertTrue(v.steps[0].leftOutText.hasPrefix("Left out: \(v.steps[0].part.droppedCount) notes ("), id)
            XCTAssertTrue((1...6).contains(v.steps[0].estimatedLevel))
            XCTAssertTrue(v.steps[0].estimateText.hasSuffix("the app's estimate"))
            XCTAssertNil(v.steps[0].note)
            XCTAssertEqual(v.steps[1].note, "One bass note per bar; the real left hand moves more.")
            XCTAssertGreaterThan(v.steps[1].part.keptAttackCount, v.steps[0].part.keptAttackCount)
            for s in v.steps {
                XCTAssertEqual(s.learningStep.kind, .easier)
                XCTAssertEqual(s.learningStep.mode, .wait)
                XCTAssertEqual(s.learningStep.firstMeasure, 0)
                XCTAssertEqual(s.learningStep.lastMeasure, v.steps[0].learningStep.lastMeasure)
                XCTAssertEqual(s.keptNoteIds, s.part.keptNoteIds.sorted())
            }
        }
    }

    func testEasierVersionsDoNotChangeTheSong() {
        let fresh = ContentPack.loadBundled()
        for id in EasierVersions.candidateIds {
            let song = Self.song(id)
            _ = EasierVersions.make(for: song)
            let again = fresh.songs.first { $0.id == id }!
            XCTAssertEqual(song.level, again.level)
            XCTAssertEqual(song.steps, again.steps)
            XCTAssertEqual(song.score, again.score)
            XCTAssertFalse(song.steps.contains { $0.kind == .easier })
        }
    }

    // MARK: Progress and setting

    func testEasierProgressIsSeparateAndOlderFilesLoad() throws {
        var p = AppProgress()
        p.markEasierStepDone(songId: "fur-elise", stepId: "easy.melody")
        XCTAssertEqual(p.easierStepsDone["fur-elise"], ["easy.melody"])
        XCTAssertNil(p.songs["fur-elise"], "an easier step does not start the song's own progress")
        XCTAssertTrue(p.sessions.isEmpty)
        XCTAssertEqual(p.practiceLog, PracticeLog())
        let data = try ProgressStore.encodeBackup(p)
        XCTAssertEqual(try ProgressStore.decodeBackup(data).easierStepsDone, p.easierStepsDone)

        // A file from before this existed: no easierStepsDone and no easierWaysIn.
        let old = #"{"schemaVersion": 1, "songs": {}, "settings": {"strictChords": true, "musicSize": "stand"}}"#
        let loaded = try ProgressStore.decodeBackup(Data(old.utf8))
        XCTAssertEqual(loaded.easierStepsDone, [:])
        XCTAssertTrue(loaded.settings.easierWaysIn, "on by default")
        // A damaged entry is dropped, not the whole file.
        let damaged = #"{"schemaVersion": 1, "songs": {}, "easierStepsDone": 7}"#
        XCTAssertEqual(try ProgressStore.decodeBackup(Data(damaged.utf8)).easierStepsDone, [:])
    }

    func testSettingIsSavedAndDefaultsOn() throws {
        XCTAssertTrue(AppSettings().easierWaysIn)
        var s = AppSettings()
        s.easierWaysIn = false
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        XCTAssertFalse(back.easierWaysIn)
        let older = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"metronomeOn": false}"#.utf8))
        XCTAssertTrue(older.easierWaysIn)
    }
}
