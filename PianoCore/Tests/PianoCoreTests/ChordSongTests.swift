import XCTest
@testable import Curriculum
import MusicModel
import TheoryKit
import PracticeEngine

/// Songs made from chords: the way to learn them, saving, and what happens to the ticks when they change.
final class ChordSongTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func sheet(_ parts: [(String, String)], order: [Int]? = nil, name: String = "Test song") -> ChordSheet {
        var s = ChordSheet(name: name, parts: [], order: [])
        for p in parts { s.addPart(named: p.0, boxes: ChordText.read(p.1, typed: true).parts.first?.boxes ?? []) }
        if let order { s.order = order.map { s.parts[$0].id } }
        return s
    }
    private let verse = ("Verse", "G D Em C G D C D"), chorus = ("Chorus", "C G Am D")

    // MARK: Steps

    func testEachDifferentPartIsTaughtOnce() throws {
        let song = try XCTUnwrap(sheet([verse, chorus, ("Bridge", "Em D C D")], order: [0, 1, 0, 1, 2, 1, 1]).preview(.broken))
        XCTAssertEqual(song.score.measures.count, 36)
        XCTAssertEqual(song.phrases, [0...3, 4...7, 8...11, 24...27])
        XCTAssertEqual(song.steps.map(\.title), [
            "Listen",
            "Verse, phrase 1: right hand", "Verse, phrase 1: left hand", "Verse, phrase 1: hands together", "Verse, phrase 1: in time, slowly", "Verse, phrase 1: nearly full speed",
            "Verse, phrase 2: right hand", "Verse, phrase 2: left hand", "Verse, phrase 2: hands together", "Verse, phrase 2: in time, slowly", "Verse, phrase 2: nearly full speed",
            "Verse: all of it",
            "Chorus: right hand", "Chorus: left hand", "Chorus: hands together", "Chorus: in time, slowly", "Chorus: nearly full speed",
            "Bridge: right hand", "Bridge: left hand", "Bridge: hands together", "Bridge: in time, slowly", "Bridge: nearly full speed",
            "Verse into Chorus", "Chorus into Verse", "Chorus into Bridge", "Bridge into Chorus", "Chorus, and round again", "The ending",
            "Whole song, slowly", "Whole song, full speed", "Perform",
        ])
        XCTAssertEqual(Set(song.steps.map(\.id)).count, song.steps.count)
        XCTAssertTrue(song.steps.allSatisfy { $0.firstMeasure >= 0 && $0.lastMeasure < 36 && $0.firstMeasure <= $0.lastMeasure })
        // A verse of one phrase played over and over is one phrase.
        XCTAssertEqual(try XCTUnwrap(sheet([("Verse", "G D Em C x4")]).preview(.held)).phrases, [0...3])
        // The mastery map shows the four, not nine.
        XCTAssertEqual(SongMasteryMap(song: song, progress: SongProgress(songId: song.id)).phrases.count, 4)
    }

    func testPhrasesCoverAPart() {
        for n in 1...60 {
            let p = ChordNotes.phrases(of: n)
            XCTAssertEqual(p.flatMap(Array.init), Array(0..<n))
            XCTAssertTrue(p.allSatisfy { $0.count <= 5 && ($0.count >= 2 || n == 1) })
        }
    }

    /// Practice of a chorus where it comes back counts for the chorus.
    func testPracticeWhereItComesBackCountsOnce() throws {
        let song = try XCTUnwrap(sheet([verse, chorus], order: [0, 1, 0, 1]).preview(.steady))
        func run(_ a: Int, _ b: Int) -> RunContext { RunContext(firstMeasure: a, lastMeasure: b, hand: .both, mode: .wait, tempoPercent: 100, helpLevel: "full") }
        XCTAssertEqual(song.whereTaught(run(12, 15)), run(0, 3))
        XCTAssertEqual(song.whereTaught(run(12, 19)), run(0, 7))
        XCTAssertEqual(song.whereTaught(run(0, 3)), run(0, 3))
        XCTAssertEqual(song.whereTaught(run(6, 13)), run(6, 13))        // across the join: as it was
        XCTAssertEqual(song.whereTaught(run(20, 22)), run(8, 10))
        XCTAssertEqual(song.whereTaught(run(20, 23)), run(20, 23))      // the held last bar is not the chorus's own
        XCTAssertEqual(song.whereTaught([13, 1, 23]), [1, 23])
        // Those bars really hold the same notes.
        for (bar, first) in song.twins {
            func notes(_ m: Int) -> [String] { song.score.notes(inMeasure: m).map { "\($0.midi) \($0.onset) \($0.duration) \($0.finger ?? 0)" } }
            XCTAssertEqual(notes(bar), notes(first))
        }
        let ode = try XCTUnwrap(ContentPack.loadBundled().songs.first)
        XCTAssertEqual(ode.whereTaught(run(2, 5)), run(2, 5))
        XCTAssertEqual(ode.whereTaught([5, 5]), [5, 5])
    }

    // MARK: Saving

    func testSavedAndReadBack() throws {
        var p = AppProgress()
        let id = try XCTUnwrap(p.finishChordSong("a", sheet: .example, way: .broken, now: now))
        let songId = try XCTUnwrap(ChordSong.songId(of: id))
        p.chordSongs["half"] = ChordSong(sheet: sheet([("Verse", "C Zz")]), now: now)
        let data = try ProgressStore.encodeBackup(p)
        let read = try ProgressStore.readBackup(data)
        XCTAssertEqual(read.progress, p)
        XCTAssertEqual(read.lost, [])
        let song = try XCTUnwrap(read.progress.chordSongs[songId])
        let entry = try XCTUnwrap(song.entry())
        XCTAssertEqual(entry.id, id)
        XCTAssertEqual(entry.title, "Paper Lanterns")
        XCTAssertEqual(entry.score, ChordSheet.example.preview(.broken)?.score)
        XCTAssertEqual(entry.printedNames, ChordSheet.example.preview(.broken)?.printedNames)
        XCTAssertFalse(id.contains("__"), "a recording's file name ends its song at two underscores")
        XCTAssertNil(read.progress.chordSongs["half"]?.entry())
        // A long song in the busiest way is a few kilobytes.
        var big = sheet([("Verse", "G D/F# Em Cadd9 x4"), ("Chorus", "C G/B Am7 Dsus4 x4"), ("Bridge", "Em D C D x2")], order: [0, 1, 0, 1, 2, 1, 1])
        big.name = String(repeating: "n", count: 60)
        var one = AppProgress()
        one.finishChordSong("a", sheet: big, way: .rollingLeft, now: now)
        XCTAssertLessThan(try ProgressStore.encodeBackup(one).count - ProgressStore.encodeBackup(AppProgress()).count, 9_000)
    }

    /// A file of before this version opens, and one whose songs are damaged loses only the damaged one.
    func testDamageStaysWhereItIs() throws {
        var p = AppProgress()
        for id in ["a", "b", "c"] { p.chordSongs[id] = ChordSong(sheet: .example, now: now) }
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: ProgressStore.encodeBackup(p)) as? [String: Any])
        var songs = try XCTUnwrap(file["chordSongs"] as? [String: Any])
        songs["b"] = ["id": "b", "sheet": 7]
        file["chordSongs"] = songs
        var read = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: file))
        XCTAssertEqual(Set(read.progress.chordSongs.keys), ["a", "c"])
        XCTAssertEqual(read.lost, ["chordSongs/b"])
        XCTAssertEqual(ProgressStore.lostText(read.lost), "1 song made from chords")
        file["chordSongs"] = nil
        read = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: file))
        XCTAssertEqual(read.progress.chordSongs, [:])
        XCTAssertEqual(read.lost, [])
        // Notes that no longer read are made again from the boxes, which are still there.
        var song = ChordSong(sheet: .example, now: now)
        XCTAssertTrue(song.finish(.example, way: .held, now: now))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(song)) as? [String: Any])
        var notes = try XCTUnwrap(json["notes"] as? [String: Any]), parts = try XCTUnwrap(notes["parts"] as? [[String: Any]])
        parts[0]["right"] = (parts[0]["right"] as! String).replacingOccurrences(of: ":w", with: ":zz")
        notes["parts"] = parts; json["notes"] = notes
        let hurt = try JSONDecoder().decode(ChordSong.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(hurt.entry()?.score, song.entry()?.score)
    }

    func testRestoringABackup() throws {
        var here = AppProgress(), backup = AppProgress()
        let mine = try XCTUnwrap(here.finishChordSong("x", sheet: sheet([verse], name: "Mine"), way: .held, now: now))
        here.songs[mine] = SongProgress(songId: mine); here.songs[mine]?.completedSteps = ["listen"]
        here.byHeart[mine] = ByHeartProgress(); here.byHeart[mine]?.known = ["0-3": "2026-12-24"]
        here.byHeart["ode-to-joy"] = ByHeartProgress()
        here.teachMe[mine] = TeachProgress(); here.teachMe[mine]?.done = ["look.0-3.lh"]
        here.teachMe["ode-to-joy"] = TeachProgress()
        here.songs["ode-to-joy"] = SongProgress(songId: "ode-to-joy")
        backup.finishChordSong("y", sheet: sheet([chorus], name: "Theirs"), way: .held, now: now)
        var both = ChordSong(sheet: sheet([verse], name: "Both"), now: now)
        backup.chordSongs[both.id] = both
        both.sheet.name = "Both, changed since"; both.changed = now.addingTimeInterval(60)
        here.chordSongs[both.id] = both
        let out = backup.restored(over: here)
        XCTAssertEqual(Set(out.chordSongs.values.map(\.title)), ["Mine", "Theirs", "Both, changed since"])
        XCTAssertEqual(out.songs[mine]?.completedSteps, ["listen"])
        XCTAssertEqual(out.byHeart, [mine: here.byHeart[mine]!], "What is known by heart of a song typed by hand stays with it")
        XCTAssertEqual(out.teachMe, [mine: here.teachMe[mine]!], "So do its lessons")
        XCTAssertNil(out.songs["ode-to-joy"], "other progress goes back as it always has")
        XCTAssertEqual(backup.restored(over: AppProgress()), backup)
    }

    func testDeletingTakesEveryVersion() throws {
        var p = AppProgress()
        let first = try XCTUnwrap(p.finishChordSong("a", sheet: .example, way: .held, now: now))
        let id = try XCTUnwrap(ChordSong.songId(of: first))
        p.songs[first] = SongProgress(songId: first)
        let second = try XCTUnwrap(p.finishChordSong(id, sheet: .example, way: .broken, now: now))
        p.songs[second] = SongProgress(songId: second)
        p.hardPartsDone[second] = ["x"]
        p.byHeart[second] = ByHeartProgress()
        p.teachMe[second] = TeachProgress()
        let other = try XCTUnwrap(p.finishChordSong("b", sheet: .example, way: .held, now: now))
        p.songs[other] = SongProgress(songId: other)
        p.deleteChordSong(id)
        XCTAssertEqual(Set(p.songs.keys), [other])
        XCTAssertEqual(p.chordSongs.count, 1)
        XCTAssertTrue(p.hardPartsDone.isEmpty)
        XCTAssertTrue(p.byHeart.isEmpty)
        XCTAssertTrue(p.teachMe.isEmpty)
    }

    // MARK: Changing a song

    func testTicksBelongToTheNotesPlayed() throws {
        var p = AppProgress()
        let start = sheet([verse, chorus], order: [0, 1, 0, 1])
        let held = try XCTUnwrap(p.finishChordSong("a", sheet: start, way: .held, now: now))
        let id = try XCTUnwrap(ChordSong.songId(of: held))
        let steps = try XCTUnwrap(p.chordSongs[id]?.entry()).steps
        var done = SongProgress(songId: held)
        done.completedSteps = Set(steps.map(\.id)); done.bestFullTempoPercent = 100
        p.songs[held] = done

        // Another way of playing: nothing is ticked, and the message can say how much is left behind.
        XCTAssertEqual(p.ticksLeftBehind(id, sheet: start, way: .broken), steps.count)
        let broken = try XCTUnwrap(p.finishChordSong(id, sheet: start, way: .broken, now: now))
        XCTAssertNotEqual(broken, held)
        XCTAssertNil(p.songs[broken])
        let song = try XCTUnwrap(p.chordSongs[id])
        XCTAssertEqual(p.ticks(song, way: .held)?.done, steps.count)
        XCTAssertEqual(p.ticks(song, way: .broken)?.done, 0)

        // Back again: everything is there.
        XCTAssertEqual(p.finishChordSong(id, sheet: start, way: .held, now: now), held)
        XCTAssertEqual(p.songs[held], done)

        // A bridge put in: the verse and the chorus are still learned, the whole song is not.
        var longer = start
        longer.addPart(named: "Bridge", boxes: ChordText.read("Em D C D", typed: true).parts[0].boxes)
        let left = p.ticksLeftBehind(id, sheet: longer, way: .held)
        let new = try XCTUnwrap(p.finishChordSong(id, sheet: longer, way: .held, now: now))
        let after = try XCTUnwrap(p.songs[new])
        let entry = try XCTUnwrap(p.chordSongs[id]?.entry())
        XCTAssertEqual(entry.steps.filter { after.completedSteps.contains($0.id) }.map(\.title).filter { $0.contains(":") }.count, 16)
        XCTAssertFalse(after.completedSteps.contains("whole.100")); XCTAssertFalse(after.completedSteps.contains("listen"))
        XCTAssertEqual(after.bestFullTempoPercent, 0)
        XCTAssertEqual(left, 4)

        // Another speed: the notes are found, playing in time is not.
        var faster = start; faster.speed = 120
        let quick = try XCTUnwrap(p.finishChordSong(id, sheet: faster, way: .held, now: now))
        let kept = try XCTUnwrap(p.songs[quick]?.completedSteps), all = try XCTUnwrap(p.chordSongs[id]?.entry()).steps
        XCTAssertTrue(all.filter { kept.contains($0.id) }.allSatisfy { $0.mode == .wait })
        XCTAssertEqual(all.filter { kept.contains($0.id) }.count, 9)

        // Another name, the same notes.
        var named = faster; named.name = "Renamed"
        XCTAssertEqual(p.ticksLeftBehind(id, sheet: named, way: .held), 0)
        XCTAssertEqual(p.finishChordSong(id, sheet: named, way: .held, now: now), quick)
        XCTAssertEqual(p.chordSongs[id]?.entry()?.title, "Renamed")
    }

    /// The marks in saved ids: changed, every tick on these songs would be lost.
    func testMarksStayTheSame() throws {
        XCTAssertEqual(ChordNotes.mark(["a", "b"]), "89dbc6cf")
        XCTAssertEqual(try XCTUnwrap(ChordMusic.make(.example, way: .held)).mark, "77e4f127")
    }

    func testNotReadyIsNotSavedAsReady() {
        var p = AppProgress()
        XCTAssertNil(p.finishChordSong("a", sheet: sheet([("Verse", "C Zz G")]), way: .held))
        XCTAssertNil(p.finishChordSong("a", sheet: ChordSheet(), way: .held))
        XCTAssertNil(p.finishChordSong("a", sheet: sheet([("Verse", "NC NC")]), way: .held))
        XCTAssertTrue(p.chordSongs.isEmpty)
        XCTAssertEqual(sheet([("Verse", "C Zz G")]).problem, "One box holds a chord the app does not know. Change it first.")
    }

    func testKeptWhileItIsTyped() throws {
        var p = AppProgress()
        p.keepChordDraft("a", ChordSheet(), now: now)
        XCTAssertTrue(p.chordSongs.isEmpty)
        var s = sheet([("Verse", "C Zz")], name: "")
        p.keepChordDraft("a", s, now: now)
        XCTAssertEqual(p.chordSongs["a"]?.title, "My song")
        XCTAssertEqual(p.unfinishedChordSongs.map(\.id), ["a"])
        // Emptied again, it is still there to carry on with.
        p.keepChordDraft("a", ChordSheet(), now: now)
        XCTAssertEqual(p.unfinishedChordSongs.map(\.id), ["a"])
        s = sheet([verse])
        let entry = try XCTUnwrap(p.finishChordSong("a", sheet: s, way: .held, now: now))
        XCTAssertEqual(ChordSong.songId(of: entry), "a")
        XCTAssertTrue(p.unfinishedChordSongs.isEmpty)
        // Changes to a finished song wait beside it: the notes being learned stay.
        let saved = try XCTUnwrap(p.chordSongs["a"]?.sheet)
        var changed = saved; changed.speed = 99
        p.keepChordDraft("a", changed, now: now)
        XCTAssertEqual(p.chordSongs["a"]?.open.speed, 99)
        XCTAssertEqual(p.chordSongs["a"]?.entryId, entry)
        p.keepChordDraft("a", saved, now: now)
        XCTAssertNil(p.chordSongs["a"]?.draft)
    }

    func testTheWordsOnThePage() throws {
        var s = sheet([("Verse", "F A# C F")])
        XCTAssertEqual(s.key.name, "F major")
        XCTAssertEqual(s.respelling, "In F major the music writes A♯ as B♭: the same key on the piano.")
        XCTAssertNil(ChordSheet.example.respelling)
        XCTAssertNil(s.recordingText)
        XCTAssertEqual(s.movedText, "As you typed them")
        s.capo = 2
        XCTAssertEqual(s.recordingText, "The recording is 2 semitones higher than this, if you typed its chords, so it will not sound right played along.")
        s.moveToCapo()
        XCTAssertNil(s.recordingText)
        XCTAssertEqual(s.movedText, "2 semitones up")
        s.capo = 7
        s.moveToCapo()
        XCTAssertNil(s.recordingText)
        XCTAssertEqual(s.movedText, "5 semitones down")
        XCTAssertEqual(ChordKey(fifths: 0).usualChords.map(\.symbol), ["C", "Dm", "Em", "F", "G", "Am", "B♭"])
        XCTAssertEqual(ChordKey(fifths: 0, minor: true).usualChords.map(\.symbol), ["Am", "C", "Dm", "Em", "E", "F", "G"])
        s.move(by: 5)
        XCTAssertEqual(s.layout(of: s.parts[0]).map { $0.map(\.box) }, [[0], [1], [2], [3]])
        let lessons = ContentPack.loadBundled().lessons.map(\.id)
        for way in ChordWay.allCases {
            if let id = way.lessonId { XCTAssertTrue(lessons.contains(id), id) }
            for beats in ChordSheet.Beats.allCases {
                let dashes = way.picture(beats)
                XCTAssertTrue(dashes.contains(where: \.isRight) && dashes.contains { !$0.isRight })
                XCTAssertTrue(dashes.allSatisfy { $0.start >= 0 && $0.length > 0 && $0.start + $0.length < 1.0001 })
            }
        }
    }

    func testTheButtonsBuildAName() {
        typealias K = TypedChord.Kind
        func after(_ start: K, _ taps: K...) -> K { taps.reduce(start) { $0.tapped($1) } }
        XCTAssertEqual(after(.major, .minor, .seventh), .minorSeventh)
        XCTAssertEqual(after(.major, .seventh, .minor), .minorSeventh)
        XCTAssertEqual(after(.major, .minor, .add9), .minorAdd9)
        XCTAssertEqual(after(.major, .sus4, .seventh), .seventhSus4)
        XCTAssertEqual(after(.major, .seventh, .sus4), .seventhSus4)
        XCTAssertEqual(after(.power, .majorSeventh), .majorSeventh)
        for k in K.allCases { for b in K.buttons {
            XCTAssertTrue(k.has(b) || k.tapped(b).has(b), "\(k) \(b)")
            XCTAssertFalse(k.has(b) && k.tapped(b).has(b), "\(k) \(b)")
        } }
    }

    func testAnotherWayKeepsUnsavedChanges() throws {
        var p = AppProgress()
        p.finishChordSong("a", sheet: sheet([verse]), way: .held, now: now)
        var changed = try XCTUnwrap(p.chordSongs["a"]?.sheet); changed.speed = 99
        p.keepChordDraft("a", changed, now: now)
        XCTAssertNotNil(p.playChordSong("a", way: .steady, now: now))
        XCTAssertEqual(p.chordSongs["a"]?.sheet.way, .steady)
        XCTAssertEqual(p.chordSongs["a"]?.sheet.speed, 80)
        XCTAssertEqual(p.chordSongs["a"]?.open.speed, 99)
        XCTAssertEqual(p.chordSongs["a"]?.open.way, .steady)
        XCTAssertEqual(p.chordSongs["a"]?.entry()?.coverName, "G")
    }

    /// The cloud build saves the page's example, plays its first phrase and looks for this tick after a new launch
    /// (.github/workflows/build.yml, "own-song-check"): change it there too.
    func testTheStepTheCloudBuildPlays() throws {
        let song = try XCTUnwrap(ChordSong(id: "example", sheet: .example, now: now).sheet.preview(.broken))
        XCTAssertEqual(song.steps.first { $0.kind == .phrase && $0.mode == .wait && $0.hand == .both }?.id, "p.d6c6eabb.both.wait")
    }

    func testTapAlong() {
        var t = TapSpeed()
        XCTAssertNil(t.tap(at: 10)); XCTAssertNil(t.tap(at: 11))
        XCTAssertEqual(t.tap(at: 12), 60)
        XCTAssertNil(t.tap(at: 12.05))
        XCTAssertEqual(t.tap(at: 13.4), 60)          // one late tap
        XCTAssertNil(t.tap(at: 20))                  // a pause starts again
        XCTAssertNil(t.tap(at: 20.5)); XCTAssertEqual(t.tap(at: 21), 120)
        var fast = TapSpeed()
        _ = fast.tap(at: 0); _ = fast.tap(at: 0.2); XCTAssertEqual(fast.tap(at: 0.4), 220)
    }

    // MARK: Kept apart from the app's own songs

    func testNeverSuggestedAndNotTheLearnersLevel() throws {
        let pack = ContentPack.loadBundled()
        var p = AppProgress()
        let id = try XCTUnwrap(p.finishChordSong("a", sheet: .example, way: .driving, now: now))
        let mine = try XCTUnwrap(p.chordSongs.values.first?.entry())
        XCTAssertGreaterThan(mine.level, 2)
        let songs = ContentPack.ranked(pack.songs + [mine])
        var sp = SongProgress(songId: id); sp.completedSteps = Set(mine.steps.map(\.id)); p.songs[id] = sp
        XCTAssertEqual(SongShelves.level(songs: songs, progress: p), SongShelves.level(songs: pack.songs, progress: AppProgress()))
        XCTAssertFalse(SongShelves.suggestions(songs: songs, progress: p)?.songIds.contains(id) ?? false)
        XCTAssertEqual(SongShelves.shelves(songs: songs, level: 1).last?.songs.map(\.id), [id])
    }
}
