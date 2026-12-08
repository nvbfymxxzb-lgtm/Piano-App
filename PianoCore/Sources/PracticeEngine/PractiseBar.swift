/// One tap from the result to the bar that went wrong: Wait for me, looping that one bar (Grok handoff, enhancement 1).
public enum PractiseBar {
    /// The bar the result offers to practise: the worst measure of the run, as the result already names and outlines it.
    /// Nil when the run had none, or when the run already was that one bar in Wait for me, where "Try again" does the same.
    public static func target(_ report: AttemptReport, loop: ClosedRange<Int>) -> Int? {
        guard let bar = report.troubleMeasures.first else { return nil }
        if report.mode == .wait && loop == bar...bar { return nil }
        return bar
    }
}
