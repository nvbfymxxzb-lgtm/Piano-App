import SwiftUI
import PianoCore

enum KeyMark: Equatable {
    case expected      // press this next
    case correct       // held and right
    case wrong         // held and not wanted
    case neutral       // held, not being judged
    case shown         // highlighted in a lesson picture
}

/// A drawing of the piano keys. States use shapes as well as colours so they can be told apart without colour vision.
struct KeyboardView: View {
    var lowest: Int = 48
    var highest: Int = 84
    var marks: [Int: KeyMark] = [:]
    var labels: [Int: String] = [:]
    /// The hand that plays each dotted key. A dot with a hand takes that hand's colour and letter.
    var keyHands: [Int: Hand] = [:]
    /// Drawn hands from the hand guide (Full). Advice from the score's finger numbers, not a reading of the learner's hands.
    var hands: [HandShape] = []
    var onTap: ((Int) -> Void)? = nil

    private static let blackClasses: Set<Int> = [1, 3, 6, 8, 10]
    private func isBlack(_ note: Int) -> Bool { KeyboardView.blackClasses.contains(((note % 12) + 12) % 12) }

    private var range: ClosedRange<Int> {
        var low = min(lowest, highest), high = max(lowest, highest)
        while isBlack(low) { low -= 1 }
        while isBlack(high) { high += 1 }
        return low...high
    }

    private func dotColour(_ note: Int) -> Color {
        keyHands[note].map { HandsLayer.colour($0) } ?? Color.blue
    }

