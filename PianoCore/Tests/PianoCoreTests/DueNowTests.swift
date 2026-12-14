import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Every display on the practice screen names the notes due now, in both modes, at every step of real songs
/// (owner, 13 December: the hint sometimes showed the note already passed).
final class DueNowTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    let lead = Tolerances().acceptUs

    /// The four songs, plus Für Elise's warm-up ("Warm up in A minor": scale, then chords), which opens the same
    /// practice screen (owner, 13 December: in that warm-up the left hand was drawn away from the keys to play).
    lazy var songs: [String] = ["ode-to-joy", "minuet-in-g", "fur-elise", "the-entertainer", "warm-up:fur-elise"]

    private func timeline(_ id: String, tempo: Int = 100) throws -> PassageTimeline {
        let score: Score
        if id.hasPrefix("warm-up:") {
            let song = try XCTUnwrap(pack.songs.first { $0.id == id.dropFirst(8) }, id)
            score = WarmUp.entry(for: song).score
        } else {
            score = try XCTUnwrap(pack.songs.first { $0.id == id }, id).score
        }
        return score.timeline(passage: score.wholePassage, tempoPercent: tempo)
    }

    /// The checks every display must pass for one moment: all of them describe `due`, and nothing describes a note
    /// before it. `next` is the group after `due`, the only place a look-ahead cue may point.
    private func checkView(_ view: DueNow.View, due: [ExpectedAttack], next: [ExpectedAttack], guide: HandGuide.Prepared,
                           _ label: String) {
        XCTAssertEqual(Set(view.attacks.map(\.id)), Set(due.map(\.id)), "\(label): notes")
        XCTAssertEqual(view.pitches, Set(due.map(\.midi)), "\(label): keyboard dots")
        XCTAssertEqual(Set(view.matchKeys), Set(due.map(\.matchKey)), "\(label): cursor")
        XCTAssertEqual(view.measureIndex, due.first?.measureIndex, "\(label): bar hint")
        XCTAssertEqual(view.handsAtUs, due.map(\.timeUs).min(), "\(label): drawn hands' moment")
        if let move = view.move {
            if view.moveIsNext {
                XCTAssertTrue(next.contains { $0.id == move.id }, "\(label): a look-ahead move must be for the next notes")
            } else {
                XCTAssertTrue(due.contains { $0.id == move.id }, "\(label): a move shown as now must be for a note due now")
            }
        }
        // The drawn hands: each fingered single note due now has its finger on its key.
        let shapes = guide.shapes(atUs: view.handsAtUs ?? 0)
        for hand in [Hand.right, .left] {
            let mine = due.filter { $0.hand == hand }
            guard mine.count == 1, let note = mine.first, let finger = note.finger,
                  let shape = shapes.first(where: { $0.hand == hand }) else { continue }
            XCTAssertEqual(shape.keys[finger - 1], note.midi, "\(label): drawn \(hand) hand, finger \(finger)")
        }
    }

    // MARK: Wait for me

    /// Wait for me: before each note and right after each correct one, every display names the notes due now.
    func testWaitForMeEveryDisplayNamesTheNotesDueNow() throws {
        for id in songs {
            let t = try timeline(id)
            for hand in [HandSelection.right, .left, .both] {
                var session = WaitModeSession(timeline: t, hand: hand)
                let guide = HandGuide.Prepared(attacks: t.attacks(for: hand))
                // The same notes in the same order as In time shows them.
                XCTAssertEqual(session.groups.map { Set($0.attacks.map(\.id)) },
                               DueNow.groups(t.attacks(for: hand).filter { !$0.unscored }).map { Set($0.attacks.map(\.id)) }, "\(id) \(hand)")
                var seq: Int64 = 0
                while let group = session.currentGroup {
                    let k = group.index
                    let next = k + 1 < session.groups.count ? session.groups[k + 1].attacks : []
                    checkView(DueNow.view(of: k, in: session.groups, guide: guide), due: group.attacks, next: next, guide: guide, "\(id) \(hand) wait \(k)")
                    // A wrong key first: nothing moves on.
                    if k % 7 == 3, let low = group.pitches.min(), !group.pitches.contains(low - 1) {
                        seq += 1
                        _ = session.handle(PerformanceEvent(seq: seq, type: .noteOn, pitch: low - 1, velocity: 70, timeUs: group.timeUs))
                        XCTAssertEqual(session.currentGroup?.index, k, "\(id) \(hand): a wrong key keeps the notes due")
                    }
                    for p in group.pitches.sorted() {
                        seq += 1
                        _ = session.handle(PerformanceEvent(seq: seq, type: .noteOn, pitch: p, velocity: 70, timeUs: group.timeUs + 1000))
                    }
                    // Right after the correct notes the next notes are due, never the ones just played.
                    XCTAssertEqual(session.currentGroup?.index ?? session.groups.count, k + 1, "\(id) \(hand) after \(k)")
                }
            }
        }
    }

    // MARK: In time

    /// In time, played on the beat: just after the notes due now are played, every display names the next notes.
    /// Before the change the screen kept the played notes until the next beat.
    func testInTimePlayedNotesMoveOnToTheNextAtOnce() throws {
        for id in songs {
            let t = try timeline(id)
            for hand in [HandSelection.right, .left, .both] {
                let attacks = t.attacks(for: hand)
                var cursor = DueNow.Cursor(attacks: attacks, leadUs: lead)
                let guide = HandGuide.Prepared(attacks: attacks)
                let groups = cursor.groups
                // The count-in shows the first notes.
                XCTAssertEqual(cursor.index, 0)
                for g in groups {
                    cursor.reached(g.timeUs)
                    XCTAssertEqual(cursor.index, g.index, "\(id) \(hand): at the beat of \(g.index)")
                    let next = g.index + 1 < groups.count ? groups[g.index + 1].attacks : []
                    checkView(cursor.view(guide: guide), due: g.attacks, next: next, guide: guide, "\(id) \(hand) in time \(g.index)")
                    for (i, a) in g.attacks.enumerated() {
                        let moved = cursor.played(a.id)
                        // A chord moves on only with its last note.
                        XCTAssertEqual(moved, i == g.attacks.count - 1, "\(id) \(hand) group \(g.index) note \(i)")
                    }
                    XCTAssertEqual(cursor.index, g.index + 1, "\(id) \(hand): after playing \(g.index)")
                    // The clock catching up changes nothing until the next show time.
                    XCTAssertFalse(cursor.reached(g.timeUs + 1), "\(id) \(hand)")
                }
                XCTAssertNil(cursor.current)
            }
        }
    }

    /// In time, nothing played (a missed note, a rest, a held note): the next notes show shortly before their beat,
    /// never before the first half of the gap, and always by their beat.
    func testInTimeMissedNotesStillMoveOnBeforeTheNextBeat() throws {
        for id in songs {
            let t = try timeline(id, tempo: 60)
            let attacks = t.attacks(for: .both)
            var cursor = DueNow.Cursor(attacks: attacks, leadUs: lead)
            let groups = cursor.groups
            for k in groups.indices.dropFirst() {
                let show = cursor.showTimesUs[k]
                let before = groups[k - 1].timeUs, at = groups[k].timeUs
                XCTAssertLessThanOrEqual(show, at, "\(id) \(k): shown by its beat")
                XCTAssertGreaterThanOrEqual(show, at - lead, "\(id) \(k): not too early")
                XCTAssertGreaterThanOrEqual(show, before + (at - before) / 2, "\(id) \(k): the notes before stay half the gap")
                XCTAssertFalse(cursor.reached(show - 1) && cursor.index == k, "\(id) \(k)")
                XCTAssertEqual(cursor.index, k - 1, "\(id) \(k): before its show time the notes before are due")
                XCTAssertTrue(cursor.reached(show), "\(id) \(k)")
                XCTAssertEqual(cursor.index, k)
            }
        }
    }

    /// A note played early (before its show time) still moves the screen on; a note of a group already passed does not
    /// move it back.
    func testInTimeEarlyAndStaleNotes() throws {
        let t = try timeline("ode-to-joy")
        var cursor = DueNow.Cursor(attacks: t.attacks(for: .right), leadUs: lead)
        let g = cursor.groups
        XCTAssertTrue(cursor.played(g[0].attacks[0].id))
        XCTAssertEqual(cursor.index, 1)
        // Group 1 missed, group 2 played early: the screen goes to group 3.
        XCTAssertTrue(cursor.played(g[2].attacks[0].id))
        XCTAssertEqual(cursor.index, 3)
        XCTAssertFalse(cursor.played(g[1].attacks[0].id), "a passed note does not go back")
        XCTAssertEqual(cursor.index, 3)
    }

    /// Going back to a bar (a tap, Loop) shows that bar's first notes in both modes, the same notes.
    func testSeekShowsTheBarsFirstNotesInBothModes() throws {
        for id in songs {
            let t = try timeline(id)
            for hand in [HandSelection.right, .both] {
                let attacks = t.attacks(for: hand)
                var cursor = DueNow.Cursor(attacks: attacks.filter { !$0.unscored }, leadUs: lead)
                var session = WaitModeSession(timeline: t, hand: hand)
                // Play to the end in both, then go back to each bar with notes, latest first.
                for g in session.groups { for p in g.pitches { _ = session.handle(PerformanceEvent(seq: Int64(g.index * 10 + p % 10), type: .noteOn, pitch: p, velocity: 70, timeUs: g.timeUs)) } }
                for g in cursor.groups { for a in g.attacks { cursor.played(a.id) } }
                let starts = Array(Set(cursor.groups.map(\.measureIndex))).sorted().reversed().prefix(6)
                for m in starts {
                    let time = t.measureStartsUs[t.measureIndexes.firstIndex(of: m)!]
                    cursor.seek(toUs: time)
                    XCTAssertTrue(session.rewind(toTimeUs: time), "\(id) bar \(m)")
                    XCTAssertEqual(cursor.current.map { Set($0.attacks.map(\.id)) }, session.currentGroup.map { Set($0.attacks.map(\.id)) }, "\(id) \(hand) bar \(m)")
                    XCTAssertEqual(cursor.current?.measureIndex, m, "\(id) \(hand) bar \(m)")
                }
            }
        }
    }

    /// The hand-move cue: on the notes before a move it is marked "next" and names the next notes; when those notes are
    /// due the same move shows as "now". Never a move for notes already played.
    func testMoveCueReadsAsNextThenNow() throws {
        var seen = 0
        for id in songs {
            let t = try timeline(id)
            for hand in [HandSelection.right, .left, .both] {
                let attacks = t.attacks(for: hand)
                let guide = HandGuide.Prepared(attacks: attacks)
                let groups = DueNow.groups(attacks)
                for (k, g) in groups.enumerated() {
                    let view = DueNow.view(of: k, in: groups, guide: guide)
                    guard let move = view.move, view.moveIsNext else { continue }
                    seen += 1
                    let after = DueNow.view(of: k + 1, in: groups, guide: guide)
                    XCTAssertEqual(after.move?.id, move.id, "\(id) \(hand) \(k)")
                    XCTAssertEqual(after.moveIsNext, false, "\(id) \(hand) \(k)")
                }
            }
        }
        XCTAssertGreaterThan(seen, 10, "the songs have hand moves")
    }

    func testNothingDueShowsNothing() {
        XCTAssertEqual(DueNow.view(of: [], nextAtUs: nil, guide: nil), .nothing)
    }
}
