import Foundation

/// One path through what the app teaches at the piano (docs/technique/ONE-PATH.md): the lessons in one order, and with
/// each the touch lesson, the warm-up and the song that belong to it. It only names and links. Nothing is locked, no
/// lesson moves, and nothing is saved for it. The order is a draft of our own: no teacher has checked it.
public struct OnePath: Sendable {
    /// A place a line can open with one tap.
    public enum Stop: Hashable, Sendable {
        case lesson(String), touch(TouchLesson.Kind), song(String)
        /// By `WarmUpRung.number`.
        case warmUp(Int)
    }

    /// A lesson and what belongs to it.
    public struct Step: Hashable, Sendable {
        public let lesson: String
        public let touch: [TouchLesson.Kind]
        /// The first is on the path; the others only say that they come from this lesson.
        public let warmUps: [Int]
        public let song: String?
        init(_ lesson: String, touch: [TouchLesson.Kind] = [], warmUps: [Int] = [], song: String? = nil) {
            self.lesson = lesson; self.touch = touch; self.warmUps = warmUps; self.song = song
        }
    }

    /// Lessons that go together, and the levels its songs may have. The name is for us, never on a screen.
    public struct Stage: Hashable, Sendable {
        public let name: String
        public let levels: ClosedRange<Int>
        public let steps: [Step]
    }

    // MARK: The table

    public static let stages: [Stage] = [
        Stage(name: "Before all", levels: 1...1, steps: [
            Step("p4.4"), Step("p1.1"), Step("p1.2"), Step("b1.1"), Step("b1.2"), Step("b1.3"),
        ]),
        Stage(name: "Five keys", levels: 1...1, steps: [
            Step("p6.1", touch: [.even], warmUps: [1, 3], song: "first-spark"),
            Step("p6.2", song: "ode-to-joy"),
        ]),
        Stage(name: "The thumb, and moving", levels: 1...3, steps: [
            Step("p2.1", warmUps: [4]),
            // It asks for the C major scale, so it follows the thumb.
            Step("p4.1", touch: [.joined, .short], song: "amazing-grace"),
            Step("p2.2", warmUps: [7], song: "minuet-in-g"),
            Step("p9.1", warmUps: [5, 11, 14]),
            Step("p2.3", song: "greensleeves"),
            // Its third rule, long fingers on black keys, is what the warm-up plays.
            Step("p2.5", warmUps: [10]),
        ]),
        Stage(name: "Chords", levels: 2...3, steps: [
            Step("p3.1", song: "gravel-road"),
            Step("p6.3", touch: [.together], song: "tidewater-lantern"),
            Step("p3.2", warmUps: [6], song: "three-keys-to-the-beach"),
            Step("p3.3"),
            Step("p5.1"),
            Step("p5.2", song: "auld-lang-syne"),
            Step("p5.4"),
            Step("p5.3"),
        ]),
        Stage(name: "Two different hands", levels: 2...3, steps: [
            Step("p4.2", touch: [.tune, .louder], song: "brahms-lullaby"),
            Step("p8.1"),
            Step("p8.2"),
            Step("p7.1", song: "canon-in-d"),
            Step("p7.2"),
            Step("p8.3", song: "morning-prayer"),
            Step("p5.5", song: "neon-pinwheel-boogie"),
        ]),
        Stage(name: "Pedal and broken chords", levels: 3...4, steps: [
            Step("p4.3", touch: [.pedal], song: "gymnopedie-1"),
            Step("p4.5", song: "old-french-song"),
            Step("p3.4", song: "prelude-in-c"),
            Step("p7.6", warmUps: [17]),
        ]),
        Stage(name: "Further and faster", levels: 4...4, steps: [
            Step("p9.2", warmUps: [9, 13]),
            Step("p2.4"),
            Step("p9.3", warmUps: [12, 15, 16], song: "pachelbel-canon-in-d"),
            Step("p9.4"),
            Step("p7.3", song: "bizet-habanera"),
            Step("p7.5"),
            Step("p7.4", song: "burgmuller-arabesque"),
            Step("p9.5", warmUps: [18], song: "minuet-in-g-complete"),
        ]),
    ]

    /// Named in the table and being made on other branches, with their draft titles. The path passes over them until they
    /// are there; the tests fail when one of them has come and still stands here.
    public static let coming: [Stop: String] = [
        .lesson("p8.1"): "Where a phrase begins, peaks and ends",
        .lesson("p8.2"): "Grow to the peak, then fade",
        .lesson("p8.3"): "A shaped tune over a soft left hand",
        .lesson("p9.1"): "A scale in opposite directions",
        .lesson("p9.2"): "Two octaves with one hand",
        .lesson("p9.3"): "Both hands the same way",
        .lesson("p9.4"): "Two minor scales",
        .lesson("p9.5"): "Even first, then a little faster",
        .warmUp(13): "Two octaves, one hand, two keys a beat",
        .warmUp(14): "Opposite directions, two keys a beat",
        .warmUp(15): "Two octaves, both hands, two keys a beat",
        .warmUp(16): "Both hands in G, A minor and D minor",
        .warmUp(17): "An arpeggio over two octaves, one hand",
        .warmUp(18): "Two octaves, one hand, a little faster",
    ]

