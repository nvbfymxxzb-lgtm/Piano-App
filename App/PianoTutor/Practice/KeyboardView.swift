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
    /// The finger for each dotted key, for VoiceOver only: the hand's line says just "stay." where the key that lights up
    /// shows the rest.
    var keyFingers: [Int: Int] = [:]
    /// The hand-position hints (`HandPlaces`): a bar over the keys each hand covers and a "1" on the thumb's key; while a
    /// line says "Then", a dashed ring with the finger's number on the key the hand goes to.
    var handCues: [HandCueLine] = []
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
        keyHands[note].map { HandsLayer.colour($0) } ?? Color.now
    }

    private func color(_ mark: KeyMark) -> Color {
        switch mark {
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
            let height = max(geometry.size.height, 20)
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
                    HandPlaceMarks(cues: handCues, coming: handCues.compactMap { cue in
                        // Not on a key that is asked for, or held, now.
                        cue.comingKey.flatMap { marks[$0.midi] == nil ? HandPlaceMarks.Coming(hand: cue.hand, midi: $0.midi, finger: $0.finger ?? 0) : nil }
                    }, whites: whites, whiteWidth: whiteWidth, keyHeight: height)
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
                keyHands[note].map { "\(MIDINote.name(note)) (\($0 == .right ? "right" : "left") hand\(keyFingers[note].map { ", finger \($0)" } ?? ""))" } ?? MIDINote.name(note)
            }
            parts.append("Highlighted: \(named.joined(separator: ", ")).")
        }
        if !wrong.isEmpty { parts.append("Wrong keys held: \(wrong.joined(separator: ", ")).") }
        for cue in handCues where !cue.isEmpty { parts.append(cue.sentence) }
        return parts.joined(separator: " ")
    }
}

/// The hand-position hints on the keys: over each hand's keys a bar in the hand's colour, and on the thumb's key a
/// "1" disc, so "thumb (1) on C" can be found on the keyboard at a glance. They show where the hand is now; the key
/// it goes to on the very next notes has a dashed ring with the finger's number (dashed: not yet). Nothing for a hand with nothing left to play. Few views, Equatable: redrawn only when a hint changes,
/// not for a key press (speed budget).
struct HandPlaceMarks: View, Equatable {
    struct Coming: Equatable { let hand: Hand, midi: Int, finger: Int }
    let cues: [HandCueLine]
    let coming: [Coming]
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

    /// What the marks draw of each cue: its hand, the keys covered and the thumb's key. A cue whose words change but
    /// whose marks do not (a hand that stays, then is told to stay) draws nothing new, so the marks are not redrawn.
    private static func drawn(_ cues: [HandCueLine]) -> [[Int]] {
        cues.filter { !$0.isEmpty }.map { [$0.hand == .right ? 0 : 1, $0.place.lowMidi, $0.place.highMidi, $0.place.thumbMidi] }
    }

    static func == (a: HandPlaceMarks, b: HandPlaceMarks) -> Bool {
        guard a.whites == b.whites, a.whiteWidth == b.whiteWidth, a.keyHeight == b.keyHeight, a.coming == b.coming else { return false }
        return drawn(a.cues) == drawn(b.cues)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(cues.filter { !$0.isEmpty }, id: \.hand) { cue in
                let place = cue.place
                let ink = HandsLayer.colour(place.hand)
                let low = whites.first.map { max(place.lowMidi, $0) } ?? place.lowMidi
                let high = whites.last.map { min(place.highMidi, $0) } ?? place.highMidi
                if let left = x(low, black: false), let right = x(high, black: false), right >= left {
                    RoundedRectangle(cornerRadius: 3).fill(ink.opacity(0.85))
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
                        .foregroundStyle(.white)
                        .frame(width: size, height: size)
                        .background(Circle().fill(ink))
                        .offset(x: centre - size / 2, y: y)
                }
            }
            ForEach(coming, id: \.hand) { ring($0) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func ring(_ next: Coming) -> some View {
        let black = HandPlaceMarks.isBlack(next.midi), ink = HandsLayer.colour(next.hand)
        // A thumb's "1" on that key already takes the place.
        if !cues.contains(where: { !$0.isEmpty && $0.place.thumbMidi == next.midi }), let at = x(next.midi, black: black) {
            let size = min(max(whiteWidth * 0.66, 15), 24)
            Text("\(next.finger)")
                .font(.system(size: size * 0.66, weight: .heavy, design: .rounded))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(ink, style: StrokeStyle(lineWidth: 1.5, dash: [4, 2])))
                .offset(x: (black ? at : at + whiteWidth / 2) - size / 2, y: black ? keyHeight * 0.62 - size - 4 : keyHeight * 0.62 + 4)
        }
    }
}

enum HandsLayer {
    static func colour(_ hand: Hand) -> Color {
        hand == .right ? .rightHand : .leftHand
    }

    static func textColour(_ hand: Hand) -> Color { colour(hand) }
}
