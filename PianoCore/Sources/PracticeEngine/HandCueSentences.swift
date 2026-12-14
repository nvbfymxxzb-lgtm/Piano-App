/// The hand-position hints in full sentences (owner's request, 14 December: "keep your left hand with your first
/// finger on C, and then when I need to shift, say, okay, now shift your left hand 2 spots to the right"), chosen in
/// Settings ("Hand hints: Full sentences"); "Short" keeps the drawn symbols of PR #73.
///
/// The usual piano convention: fingers 1 to 5, 1 = the thumb, 5 = the little finger. Directions are "to the right"
/// (toward higher notes) and "to the left", as the owner said it and as the arrows of the short hints and the marks
/// over the keys show it; never "up" or "down", which at the piano can mean the page, the staff or the keyboard
/// (docs/FINGERING.md, "Full sentences"). Distances count white keys; when a black key is under the thumb before or
/// after, every key is counted ("4 keys").
///
/// Worked out from the same `HandPlace` as the short hints: only the words differ. Built when a hint changes, never
/// per note or per frame.
extension HandCueLine {
    /// The sentence in two parts: the lead, drawn in the hand's colour ("Left hand:", or "Next:" for a change coming
    /// up, so the look-ahead is clearly not "now"), and the rest. Together they read
    /// - before playing: "Left hand: thumb (1) on D, little finger (5) on G."
    /// - while the hand stays: "Left hand: stay, thumb (1) on D."
    /// - a move, on its note: "Right hand: move 3 white keys to the right, thumb (1) on C."
    /// - a move, the note before: "Next: move right hand 3 white keys to the right, thumb (1) on C."
    /// - the thumb passing under: "Right hand: pass the thumb (1) under to F." / "Next: pass right thumb (1) under to F."
    /// - a finger crossing over: "Right hand: cross finger 2 over the thumb to F♯." /
    ///   "Next: cross right-hand finger 2 over the thumb to F♯."
    /// - a stride, once, and while it lasts: "Left hand: jump between bass and chord, thumb (1) on C." /
    ///   "Next: left hand jumps between bass and chord, thumb (1) on C."
    public var sentenceParts: (lead: String, rest: String) {
        let p = place
        let hand = p.hand == .right ? "right" : "left"
        let Hand = p.hand == .right ? "Right hand:" : "Left hand:"
        if let pattern = p.pattern, kind == .position || p.change == .jumps {
            let sides = p.hand == .left ? "bass and chord" : "low and high"
            let words = "between \(sides), \(HandCueLine.fingerWords(1)) on \(pattern.chordName)."
            if kind == .next { return ("Next:", "\(hand) hand jumps " + words) }
            return (Hand, "jump " + words)
        }
        switch (kind, p.change) {
        case (.position, _), (_, .start):
            if staying { return (Hand, "stay, \(HandCueLine.fingerWords(1)) on \(p.thumbName).") }
            return (Hand, "\(HandCueLine.spanWords(p)).")
        case let (_, .move(whiteKeys, direction)):
            let how = HandCueLine.moveWords(whiteKeys: whiteKeys, keys: p.keysMoved, direction: direction)
            let fingers = HandCueLine.moveFingerWords(p)
            if kind == .next { return ("Next:", "move \(hand) hand\(how), \(fingers).") }
            return (Hand, "move\(how), \(fingers).")
        case (_, .thumbUnder):
            if kind == .next { return ("Next:", "pass \(hand) thumb (1) under to \(p.firstName).") }
            return (Hand, "pass the thumb (1) under to \(p.firstName).")
        case let (_, .crossOver(finger)):
            if kind == .next { return ("Next:", "cross \(hand)-hand finger \(finger) over the thumb to \(p.firstName).") }
            return (Hand, "cross finger \(finger) over the thumb to \(p.firstName).")
        case (_, .jumps):
            return (Hand, "\(HandCueLine.spanWords(p)).")
        }
    }

    /// The whole sentence, for VoiceOver, the tests and `pianotool hand-cues`.
    public var sentence: String {
        let s = sentenceParts
        return s.lead + " " + s.rest
    }

    /// "thumb (1)", "little finger (5)", "finger 3".
    static func fingerWords(_ finger: Int) -> String {
        switch finger {
        case 1: return "thumb (1)"
        case 5: return "little finger (5)"
        default: return "finger \(finger)"
        }
    }

    /// Both ends of the hand: "thumb (1) on D, little finger (5) on G"; the thumb alone when nothing else plays.
    static func spanWords(_ p: HandPlace) -> String {
        var s = "\(fingerWords(1)) on \(p.thumbName)"
        if let f = p.otherFinger, let name = p.otherName { s += ", \(fingerWords(f)) on \(name)" }
        return s
    }

    /// Where a move lands: the thumb's key, as the owner put it ("now your first finger on E"). The marks over the
    /// keyboard show the whole span, and the line stays one line upright on the 11-inch iPad.
    static func moveFingerWords(_ p: HandPlace) -> String { "\(fingerWords(1)) on \(p.thumbName)" }

    /// " 3 white keys to the right", " an octave to the left", " 4 keys to the right" (a black key: every key counted),
    /// " to the right" when there is no count; with its leading space, or empty for no direction.
    static func moveWords(whiteKeys: Int?, keys: Int, direction: Int) -> String {
        guard direction != 0 else { return "" }
        let way = direction < 0 ? "to the left" : "to the right"
        if let n = whiteKeys, n > 0 {
            if n % 7 == 0 { return n == 7 ? " an octave \(way)" : " \(n / 7) octaves \(way)" }
            return " \(n) white key\(n == 1 ? "" : "s") \(way)"
        }
        if keys > 0 {
            if keys % 12 == 0 { return keys == 12 ? " an octave \(way)" : " \(keys / 12) octaves \(way)" }
            return " \(keys) key\(keys == 1 ? "" : "s") \(way)"
        }
        return " \(way)"
    }
}
