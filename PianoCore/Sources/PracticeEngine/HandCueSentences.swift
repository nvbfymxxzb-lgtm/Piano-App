import MusicModel

/// The hand lines in full sentences (owner's request, 14 December: "keep your left hand with your first finger on C, and
/// then when I need to shift, say, okay, now shift your left hand 2 spots to the right"), chosen in Settings ("Hand
/// hints: Full sentences"). "Short" draws the same `HandSay` as symbols; VoiceOver reads the sentence in both.
///
/// The usual piano convention: fingers 1 to 5, 1 = the thumb, 5 = the little finger. Directions are "to the right"
/// (toward higher notes) and "to the left", as the owner said it and as the arrows of the short hints show it; never
/// "up" or "down", which at the piano can mean the page, the staff or the keyboard (docs/FINGERING.md, "Full
/// sentences"). Distances count white keys and octaves only.
///
/// - where the hand is: "Left hand: thumb (1) on D, little finger (5) on G."
/// - where the player puts it down: "Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."
/// - while it stays: "Left hand: stay."; after a wrong key, with what is due: "Left hand: stay, thumb (1) on D."
/// - a move: "Right hand: move 3 white keys to the right, thumb (1) on C.", or only its way: "move to the right, …"
/// - what comes on the very next notes, and where to: "Right hand: stay. Then 3 white keys to the left, thumb (1) on G."
/// - the thumb passing under, a finger crossing over: "Right hand: pass the thumb (1) under to F.", "Right hand: cross
///   finger 2 over the thumb to F♯."; a note early: "Then pass the thumb (1) under to F.", "Then cross finger 2 over the thumb to F♯."
/// - a stride, while it lasts: "Left hand: jump between bass and chord, little finger (5) on G."; in time, one line for both
///   sides: "(chord: thumb (1) on C)."
/// - notes without finger numbers: "Right hand: play C, E and G."
/// - in time, too fast to say each: "Right hand: quick moves here, follow the finger numbers."
extension HandCueLine {
    /// "Left hand:", drawn in the hand's colour.
    public var lead: String { hand == .right ? "Right hand:" : "Left hand:" }

    /// The whole sentence, for VoiceOver, the checker and `pianotool captions`; empty with nothing left to play.
    public var sentence: String {
        guard now != nil else { return "" }
        if let startRest { return "\(lead) \(rest) \(startRest)" }
        return thenRest.map { "\(lead) \(rest) Then \($0)" } ?? "\(lead) \(rest)"
    }

    /// `coming`: behind "Then". A move leaves out the word "move", or its key would not fit the line; a stride its key,
    /// which changes from side to side.
    /// Put together in one text, as a long piece has a thousand of these to make before Start.
    static func words(_ say: HandSay, hand: Hand, coming: Bool = false) -> String {
        var out = ""
        out.reserveCapacity(72)
        switch say.verb {
        case .position:
            if !say.named.isEmpty { addNamed(say.named, to: &out) } else { out += "stay" }
        case .stay:
            out += "stay"
            addNamed(say.named, more: true, to: &out)
        case let .move(whiteKeys, direction):
            if !coming { out += "move " }
            addDistance(whiteKeys, direction, to: &out)
            // With a distance the little finger is "finger 5", or the line would not fit (65 characters).
            if whiteKeys != nil || coming, let n = say.named.first, n.finger == 5 {
                out += ", finger 5 on "
                out += n.name
            } else {
                addNamed(say.named, more: true, to: &out)
            }
        case .thumbUnder:
            out += "pass the thumb (1) under to \(say.named[0].name)"
        case let .crossOver(finger):
            out += "cross finger \(finger) over the thumb to \(say.named[0].name)"
        case let .jumps(steadyIsHigh):
            let sides = hand == .left ? ("bass", "chord") : ("low", "high")
            out += "jump between \(sides.0) and \(sides.1)"
            if !coming, steadyIsHigh == nil { addNamed(say.named, more: true, to: &out) }
            if !coming, let steadyIsHigh, !say.named.isEmpty {
                out += " (\(steadyIsHigh ? sides.1 : sides.0): "
                addNamed(say.named, to: &out)
                out += ")"
            }
        case .keys:
            out += "play "
            for (i, key) in say.named.enumerated() {
                if i > 0 { out += i == say.named.count - 1 ? " and " : ", " }
                out += key.name
            }
        case .quickMoves:
            out += "quick moves here, follow the finger numbers"
        }
        out += "."
        return out
    }

    /// "thumb (1)", "little finger (5)", "finger 3".
    static func fingerWords(_ finger: Int) -> String {
        switch finger {
        case 1: return "thumb (1)"
        case 5: return "little finger (5)"
        default: return "finger \(finger)"
        }
    }

    /// "thumb (1) on F, little finger (5) on D"; the same letter twice: "little finger (5) on the D below".
    /// `more`: after other words.
    private static func addNamed(_ named: [HandSay.Named], more: Bool = false, to out: inout String) {
        guard let first = named.first else { return }
        out += (more ? alsoOn : on)[first.finger ?? 0]
        out += first.name
        guard named.count > 1 else { return }
        out += alsoOn[named[1].finger ?? 0]
        out += keyWords(named[1], after: first)
    }
    private static let on = (0...5).map { fingerWords($0) + " on " }
    private static let alsoOn = on.map { ", " + $0 }

    /// "D", or "the D below" when the key before it has the same letter.
    public static func keyWords(_ key: HandSay.Named, after first: HandSay.Named) -> String {
        key.name == first.name ? "the \(key.name) \(key.midi > first.midi ? "above" : "below")" : key.name
    }

    /// "3 white keys to the right", "an octave to the left", "far to the left" beyond that, "to the right" when only the
    /// way is true.
    private static func addDistance(_ whiteKeys: Int?, _ direction: Int, to out: inout String) {
        if let n = whiteKeys, n > 0 {
            if n == 7 { out += "an octave " }
            else if n > HandSay.countedKeys { out += "far " }
            else { out += n == 1 ? "1 white key " : "\(n) white keys " }
        }
        out += direction < 0 ? "to the left" : "to the right"
    }
}
