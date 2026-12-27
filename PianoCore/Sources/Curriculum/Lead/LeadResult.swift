import MusicModel
import PracticeEngine

/// What a run says to the lesson: where the slips were, and in which hand where that can be known.
public struct LeadResult: Hashable, Sendable {
    /// Counted as an ordinary run: not stopped, cut off or gone back.
    public var counts: Bool
    /// Its grade can be used. Bars the app cannot grade are passed by.
    public var isGraded: Bool
    public var passed: Bool
    /// Missed, wrong and extra notes by bar.
    public var slips: [Int: Int] = [:]
    /// The slips of each hand, where a note tells it. An extra key has no hand.
    public var byHand: [Int: [Hand: Int]] = [:]
    /// Bars with slips no one hand can be told for.
    public var unsure: Set<Int> = []
    /// Bars where three wrong keys or more came on the same notes: the dots came back there.
    public var dotsBack: Set<Int> = []
    /// In time: the right keys, off the beat.
    public var beat: TimingAdvice.Advice?
    /// Slips the grader could put in no bar.
    public var unplaced = 0

    public var isRight: Bool { isGraded && passed && slips.isEmpty && unplaced == 0 }
    /// Every key right, but not on the beat by the usual rule.
    public var isOffBeat: Bool { isGraded && !passed && slips.isEmpty && unplaced == 0 }

    public init(_ report: AttemptReport, _ ask: LeadAsk, timeline: PassageTimeline) {
        counts = report.result != .interrupted && !report.rewound
        isGraded = report.result.isGraded
        passed = report.result == .pass
        guard isGraded else { return }
        let hands = Dictionary(timeline.attacks.map { ($0.id, $0.hand) }) { a, _ in a }
        let own: Hand? = ask.hand == .left ? .left : ask.hand == .right ? .right : nil
        // Wait for me: a wrong key stands before the notes that were due when it came.
        var due: [Int: (hands: Set<Hand>, key: String?)] = [:]
        if report.mode == .wait, own == nil {
            var next: (hands: Set<Hand>, key: String?) = ([], nil)
            for (i, e) in report.evaluations.enumerated().reversed() {
                if let id = e.expectedId, let hand = hands[id] {
                    let at = e.matchKey.map { String($0.split(separator: ":").first ?? "") + ":" + String($0.split(separator: ":").last ?? "") }
                    if next.key == at { next.hands.insert(hand) } else { next = ([hand], at) }
                } else { due[i] = next }
            }
        }
        var onSame: [Int: (count: Int, key: String?)] = [:]
        for (i, e) in report.evaluations.enumerated() where [.missed, .wrongPitch, .extra].contains(e.classification) {
            guard let bar = e.measureIndex else { unplaced += 1; continue }
            slips[bar, default: 0] += 1
            var hand = own
            if hand == nil {
                if let id = e.expectedId { hand = hands[id] } else if let d = due[i], d.hands.count == 1 { hand = d.hands.first }
            }
            if e.classification == .extra { hand = nil }
            if let hand { byHand[bar, default: [:]][hand, default: 0] += 1 } else { unsure.insert(bar) }
            if report.mode == .wait, e.classification == .wrongPitch {
                let key = due[i]?.key ?? "\(report.evaluations[i...].first { $0.expectedId != nil }?.matchKey ?? "")"
                let n = onSame[bar].flatMap { $0.key == key ? $0.count : 0 } ?? 0
                onSame[bar] = (n + 1, key)
                if n + 1 >= 3 { dotsBack.insert(bar) }
            }
        }
        if isOffBeat { beat = TimingAdvice.advise(report: report, firstMeasure: ask.first, lastMeasure: ask.last, tempoPercent: ask.percent) }
    }

    init(passed: Bool) { counts = true; isGraded = true; self.passed = passed }

    /// Whether that hand slipped in that bar: nil where it cannot be told.
    func slipped(_ s: LeadSpot) -> Bool? {
        if (byHand[s.bar]?[s.hand] ?? 0) > 0 { return true }
        return unsure.contains(s.bar) ? nil : false
    }
}
