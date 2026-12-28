import XCTest
@testable import Curriculum
import TheoryKit

/// Reading chords from typed and pasted text (docs/PLAY-FROM-CHORDS.md). Every progression and every word is made up.
final class ChordTextTests: XCTestCase {
    private func name(_ s: String, anyCase: Bool = false) -> String? {
        switch ChordReading.read(s, anyCase: anyCase) {
        case .chord(let c): return c.symbol
        case .rest: return "N.C."
        case .unknown: return nil
        }
    }
    private func line(_ s: String, beats: ChordSheet.Beats = .four, typed: Bool = false) -> String? {
        ChordText.chords(s, beats: beats, typed: typed)?.boxes.map { $0.shown + ($0.length == 4 ? "" : ":\($0.length)") }.joined(separator: " ")
    }

    func testNames() {
        let same = [
            "C": ["C", "CM", "Cmaj", "Cmajor"], "Cm": ["Cm", "Cmin", "C-", "Cminor", "Cmi"], "C5": ["C5", "C(no3)"],
            "C6": ["C6", "CM6", "Cadd6"], "Cm6": ["Cm6", "C-6"], "C7": ["C7", "Cdom7"], "Cmaj7": ["Cmaj7", "CM7", "CΔ", "CΔ7", "Cma7", "CMaj7", "C△7"],
            "Cm7": ["Cm7", "Cmin7", "C-7", "Cmi7"], "Csus2": ["Csus2"], "Csus4": ["Csus4", "Csus", "C4", "CSus4"], "C7sus4": ["C7sus4", "C7sus", "Csus7"],
            "Cadd9": ["Cadd9", "Cadd2", "C2", "C(add9)"], "Cmadd9": ["Cmadd9", "Cm(add9)", "Cmadd2", "Cm2"], "C9": ["C9"], "Cmaj9": ["Cmaj9", "CM9"],
            "Cm9": ["Cm9", "Cmin9"], "Cdim": ["Cdim", "C°", "Cº"], "F♯dim": ["F#o", "F♯o"], "B♭dim/D♭": ["Bbo/Db"], "Cdim7": ["Cdim7", "C°7", "Co7"], "Cm7♭5": ["Cm7b5", "Cø", "Cø7", "Cm7♭5", "Cm7(b5)", "Cm7-5"],
            "Caug": ["Caug", "C+", "C(#5)"], "F♯m7/C♯": ["F#m7/C#", "F♯m7/C♯", "F#min7/C#"], "B♭maj7": ["Bbmaj7", "B♭M7"], "B♭5": ["Bb5"], "C/G": ["C/G"],
            "N.C.": ["N.C.", "NC", "n.c."],
        ]
        for (want, typed) in same { for t in typed { XCTAssertEqual(name(t), want, t) } }
        // Every kind the app writes is read back as itself, on every root.
        for r in ChordMusicTests.roots { for k in TypedChord.Kind.allCases {
            let c = TypedChord(NoteName(r)!, k, bass: NoteName("A"))
            XCTAssertEqual(ChordReading.read(c.ascii).chord, c)
            XCTAssertEqual(ChordReading.read(c.symbol).chord, c)
        } }
        XCTAssertEqual(name("em7", anyCase: true), "Em7")
        XCTAssertEqual(name("bb", anyCase: true), "B♭")
        XCTAssertEqual(name("c/e", anyCase: true), "C/E")
        XCTAssertNil(name("em7"))
        XCTAssertEqual(name("C/C"), "C")
    }

    func testUnknownNamesSayWhatToType() {
        for (typed, near) in ["Cmaj13": "Cmaj7", "C13": "C7", "C7#9": "C7", "Cm11": "Cm7", "C6/9": "C6", "C9sus4": "C7sus4", "Cmmaj7": "Cm", "F#7b9/C#": "F♯7/C♯", "C11": "C7", "C7alt": "C7", "G/H": "G"] {
            let help = ChordReading.read(typed).help
            XCTAssertEqual(help?.suggestion, near, typed)
            XCTAssertNotNil(ChordReading.read(near).chord)
        }
        XCTAssertEqual(ChordReading.read("Cmaj13").help?.message, "The app does not know Cmaj13. The nearest one it knows is Cmaj7.")
        for bad in ["", "H", "x", "7", "♯", "/", "hello"] {
            let help = ChordReading.read(bad).help
            XCTAssertNotNil(help, bad); XCTAssertNil(help?.suggestion, bad)
        }
    }

