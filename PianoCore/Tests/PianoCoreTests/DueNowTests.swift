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
    /// before it. `next` is the group after `due`, the only place "Then" may point. `lines`: the hand lines at that moment.
    private func checkView(_ view: DueNow.View, due: [ExpectedAttack], next: [ExpectedAttack], guide: HandGuide.Prepared,
                           lines: [HandCueLine], _ label: String) {
        XCTAssertEqual(Set(view.attacks.map(\.id)), Set(due.map(\.id)), "\(label): notes")
        XCTAssertEqual(view.pitches, Set(due.map(\.midi)), "\(label): keyboard dots")
        XCTAssertEqual(Set(view.matchKeys), Set(due.map(\.matchKey)), "\(label): cursor")
        XCTAssertEqual(view.measureIndex, due.first?.measureIndex, "\(label): bar hint")
        XCTAssertEqual(view.handsAtUs, due.map(\.timeUs).min(), "\(label): drawn hands' moment")
        for line in lines {
            let mine = due.filter { $0.hand == line.hand }
            if line.then != nil { XCTAssertTrue(next.contains { $0.hand == line.hand }, "\(label): Then must be for the next notes") }
            // A change of place said as now is for a note this hand plays now.
            if case .jumps = line.now?.verb { continue }   // said on both sides of a stride
            if line.now?.isChange == true { XCTAssertFalse(mine.isEmpty, "\(label): a move shown as now must be for a note due now") }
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
                let captions = captions(t.attacks(for: hand), guide, t)
                // The same notes in the same order as In time shows them.
                XCTAssertEqual(session.groups.map { Set($0.attacks.map(\.id)) },
                               DueNow.groups(t.attacks(for: hand).filter { !$0.unscored }).map { Set($0.attacks.map(\.id)) }, "\(id) \(hand)")
                var seq: Int64 = 0
                while let group = session.currentGroup {
                    let k = group.index
                    let next = k + 1 < session.groups.count ? session.groups[k + 1].attacks : []
                    checkView(DueNow.view(of: group.attacks), due: group.attacks, next: next, guide: guide,
                              lines: captions.lines(atUs: group.timeUs, nextAtUs: next.first?.timeUs), "\(id) \(hand) wait \(k)")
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
                let guide = HandGuide.Prepared(attacks: attacks), captions = captions(attacks, guide, t, inTime: true)
                let groups = cursor.groups
                // The count-in shows the first notes.
                XCTAssertEqual(cursor.index, 0)
                for g in groups {
                    cursor.reached(g.timeUs)
                    XCTAssertEqual(cursor.index, g.index, "\(id) \(hand): at the beat of \(g.index)")
                    let next = g.index + 1 < groups.count ? groups[g.index + 1].attacks : []
                    checkView(cursor.view, due: g.attacks, next: next, guide: guide,
                              lines: captions.lines(atUs: g.timeUs, nextAtUs: next.first?.timeUs), "\(id) \(hand) in time \(g.index)")
                    var remaining = g.pitches
                    for a in g.attacks where remaining.remove(a.midi) != nil {
                        let moved = cursor.played(a.id)
                        // A chord moves on with its last physical key, including the shared G3 in Ode to Joy.
                        XCTAssertEqual(moved, remaining.isEmpty, "\(id) \(hand) group \(g.index) pitch \(a.midi)")
                    }
                    XCTAssertEqual(cursor.index, g.index + 1, "\(id) \(hand): after playing \(g.index)")
                    // The clock catching up changes nothing until the next show time.
                    XCTAssertFalse(cursor.reached(g.timeUs + 1), "\(id) \(hand)")
                }
                XCTAssertNil(cursor.current)
            }
        }
    }

    func testSharedKeyKeepsBothNoteIDsButCountsOnlyOncePerChord() throws {
        let s = try tiny("[C4 E4]:h C4", "C4:h C3")
        let t = s.timeline(passage: s.wholePassage)
        var cursor = DueNow.Cursor(attacks: t.attacks, leadUs: lead)
        let shared = cursor.view.attacks.filter { $0.midi == 60 }
        let e = try XCTUnwrap(cursor.due.first { $0.midi == 64 })
        XCTAssertEqual(shared.count, 2)
        XCTAssertEqual(cursor.view.matchKeys.count, 3)
        for c in shared {
            cursor.seek(toUs: 0)
            XCTAssertFalse(cursor.played(e.id))
            XCTAssertTrue(cursor.played(c.id), "either staff can supply the C")
            XCTAssertEqual(cursor.index, 1)
        }
        cursor.seek(toUs: 0)
        for c in shared { XCTAssertFalse(cursor.played(c.id), "another C cannot replace E") }
        XCTAssertTrue(cursor.played(e.id))
        let bass = try XCTUnwrap(cursor.due.first { $0.midi == 48 })
        let repeated = try XCTUnwrap(cursor.due.first { $0.midi == 60 })
        XCTAssertFalse(cursor.played(bass.id), "the next C needs a new strike")
        XCTAssertTrue(cursor.played(repeated.id))
        XCTAssertNil(cursor.current)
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

    /// The hand lines: on the notes before a move, "stay. Then move …"; when those notes are due, the same move as now.
    /// Never a move for notes already played.
    func testMoveCueReadsAsThenThenNow() throws {
        var seen = 0
        for id in songs {
            let t = try timeline(id)
            for hand in [HandSelection.right, .left, .both] {
                let attacks = t.attacks(for: hand)
                let captions = captions(attacks, HandGuide.Prepared(attacks: attacks), t)
                let times = DueNow.groups(attacks).map(\.timeUs)
                for k in times.indices.dropLast() {
                    let after = captions.lines(atUs: times[k + 1], nextAtUs: k + 2 < times.count ? times[k + 2] : nil)
                    for (line, then) in zip(captions.lines(atUs: times[k], nextAtUs: times[k + 1]), after) where line.then != nil {
                        seen += 1
                        XCTAssertEqual(line.now?.verb, .stay, "\(id) \(hand) \(k)")
                        XCTAssertEqual(then.now, line.then, "\(id) \(hand) \(k)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(seen, 10, "the songs have hand moves")
    }

    private func captions(_ attacks: [ExpectedAttack], _ guide: HandGuide.Prepared, _ t: PassageTimeline, inTime: Bool = false) -> HandCaptions {
        HandCaptions(attacks: attacks, places: HandPlaces(attacks: attacks, guide: guide), guide: guide, barStartsUs: t.measureStartsUs, inTime: inTime)
    }

    func testNothingDueShowsNothing() {
        XCTAssertEqual(DueNow.view(of: []), .nothing)
    }
}