    public static var comingWarmUps: [Int] { coming.keys.compactMap { if case .warmUp(let n) = $0 { return n } else { return nil } }.sorted() }

    // MARK: This app's path

    /// The steps whose lessons this app has, each with only what the app has.
    public let steps: [Step]
    private let titles: [Stop: String]

    /// `coming`: also what is still being made, for reading the whole path before it is there. Never in the app.
    public init(pack: ContentPack, touch: [TouchLesson], coming: Bool = false) {
        var titles: [Stop: String] = coming ? OnePath.coming : [:]
        for l in pack.lessons { titles[.lesson(l.id)] = l.title }
        for s in pack.songs { titles[.song(s.id)] = s.title }
        for t in touch { titles[.touch(t.kind)] = t.title }
        for r in WarmUpRung.all { titles[.warmUp(r.number)] = r.title }
        self.titles = titles
        steps = OnePath.stages.flatMap(\.steps).filter { titles[.lesson($0.lesson)] != nil }.map { s in
            Step(s.lesson, touch: s.touch.filter { titles[.touch($0)] != nil }, warmUps: s.warmUps.filter { titles[.warmUp($0)] != nil },
                 song: s.song.flatMap { titles[.song($0)] == nil ? nil : $0 })
        }
    }

    /// Where a lesson's line leads: to what belongs to it and has not been tried yet (touch, warm-up, song), and then to
    /// the next lesson that is not finished: one further on, or else the first one left out before. Nil when every other
    /// lesson is finished, and for a lesson that is not on the path (music theory). For a lesson, tried means finished.
    public func next(after lesson: String, tried: (Stop) -> Bool = { _ in false }) -> Stop? {
        guard let i = steps.firstIndex(where: { $0.lesson == lesson }) else { return nil }
        let s = steps[i]
        let own = s.touch.map(Stop.touch) + s.warmUps.prefix(1).map(Stop.warmUp) + (s.song.map { [Stop.song($0)] } ?? [])
        let others = (steps[(i + 1)...] + steps[..<i]).map { Stop.lesson($0.lesson) }
        return own.first { !tried($0) } ?? others.first { !tried($0) }
    }

    /// The lesson a touch lesson comes from.
    public func lesson(of kind: TouchLesson.Kind) -> String? { steps.first { $0.touch.contains(kind) }?.lesson }
    /// The lesson a warm-up comes from. Two warm-ups are touch lessons, and share theirs.
    public func lesson(of rung: WarmUpRung) -> String? {
        if let kind = rung.touchLesson.flatMap(TouchLesson.Kind.init(rawValue:)) { return lesson(of: kind) }
        return steps.first { $0.warmUps.contains(rung.number) }?.lesson
    }

    // MARK: The words

    /// The line at the end of a lesson: "Next on this path: the lesson “A minor”". Nil for a lesson that is not on the path.
    public func line(after lesson: String, tried: (Stop) -> Bool = { _ in false }) -> String? {
        guard steps.contains(where: { $0.lesson == lesson }) else { return nil }
        guard let stop = next(after: lesson, tried: tried) else { return OnePath.end }
        return "Next on this path: \(name(of: stop))"
    }
    /// When every other lesson is finished. It opens nothing.
    public static let end = "This path ends here. Keep playing the songs you like."

    /// The line on a touch lesson and under a warm-up.
    public func line(from lesson: String) -> String { "This comes from \(name(of: .lesson(lesson)))" }

    private func name(of stop: Stop) -> String {
        let kind: String
        switch stop {
        case .lesson: kind = "lesson"
        case .touch: kind = "touch lesson"
        case .warmUp: kind = "warm-up"
        case .song: kind = "song"
        }
        return "the \(kind) “\(titles[stop] ?? "")”"
    }
}

extension AppProgress {
    /// Whether something on the path has been tried (a lesson: finished), for the line's sake. It is no grade, and it is worked out from what is
    /// saved anyway. A warm-up the learner skipped, or that was too easy from the start, is not asked for again.
    public func hasTried(_ stop: OnePath.Stop) -> Bool {
        switch stop {
        case .lesson(let id): return lessons[id]?.completed == true
        case .touch(let kind): return (touch["touch.\(kind.rawValue)"]?.times ?? 0) > 0
        case .song(let id): return songs[id]?.lastPracticed != nil
        case .warmUp(let n):
            guard let r = WarmUpRung.all.first(where: { $0.number == n }) else { return true }
            if n < (wholeLesson.firstRung ?? 1) || wholeLesson.isDone(r) { return true }
            guard let p = wholeLesson.rungs[r.id] else { return false }
            return p.isSkipped || p.came > 0 || p.hasLooked || !p.days.isEmpty || !p.sure.isEmpty
        }
    }
}