    private func color(_ mark: KeyMark) -> Color {
        switch mark {
        case .expected: return Color.blue
        case .correct: return Color.green
        case .wrong: return Color.red
        case .neutral: return Color.gray
        case .shown: return Color.orange
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let whites = range.filter { !isBlack($0) }
            let whiteWidth = geometry.size.width / CGFloat(max(whites.count, 1))
            let height = geometry.size.height
            ZStack(alignment: .topLeading) {
                ForEach(Array(whites.enumerated()), id: \.element) { index, note in
                    keyShape(note: note, black: false, width: whiteWidth, height: height)
                        .offset(x: CGFloat(index) * whiteWidth)
                }
                ForEach(Array(whites.enumerated()), id: \.element) { index, note in
                    if isBlack(note + 1) && note + 1 <= range.upperBound {
                        keyShape(note: note + 1, black: true, width: whiteWidth * 0.62, height: height * 0.62)
                            .offset(x: CGFloat(index + 1) * whiteWidth - whiteWidth * 0.31)
                    }
                }
                if !hands.isEmpty, let lowestWhite = whites.first {
                    // Equatable: a key press changes the marks but not the hands, so the hands are not redrawn for it.
                    HandsLayer(hands: hands, lowestWhite: HandShape.centre(of: lowestWhite) - 0.5,
                               whiteWidth: whiteWidth, height: height)
                        .equatable()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private func keyShape(note: Int, black: Bool, width: CGFloat, height: CGFloat) -> some View {
        let mark = marks[note]
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 3)
                .fill(mark.map { $0 == .expected ? (black ? Color.black : Color.white) : color($0).opacity(black ? 0.95 : 0.55) } ?? (black ? Color.black : Color.white))
            RoundedRectangle(cornerRadius: 3)
                .stroke(mark == .expected ? dotColour(note) : Color.black.opacity(0.55), lineWidth: mark == .expected ? 3 : 1)
            VStack(spacing: 2) {
                if let mark {
                    switch mark {
                    case .expected:
                        let size = min(max(width * 0.5, 12), 18)
                        Circle().fill(dotColour(note)).frame(width: size, height: size)
                            .overlay {
                                if let hand = keyHands[note] {
                                    Text(hand == .right ? "R" : "L")
                                        .font(.system(size: size * 0.6, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                }
                            }
                    case .correct: Image(systemName: "checkmark").font(.system(size: min(width * 0.5, 15), weight: .bold)).foregroundColor(black ? .white : .black)
                    case .wrong: Image(systemName: "xmark").font(.system(size: min(width * 0.5, 15), weight: .bold)).foregroundColor(black ? .white : .black)
                    case .neutral, .shown: EmptyView()
                    }
                }
                if let label = labels[note] {
                    Text(label).font(.system(size: min(max(width * 0.42, 9), 14), weight: .semibold)).foregroundColor(black ? .white : .black)
                        .minimumScaleFactor(0.6).lineLimit(1)
                } else if !black && note % 12 == 0 {
                    Text("C\(note / 12 - 1)")
                        .font(.system(size: min(max(width * 0.42, 13), 18), weight: .semibold))
                        .minimumScaleFactor(0.7)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.bottom, 5)
        }
        .frame(width: max(width - 1, 2), height: height)
        .contentShape(Rectangle())
        .onTapGesture { onTap?(note) }
    }

    private var accessibilityText: String {
        let expected = marks.filter { $0.value == .expected || $0.value == .shown }.keys.sorted().map { MIDINote.name($0) }
        let wrong = marks.filter { $0.value == .wrong }.keys.sorted().map { MIDINote.name($0) }
        var parts: [String] = ["Piano keyboard."]
        if !expected.isEmpty {
            let named = marks.filter { $0.value == .expected || $0.value == .shown }.keys.sorted().map { note in
                keyHands[note].map { "\(MIDINote.name(note)) (\($0 == .right ? "right" : "left") hand)" } ?? MIDINote.name(note)
            }
            parts.append("Highlighted: \(named.joined(separator: ", ")).")
        }
        if !wrong.isEmpty { parts.append("Wrong keys held: \(wrong.joined(separator: ", ")).") }
        for shape in hands {
            let which = shape.hand == .right ? "right" : "left"
            let fingers = (1...5).compactMap { f in shape.keys[f - 1].map { "finger \(f) on \(MIDINote.name($0))" } }
            parts.append("Suggested \(which)-hand position: \(fingers.joined(separator: ", ")). Advice from the music, not a check of your hands.")
        }
        return parts.joined(separator: " ")
    }
}

/// The suggested hands, drawn light and see-through over the keys (Hand guide, Full). Each fingertip sits on the key the
/// music's finger numbers give, so a stretch shows as spread fingers and a five-key position as a closed hand. The palm
/// is at the front edge of the keys, where the player sits. Fingers the music does not number nearby are filled in
/// between and drawn with a fainter number. Nothing animates.
struct HandsLayer: View, Equatable {
    let hands: [HandShape]
    /// The white-key scale position of the keyboard's left edge.
    let lowestWhite: Double
    let whiteWidth: CGFloat
    let height: CGFloat

    static func colour(_ hand: Hand) -> Color {
        hand == .right ? Color(red: 0.36, green: 0.27, blue: 0.78) : Color(red: 0.78, green: 0.42, blue: 0.08)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(hands, id: \.hand) { shape in
                let g = geometry(shape)
                let colour = HandsLayer.colour(shape.hand)
                ZStack(alignment: .topLeading) {
                    // One silhouette (fingers, thumb and palm joined), a faint tint with a thin rim, so the keys and
                    // their dots stay readable underneath.
                    g.silhouette.fill(colour.opacity(0.14))
                    g.silhouette.stroke(colour.opacity(0.62), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    // The finger numbers sit on the key itself, below the black keys for a white key, so a finger on D does
                    // not look as if it is on D sharp; large enough to read from the bench, on a light disc.
                    ForEach(0..<5, id: \.self) { i in
                        // 20 points where the keys are wide (an iPad held sideways); smaller on narrow keys (Split View),
                        // so the numbers of neighbouring fingers do not run into each other.
                        let size = min(20, max(10, whiteWidth * 0.68))
                        Text("\(i + 1)")
                            .font(.system(size: size, weight: .heavy, design: .rounded))
                            .foregroundStyle(colour.opacity(shape.isFromMusic(i + 1) ? 1 : 0.6))
                            .frame(width: size * 1.35, height: size * 1.35)
                            .background(Circle().fill(Color.white.opacity(0.9)))
                            .overlay(Circle().stroke(colour.opacity(shape.isFromMusic(i + 1) ? 0.9 : 0.45), lineWidth: 1.5))
                            .position(g.numbers[i])
                    }
                    Text(shape.hand == .right ? "R" : "L")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(colour)
                        .position(g.palmLabel)
                }
            }
        }
        .frame(width: nil, height: height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    struct Geometry {
        var silhouette = Path()
        var tips: [CGPoint] = []
        /// Where each finger's number is drawn: on its key, in the part of the key a player sees.
        var numbers: [CGPoint] = []
        var fingerWidth: CGFloat = 10
        var palmLabel: CGPoint = .zero
    }

    /// A tapered finger from its base to a rounded tip.
    static func finger(from base: CGPoint, to tip: CGPoint, baseWidth: CGFloat, tipWidth: CGFloat) -> Path {
        let dx = tip.x - base.x, dy = tip.y - base.y
        let length = max(hypot(dx, dy), 0.001)
        let n = CGPoint(x: -dy / length, y: dx / length)
        var p = Path()
        p.move(to: CGPoint(x: base.x + n.x * baseWidth / 2, y: base.y + n.y * baseWidth / 2))
        p.addLine(to: CGPoint(x: tip.x + n.x * tipWidth / 2, y: tip.y + n.y * tipWidth / 2))
        p.addLine(to: CGPoint(x: tip.x - n.x * tipWidth / 2, y: tip.y - n.y * tipWidth / 2))
        p.addLine(to: CGPoint(x: base.x - n.x * baseWidth / 2, y: base.y - n.y * baseWidth / 2))
        p.closeSubpath()
        p.addEllipse(in: CGRect(x: tip.x - tipWidth / 2, y: tip.y - tipWidth / 2, width: tipWidth, height: tipWidth))
        return p
    }

    /// Fingers lean from knuckles that keep roughly a hand's width toward the keys their tips are on. The middle finger
    /// reaches furthest and the little finger least; a fingertip on a black key reaches further back, as a real finger
    /// does. The thumb is thicker, bends at a joint, and grows from the side of the palm with a web of skin.
    func geometry(_ shape: HandShape) -> Geometry {
        var g = Geometry()
        let fw = min(max(whiteWidth * 0.6, 8), 24)
        g.fingerWidth = fw
        let xs = shape.positions.map { CGFloat($0 - lowestWhite) * whiteWidth }
        let onBlack = shape.positions.map { abs($0 - $0.rounded()) < 0.01 }
        let whiteTip: [CGFloat] = [0.66, 0.30, 0.24, 0.28, 0.38]
        let blackTip: [CGFloat] = [0.50, 0.20, 0.15, 0.19, 0.27]
        g.tips = (0..<5).map { CGPoint(x: xs[$0], y: height * (onBlack[$0] ? blackTip[$0] : whiteTip[$0])) }
        // A white key's number just below the black keys (they end at 62% of the height); a black key's on its lower part.
        // Above the key dots, which sit at the front edge.
        g.numbers = (0..<5).map { CGPoint(x: xs[$0], y: height * (onBlack[$0] ? 0.44 : 0.71)) }
        let d: CGFloat = shape.hand == .right ? 1 : -1      // the thumb side is the low side for the right hand
        let spacing = fw * 1.08
        let centre = (xs[1] + xs[2] + xs[3] + xs[4]) / 4
        let knuckleY = height * 0.74
        let knuckleRise: [CGFloat] = [0, -0.01, -0.03, -0.02, 0.03]
        var knuckles: [CGPoint] = [.zero]
        for i in 1...4 {
            let natural = d * spacing * (CGFloat(i) - 2.5)
            knuckles.append(CGPoint(x: centre + natural + 0.3 * ((xs[i] - centre) - natural),
                                    y: knuckleY + knuckleRise[i] * height))
        }
        let widths: [(CGFloat, CGFloat)] = [(1.35, 1.05), (1.0, 0.82), (1.02, 0.84), (0.98, 0.8), (0.86, 0.7)]
        var parts: [Path] = []
        for i in 1...4 {
            parts.append(Self.finger(from: CGPoint(x: knuckles[i].x, y: knuckles[i].y + fw * 0.6), to: g.tips[i],
                                     baseWidth: fw * widths[i].0, tipWidth: fw * widths[i].1))
        }
        // The palm: a curved top through the knuckles, the little-finger side down past the front edge, and the
        // thumb side bulging out a little at the ball of the thumb.
        let index = knuckles[1], little = knuckles[4]
        let thumbSide = index.x - d * fw * 0.62, littleSide = little.x + d * fw * 0.55
        let bottom = height + 12
        var palm = Path()
        palm.move(to: CGPoint(x: thumbSide, y: index.y + fw * 0.35))
        palm.addQuadCurve(to: CGPoint(x: littleSide, y: little.y + fw * 0.3),
                          control: CGPoint(x: (index.x + little.x) / 2, y: min(index.y, little.y) - fw * 0.55))
        palm.addQuadCurve(to: CGPoint(x: littleSide, y: bottom),
                          control: CGPoint(x: littleSide + d * fw * 0.25, y: (little.y + bottom) / 2))
        palm.addLine(to: CGPoint(x: thumbSide - d * fw * 0.7, y: bottom))
        palm.addQuadCurve(to: CGPoint(x: thumbSide, y: index.y + fw * 0.35),
                          control: CGPoint(x: thumbSide - d * fw * 0.75, y: index.y + fw * 0.9))
        palm.closeSubpath()
        parts.append(palm)
        // The thumb: a thick base low on the palm's thumb side, a joint that bows away from the fingers, then a shorter
        // segment leaning to its key, with the web of skin between thumb and index finger so it grows out of the hand.
        let tip = g.tips[0]
        let base = CGPoint(x: index.x - d * fw * 0.95, y: height)
        let vx = tip.x - base.x, vy = tip.y - base.y
        let length = max(hypot(vx, vy), 0.001)
        var normal = CGPoint(x: -vy / length, y: vx / length)
        if normal.x * d > 0 { normal = CGPoint(x: -normal.x, y: -normal.y) }
        let joint = CGPoint(x: base.x + vx * 0.5 + normal.x * fw * 0.35, y: base.y + vy * 0.5 + normal.y * fw * 0.35)
        parts.append(Self.finger(from: base, to: joint, baseWidth: fw * 1.5, tipWidth: fw * 1.25))
        parts.append(Self.finger(from: joint, to: tip, baseWidth: fw * 1.25, tipWidth: fw * widths[0].1))
        parts.append(Path(ellipseIn: CGRect(x: joint.x - fw * 0.62, y: joint.y - fw * 0.62, width: fw * 1.24, height: fw * 1.24)))
        let indexBase = CGPoint(x: index.x - d * fw * 0.45, y: index.y + fw * 0.9)
        var web = Path()
        web.move(to: indexBase)
        web.addQuadCurve(to: joint, control: CGPoint(x: (indexBase.x + joint.x) / 2 + d * fw * 0.15,
                                                     y: (indexBase.y + joint.y) / 2 + fw * 0.35))
        web.addLine(to: base)
        web.addLine(to: CGPoint(x: index.x, y: bottom))
        web.closeSubpath()
        parts.append(web)
        g.silhouette = parts.dropFirst().reduce(parts[0]) { $0.union($1) }
        g.palmLabel = CGPoint(x: centre, y: min(height - 8, knuckleY + fw * 0.9))
        return g
    }
}
