import XCTest
@testable import Curriculum

/// The Learn page's words and what it says comes next.
final class LearnPageTests: XCTestCase {
    private static let content = Result { (ContentPack.loadBundled(), try TouchPack.load().lessons) }

    func testAGroupOnOneLine() {
        func line(_ count: Int, _ finished: Int, _ next: String?) -> String { LearnPage.line(UnitOverview(count: count, finished: finished), next: next) }
        XCTAssertEqual(line(8, 0, "C major"), "8 lessons · first: C major")
        XCTAssertEqual(line(8, 5, "Stay or move"), "5 of 8 finished · next: Stay or move")
        XCTAssertEqual(line(3, 3, nil), "All 3 finished")
        XCTAssertEqual(line(1, 0, "Pedal"), "1 lesson: Pedal")
        XCTAssertEqual(line(1, 1, nil), "Finished")
        XCTAssertEqual(line(0, 0, nil), "No lessons")
        XCTAssertEqual(LearnPage.heading(UnitOverview(count: 44, finished: 0)), "44 lessons")
        XCTAssertEqual(LearnPage.heading(UnitOverview(count: 44, finished: 5)), "44 lessons · 5 finished")
        XCTAssertEqual(LearnPage.heading(UnitOverview(count: 1, finished: 0)), "1 lesson")
    }

    /// Going through every group in any order, its line always names the first lesson still open, and every lesson has its turn.
    func testEveryLessonHasItsTurnOnItsGroupsLine() throws {
        let (pack, _) = try Self.content.get()
        for unit in pack.units {
            var finished: Set<String> = [], seen: [String] = []
            while let next = unit.nextLesson(finished: { finished.contains($0) }) {
                let overview = pack.overview(of: unit) { finished.contains($0) }
                XCTAssertTrue(LearnPage.line(overview, next: next.title).hasSuffix(next.title), next.title)
                seen.append(next.id); finished.insert(next.id)
            }
            XCTAssertEqual(seen, unit.lessons.map(\.id), unit.title)
            XCTAssertTrue(LearnPage.line(pack.overview(of: unit) { finished.contains($0) }, next: nil).lowercased().hasSuffix("finished"))
        }
    }

    func testWhatComesNext() throws {
        let (pack, touch) = try Self.content.get()
        var p = AppProgress()
        var next = LearnPage.next(pack: pack, touch: touch, progress: p)
        XCTAssertEqual(next.lesson?.id, pack.units(in: .pianoTechnique).first?.lessons.first?.id)
        XCTAssertEqual(next.touch?.id, touch.first?.id)
        XCTAssertEqual(next.warmUp, p.wholeLesson.nextRung(touch: true))

        // Every lesson at the piano finished: music theory goes on.
        func finish(_ lessons: [Lesson]) { for l in lessons { var done = LessonProgress(); done.completed = true; p.lessons[l.id] = done } }
        finish(pack.units(in: .pianoTechnique).flatMap(\.lessons))
        next = LearnPage.next(pack: pack, touch: touch, progress: p)
        XCTAssertEqual(next.lesson?.id, pack.units(in: .musicTheory).first?.lessons.first?.id)

        // The warm-ups' own line says the same one.
        XCTAssertEqual(LearnPage.line(p.wholeLesson, touch: true), "Next: Five keys, joined")
        p.wholeLesson.rungs[WarmUpRung.all[0].id, default: .init()].days = (0..<WarmUpRung.all[0].days).map { "2026-12-0\($0 + 1)" }
        XCTAssertEqual(LearnPage.line(p.wholeLesson, touch: true), "1 done · next: Short and light")

        // The touch lesson that is the next warm-up is not said twice.
        for rung in WarmUpRung.all.prefix(while: { $0.touchLesson == nil }) { p.wholeLesson.rungs[rung.id, default: .init()].isSkipped = true }
        let kind = try XCTUnwrap(p.wholeLesson.nextRung(touch: true)?.touchLesson)
        for lesson in touch.prefix(while: { $0.kind.rawValue != kind }) { p.touch[lesson.id] = TouchProgress(times: 1) }
        next = LearnPage.next(pack: pack, touch: touch, progress: p)
        XCTAssertEqual(next.warmUp?.touchLesson, kind)
        XCTAssertNotEqual(next.touch?.kind.rawValue, kind)
        XCTAssertNotNil(next.touch)

        // Nothing left: no card.
        finish(pack.units.flatMap(\.lessons))
        for lesson in touch { p.touch[lesson.id] = TouchProgress(times: 1) }
        for rung in WarmUpRung.all { p.wholeLesson.rungs[rung.id, default: .init()].isSkipped = true }
        XCTAssertTrue(LearnPage.next(pack: pack, touch: touch, progress: p).isEmpty)
        XCTAssertEqual(LearnPage.line(p.wholeLesson, touch: true), "Any of them, to play again")
    }

    // MARK: The old name

    /// Nothing the learner reads still sends them to a page called Theory. "Music theory" is the name of a group of lessons.
    func testNoSentenceSendsTheLearnerToTheory() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
        var read = 0
        for folder in ["App/PianoTutor", "PianoCore/Sources/Curriculum", "PianoCore/Sources/PracticeEngine"] {
            let files = try XCTUnwrap(FileManager.default.enumerator(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil))
            for case let file as URL in files where ["swift", "json"].contains(file.pathExtension) {
                read += 1
                for (n, line) in try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                    for words in Self.quoted(String(line)) where words != LearnPage.oldName {
                        XCTAssertFalse(Self.namesThePage(words), "\(file.lastPathComponent):\(n + 1): \(words)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(read, 100)
        // The check itself finds what it looks for, and only that.
        for bad in ["From the Theory page", "It is under Theory, At the piano", "Theory", "Open the theory tab.", "under Theory."] { XCTAssertTrue(Self.namesThePage(bad), bad) }
        for good in ["Music theory", ", in Music theory", "\\(Theory.keyName(fifths: 1)) warm-up", "musicTheory", "theory:touch", "the theory of chords"] { XCTAssertFalse(Self.namesThePage(good), good) }
    }

    private static func namesThePage(_ words: String) -> Bool {
        words.range(of: #"\bTheory\b(?!\.[a-zA-Z])"#, options: .regularExpression) != nil
            || words.range(of: #"\btheory (page|tab|screen|section)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The words between quotation marks of a line of code, comments left out.
    private static func quoted(_ line: String) -> [String] {
        let code = line.trimmingCharacters(in: .whitespaces)
        guard !code.hasPrefix("//"), code.contains("heory") else { return [] }
        let parts = code.replacingOccurrences(of: "\\\"", with: "\u{1}").components(separatedBy: "\"")
        return parts.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
    }
}
