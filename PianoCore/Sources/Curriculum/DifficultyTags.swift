import Foundation
import Difficulty

/// Short labels for what makes a piece hard (UX plan 1.2): at most two per song in the song list.
/// The full sentence stays on the song page.
public enum DifficultyTags {
    public static let limit = 2

    /// The short tag for one of `DifficultyReport.topReasons`.
    public static func short(_ reason: String) -> String {
        let r = reason.lowercased()
        if r.hasPrefix("fast notes") { return "Fast notes" }
        if r.hasPrefix("tricky rhythm") { return "Tricky rhythms" }
        if r.hasPrefix("the hands move independently") { return "Independent hands" }
        if r.hasPrefix("chords of up to") { return "Chords" }
        if r.contains("stretches") { return "Wide stretches" }
        if r.hasPrefix("quick leaps") { return "Leaps" }
        if r.hasPrefix("frequent changes of hand position") { return "Hand shifts" }
        if r.hasPrefix("sharps or flats") { return "Sharps and flats" }
        if r.hasPrefix("two melodic lines") { return "Two lines in one hand" }
        if r.hasPrefix("length") { return "Long" }
        return reason.prefix(1).uppercased() + reason.dropFirst()
    }

    /// The first two tags, hardest first, without repeats.
    public static func tags(for report: DifficultyReport) -> [String] {
        var out: [String] = []
        for reason in report.topReasons {
            let tag = short(reason)
            if !out.contains(tag) { out.append(tag) }
            if out.count == limit { break }
        }
        return out
    }
}
