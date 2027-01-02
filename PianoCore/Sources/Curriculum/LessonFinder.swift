import Foundation

/// Finds a lesson at the piano or of music theory, a touch lesson or a warm-up by words of its name or of what it is about
/// (docs/UX-PLAN.md, "Easier screens"). For the search on the Theory page, and for a search on Songs that no song matches.
///
/// Every word has to be there, each as the beginning of a word, in any order, in capitals or not. A name counts most, then
/// what the lesson is filed under, then its one-sentence summary. Only when none of those has all the words is the text of
/// the lessons looked through.
public struct LessonFinder: Sendable {
    public enum Found: Hashable, Identifiable, Sendable {
        case lesson(Lesson), touch(TouchLesson), warmUp(WarmUpRung)

        public var id: String {
            switch self {
            case .lesson(let l): return "lesson.\(l.id)"
            case .touch(let t): return t.id
            case .warmUp(let r): return "warmUp.\(r.id)"
            }
        }
        public var title: String {
            switch self {
            case .lesson(let l): return l.title
            case .touch(let t): return t.title
            case .warmUp(let r): return r.title
            }
        }
    }

    private struct Entry: Sendable {
        let found: Found
        /// "Lesson · At the piano, Scales and fingering".
        let line: String
        let title, filed, summary, text: [String]
    }
    private let entries: [Entry]

    public init(pack: ContentPack, touch: [TouchLesson]) {
        let skills = Dictionary(pack.skills.map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
        let lessons = pack.units.flatMap { unit in
            unit.lessons.map { l in
                Entry(found: .lesson(l), line: "Lesson · \(unit.track.tabTitle), \(unit.title)", title: Self.words(l.title),
                      filed: Self.words(([unit.title, Self.otherNames["lesson.\(l.id)"] ?? ""] + l.skillIds.compactMap { skills[$0] }).joined(separator: " ")),
                      summary: Self.words(l.summary),
                      text: Self.words(l.blocks.flatMap { [$0.text ?? ""] + ($0.items ?? []) + ($0.chordLabels ?? []) }.joined(separator: " ")))
            }
        }
        let touches = touch.map { t in
            Entry(found: .touch(t), line: "Touch lesson · \(Track.pianoTechnique.tabTitle)", title: Self.words(t.title), filed: Self.words("touch \(Self.otherNames[t.id] ?? "")"),
                  summary: Self.words(t.line), text: Self.words(t.turns.map { "\($0.how) \($0.play)" }.joined(separator: " ")))
        }
        // The two that are touch lessons themselves are found as those.
        let warmUps = WarmUpRung.all.filter { $0.touchLesson == nil }.map { r in
            Entry(found: .warmUp(r), line: "Warm-up \(r.number)", title: Self.words(r.title), filed: Self.words("warm-up warmup \(r.number)"), summary: [], text: [])
        }
        entries = lessons + touches + warmUps
    }

    /// Where it is: "Lesson · At the piano, Scales and fingering", "Warm-up 4".
    public func line(of found: Found) -> String { entries.first { $0.found.id == found.id }?.line ?? "" }

    /// What the words find, the best first. Nothing for no words.
    public func find(_ query: String) -> [Found] {
        let all = Self.words(query)
        // "The lesson about pedal" looks for the pedal, and "the" alone for "the".
        let telling = all.filter { !Self.idle.contains($0) }
        let wanted = telling.isEmpty ? all : telling
        guard !wanted.isEmpty else { return [] }
        let near = entries.enumerated().compactMap { i, e -> (rank: Int, place: Int, found: Found)? in
            var rank = 0
            for w in wanted {
                if Self.has(w, e.title) { continue }
                if Self.has(w, e.filed) { rank = max(rank, 1) } else if Self.has(w, e.summary) { rank = max(rank, 2) } else { return nil }
            }
            return (rank, i, e.found)
        }
        if !near.isEmpty { return near.sorted { ($0.rank, $0.place) < ($1.rank, $1.place) }.map(\.found) }
        return entries.filter { e in wanted.allSatisfy { w in [e.title, e.filed, e.summary, e.text].contains { Self.has(w, $0) } } }.map(\.found)
    }

    /// What a teacher or a book may call it, where the lesson's own name is plainer.
    static let otherNames = ["touch.joined": "legato", "touch.short": "staccato", "touch.louder": "crescendo diminuendo dynamics", "touch.tune": "voicing balance melody",
                             "touch.even": "evenness", "lesson.p8.2": "crescendo diminuendo", "lesson.p1.1": "posture bench", "lesson.p4.5": "repeated notes",
                             // Moving the hand or passing the thumb: a learner may type either word.
                             "lesson.p2.6": "move hand pass thumb crossing", "lesson.p2.7": "move hand pass thumb crossing", "lesson.p2.8": "move hand pass thumb crossing"]

    /// Words that say nothing about what is looked for.
    private static let idle: Set<String> = ["a", "an", "the", "of", "in", "on", "to", "and", "with", "for", "about", "how", "lesson", "lessons"]

    /// A word of the query begins one of the text, or the text has it without its "s": "scales" finds "scale".
    private static func has(_ word: String, _ text: [String]) -> Bool {
        if text.contains(where: { $0.hasPrefix(word) }) { return true }
        guard word.count > 3, word.hasSuffix("s") else { return false }
        return text.contains(String(word.dropLast()))
    }

    /// Small letters without accents, apart at everything that is no letter or number: "Warm-up" is "warm" and "up". A flat
    /// or a sharp is a word: "B♭" is "b" and "flat".
    static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .replacingOccurrences(of: "♭", with: " flat ").replacingOccurrences(of: "♯", with: " sharp ").replacingOccurrences(of: "#", with: " sharp ")
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
