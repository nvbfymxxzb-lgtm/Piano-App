import Foundation
import MusicModel
import PracticeEngine
import TheoryKit

/// What the practice plan's page says about each step (docs/design/practice-pages, design A), and the bars of music it
/// shows. Words only: what a plan holds and how its steps are credited are `SessionPlan` and `GuidedLesson`.
public struct PlanWords: Hashable, Sendable {
    /// "Review", "Warm up", "Focus", "Check".
    public let stage: String
    /// "When the Saints Go Marching In", "C major", "Bars 10–11", "The same bars, without help".
    public let heading: String
    /// "Right hand, in time at 80%", "The scale, then C and G chords".
    public let line: String

    public init(_ item: SessionPlan.Item, song: SongEntry) {
        let place = item.step.map { Self.bars($0, in: song.score) }, how = item.step.map { Self.how($0) }
        switch item.kind {
        case .review:
            stage = "Review"
            heading = song.title
            line = [place, item.step.map { Self.hand($0.hand) }, how].compactMap { $0 }.joined(separator: ", ")
        case .warmUp:
            stage = "Warm up"
            let first = song.score.measures.first
            heading = Theory.keyName(fifths: first?.keyFifths ?? 0, minor: first?.minor ?? false)
            var names: [String] = []
            for chord in WarmUp.chords(for: song) where !names.contains(chord.symbol) { names.append(chord.symbol) }
            line = "The scale, then \(names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1] : names.joined()) chords"
        case .focus:
            stage = "Focus"
            heading = place ?? song.title
            line = [item.step.map { Self.hand($0.hand).capitalizedFirst }, how].compactMap { $0 }.joined(separator: ", ")
        case .check:
            stage = "Check"
            heading = "The same bars, without help"
            line = "Hand guide and note names hidden"
        case .reflect:
            stage = "Recap"
            heading = item.title
            line = item.detail
        }
    }

    /// "Bars 10–11", "Bar 4", "The whole piece".
    public static func bars(_ step: LearningStep, in score: Score) -> String {
        let last = score.measures.count - 1
        guard score.measures.indices.contains(step.firstMeasure), score.measures.indices.contains(step.lastMeasure) else { return step.title }
        if step.firstMeasure == 0, step.lastMeasure == last, last > 0 { return "The whole piece" }
        let a = score.measures[step.firstMeasure].number, b = score.measures[step.lastMeasure].number
        return a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
    }

    /// "Bars 10–11, both hands".
    public static func passage(_ step: LearningStep, in score: Score) -> String { "\(bars(step, in: score)), \(hand(step.hand))" }

    public static func hand(_ hand: HandSelection) -> String {
        switch hand {
        case .both: return "both hands"
        case .left: return "left hand"
        case .right: return "right hand"
        }
    }

    private static func how(_ step: LearningStep) -> String {
        guard step.mode == .rhythm else { return "at your own pace" }
        return step.tempoPercent == 100 ? "in time at full speed" : "in time at \(step.tempoPercent)%"
    }

    /// Under the big button: "First, a 2-minute review", then "Step 3: focus on these bars".
    public static func upNext(_ item: SessionPlan.Item, in lesson: GuidedLesson) -> String {
        let step = (lesson.steps.firstIndex(of: item) ?? 0) + 1
        if step == 1, lesson.attemptedCount == 0 {
            switch item.kind {
            case .review: return "First, a \(item.minutes)-minute review"
            case .warmUp: return "First, a \(item.minutes)-minute warm-up"
            default: break
            }
        }
        switch item.kind {
        case .review: return "Step \(step): a short review"
        case .warmUp: return "Step \(step): warm up"
        case .focus: return "Step \(step): focus on these bars"
        case .check: return "Step \(step): the check, without help"
        case .reflect: return item.title
        }
    }

    /// The planned minutes of the steps still to do: neither finished nor skipped.
    public static func minutesLeft(in lesson: GuidedLesson) -> Int {
        lesson.steps.filter { !lesson.completed($0) && !lesson.skipped.contains($0.id) }.reduce(0) { $0 + $1.minutes }
    }
}

/// The start of a step's music, cut to what one line of the plan's music panel can hold.
public struct PlanMusic: Hashable, Sendable {
    /// Ready for the notation page.
    public let xml: String
    /// The size to ask for: as large as is likely to stay on one line and inside the panel, so the page seldom has to draw twice.
    public let zoom: Double
    public let bars: Int
    public let ofBars: Int
    /// "The first 3 bars of 16" when the passage is longer than what is drawn; nil when all of it shows.
    public var cutLine: String? { bars < ofBars ? "The first \(bars == 1 ? "bar" : "\(bars) bars") of \(ofBars)" : nil }

