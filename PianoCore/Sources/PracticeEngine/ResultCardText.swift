import Foundation

/// Words for the result card after a run (docs/UX-PLAN.md 5.1).
public enum ResultCardText {
    /// The line under the headline. The advice often starts by saying the headline again ("Passed, with 1 slip.
    /// Move on, or …" under "Passed, with 1 slip"); that first sentence is left off, so the card says it once.
    /// Advice that does not start with the headline is kept whole. Never empty when the advice has more to say.
    public static func line(headline: String, message: String) -> String {
        let trimmed = message.trimmingCharacters(in: .whitespaces)
        let head = headline.trimmingCharacters(in: .whitespaces)
        guard !head.isEmpty, let dot = trimmed.firstIndex(where: { $0 == "." || $0 == "!" }) else { return trimmed }
        let first = trimmed[..<dot]
        guard first.compare(head, options: [.caseInsensitive]) == .orderedSame else { return trimmed }
        let rest = trimmed[trimmed.index(after: dot)...].trimmingCharacters(in: .whitespaces)
        return rest
    }
}
