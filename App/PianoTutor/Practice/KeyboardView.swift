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
    /// Every hand shape the passage will show (`HandGuide.Prepared.allShapes`): their pictures are worked out on another
    /// thread as soon as the keyboard's size is known, so a run only looks them up.
    var upcomingHands: [HandShape] = []
    /// A strip below the keys where the drawn hands' backs show. Kept whenever the hand guide draws hands, even while
    /// no hand shows, so the keys do not move.
    var handRoom: CGFloat = 0
    /// The hand-position hints (`HandPlaces`): a bracket over the keys each hand covers and a "1" on the thumb's key;
    /// dashed for the next place, ahead of a change.
    var handCues: [HandCueLine] = []
    var onTap: ((Int) -> Void)? = nil
    /// The drawn hands' geometry, worked out ahead (`upcomingHands`) and looked up only when the hands or the keyboard's
    /// size change, not on every key press.
    @State private var handPictures = HandPictureMemo()

    private static let blackClasses: Set<Int> = [1, 3, 6, 8, 10]
    private func isBlack(_ note: Int) -> Bool { KeyboardView.blackClasses.contains(((note % 12) + 12) % 12) }

    private var range: ClosedRange<Int> {
        var low = min(lowest, highest), high = max(lowest, highest)
        while isBlack(low) { low -= 1 }
        while isBlack(high) { high += 1 }
        return low...high
    }

    private func dotColour(_ note: Int) -> Color {
        keyHands[note].map { HandsLayer.colour($0) } ?? Color.now
    }

    private func color(_ mark: KeyMark) -> Color {
        switch mark {
        // Named colours (UX plan 8.2): the keys to play and the demonstration's keys in the Now blue, not orange,
        // which the left hand already uses.
        case .expected: return Color.now
        case .correct: return Color.correct
        case .wrong: return Color.wrong
        case .neutral: return Color.gray
        case .shown: return Color.now
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let whites = range.filter { !isBlack($0) }
            let whiteWidth = geometry.size.width / CGFloat(max(whites.count, 1))
            let height = max(geometry.size.height - handRoom, 20)
            let handGeometry = whites.first.map {
                HandPictureCache.Geometry(lowestWhite: HandShape.centre(of: $0) - 0.5, whiteWidth: Double(whiteWidth),
                                          keyHeight: Double(height), rest: Double(handRoom))
            }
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
                if !handCues.isEmpty {
                    HandPlaceMarks(cues: handCues, whites: whites, whiteWidth: whiteWidth, keyHeight: height)
                        .equatable()
                }
                if !hands.isEmpty, let handGeometry {
                    let drawn = handPictures.pictures(for: hands, in: handGeometry)
                    // Equatable: a key press changes the marks but not the hands, so the hands are not redrawn for it.
                    HandsLayer(pictures: drawn, keyHeight: height, rest: handRoom)
                        .equatable()
                    FingerNumbersLayer(hands: hands, pictures: drawn, whiteWidth: whiteWidth, keyHeight: height, rest: handRoom,
                                       pressing: Set(marks.compactMap { $0.value == .expected ? $0.key : nil }))
                }
            }
            // The passage's drawn hands, worked out on another thread before the run reaches them, so the main thread
            // only looks them up while the music plays (speed budget, docs/UX-PLAN.md). A new passage or keyboard size
            // starts it again, and the older one stops (`HandPictureCache.prepare`).
            .task(id: HandsAhead(shapes: upcomingHands, geometry: handGeometry)) {
                guard !upcomingHands.isEmpty, let handGeometry, handGeometry.whiteWidth > 4 else { return }
                let cache = handPictures.cache
                let shapes = upcomingHands
                await Task.detached(priority: .utility) { cache.prepare(shapes, in: handGeometry) }.value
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
                        .foregroundStyle(Color.readableSecondary)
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
        for cue in handCues { parts.append(cue.text + ".") }
        for shape in hands {
            let which = shape.hand == .right ? "right" : "left"
            let fingers = (1...5).compactMap { f in shape.keys[f - 1].map { "finger \(f) on \(MIDINote.name($0))" } }
            parts.append("Suggested \(which)-hand position: \(fingers.joined(separator: ", ")). Advice from the music, not a check of your hands.")
        }
        return parts.joined(separator: " ")
    }
}

