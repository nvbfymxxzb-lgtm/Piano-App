import MusicModel

/// Everything the practice screen's hand guide and hand-position hints for one passage are worked out from that can
/// change while the screen is open (audit finding 12). The song, its level, its note spellings and an easier step's kept
/// notes are fixed for a screen, so they are not part of it. Mode is not either: both modes read the same passage; Wait
/// for me's run uses tempo 100, which is part of the key. Only the lines differ, and are kept for each
/// (`PassagePrepCache.captions`).
public struct PassagePrepKey: Hashable, Sendable {
    public var firstMeasure: Int
    public var lastMeasure: Int
    /// The speed the passage's timeline is placed at: the note times the drawn hands are looked up by follow it.
    public var tempoPercent: Int
    public var hand: HandSelection
    public var handSize: HandSize

    public init(firstMeasure: Int, lastMeasure: Int, tempoPercent: Int, hand: HandSelection, handSize: HandSize) {
        self.firstMeasure = firstMeasure
        self.lastMeasure = lastMeasure
        self.tempoPercent = tempoPercent
        self.hand = hand
        self.handSize = handSize
    }
}

/// The prepared hand guide and hand lines of the passage now shown, each built once per `PassagePrepKey`.
/// Before (audit finding 12), the screen kept them only while a run's timeline existed, so each change of hand, mode or
/// loop built the guide three times and the hints twice. A key that differs in anything builds them again, so a stale
/// guide is never returned. Counts the builds, for the tests.
public struct PassagePrepCache {
    private var guide: (key: PassagePrepKey, value: HandGuide.Prepared)?
    /// The lines of Wait for me, and those of a run in time.
    private var captions: [Bool: (key: PassagePrepKey, value: HandCaptions)] = [:]
    /// How many times a guide and a set of lines were built.
    public private(set) var guideBuilds = 0
    public private(set) var captionBuilds = 0

    public init() {}

    /// The guide for `key`, built with `build` only when the stored one is for another key.
    public mutating func guide(for key: PassagePrepKey, build: () -> HandGuide.Prepared) -> HandGuide.Prepared {
        if let guide, guide.key == key { return guide.value }
        let value = build()
        guideBuilds += 1
        guide = (key, value)
        return value
    }

    /// The hand lines for `key`, built from the same key's guide (`buildGuide` only when that is not stored either), so
    /// the words read the same drawn hands the screen shows.
    public mutating func captions(for key: PassagePrepKey, inTime: Bool, buildGuide: () -> HandGuide.Prepared,
                                  build: (HandGuide.Prepared) -> HandCaptions) -> HandCaptions {
        if let stored = captions[inTime], stored.key == key { return stored.value }
        let value = build(guide(for: key, build: buildGuide))
        captionBuilds += 1
        captions[inTime] = (key, value)
        return value
    }

    /// Forgets both, so the next question builds them again.
    public mutating func clear() {
        guide = nil
        captions = [:]
    }
}

/// The range of piano keys the practice screen draws for a passage: its notes with three keys' room each side, at
/// least three octaves, widened to whole octaves (C to B), within the 88 keys.
public enum KeyboardRange {
    public static func forPassage(_ score: Score, firstMeasure: Int, lastMeasure: Int) -> ClosedRange<Int> {
        var lowest: Int?, highest: Int?
        for note in score.notes where note.measureIndex >= firstMeasure && note.measureIndex <= lastMeasure {
            lowest = min(lowest ?? note.midi, note.midi)
            highest = max(highest ?? note.midi, note.midi)
        }
        var low = (lowest ?? 48) - 3, high = (highest ?? 84) + 3
        while high - low < 36 { low -= 2; high += 2 }
        return max(21, low - (low % 12))...min(108, high + (11 - high % 12))
    }
}

/// The keyboard range worked out once per passage instead of on every screen update (audit finding 12).
public struct KeyboardRangeMemo {
    private var stored: (first: Int, last: Int, range: ClosedRange<Int>)?
    /// How many times the range was worked out, for the tests.
    public private(set) var computations = 0

    public init() {}

    public mutating func range(_ score: Score, firstMeasure: Int, lastMeasure: Int) -> ClosedRange<Int> {
        if let stored, stored.first == firstMeasure, stored.last == lastMeasure { return stored.range }
        let range = KeyboardRange.forPassage(score, firstMeasure: firstMeasure, lastMeasure: lastMeasure)
        computations += 1
        stored = (firstMeasure, lastMeasure, range)
        return range
    }
}
