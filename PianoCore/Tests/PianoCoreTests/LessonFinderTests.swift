import XCTest
@testable import Curriculum

/// The search for a lesson, a touch lesson or a warm-up by its words.
final class LessonFinderTests: XCTestCase {
    private static let content = Result { (ContentPack.loadBundled(), try TouchPack.load().lessons) }
    private func finder() throws -> LessonFinder { let (pack, touch) = try Self.content.get(); return LessonFinder(pack: pack, touch: touch) }

    func testEveryLessonIsFoundByItsNameAndComesFirst() throws {
        let (pack, touch) = try Self.content.get(), finder = try finder()
        for l in pack.lessons { XCTAssertEqual(finder.find(l.title).first { $0.title == l.title }?.id, "lesson.\(l.id)", l.title) }
        for l in pack.lessons { XCTAssertTrue(finder.find(l.title).prefix(3).contains { $0.id == "lesson.\(l.id)" }, l.title) }
        for t in touch { XCTAssertTrue(finder.find(t.title).prefix(3).contains { $0.id == t.id }, t.title) }
        for r in WarmUpRung.all where r.touchLesson == nil { XCTAssertTrue(finder.find(r.title).contains { $0.id == "warmUp.\(r.id)" }, r.title) }
    }

    func testWhatALearnerMightType() throws {
        let finder = try finder()
        func first(_ words: String) -> [String] { finder.find(words).map(\.title) }
        // Capitals, accents, part of a word and the order of the words do not matter.
        for words in ["legato", "LEGATO", "Lega", "joining legato", "the lesson about legato", "légato"] {
            XCTAssertEqual(first(words).first, "Legato: joining the notes", words)
        }
        XCTAssertEqual(first("thumb").first, "C major and the thumb crossing")
        XCTAssertTrue(first("pedal").prefix(2).contains("The right pedal"))
        XCTAssertTrue(first("pedal").contains("The pedal"), "the touch lesson too")
        XCTAssertTrue(first("scales").contains("The C major scale"), "the warm-up is called a scale")
        XCTAssertTrue(first("b flat major").contains("A, E and B♭ major"))
        XCTAssertTrue(first("warm up").count >= 17)
        XCTAssertEqual(first("warm-up 6b"), [WarmUpRung(kind: .brokenChord).title])
        // In no name and no summary, but in the text of a lesson.
        XCTAssertFalse(first("metronome").isEmpty)
        // A teacher's words for what the app says more plainly.
        XCTAssertEqual(first("staccato").first, "Short and light")
        XCTAssertEqual(first("crescendo").first, "Grow to the peak, then fade")
        XCTAssertEqual(first("posture").first, "Sitting and hand shape")
        for nothing in ["", "   ", "-", "zzz", "legato zzz"] { XCTAssertEqual(finder.find(nothing), [], nothing) }
        XCTAssertFalse(first("the").isEmpty)
    }

    /// The lessons about when to move the hand and when to pass the thumb (P2), by the words a learner would try.
    func testTheLessonsAboutMovingTheHandAreFound() throws {
        let (pack, _) = try Self.content.get(), finder = try finder()
        for id in ["p2.6", "p2.7", "p2.8"] {
            guard let lesson = pack.lesson(id) else { continue } // Made on a branch of its own.
            for words in ["thumb", "move"] { XCTAssertTrue(finder.find(words).contains { $0.id == "lesson.\(id)" }, "\(words): \(lesson.title)") }
        }
    }

    func testEveryOtherNameBelongsToSomething() throws {
        let (pack, touch) = try Self.content.get(), all = Set(pack.lessons.map { "lesson.\($0.id)" } + touch.map(\.id))
        // The three about moving the hand come together, from a branch of their own: all of them are there, or none yet.
        let moving = pack.lesson("p2.6") == nil && pack.lesson("p2.7") == nil && pack.lesson("p2.8") == nil ? ["lesson.p2.6", "lesson.p2.7", "lesson.p2.8"] : []
        for id in LessonFinder.otherNames.keys where !moving.contains(id) { XCTAssertTrue(all.contains(id), id) }
    }

    func testEachSaysWhereItIs() throws {
        let finder = try finder()
        XCTAssertEqual(finder.find("legato").first.map(finder.line), "Lesson · At the piano, Touch, balance and pedal")
        XCTAssertEqual(finder.find("warm-up 6b").first.map(finder.line), "Warm-up 6b")
        XCTAssertTrue(finder.find("tune on top").map(finder.line).contains("Touch lesson · At the piano"))
        for words in ["the", "warm up", "chord"] {
            let all = finder.find(words)
            XCTAssertEqual(Set(all.map(\.id)).count, all.count, words)
            for found in all { XCTAssertFalse(finder.line(of: found).isEmpty, found.title) }
        }
    }
}
