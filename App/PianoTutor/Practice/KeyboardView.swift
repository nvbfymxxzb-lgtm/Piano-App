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
                .stroke(mark == .expected ? Color.blue : Color.black.opacity(0.55), lineWidth: mark == .expected ? 3 : 1)
            VStack(spacing: 2) {
                if let mark {
                    switch mark {
                    case .expected: Circle().fill(Color.blue).frame(width: min(width * 0.5, 16), height: min(width * 0.5, 16))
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
        if !expected.isEmpty { parts.append("Highlighted: \(expected.joined(separator: ", ")).") }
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
                    // The silhouette: a coloured rim, the inside cut out of it, then a faint tint inside, drawn as one
                    // see-through layer so the keys and their dots stay readable underneath.
                    ZStack {
                        Group {
                            g.fingers.stroke(colour, style: StrokeStyle(lineWidth: g.fingerWidth + 3, lineCap: .round))
                            g.thumb.stroke(colour, style: StrokeStyle(lineWidth: g.fingerWidth + 5, lineCap: .round))
                            g.palm.fill(colour)
                            g.palm.stroke(colour, lineWidth: 3)
                        }
                        Group {
                            g.fingers.stroke(Color.black, style: StrokeStyle(lineWidth: g.fingerWidth - 1, lineCap: .round))
                            g.thumb.stroke(Color.black, style: StrokeStyle(lineWidth: g.fingerWidth + 1, lineCap: .round))
                            g.palm.fill(Color.black)
                        }
                        .blendMode(.destinationOut)
                        Group {
                            g.fingers.stroke(colour, style: StrokeStyle(lineWidth: g.fingerWidth - 1, lineCap: .round))
                            g.thumb.stroke(colour, style: StrokeStyle(lineWidth: g.fingerWidth + 1, lineCap: .round))
                            g.palm.fill(colour)
                        }
                        .opacity(0.3)
                    }
                    .compositingGroup()
                    .opacity(0.6)
                    ForEach(0..<5, id: \.self) { i in
                        Text("\(i + 1)")
                            .font(.system(size: min(max(g.fingerWidth * 0.62, 10), 14), weight: .bold, design: .rounded))
                            .foregroundStyle(colour.opacity(shape.isFromMusic(i + 1) ? 1 : 0.55))
                            .position(g.tips[i].applying(CGAffineTransform(translationX: 0, y: g.fingerWidth * 0.55)))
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
        var fingers = Path()
        var thumb = Path()
        var palm = Path()
        var tips: [CGPoint] = []
        var fingerWidth: CGFloat = 10
        var palmLabel: CGPoint = .zero
    }

    /// Finger lines run from knuckles along the front of the keys to the fingertips. A fingertip on a black key reaches
    /// further back, as a real finger does. The knuckles keep a hand's width, so spread fingertips fan out.
    func geometry(_ shape: HandShape) -> Geometry {
        var g = Geometry()
        let fw = min(max(whiteWidth * 0.58, 8), 22)
        g.fingerWidth = fw
        let xs = shape.positions.map { CGFloat($0 - lowestWhite) * whiteWidth }
        let onBlack = shape.positions.map { abs($0 - $0.rounded()) < 0.01 }
        // Fingers 2 to 5: the middle finger reaches furthest, the little finger least.
        let reach: [CGFloat] = [0, 0.40, 0.36, 0.40, 0.48]
        g.tips = (0..<5).map { (i: Int) -> CGPoint in
            let whiteTip = i == 0 ? height * 0.60 : height * reach[i]
            let tipY = onBlack[i] ? min(whiteTip, height * 0.30) - (i == 0 ? 0 : height * 0.06) : whiteTip
            return CGPoint(x: xs[i], y: tipY)
        }
        // Knuckles sit evenly under fingers 2 to 5, a finger's width and a bit apart, centred under those fingertips.
        let spacing = fw * 1.15
        let centre = (xs[1] + xs[2] + xs[3] + xs[4]) / 4
        let direction: CGFloat = shape.hand == .right ? 1 : -1      // thumb side is the low side for the right hand
        let knuckleY = height * 0.80
        for i in 1...4 {
            let k = CGPoint(x: centre + direction * spacing * (CGFloat(i) - 2.5), y: knuckleY)
            g.fingers.move(to: k)
            g.fingers.addLine(to: g.tips[i])
        }
        // The palm: from the index knuckle to the little-finger knuckle, down past the front edge.
        let palmLeft = min(centre - spacing * 1.5, centre + spacing * 1.5) - fw * 0.55
        let palmRight = max(centre - spacing * 1.5, centre + spacing * 1.5) + fw * 0.55
        g.palm = Path(roundedRect: CGRect(x: palmLeft, y: knuckleY - fw * 0.2, width: palmRight - palmLeft, height: height * 0.4),
                      cornerRadius: fw * 0.6)
        // The thumb leaves the palm's lower corner on the thumb side.
        let thumbBase = CGPoint(x: centre - direction * (spacing * 1.5 + fw * 0.2), y: height * 0.97)
        g.thumb.move(to: thumbBase)
        g.thumb.addLine(to: g.tips[0])
        g.palmLabel = CGPoint(x: centre, y: min(height - 8, knuckleY + fw * 0.75))
        return g
    }
}