    func testWordsAreNotChords() {
        for w in ["Add", "Go", "Edge", "Bad", "Dim", "Face", "Be", "Do", "Everyone", "I", "Am I", "A day", "And", "Cab", "Baggage", "Fade away", "Ace", "Gone", "Dead", "Come 2 me"] {
            XCTAssertNil(line(w), w)
        }
        XCTAssertEqual(line("Am"), "Am")
        XCTAssertEqual(line("A"), "A")
    }

    func testLines() {
        XCTAssertEqual(line("C G  Am\tF"), "C G Am F")
        XCTAssertEqual(line("| C | G Am |"), "C G:2 Am:2")
        XCTAssertEqual(line("|C|G|Am F|"), "C G Am:2 F:2")
        XCTAssertEqual(line("| C | % | F C | % |"), "C C F:2 C:2 F:2 C:2")
        XCTAssertEqual(line("C G x2"), "C G C G")
        XCTAssertEqual(line("| C | G Am | x2"), "C G:2 Am:2 C G:2 Am:2")
        XCTAssertEqual(line("C G (x3)"), "C G C G C G")
        XCTAssertEqual(line("|: C | G :| Am | F |"), "C G C G Am F")
        XCTAssertEqual(line("| C / G / | Am / / G | F . . . |"), "C:2 G:2 Am:3 G:1 F")
        XCTAssertEqual(line("| C G Am F |"), "C:1 G:1 Am:1 F:1")
        XCTAssertEqual(line("| C G | Am |", beats: .three), "C:2 G:2 Am")
        XCTAssertEqual(line("| C G Am |", beats: .three), "C:1 G:1 Am:1")
        XCTAssertEqual(line("C - G - Am"), "C G Am")
        XCTAssertEqual(line("C-G-Am"), "C G Am")
        XCTAssertEqual(line("C, G, Am"), "C G Am")
        XCTAssertEqual(line("C G* (Am) F (let it ring)"), "C G Am F")
        XCTAssertEqual(line("[C]made up [G/B]words [Am]here"), "C G/B Am")
        XCTAssertEqual(line("C Gmaj13 F"), "C Gmaj13 F")            // kept, to be marked
        // Typed on the page: small letters, and a slip is marked and not lost.
        XCTAssertEqual(line("em c g d/f#", typed: true), "Em C G D/F♯")
        XCTAssertEqual(line("C Q G", typed: true), "C Q G")
        XCTAssertEqual(line("Q", typed: true), "Q")
        XCTAssertNil(line("made up words here", typed: true))
        XCTAssertTrue(ChordText.chords("| C G Am |", beats: .four, typed: false)!.crowded)
    }

    /// Pasted words go nowhere: not into boxes, not into the saved song, whatever letter their lines start with.
    func testPastedWordsAreNeverKept() throws {
        let words = "A lamp is in the window\nAm I the one who waits\nEvery bad day is a dead end\nA\u{2019}s and B\u{2019}s\nGo on, be bold\nBe a good dad, Ed"
        let r = ChordText.readPasted(words)
        XCTAssertTrue(r.isEmpty)
        XCTAssertEqual(r.linesLeftOut, 6)
        XCTAssertEqual(r.summary, "No chords found. 6 lines of words were left out and not kept.")
        for text in [words, words + "\nem c g d", words.lowercased() + "\nem c g d", words + "\nEm C G D"] {
            let r = ChordText.readPasted(text)
            var sheet = ChordSheet()
            sheet.add(r, to: "1")
            XCTAssertEqual(sheet.parts.flatMap(\.boxes).count, text == words ? 0 : 4, text)
            var progress = AppProgress()
            progress.keepChordDraft("x", sheet)
            // The name of the entry for today's lesson has "who" in it, and is no pasted word.
            let file = String(decoding: try JSONEncoder().encode(progress), as: UTF8.self).lowercased().replacingOccurrences(of: "\"wholelesson\":", with: "")
            for w in ["lamp", "window", "waits", "every", "bold", "dad", "who"] { XCTAssertFalse(file.contains(w), w) }
        }
        // A line of them in the field, or in one box.
        for line in words.split(separator: "\n").map(String.init) {
            XCTAssertTrue(ChordText.read(line, typed: true).isEmpty, line)
            XCTAssertNil(ChordText.oneName(line), line)
        }
        XCTAssertEqual(ChordText.readPasted("em c g d/f#").chords, 4)
        XCTAssertEqual(["em", "C maj7", "Cmaj13", "Q", "C G", "n.c."].map(ChordText.oneName), ["em", "Cmaj7", "Cmaj13", "Q", nil, "n.c."])
    }