/// The hand-position hints on the keys: over each hand's keys a bar in the hand's colour, and on the thumb's key a
/// "1" disc, so "thumb (1) on C" can be found on the keyboard at a glance. A hand's next place, ahead of a change, is
/// dashed. Few views, Equatable: redrawn only when a hint changes, not for a key press (speed budget).
struct HandPlaceMarks: View, Equatable {
    let cues: [HandCueLine]
    let whites: [Int]
    let whiteWidth: CGFloat
    let keyHeight: CGFloat

    /// The left edge of a white key, or the centre of a black one, in points; nil off the keyboard.
    private func x(_ midi: Int, black: Bool) -> CGFloat? {
        let white = black ? midi - 1 : midi
        guard let i = whites.firstIndex(of: white) else { return nil }
        return CGFloat(i + (black ? 1 : 0)) * whiteWidth
    }

    private static func isBlack(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(((midi % 12) + 12) % 12) }

    /// What the marks draw of each cue: its hand, whether it is the next place (dashed), the keys covered and the
    /// thumb's key. A cue whose words change but whose marks do not (a hand that stays, then is told to stay) draws
    /// nothing new, so the marks are not redrawn for it.
    private static func drawn(_ cues: [HandCueLine]) -> [[Int]] {
        var out: [[Int]] = []
        for cue in cues {
            let place = cue.place
            let hand: Int = place.hand == .right ? 0 : 1
            let next: Int = cue.kind == .next ? 1 : 0
            out.append([hand, next, place.lowMidi, place.highMidi, place.thumbMidi])
        }
        return out
    }

