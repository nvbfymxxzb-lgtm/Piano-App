import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The prepared hand guide must give the same answers as the older functions, including on long pieces.
final class HandGuideCacheTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func song(_ id: String) throws -> SongEntry {
        try XCTUnwrap(pack.songs.first { $0.id == id }, id)
    }

    func testPreparedAnswersMatchTheOldGuide() throws {
        let ids = ["ode-to-joy", "minuet-in-g", "amazing-grace", "greensleeves", "dust-and-diesel", "clair-de-lune", "the-entertainer"]
        for id in ids {
            let score = try song(id).score
            let timeline = score.timeline(passage: score.wholePassage)
            for hand in [HandSelection.both, .right, .left] {
                let attacks = timeline.attacks(for: hand)
                let prepared = HandGuide.Prepared(attacks: attacks)
                let shifts = HandGuide.shiftIds(attacks)
                XCTAssertEqual(prepared.shifts, shifts, "\(id) \(hand.rawValue) shifts")
                let groups = onsetGroups(attacks)
                var times = groups.map(\.timeUs)
                if let first = times.first, let last = times.last {
                    times.append(first - 1)
                    times.append(last + 1)
                    times.append(first + (last - first) / 2)
                } else {
                    times.append(contentsOf: [-1, 0, 1])
                }
                for time in times {
                    XCTAssertEqual(prepared.spans(atUs: time), HandGuide.spans(in: attacks, atUs: time), "\(id) \(hand.rawValue) at \(time)")
                }
                for group in groups {
                    let notes = group.notes
                    XCTAssertEqual(prepared.announcedShift(among: notes),
                                   HandGuide.announcedShift(among: notes, in: attacks, shifts: shifts),
                                   "\(id) \(hand.rawValue) onset \(group.timeUs)")
                    let reversed = Array(notes.reversed())
                    XCTAssertEqual(prepared.announcedShift(among: reversed),
                                   HandGuide.announcedShift(among: reversed, in: attacks, shifts: shifts),
                                   "\(id) \(hand.rawValue) onset \(group.timeUs) reversed")
                }
            }
        }
    }

    func testAFingeredChordToneDoesNotSkipAheadToALaterShift() throws {
        // The lowest note of the chord has no finger. The note above it does, so that time is the next
        // fingered moment, but it is not a shift. The leap after it is a shift. The cue must not jump to the leap.
        let score = try tiny("C4:q/1 [C4 E4]:q r:h | G5:q/1 r:h r:q")
        var attacks = score.timeline(passage: score.wholePassage).attacks(for: .right)
        let chordTime = try XCTUnwrap(attacks.map(\.timeUs).filter { t in attacks.filter { $0.timeUs == t }.count > 1 }.first)
        let higher = try XCTUnwrap(attacks.indices.filter { attacks[$0].timeUs == chordTime }.max { attacks[$0].midi < attacks[$1].midi })
        let lower = try XCTUnwrap(attacks.indices.filter { attacks[$0].timeUs == chordTime }.min { attacks[$0].midi < attacks[$1].midi })
        XCTAssertLessThan(attacks[lower].midi, attacks[higher].midi)
        attacks[lower].finger = nil
        attacks[higher].finger = 3
        let prepared = HandGuide.Prepared(attacks: attacks)
        let shifts = HandGuide.shiftIds(attacks)
        XCTAssertEqual(prepared.shifts, shifts)
        XCTAssertFalse(shifts.contains(attacks[higher].id), "a higher chord tone does not move the five-key span")
        XCTAssertTrue(shifts.contains(attacks.last { $0.finger != nil }!.id), "the later leap is a real shift")
        let due = [attacks[0]]
        let announced = prepared.announcedShift(among: due)
        XCTAssertEqual(announced, HandGuide.announcedShift(among: due, in: attacks, shifts: shifts))
        XCTAssertNil(announced, "the fingered chord tone holds the next time, so the later shift is not announced yet")
    }

    func testAnEmptyPassageHasNoGuide() {
        let prepared = HandGuide.Prepared(attacks: [])
        XCTAssertEqual(prepared.shifts, HandGuide.shiftIds([]))
        XCTAssertEqual(prepared.openingUs, 0)
        XCTAssertTrue(prepared.fingeredSingles.isEmpty)
        XCTAssertEqual(prepared.spans(atUs: 0), HandGuide.spans(in: [], atUs: 0))
        XCTAssertEqual(prepared.spans(atUs: -1), [])
        XCTAssertNil(prepared.announcedShift(among: []))
        XCTAssertNil(HandGuide.announcedShift(among: [], in: [], shifts: []))
    }

    /// This is not an iPad measurement. It only checks that one prepared list is cheaper than sorting The Entertainer on every question.
    func testPreparedLookupsAreFasterOnTheEntertainer() throws {
        let score = try song("the-entertainer").score
        let attacks = score.timeline(passage: score.wholePassage).attacks(for: .both)
        let groups = onsetGroups(attacks)
        var times = groups.map(\.timeUs)
        let first = try XCTUnwrap(times.first)
        let last = try XCTUnwrap(times.last)
        times.append(first - 1)
        times.append(last + 1)
        times.append(first + (last - first) / 2)
        let byTime = Dictionary(uniqueKeysWithValues: groups.map { ($0.timeUs, $0.notes) })
        let clock = ContinuousClock()
        let old = clock.measure {
            for time in times {
                let shifts = HandGuide.shiftIds(attacks)
                _ = HandGuide.spans(in: attacks, atUs: time)
                if let notes = byTime[time] {
                    _ = HandGuide.announcedShift(among: notes, in: attacks, shifts: shifts)
                }
            }
        }
        let preparedTime = clock.measure {
            let prepared = HandGuide.Prepared(attacks: attacks)
            for time in times {
                _ = prepared.spans(atUs: time)
                if let notes = byTime[time] {
                    _ = prepared.announcedShift(among: notes)
                }
            }
        }
        let oldSeconds = seconds(old)
        let preparedSeconds = seconds(preparedTime)
        print(String(format: "Hand-guide timing is not an iPad measurement old %.4fs prepared %.4fs", oldSeconds, preparedSeconds))
        XCTAssertLessThan(preparedSeconds, oldSeconds)
    }

    private struct OnsetGroup {
        var timeUs: Int64
        var notes: [ExpectedAttack]
    }

    /// Onset groups in the order the attacks appear, notes inside a group in that same order.
    private func onsetGroups(_ attacks: [ExpectedAttack]) -> [OnsetGroup] {
        var groups: [OnsetGroup] = []
        var index: [Int64: Int] = [:]
        for attack in attacks {
            if let i = index[attack.timeUs] {
                groups[i].notes.append(attack)
            } else {
                index[attack.timeUs] = groups.count
                groups.append(OnsetGroup(timeUs: attack.timeUs, notes: [attack]))
            }
        }
        return groups
    }

    private func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