    func testStrokesSpacesAndSectionLetters() {
        XCTAssertEqual(line("Em /// C ///"), "Em C")
        XCTAssertEqual(line("| Em // C / |"), "Em:2 C:2")
        XCTAssertEqual(line("| Em // C D |", typed: true), "Em:2 C:1 D:1")
        XCTAssertEqual(line("C maj7  A m7 F# m D"), "Cmaj7 Am7 F♯m D")
        XCTAssertEqual(line("c maj7 a m7", typed: true), "Cmaj7 Am7")
        XCTAssertEqual(line("C dim x2"), "Cdim Cdim")
        let lettered = ChordText.read("[A]\nEm C G D\n[B]\nAm F C G\n[A]")
        XCTAssertEqual(lettered.parts.map(\.name), ["Part A", "Part B"])
        XCTAssertEqual(lettered.order, [0, 1, 0])
        // Where the page puts its chords in brackets, a lone one is a chord.
        XCTAssertEqual(ChordText.read("[A]la la [D]la\n[A]").parts.map { $0.boxes.map(\.shown) }, [["A", "D", "A"]])
        XCTAssertEqual(ChordText.read("[A]\n[D]\n[E]").chords, 3)
    }

    static let page = """
    Paper Lanterns - made-up words for a test
    Capo 2
    Tuning: E A D G B E
    E A D G B E

    Intro: G D Em C

    [Verse 1]
    G              D
    lantern lantern on the wall
    Em             C
    paper paper after all
    [Chorus]
    | C | G | Am7 D | G |
    turn around and round we go

    [Verse 2]
    another line without a chord

    CHORUS x2
    [Bridge: someone's name]
    Em C Em D
    [Verse 3]
    G              D
    Em             C
    Chorus:
    | C | G | Am7 D | G |
    """

    func testAPage() {
        let r = ChordText.read(Self.page)
        XCTAssertEqual(r.parts.map(\.name), ["Intro", "Verse", "Chorus", "Bridge"])
        XCTAssertEqual(r.parts.map(\.boxes.count), [4, 4, 5, 4])
        XCTAssertEqual(r.order, [0, 1, 2, 1, 2, 2, 3, 1, 2])
        XCTAssertEqual(r.capo, 2)
        XCTAssertEqual(r.linesLeftOut, 7)
        XCTAssertEqual(r.chords, 17)
        XCTAssertEqual(r.summary, "17 chords read. 7 lines of words were left out and not kept. Verse 2 had no chords written, so it plays the earlier ones.")

        var sheet = ChordSheet()
        sheet.add(r, to: "1")
        XCTAssertEqual(sheet.parts.map(\.name), ["Intro", "Verse", "Chorus", "Bridge"])
        XCTAssertEqual(sheet.order.compactMap { sheet.part($0)?.name }, ["Intro", "Verse", "Chorus", "Verse", "Chorus", "Chorus", "Bridge", "Verse", "Chorus"])
        XCTAssertNil(sheet.problem)
    }

    /// The words of a pasted page are nowhere in what is kept: not in the boxes, the names, the message or the file.
    func testNoWordIsKept() throws {
        let r = ChordText.read(Self.page)
        var sheet = ChordSheet()
        sheet.add(r, to: "1")
        var progress = AppProgress()
        progress.finishChordSong("a", sheet: sheet, way: .broken)
        let kept = String(decoding: try ProgressStore.encodeBackup(progress), as: UTF8.self) + r.summary + "\(r)" + "\(sheet)"
        for word in ["lantern", "Lantern", "paper", "wall", "around", "without", "someone", "made-up", "turn"] { XCTAssertFalse(kept.contains(word), word) }
    }

    func testHeadings() {
        func h(_ s: String) -> String? { ChordText.heading(s).map { "\($0.name)|\($0.times)|\($0.rest)" } }
        XCTAssertEqual(h("[Chorus]"), "Chorus|1|")
        XCTAssertEqual(h("Chorus:"), "Chorus|1|")
        XCTAssertEqual(h("CHORUS"), "Chorus|1|")
        XCTAssertEqual(h("[Verse 2]"), "Verse 2|1|")
        XCTAssertEqual(h("Pre-Chorus"), "Pre-chorus|1|")
        XCTAssertEqual(h("[Chorus x3]"), "Chorus|3|")
        XCTAssertEqual(h("Chorus: x2"), "Chorus|2|")
        XCTAssertEqual(h("Intro: G D"), "Intro|1|G D")
        XCTAssertEqual(h("[Outro]"), "Ending|1|")
        XCTAssertEqual(h("[Guitar Solo]"), "Solo|1|")
        XCTAssertEqual(h("[Something else]"), "Part|1|")
        XCTAssertNil(h("[G]"))
        XCTAssertNil(h("Verses of old were long"))
        XCTAssertNil(h("Bridge over the made-up water"))
        XCTAssertNil(h("Breaking down"))
        XCTAssertNil(h("Tuning: E A D G B E"))
        XCTAssertNil(h("G D Em C"))
    }

