import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// "Something's off" (docs/SOMETHING-OFF.md). Every note here is made up.
final class NotedSpotsTests: XCTestCase {
    static let bundled = ContentPack.loadBundled()
    private let day = Date(timeIntervalSince1970: 1_798_156_800)

    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.bundled.songs.first { $0.id == id }, id) }

    /// The practice screen's part in this, as `PracticeViewModel` does it: the lines and hands of a passage, prepared
    /// once, and each moment handed over as it is shown.
    private struct Desk {
        let song: SongEntry, passage: NotedSpot.Passage, groups: [OnsetGroup], captions: HandCaptions, guide: HandGuide.Prepared
        let names: [String: String], numbers: [String: Int], size: HandSize
        var recent = RecentMoments(), now: Int64 = 0

        init(_ song: SongEntry, bars: ClosedRange<Int>? = nil, hand: HandSelection = .both, inTime: Int? = nil, size: HandSize = .average, kept: Set<String>? = nil) {
            let score = song.score, range = bars ?? 0...(score.measures.count - 1)
            var t = score.timeline(passage: score.passage(measures: range.lowerBound, range.upperBound), tempoPercent: inTime ?? 100)
            if let kept { t = t.keeping(noteIds: kept) }
            let attacks = t.attacks(for: hand)
            self.song = song; self.size = size
            passage = .init(first: range.lowerBound, last: range.upperBound, hand: hand, tempoPercent: inTime ?? 100, inTime: inTime != nil)
            groups = DueNow.groups(attacks)
            names = Dictionary(score.notes.map { ($0.id, $0.pitch) }, uniquingKeysWith: { a, _ in a }).mapValues(\.name)
            numbers = ChordFingers.suggested(for: score, size: size)
            guide = HandGuide.Prepared(attacks: attacks, handSize: size, chordNumbers: numbers)
            let places = HandPlaces(attacks: attacks, handSize: size, names: names, guide: guide, level: song.hintLevel, preferFlats: score.prefersFlats)
            captions = HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: song.hintLevel, preferFlats: score.prefersFlats,
                                    barStartsUs: t.measureStartsUs, inTime: inTime != nil)
        }

        mutating func show(_ i: Int?, wentBackTo: Int64? = nil, nextHidden: Bool = false, slipped: Bool = false, bare: Set<Hand> = [], gone: Set<Hand> = []) {
            now += 400_000
            let g = groups[i ?? 0], next = (i ?? 0) + 1 < groups.count && !nextHidden ? groups[(i ?? 0) + 1].timeUs : nil
            let lines = i == nil ? captions.startLines : captions.lines(atUs: g.timeUs, nextAtUs: next, wentBackTo: wentBackTo, slipped: slipped)
            let hands = PracticeHands(shapes: guide.shapes(atUs: g.timeUs), due: g.attacks, cues: lines, chordNumbers: numbers).showing(bare: bare, gone: gone)
            recent.add(.init(kind: i == nil ? .beforeStart : .playing, due: g.attacks, lines: hands.cues, hands: hands, passage: passage,
                             wentBackToUs: wentBackTo, nextHidden: nextHidden, slipped: slipped, cameUpUs: now))
        }

        func note(words: String = "", at date: Date, easier: String? = nil) -> NotedSpot {
            let bars = song.score.measures
            var place = NotedSpot.Place(songId: song.id, title: song.title, first: passage.first, last: passage.last,
                                        firstBar: bars[passage.first].number, lastBar: bars[passage.last].number, hand: passage.hand,
                                        mode: passage.inTime ? .rhythm : .wait, tempoPercent: passage.tempoPercent)
            place.scoreHash = Replay.hash(song.score)
            place.easierId = easier
            var shown = AppSettings(); shown.handSize = size
            return NotedSpot(date: date, place: place, moments: recent.noted(atUs: now + 200_000, bars: bars, names: names, chordNumbers: numbers),
                             keys: [.init(midi: 60, agoMs: 900)], message: "Good.",
                             screen: .init(width: 1180, height: 820, textSize: "L", hints: "My settings", shown: shown, hands: .full),
                             app: "abc1234 2026-12-25", words: words)
        }
    }

    // MARK: The last moments

    func testKeepsTheLastTwelveInOrderAndEachOnce() throws {
        var desk = Desk(try song("ode-to-joy"))
        desk.show(nil); desk.show(nil)
        XCTAssertEqual(desk.recent.all.count, 1, "the screen before Start is set several times")
        for i in 0..<20 { desk.show(i); desk.show(i) }   // each key of a chord sets the screen again
        XCTAssertEqual(desk.recent.all.map { $0.due[0].timeUs }, desk.groups[8..<20].map(\.timeUs))
        let noted = desk.note(at: day).moments
        XCTAssertEqual(noted.count, 12)
        XCTAssertEqual(noted.map(\.agoMs), noted.map(\.agoMs).sorted(by: >))
        XCTAssertEqual(noted.last?.agoMs, 600, "from when it first came up, not from when it was set again")
    }

    func testGoingBackANewRoundAndANewPassage() throws {
        let ode = try song("ode-to-joy")
        var desk = Desk(ode, bars: 0...0, hand: .right)
        XCTAssertEqual(desk.groups.count, 4)
        for i in 0..<4 { desk.show(i) }
        // Back to the first note, then to the same place again without playing anything.
        desk.recent.startOver(); desk.show(0, wentBackTo: 0)
        desk.recent.startOver(); desk.show(0, wentBackTo: 0)
        XCTAssertEqual(desk.recent.all.count, 6)
        // A new round: Stop, the screen before Start twice, and the first notes.
        desk.show(nil); desk.recent.startOver(); desk.show(nil); desk.show(0)
        XCTAssertEqual(desk.recent.all.map(\.kind), [.playing, .playing, .playing, .playing, .playing, .playing, .beforeStart, .playing])
        // Other bars: the moments of the passage before stay, each with its own bars.
        var other = Desk(ode, bars: 4...7)
        other.recent = desk.recent; other.now = desk.now
        other.show(nil); other.show(0)
        let noted = other.note(at: day).moments
        XCTAssertEqual(noted.map(\.passage.first), [0, 0, 0, 0, 0, 0, 0, 0, 4, 4])
        XCTAssertEqual(noted.last?.bar, "5")
    }

    func testNothingDueIsNotAMoment() {
        var recent = RecentMoments()
        recent.add(.init(kind: .playing, due: [], lines: [], hands: .empty, passage: .init(first: 0, last: 0, hand: .both, tempoPercent: 100, inTime: false), cameUpUs: 0))
        XCTAssertTrue(recent.all.isEmpty)
    }

    func testTheKeysOfTheLastTenSeconds() {
        func event(_ type: EventType, _ pitch: Int?, _ s: Double) -> PerformanceEvent { .init(seq: 0, type: type, pitch: pitch, timeUs: Int64(s * 1_000_000)) }
        let events = [event(.noteOn, 60, 1), event(.noteOff, 60, 2), event(.noteOn, 62, 8), event(.seek, nil, 0), event(.noteOn, 64, 14)]
        let wait = NotedSpot.keys(in: events, startUs: 5_000_000, nowUs: 20_000_000, inTime: false)
        XCTAssertEqual(wait, [.init(midi: 62, agoMs: 7000), .init(midi: 64, agoMs: 1000)])
        XCTAssertEqual(NotedSpot.keys(in: events, startUs: 5_000_000, nowUs: 20_000_000, inTime: true), [.init(midi: 64, agoMs: 1000)])
    }

    // MARK: The text

    private let awkward = "It said “E”, not \"F\".\nTwice!\r\n> quoted | 'so' 🎹🙈 \\ END OF NOTE\nNOTE 2 abc"

    /// A song of the app, one from a file and one from chords.
    private func three() throws -> [NotedSpot] {
        var score = try tiny(twoHandPiece.rh, twoHandPiece.lh)
        score.title = "Waltz \"No. 1\"\nfrom a file"
        let imported = SongEntry(id: "imported-waltz", origin: .imported, score: score)
        var sheet = ChordSheet(name: "Made up", beats: .four, speed: 80)
        sheet.add(ChordText.read("C Am F G", beats: .four), to: nil)
        let chords = try XCTUnwrap(sheet.preview(.broken))
        return try [song("fur-elise-complete"), imported, chords].enumerated().map { k, piece in
            var desk = Desk(piece)
            desk.show(nil)
            for i in 0..<5 { desk.show(i) }
            var spot = desk.note(words: awkward, at: day.addingTimeInterval(Double(k)))
            spot.about = .line
            return spot
        }
    }

    func testANoteSurvivesTheTextAndBack() throws {
        let spots = try three(), text = NotedText.make(spots)
        for paste in [text, text.replacingOccurrences(of: "\n", with: "\r\n"),
                      text.split(separator: "\n", omittingEmptySubsequences: false).map { "> " + $0 }.joined(separator: "\n"),
                      text.replacingOccurrences(of: "\"", with: "”"),
                      text.split(separator: "\n", omittingEmptySubsequences: false).map { "    \($0)  " }.joined(separator: "\n\n")] {
            let read = NotedText.read("Hello, here they are:\n" + paste + "\nThanks")
            XCTAssertEqual(read.damaged, [])
            XCTAssertEqual(read.spots.map(\.number), [1, 2, 3])
            XCTAssertEqual(read.spots.map(\.spot), spots)
        }
        let full = text.components(separatedBy: "Please leave this part as it is.")
        XCTAssertEqual(full.count, 2)
        XCTAssertTrue(full[1].split(separator: "\n").allSatisfy { $0.count <= 80 && $0.allSatisfy(\.isASCII) })
        XCTAssertTrue(full[0].contains("1. Für Elise (complete), bar "), full[0])
        XCTAssertTrue(full[0].contains("both hands, Wait for me. Practising"), full[0])
        XCTAssertTrue(full[0].contains("You said: The line above the keys: It said “E”, not \"F\". / Twice!"), full[0])
        XCTAssertTrue(full[0].contains("The line said: Left hand: "), full[0])
        XCTAssertLessThan(text.utf8.count / 3, 9_000, "a note is short enough to paste")
    }

    func testADamagedNoteCostsOnlyItself() throws {
        let spots = try three(), rows = NotedText.make(spots).components(separatedBy: "\n")
        let second = try XCTUnwrap(rows.firstIndex { $0.hasPrefix("NOTE 2 ") }), end = try XCTUnwrap(rows[second...].firstIndex(of: "END OF NOTE"))
        var lost = rows; lost.remove(at: second + 3)                 // a row lost
        var typo = rows; typo[second + 2] = "A" + typo[second + 2]   // a letter too many
        var open = rows; open.remove(at: end)                        // its end lost: nothing else is
        for (text, damaged) in [(lost, [2]), (typo, [2]), (open, [])] {
            let read = NotedText.read(text.joined(separator: "\n"))
            XCTAssertEqual(read.damaged, damaged)
            XCTAssertEqual(read.spots.map(\.number), damaged.isEmpty ? [1, 2, 3] : [1, 3])
        }
        XCTAssertEqual(NotedText.read(rows[..<(end - 1)].joined(separator: "\n")).damaged, [2], "cut off in the middle")
        XCTAssertTrue(NotedText.read("nothing here").spots.isEmpty)
    }

    /// The text names nobody and no device; what is typed by the learner is the learner's.
    func testANoteWithWordsOnly() {
        let spot = NotedSpot(date: day, app: "unknown", words: "The Songs page jumped")
        let text = NotedText.make([spot], timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertTrue(text.hasPrefix("Things noted in Piano Tutor: 1.\n\n1. A note without a place.\n   Noted 25 December 2026, 00:00. App version unknown.\n   You said: The Songs page jumped\n"), text)
        XCTAssertEqual(NotedText.read(text).spots.map(\.spot), [spot])
        XCTAssertNil(NotedCheck(spot, songs: Self.bundled.songs))
    }

    // MARK: Saving

    func testAtMostAHundredTheOldestLeaveFirst() {
        var p = AppProgress()
        for i in 0..<130 { p.keep([KeptSpot(NotedSpot(id: "\(i)", date: day.addingTimeInterval(Double(i)), app: "test"))]) }
        XCTAssertEqual(p.notedSpots.map(\.id), (30..<130).map(String.init))
        var again = p.notedSpots[5]; again.words = "now with words"
        p.keep([again])
        XCTAssertEqual(p.notedSpots.count, 100)
        XCTAssertEqual(p.notedSpots[5].words, "now with words")
    }

    func testBackups() throws {
        var p = AppProgress(); p.notedSpots = try three().map(KeptSpot.init)
        let data = try ProgressStore.encodeBackup(p)
        XCTAssertEqual(p.notedSpots.map(\.spot), try three().enumerated().map { k, s in var s = s; s.id = p.notedSpots[k].id; return s })
        XCTAssertEqual(try ProgressStore.decodeBackup(data), p)
        // One from before the notes opens as it did.
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old["notedSpots"] = nil
        let read = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: old))
        XCTAssertEqual(read.lost, [])
        XCTAssertEqual(read.progress, AppProgress())
        // Put back over an iPad that has notes: none of them is lost, and none is there twice.
        XCTAssertEqual(read.progress.restored(over: p).notedSpots, p.notedSpots)
        XCTAssertEqual(p.restored(over: p).notedSpots, p.notedSpots)
        // One damaged note costs only itself, and the app says so.
        var damaged = old
        var list = try XCTUnwrap((JSONSerialization.jsonObject(with: data) as? [String: Any])?["notedSpots"] as? [Any])
        list[1] = ["id": 4]
        damaged["notedSpots"] = list
        let rest = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: damaged))
        XCTAssertEqual(rest.lost, ["notedSpots/1"])
        XCTAssertEqual(rest.progress.notedSpots, [p.notedSpots[0], p.notedSpots[2]])
        XCTAssertEqual(ProgressStore.lostText(rest.lost), "1 thing you noted")
    }

    // MARK: The same moment in today's app

    /// Songs of every level, in Wait for me and in time, before Start, after going back, and before a hidden bar: the tool
    /// finds each moment again from the text and says what the screen said.
    func testTheToolFindsTheSameLineAtTheSameMoment() throws {
        let songs = Self.bundled.songs
        var picked: [SongEntry] = []
        for level in Set(songs.map(\.level)).sorted() { let own = songs.filter { $0.level == level }; picked += [own[0], own[own.count / 2]] }
        XCTAssertGreaterThanOrEqual(Set(picked.map(\.level)).count, 5)
        var compared = 0
        for piece in picked {
            let last = piece.score.measures.count - 1
            for (bars, hand, inTime) in [(0...last, HandSelection.both, nil), (last / 2...min(last, last / 2 + 3), .both, 80), (0...min(3, last), .right, 100)] as [(ClosedRange<Int>, HandSelection, Int?)] {
                var desk = Desk(piece, bars: bars, hand: hand, inTime: inTime, size: compared % 2 == 0 ? .average : .smaller)
                guard desk.groups.count > 4 else { continue }
                desk.show(nil)
                let middle = desk.groups.count / 2
                for i in middle..<min(middle + 5, desk.groups.count) { desk.show(i); if inTime == nil { desk.show(i, slipped: true) } }
                desk.recent.startOver()
                for i in (middle - 1)...middle { desk.show(i, wentBackTo: desk.groups[middle - 1].timeUs) }
                desk.show(middle + 1, wentBackTo: desk.groups[middle - 1].timeUs, nextHidden: true)
                let spot = try XCTUnwrap(NotedText.read(NotedText.make([desk.note(at: day)])).spots.first).spot
                let check = try XCTUnwrap(NotedCheck(spot, songs: songs), piece.id)
                XCTAssertFalse(check.songChanged)
                for m in spot.moments {
                    let now = try XCTUnwrap(check.now(m), "\(piece.id), bar \(m.bar)")
                    XCTAssertEqual(now.lines, m.lines, "\(piece.id), bar \(m.bar)")
                    XCTAssertEqual(now.notes, m.notes, "\(piece.id), bar \(m.bar)")
                    XCTAssertEqual(now.drawn, m.drawn, "\(piece.id), bar \(m.bar)")
                    XCTAssertEqual(now.faults, [], "\(piece.id), bar \(m.bar): \(m.lines.map(\.text))")
                    XCTAssertEqual(now.faultsThen, now.faults)
                    compared += 1
                }
            }
        }
        XCTAssertGreaterThan(compared, 200)
    }

    /// A lesson shows less where the learner knows the notes ("The app leads"): that is no difference to today's app.
    func testALessonThatShowsLessIsNoDifference() throws {
        let song = try XCTUnwrap(Self.bundled.songs.first { $0.id == "minuet-in-g" })
        var desk = Desk(song, bars: 0...3)
        desk.show(0, bare: [.left]); desk.show(1, gone: [.right]); desk.show(2, bare: [.left], gone: [.right]); desk.show(3)
        var spot = desk.note(at: day)
        func differ(_ s: NotedSpot) throws -> [Bool] {
            let read = try XCTUnwrap(NotedText.read(NotedText.make([s])).spots.first).spot
            let check = try XCTUnwrap(NotedCheck(read, songs: Self.bundled.songs))
            return try read.moments.map { m in let now = try XCTUnwrap(check.now(m)); return now.lines != m.lines || now.drawn != m.drawn || now.notes != m.notes }
        }
        XCTAssertEqual(try differ(spot), [true, true, true, false])
        spot.place?.lesson = 1
        XCTAssertEqual(try differ(spot), [false, false, false, false])
        XCTAssertEqual(spot.place?.openedText, "lesson 1")
    }

    func testAWrongLineAndAChangedSongAreSaid() throws {
        let piece = try song("fur-elise-complete")
        var desk = Desk(piece, bars: 60...63, hand: .right)
        for i in 0..<4 { desk.show(i) }
        var spot = desk.note(at: day)
        spot.moments[1].lines[0].text = "Right hand: move 5 white keys to the left, thumb (1) on B."
        let check = try XCTUnwrap(NotedCheck(spot, songs: Self.bundled.songs)), now = try XCTUnwrap(check.now(spot.moments[1]))
        XCTAssertNotEqual(now.lines, spot.moments[1].lines)
        XCTAssertEqual(now.faults, [])
        XCTAssertFalse(now.faultsThen.isEmpty)
        spot.place?.scoreHash = "another"
        XCTAssertEqual(NotedCheck(spot, songs: Self.bundled.songs)?.songChanged, true)
        spot.moments[1].atUs += 1
        XCTAssertNil(check.now(spot.moments[1]))
    }

    /// A warm-up, a hard part's drill and an easier version are made again from their song; a lesson's exercise is not.
    func testThePiecesMadeFromASong() throws {
        let songs = Self.bundled.songs, base = try song("the-entertainer")
        let easierSong = try XCTUnwrap(songs.first { EasierVersions.make(for: $0) != nil })
        let easier = try XCTUnwrap(EasierVersions.make(for: easierSong)?.steps.first)
        let drill = try XCTUnwrap(HardParts.plan(for: base).parts.lazy.compactMap { HardParts.drillEntry(for: $0, in: base) }.first)
        for (piece, step) in [(WarmUp.entry(for: base), nil), (drill, nil), (easierSong, easier)] as [(SongEntry, EasierStep?)] {
            var desk = Desk(piece, kept: step.map { Set($0.keptNoteIds) })
            desk.show(nil); desk.show(0); desk.show(1)
            let spot = desk.note(at: day, easier: step?.id)
            XCTAssertEqual(spot.place?.base(in: songs)?.id, step == nil ? base.id : easierSong.id)
            let check = try XCTUnwrap(NotedCheck(spot, songs: songs), piece.id)
            XCTAssertFalse(check.songChanged, piece.id)
            for m in spot.moments { XCTAssertEqual(check.now(m)?.lines, m.lines, piece.id) }
        }
        var lost = Desk(base).note(at: day)
        lost.place?.songId = "m1.1-task"
        XCTAssertNil(NotedCheck(lost, songs: songs))
    }

    func testTheDayOfTheVersion() throws {
        // Nine in the evening in New York on 1 January is already 2 January in the file's own day.
        let file = "abc1234 2027-01-02\n1798855200\n"
        func day(_ date: Date?, in zone: String) throws -> DateComponents {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            return calendar.dateComponents([.year, .month, .day], from: try XCTUnwrap(date))
        }
        XCTAssertEqual(try day(NotedSpot.versionDate(file), in: "America/New_York"), DateComponents(year: 2027, month: 1, day: 1))
        XCTAssertEqual(try day(NotedSpot.versionDate(file), in: "UTC"), DateComponents(year: 2027, month: 1, day: 2))
        // Only the first line, as before 1 January 2027: that day, in New York and in Sydney.
        for zone in ["America/New_York", "Australia/Sydney"] {
            XCTAssertEqual(try day(NotedSpot.versionDate("abc1234 2026-12-25\n"), in: zone), DateComponents(year: 2026, month: 12, day: 25))
        }
        for file in [nil, "", "$Format:%h %cs$\n$Format:%ct$\n", "abc1234", "abc1234 2026-13-45", "abc1234 today\nsoon", "abc1234 1970-01-01\n12", "abc1234 2027-01-02\n99999999999"] {
            XCTAssertNil(NotedSpot.versionDate(file), file ?? "no file")
        }
    }

    func testTheVersionAndTheHintsOfASpot() throws {
        XCTAssertEqual(NotedSpot.version("abc1234 2026-12-25\n"), "abc1234 2026-12-25")
        for file in [nil, "", "$Format:%h %cs$\n"] { XCTAssertEqual(NotedSpot.version(file), "unknown") }
        // The second line, for Settings, changes nothing in a note.
        XCTAssertEqual(NotedSpot.version("abc1234 2026-12-25\n1766707200\n"), "abc1234 2026-12-25")
        XCTAssertEqual(NotedSpot.version("$Format:%h %cs$\n$Format:%ct$\n"), "unknown")
        var then = AppSettings(); then.helpLevel = .little; then.handGuide = .off; then.showChordNames = true; then.showNoteNames = true
        let screen = NotedSpot.Screen(width: 1, height: 1, textSize: "L", hints: "My settings", shown: then, hands: .full)
        var now = AppSettings(); now.metronomeOn.toggle(); now.helpLevel = .lots
        let opened = screen.applied(to: now)
        XCTAssertEqual(opened.helpLevel, .little)
        XCTAssertEqual(opened.handGuide, .full)
        XCTAssertTrue(opened.showChordNames && opened.showNoteNames)
        XCTAssertEqual(opened.metronomeOn, now.metronomeOn, "everything else is as it is set now")
    }

    /// The pictures' notes are of the same kind as real ones.
    func testTheMadeUpNotes() throws {
        let songs = Self.bundled.songs, notes = NotedSpot.madeUp(songs, now: day)
        XCTAssertEqual(notes.count, 3)
        XCTAssertEqual(notes.map { $0.place == nil }, [false, false, true])
        for note in notes.dropLast() {
            XCTAssertFalse(note.lineText.isEmpty)
            let check = try XCTUnwrap(NotedCheck(note, songs: songs)), last = try XCTUnwrap(note.last), now = try XCTUnwrap(check.now(last))
            XCTAssertEqual(now.lines, last.lines)
            XCTAssertEqual(now.faults, [])
        }
        try NotedText.make(notes).write(toFile: NSTemporaryDirectory() + "noted-sample.txt", atomically: true, encoding: .utf8)
    }

    /// What a hundred full notes add to a save of the whole progress: every save writes them, on the main thread.
    /// Packing makes them small, which is counted in bytes, the same on every machine. How long the save takes has a limit
    /// of its own in yardsticks: how much faster packed notes are written than unpacked ones is a matter of the system's
    /// JSON writer (43 times on Linux, 1.6 on the cloud Mac, 25 December 2026).
    func testWhatAHundredNotesCost() throws {
        var desk = Desk(try song("the-entertainer"))
        for i in 0..<12 { desk.show(i + 40) }
        let one = desk.note(words: "The line named the wrong finger here, I think.", at: day)
        XCTAssertEqual(one.moments.count, 12)
        var p = AppProgress()
        p.keep((0..<100).map { var s = one; s.id = "\($0)"; return KeptSpot(s) })
        var size = 0
        let kept = yardsticks(times: 5) { size = (try? ProgressStore.encodeBackup(p).count) ?? 0 }
        let whole = processorSeconds { _ = try? ProgressStore.encoder.encode(p.notedSpots.map { _ in one }) }
        let packed = try ProgressStore.encoder.encode(p.notedSpots).count, plain = try ProgressStore.encoder.encode(p.notedSpots.map { _ in one }).count
        let making = processorSeconds { _ = KeptSpot(one) }, hash = processorSeconds { _ = Replay.hash(desk.song.score) }
        func ms(_ s: Double) -> String { String(format: "%.1f ms", s * 1000) }
        print("100 notes: \(size / 1000) kB, \(ms(kept.seconds)) a save (\(ms(whole)) unpacked), \(String(format: "%.2f", kept.count)) yardsticks (limit 1); \(packed) bytes for \(plain) unpacked; one note \(ms(making)), the song's hash \(ms(hash))")
        XCTAssertLessThan(size, 2_000_000)
        func small(_ bytes: Int) -> Bool { bytes * 5 < plain * 3 }
        XCTAssertTrue(small(packed), "Packed they take under 60% of the bytes: \(packed) of \(plain)")
        XCTAssertFalse(small(plain), "Kept unpacked, this limit would say so")
        XCTAssertLessThan(kept.count, 1, "\(ms(kept.seconds)) a save")
    }
}
