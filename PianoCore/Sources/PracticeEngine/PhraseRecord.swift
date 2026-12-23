import MusicModel

/// One summary per phrase and hand. Only runs leaving the rolling history are archived.
/// Replaying the remaining runs over the archive also works for pre-map progress files.
public struct PhraseRecord: Codable, Hashable, Sendable {
    public private(set) var needsWork = false
    public private(set) var mastered = false
    public private(set) var bestCleanTempo: Int?
    public private(set) var bestWithHelp: Int?
    public private(set) var foundNotes = false
    public private(set) var lastCheckTempo: Int?
    public private(set) var lastCheckClean: Bool?

    static func key(_ range: ClosedRange<Int>, _ hand: HandSelection) -> String {
        "\(range.lowerBound)-\(range.upperBound).\(hand.rawValue)"
    }

    static func apply(_ run: RunRecord, phrases: [ClosedRange<Int>], to records: inout [String: Self]) {
        guard let c = run.context, c.firstMeasure >= 0, c.firstMeasure <= c.lastMeasure,
              c.mode == .wait || (40...120).contains(c.tempoPercent) else { return }
        let clean = run.passed && run.errorFree && !c.noteNamesShown && run.assisted != true
        for range in phrases where c.firstMeasure <= range.lowerBound && c.lastMeasure >= range.upperBound {
            let exact = c.firstMeasure == range.lowerBound && c.lastMeasure == range.upperBound
            // Only a clean longer run tells us how every individual phrase went.
            guard exact || clean else { continue }
            let key = key(range, c.hand)
            var record = records[key] ?? Self()
            record.needsWork = !run.passed
            if !run.passed { record.mastered = false }
            if run.passed { record.foundNotes = true }
            if c.mode == .rhythm {
                if clean {
                    record.bestCleanTempo = max(record.bestCleanTempo ?? 0, c.tempoPercent)
                    if c.tempoPercent >= 100 { record.mastered = true }
                } else if run.passed && run.mistakes == 0 && (c.noteNamesShown || run.assisted == true) {
                    record.bestWithHelp = max(record.bestWithHelp ?? 0, c.tempoPercent)
                }
                if exact && run.phase == .retention {
                    record.lastCheckTempo = c.tempoPercent
                    record.lastCheckClean = clean
                }
            }
            records[key] = record
        }
    }
}

extension SongProgress {
    public func phraseRecords(for phrases: [ClosedRange<Int>], hand: HandSelection) -> [PhraseRecord?] {
        var records = phraseArchive
        for run in recentRuns where run.context?.hand == hand {
            PhraseRecord.apply(run, phrases: phrases, to: &records)
        }
        return phrases.map { records[PhraseRecord.key($0, hand)] }
    }
}