    func testCapoAndTuning() {
        XCTAssertEqual(ChordText.capo("Capo 2"), 2)
        XCTAssertEqual(ChordText.capo("CAPO: 3rd fret"), 3)
        XCTAssertEqual(ChordText.capo("(capo on 7)"), 7)
        XCTAssertNil(ChordText.capo("No capo"))
        XCTAssertNil(ChordText.capo("Capo 0"))
        XCTAssertNil(ChordText.capo("Escapo 2"))
        XCTAssertTrue(ChordText.isTuning("e-a-d-g-b-e"))
        XCTAssertFalse(ChordText.isTuning("E A D G"))
        XCTAssertTrue(ChordText.read("Tuning: E A D G B E").isEmpty)
        XCTAssertTrue(ChordText.read("E|--0--2--3--|").isEmpty)
    }

    func testAddingToThePage() {
        // Chords without a heading go where the learner is, after what is there.
        var sheet = ChordSheet()
        sheet.add(ChordText.read("G D Em C", typed: true), to: "1")
        sheet.add(ChordText.read("G D"), to: "1")
        XCTAssertEqual(sheet.parts.map(\.boxes.count), [6])
        // A page with parts comes after them, with names of its own.
        sheet.add(ChordText.read("[Verse]\nAm F\n[Chorus]\nC G"), to: "1")
        XCTAssertEqual(sheet.parts.map(\.name), ["Verse", "Verse 2", "Chorus"])
        XCTAssertEqual(sheet.order.count, 3)
        XCTAssertNil(sheet.problem)
        sheet.removePart("1")
        XCTAssertEqual(sheet.order.count, 2)
        // Two verses with other chords are two parts; the same chords are one.
        XCTAssertEqual(ChordText.read("[Verse 1]\nG D\n[Verse 2]\nG C").parts.map(\.name), ["Verse 1", "Verse 2"])
        XCTAssertEqual(ChordText.read("[Verse 1]\nG D\n[Verse 2]\nG D").parts.map(\.name), ["Verse"])
    }

    func testLimitsAreKind() {
        let long = ChordText.read(String(repeating: "C G Am F\n", count: 5000))
        XCTAssertTrue(long.cutShort)
        XCTAssertLessThanOrEqual(long.chords, ChordSheet.mostBars * 2)
        var sheet = ChordSheet()
        sheet.add(long, to: "1")
        XCTAssertEqual(sheet.problem?.hasPrefix("This is 400 bars. The app takes up to 200"), true)
        XCTAssertLessThanOrEqual(ChordText.read("C x16 x16 x16 x16 x16 x16").chords, ChordSheet.mostBars * 2)
        XCTAssertLessThanOrEqual(ChordText.read("|: C :| x16 x16 x16 x16 x16 x16 x16").chords, ChordSheet.mostBars * 2)
    }

    /// Whatever is pasted, nothing crashes, and what comes out can be put on the page and saved.
    func testRandomTextNeverCrashes() throws {
        var rng = SeededGenerator(seed: 24)
        let bits = ["C", "G", "b", "#", "♯", "♭", "m", "maj", "7", "/", "|", ":", "%", "x2", "x", "[", "]", "(", ")", " ", " ", " ", "\n", "\n", "\t", "sus", "add9", "Chorus", "Verse", "Capo", "2",
                    "é", "👍🏽", "\u{0}", "\u{200D}", "word", "-", ".", "N.C.", "Δ", "°", "ø", "+", ",", "\r\n", "999999999999999999999", "=", "§", "/G", "|:", ":|", "*"]
        for i in 0..<600 {
            let text = (0..<Int(rng.next() % 60)).map { _ in rng.pick(bits) }.joined()
            for typed in [false, true] {
                let r = ChordText.read(text, beats: ChordSheet.Beats.allCases[i % 3], typed: typed)
                _ = r.summary
                var sheet = ChordSheet(beats: ChordSheet.Beats.allCases[i % 3])
                sheet.add(r, to: "1")
                sheet.move(by: i % 13 - 6)
                let back = try JSONDecoder().decode(ChordSheet.self, from: JSONEncoder().encode(sheet))
                XCTAssertEqual(back, sheet, text)
                if sheet.problem == nil, sheet.barCount < 40 { XCTAssertNotNil(sheet.preview(ChordWay.allCases[i % 7]), text) }
            }
        }
    }
}