    static func == (a: HandPlaceMarks, b: HandPlaceMarks) -> Bool {
        guard a.whites == b.whites, a.whiteWidth == b.whiteWidth, a.keyHeight == b.keyHeight else { return false }
        return drawn(a.cues) == drawn(b.cues)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(cues, id: \.place.attackId) { cue in
                let place = cue.place
                let ink = HandsLayer.colour(place.hand)
                let dashed = cue.kind == .next
                let low = whites.first.map { max(place.lowMidi, $0) } ?? place.lowMidi
                let high = whites.last.map { min(place.highMidi, $0) } ?? place.highMidi
                if let left = x(low, black: false), let right = x(high, black: false), right >= left {
                    let bar = RoundedRectangle(cornerRadius: 3)
                    Group {
                        if dashed {
                            bar.strokeBorder(ink, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                        } else {
                            bar.fill(ink.opacity(0.85))
                        }
                    }
                    .frame(width: right + whiteWidth - left - 4, height: 7)
                    .offset(x: left + 2, y: 1)
                }
                let black = HandPlaceMarks.isBlack(place.thumbMidi)
                if let at = x(place.thumbMidi, black: black) {
                    let size = min(max(whiteWidth * 0.62, 14), 22)
                    let centre = black ? at : at + whiteWidth / 2
                    let y = black ? keyHeight * 0.62 - size - 4 : keyHeight * 0.62 + 4
                    Text("1")
                        .font(.system(size: size * 0.68, weight: .heavy, design: .rounded))
                        .foregroundStyle(dashed ? ink : .white)
                        .frame(width: size, height: size)
                        .background(Circle().fill(dashed ? Color.white : ink))
                        .overlay(Circle().strokeBorder(ink, style: StrokeStyle(lineWidth: 1.5, dash: dashed ? [3, 2] : [])))
                        .offset(x: centre - size / 2, y: y)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The suggested hands (Hand guide, Drawn hands), seen from above as a player sees their own: fingertips on the keys
/// the music's finger numbers give, knuckles just in front of the keys, the thumb from low on the palm pointing a
/// little in toward the fingers, and the palm coming toward the player into a strip below the keys, where it fades out. The shapes come from `HandPicture` (PracticeEngine),
/// which `pianotool hand-svg` also draws for checking without an iPad. Redrawn only when the hands move, not for a key
/// press (Equatable). The finger numbers are a separate, lighter layer, so the finger that plays next can light up.
struct HandsLayer: View, Equatable {
    /// One picture per hand, from `HandPictureMemo` (looked up when the hands change).
    let pictures: [HandPicture]
    /// The keys' length; the hands' strip is below it.
    let keyHeight: CGFloat
    let rest: CGFloat

    static func colour(_ hand: Hand) -> Color {
        hand == .right ? Color.rightHand : Color.leftHand
    }
    /// For words and small letters in the hand's colour: the left hand's orange a shade deeper, so text passes
    /// 4.5 : 1 (UX plan 8.2); the right hand's violet already does (6.7 : 1).
    static func textColour(_ hand: Hand) -> Color {
        hand == .right ? Color.rightHand : Color.leftHandText
    }
    /// The skin: a light tint of the hand's colour, a little deeper toward the wrist.
    static func skin(_ hand: Hand) -> (light: Color, deep: Color) {
        hand == .right
            ? (Color(red: 0.914, green: 0.898, blue: 0.98), Color(red: 0.81, green: 0.776, blue: 0.95))
            : (Color(red: 0.984, green: 0.918, blue: 0.859), Color(red: 0.945, green: 0.812, blue: 0.682))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Each hand its own Equatable view: when one hand moves, the other is not drawn again.
            ForEach(pictures.indices, id: \.self) { index in
                DrawnHand(pic: pictures[index], keyHeight: keyHeight, rest: rest).equatable()
            }
        }
        .frame(width: nil, height: keyHeight + rest, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One drawn hand of `HandsLayer`. Few views, so moving a hand is quick to draw (speed budget): all the outlines of a
/// layer as one path, the fills, then the creases and the nails each as one path.
struct DrawnHand: View, Equatable {
    let pic: HandPicture
    let keyHeight: CGFloat
    let rest: CGFloat

    var body: some View {
        let total = keyHeight + rest
        let keysShare = total > 0 ? keyHeight / total : 1
        let ink = HandsLayer.colour(pic.hand)
        let tint = HandsLayer.skin(pic.hand)
        let fill = LinearGradient(stops: [.init(color: tint.light, location: 0), .init(color: tint.light, location: keysShare),
                                          .init(color: tint.deep, location: 1)], startPoint: .top, endPoint: .bottom)
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                // The thumb and hand as one shape, or the thumb first when it passes under the hand, so it shows going
                // under (`layers`). Within each, the outline of every part first, then every part filled on top: only
                // the outer edge shows, so the parts read as one. (Each part is filled on its own: two parts drawn in
                // opposite directions would leave a hole where they overlap if filled as one path.)
                let layers = pic.layers
                ForEach(layers.indices, id: \.self) { layer in
                    let shapes = layers[layer]
                    Path(joined: shapes).stroke(ink.opacity(0.55), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
                    ForEach(shapes.indices, id: \.self) { i in Path(shapes[i]).fill(fill) }
                }
                Path(joined: pic.creases).stroke(ink.opacity(0.28), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                // The nails do not overlap, so they fill as one path.
                let nails = Path(joined: pic.nails)
                nails.fill(Color.white.opacity(0.75))
                nails.stroke(ink.opacity(0.35), lineWidth: 1)
            }
            // The back of the hand fades out toward the player, so it reads as a hand coming from below.
            .mask(LinearGradient(stops: [.init(color: .white, location: 0),
                                         .init(color: .white, location: total > 0 ? (keyHeight + rest * HandPicture.fadeFrom) / total : 1),
                                         .init(color: .white.opacity(0.15), location: 1)], startPoint: .top, endPoint: .bottom))
            Text(pic.hand == .right ? "R" : "L")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(ink)
                .position(CGPoint(x: pic.label.x, y: pic.label.y))
        }
    }
}

/// The finger numbers on the drawn hands: on each finger, over the key it plays, large enough to read from the bench.
/// The finger that plays next is filled in the hand's colour, so a glance at the hand shows which finger goes down.
/// A finger the music does not number (filled in between) has a fainter number.
struct FingerNumbersLayer: View {
    let hands: [HandShape]
    /// The same pictures as `HandsLayer`, in the same order as `hands`.
    let pictures: [HandPicture]
    let whiteWidth: CGFloat
    let keyHeight: CGFloat
    let rest: CGFloat
    /// Keys to press now.
    let pressing: Set<Int>

    var body: some View {
        // 18 points where the keys are wide (an iPad held sideways); smaller on narrow keys (Split View), so the
        // numbers of neighbouring fingers do not run into each other.
        let size = CGFloat(HandPicture.numberSize(whiteWidth: Double(whiteWidth)))
        ZStack(alignment: .topLeading) {
            ForEach(pictures.indices, id: \.self) { index in
                let pic = pictures[index]
                let shape = hands[index]
                let ink = HandsLayer.colour(shape.hand)
                ForEach(0..<5, id: \.self) { i in
                    let now = shape.keys[i].map { pressing.contains($0) } ?? false
                    let fromMusic = shape.isFromMusic(i + 1)
                    Text("\(i + 1)")
                        .font(.system(size: size, weight: .heavy, design: .rounded))
                        .foregroundStyle(now ? Color.white : ink.opacity(fromMusic ? 1 : 0.6))
                        .frame(width: size * HandPicture.discScale, height: size * HandPicture.discScale)
                        .background(Circle().fill(now ? ink : Color.white.opacity(0.92)))
                        .overlay(Circle().stroke(ink.opacity(now || fromMusic ? 0.9 : 0.45), lineWidth: 1.5))
                        .overlay(Circle().stroke(ink.opacity(now ? 0.3 : 0), lineWidth: 5).padding(-3))
                        .position(CGPoint(x: pic.numbers[i].x, y: pic.numbers[i].y))
                }
            }
        }
        .frame(width: nil, height: keyHeight + rest, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension Path {
    /// One of `HandPicture`'s shapes.
    init(_ shape: HandPicture.Shape) {
        self.init()
        add(shape)
    }

    /// Several of `HandPicture`'s shapes as one path (each starts its own outline).
    init(joined shapes: [HandPicture.Shape]) {
        self.init()
        for shape in shapes { add(shape) }
    }

    private mutating func add(_ shape: HandPicture.Shape) {
        for segment in shape {
            switch segment {
            case .move(let p): move(to: CGPoint(x: p.x, y: p.y))
            case .line(let p): addLine(to: CGPoint(x: p.x, y: p.y))
            case .quad(let p, let c): addQuadCurve(to: CGPoint(x: p.x, y: p.y), control: CGPoint(x: c.x, y: c.y))
            case .cubic(let p, let c1, let c2):
                addCurve(to: CGPoint(x: p.x, y: p.y), control1: CGPoint(x: c1.x, y: c1.y), control2: CGPoint(x: c2.x, y: c2.y))
            case .close: closeSubpath()
            }
        }
    }
}

/// Keeps the drawn hands' geometry between key presses. A key press redraws the keyboard, but the hands only move when
/// the music's hand positions do, so the pictures are looked up only when the hands or the keyboard's size change. The
/// pictures themselves come from `cache`, worked out ahead of the run on another thread (`KeyboardView.upcomingHands`);
/// one not ready yet is worked out here, on the main thread, about half a millisecond.
final class HandPictureMemo {
    let cache = HandPictureCache()
    private var hands: [HandShape]?
    private var geometry: HandPictureCache.Geometry?
    private var pictures: [HandPicture] = []

    func pictures(for hands: [HandShape], in geometry: HandPictureCache.Geometry) -> [HandPicture] {
        if hands == self.hands, geometry == self.geometry { return pictures }
        self.hands = hands
        self.geometry = geometry
        pictures = hands.map { cache.picture(for: $0, in: geometry) }
        return pictures
    }
}

/// What the drawn hands are worked out ahead for: the passage's hand shapes on this keyboard.
private struct HandsAhead: Equatable {
    var shapes: [HandShape]
    var geometry: HandPictureCache.Geometry?
}
