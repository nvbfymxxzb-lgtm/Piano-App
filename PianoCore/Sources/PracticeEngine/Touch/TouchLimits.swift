/// Every limit of the touch lessons (docs/TOUCH-LESSONS.md), in one place. All are DRAFTS until the owner has played on the
/// real piano: to change one, change the number on its line. No sentence and no test repeats a number from here.
public struct TouchLimit: Sendable {
    public let value: Double
    public let unit: String
    /// What it decides.
    public let means: String
    /// Where the number comes from.
    public let from: String

    init(_ value: Double, _ unit: String, _ means: String, _ from: String) {
        self.value = value; self.unit = unit; self.means = means; self.from = from
    }
}

public enum TouchLimits {
    /// All of them are drafts. Set to false only when they have been set from playing on the real piano.
    public static let areDrafts = true
    /// How many times in a row a goal is met before the lesson goes on.
    public static let inARow = 2
    /// After this many tries in a row that were not there yet, the two versions are played again.
    public static let missesBeforeListening = 3

    public static let spacing = TouchLimit(20, "% of the usual distance", "Even: a note may come this much too soon or too late", "Our guess: 4 to 8 times the smallest shift listeners notice (2.5 to 5%, Friberg and Sundberg; summary only)")
    public static let loudness = TouchLimit(12, "steps of 127", "Even: a note may be this far from the average loudness of the try", "Our guess, stricter than the 20 the app uses after a run")
    public static let gap = TouchLimit(45, "ms", "Joined: a silence between two keys up to this long is not called a gap", "Our guess, loose enough that a good try is hardly ever refused; the app's figure after a run counts any gap at all")
    public static let blur = TouchLimit(200, "ms", "Joined: two neighbouring keys may be down together this long", "Our guess; pianists overlap more when they play slowly (Jacobs and Bullock; summary only)")
    public static let shortMs = TouchLimit(300, "ms", "Short: a key may stay down this long", "Our guess, for slow playing")
    public static let shortShare = TouchLimit(50, "% of the distance to the next note", "Short: and no longer than this", "Pianists' short notes last about 40% (a study of Mozart's K. 545; summary only), plus a little room")
    public static let shortLouder = TouchLimit(10, "steps of 127", "Short: the short notes may be this much louder than the five before them", "Our guess")
    public static let grows = TouchLimit(20, "steps of 127", "Louder: the last note is at least this much louder than the first", "Our guess")
    public static let dip = TouchLimit(8, "steps of 127", "Louder: a note on the way may be this much softer than the one before", "Our guess: one hand's ordinary wobble")
    public static let lean = TouchLimit(12, "steps of 127", "Heavy, light: the second note is at least this much softer", "Our guess")
    public static let tune = TouchLimit(10, "steps of 127", "The tune on top: the tune's hand is louder by at least this, on average", "Our guess; after a run the app speaks up only when the tune is 3 softer")
    public static let together = TouchLimit(65, "ms", "Hands together: the two hands' keys go down within this time, for every pair", "Our guess, loose enough that a good try is hardly ever refused: the app uses 40 for the average of a run; skilled players' tune is often about 30 early (Goebl 2001; summary only)")
    public static let silence = TouchLimit(80, "ms", "The pedal: a silence before a new chord up to this long is not mentioned", "Our guess")

    /// When the pedal has to come up and go down again: the app's own rule for songs, unchanged.
    public static let pedalRule = "The pedal: up between 150 ms before and 300 ms after the new chord, and down again within 250 to 800 ms (TechniqueMetrics.pedal, as for songs; drafts too)"

    public static let all: [(name: String, limit: TouchLimit)] = [
        ("spacing", spacing), ("loudness", loudness), ("gap", gap), ("blur", blur), ("shortMs", shortMs), ("shortShare", shortShare),
        ("shortLouder", shortLouder), ("grows", grows), ("dip", dip), ("lean", lean), ("tune", tune), ("together", together), ("silence", silence),
    ]
}