    /// `score`: with the finger numbers the song's page shows (`SongEntry.numberedScore`), so the learner sees the same ones here.
    /// `width` and `height`: the panel's, in points. `zooms`: the smallest and the largest the notes may be drawn. As many bars as fit
    /// at the smallest; at least one bar always.
    public init?(_ step: LearningStep, in score: Score, width: Double, height: Double, zooms: ClosedRange<Double>) {
        guard score.measures.indices.contains(step.firstMeasure), score.measures.indices.contains(step.lastMeasure),
              step.firstMeasure <= step.lastMeasure, width > 0 else { return nil }
        let notes = score.notes.filter { step.hand == .both || $0.hand == (step.hand == .right ? .right : .left) }
        let byBar = Dictionary(grouping: notes) { $0.measureIndex }
        var last = step.firstMeasure
        var used = Self.start(score.measures[last]) + Self.width(byBar[last] ?? [])
        while last < step.lastMeasure {
            let more = used + Self.width(byBar[last + 1] ?? [])
            // The widths below are a little generous, so a bar that misses by that little still fits.
            if more * zooms.lowerBound > width * 1.06 { break }
            used = more
            last += 1
        }
        let shown = step.firstMeasure...last
        var cut = score
        cut.measures = score.measures[shown].enumerated().map { var m = $1; m.index = $0; return m }
        cut.notes = shown.flatMap { byBar[$0] ?? [] }.map { var n = $0; n.measureIndex -= step.firstMeasure; return n }
        xml = MusicXMLWriter.write(cut, singleStaff: step.hand != .both, showTempo: false)
        zoom = (min(zooms.upperBound, max(zooms.lowerBound, min(width / used, (height - 16) / Self.height(cut.notes, staves: step.hand == .both ? 2 : 1)))) * 100).rounded(.down) / 100
        bars = shown.count
        ofBars = step.lastMeasure - step.firstMeasure + 1
    }

    /// How wide the notation page draws the clef, key and time, and then a bar, at zoom 1: a little over the middle of what
    /// it drew for the app's songs' steps, one to three bars of each (24 December 2026). `height` likewise, without the
    /// page's own edges (the 16 points above).
    static func start(_ m: Measure) -> Double { 100 + 10 * Double(abs(m.keyFifths)) }
    static func width(_ notes: [ScoreNote]) -> Double {
        let onsets = Set(notes.map(\.onset)).count
        let altered = Set(notes.filter { $0.pitch.alter != 0 }.map(\.onset)).count
        return 66 + 30 * Double(max(1, onsets)) + 5 * Double(altered)
    }
    static func height(_ notes: [ScoreNote], staves: Int) -> Double {
        // Lines and spaces above a staff's top line and below its bottom line, at least -2 (inside the staff), as points.
        // The finger numbers of a chord stand on one another over it, so each moment counts with its own: a low chord's three
        // seldom reach over a high note elsewhere.
        func room(_ notes: [ScoreNote], top: Int, bottom: Int, above: Double, below: Double, number: Double) -> Double {
            func place(_ n: ScoreNote) -> Int { n.pitch.octave * 7 + n.pitch.step.rawValue }
            let moments = Dictionary(grouping: notes) { [Rational(Int64($0.measureIndex)), $0.onset] }.values
            let up = moments.map { struck -> Double in
                let numbers = struck.filter { $0.finger != nil && $0.isAttack }.count
                return above * Double(max(-2, struck.map(place).max()! - top)) + number * Double(max(0, numbers - 1))
            }.max() ?? -2 * above
            return up + below * Double(max(-2, bottom - (notes.map(place).min() ?? top)))
        }
        if staves == 1 {
            let bass = (notes.map(\.midi).min() ?? 60) < 55
            return 110 + room(notes, top: bass ? 26 : 38, bottom: bass ? 18 : 30, above: 3.7, below: 4.4, number: 13)
        }
        return 205 + room(notes.filter { $0.staff == 1 }, top: 38, bottom: 30, above: 3.4, below: 4.3, number: 10)
            + room(notes.filter { $0.staff == 2 }, top: 26, bottom: 18, above: 4.2, below: 5.8, number: 10)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
