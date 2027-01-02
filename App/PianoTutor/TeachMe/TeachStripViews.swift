import SwiftUI
import PianoCore

/// One box of the strip. The one being played is filled in and the others only outlined, so it never hangs on a colour;
/// one still to be answered is empty.
struct TeachBox: View {
    enum Look { case plain, now, blank, asked }
    let cell: TeachCell
    let hand: Hand
    let look: Look
    var height: CGFloat = 40

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let color = hand.teachColor
        Text(look == .blank || look == .asked ? "?" : cell.label)
            .font(cell.isRest ? .subheadline : .title3.weight(.bold))
            .foregroundStyle(look == .now ? Color.white : cell.isRest || look == .blank ? Color.readableSecondary : color)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 8)
            .frame(minWidth: 40, minHeight: height)
            .background(shape.fill(look == .now ? color : look == .blank ? Color.clear : color.opacity(0.10)))
            .overlay(shape.strokeBorder(look == .asked ? color : color.opacity(look == .now ? 0 : 0.35), lineWidth: look == .asked ? 3 : 1))
    }
}

/// The strip on a card: every bar, going onto a new line where one does not hold them.
struct TeachStripOnCard: View, Equatable {
    let strip: TeachStrip
    let names: [Int: String]
    var now: Int?
    /// In "From memory": which boxes are filled in, and the one asked for.
    var filled: [Bool]?
    var asked: Int?

    var body: some View {
        SideBySideOrUnder(spacing: 16, lineSpacing: 12) {
            ForEach(strip.bars) { bar in
                VStack(spacing: 5) {
                    HStack(spacing: 6) {
                        ForEach(Array(bar.cells), id: \.self) { i in
                            TeachBox(cell: strip.cells[i], hand: strip.hand, look: look(i))
                        }
                    }
                    Text(TeachStripWords.bar(bar.bar, names)).font(.footnote).foregroundStyle(Color.readableSecondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TeachStripWords.spoken(bar, strip, names, now: now, filled: filled))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func look(_ i: Int) -> TeachBox.Look {
        if let filled, filled.indices.contains(i), !filled[i] { return i == asked ? .asked : .blank }
        return i == now ? .now : .plain
    }
}

/// The strip under the music, in the chord hints' place and at their height, so that nothing moves. Only the bars that
/// fit show, a page of them at a time. It is drawn again only when the box changes.
struct TeachStripBar: View {
    @ObservedObject var guide: TeachGuide
    /// Sideways: one line, without the bars' numbers under the boxes.
    let oneLine: Bool
    @ScaledMetric(relativeTo: .title3) private var letter: CGFloat = 11.5
    /// The line of the bars' numbers under the boxes. The type stops growing at the size set below, and so does its line.
    @ScaledMetric(relativeTo: .caption) private var numbersLine: CGFloat = 16
    private var under: CGFloat { max(26, min(numbersLine, 28) + 6) }

    var body: some View {
        if let strip = guide.strip {
            GeometryReader { room in
                let page = strip.page(at: guide.current, room: Double(room.size.width) - 32, between: oneLine ? 46 : 16) { cell in
                    max(40, Double(letter) * Double(cell.label.count) + 16) + 6
                }
                HStack(spacing: 16) {
                    ForEach(page) { bar in
                        if oneLine {
                            HStack(spacing: 6) {
                                if guide.isNumbered { Text(guide.names[bar.bar] ?? "").font(.footnote).foregroundStyle(Color.readableSecondary) }
                                boxes(bar, strip, height: 28)
                            }
                        } else {
                            VStack(spacing: 2) {
                                boxes(bar, strip, height: max(26, room.size.height - under))
                                Text(guide.isNumbered ? TeachStripWords.bar(bar.bar, guide.names) : " ").font(.caption).foregroundStyle(Color.readableSecondary).lineLimit(1)
                            }
                        }
                    }
                }
                .frame(width: room.size.width, height: room.size.height)
            }
            .background(Color.paper)
            // The boxes have the hints' fixed height to fit in.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(strip))
        }
    }

    private func boxes(_ bar: TeachStrip.Bar, _ strip: TeachStrip, height: CGFloat) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(bar.cells), id: \.self) { i in
                TeachBox(cell: strip.cells[i], hand: strip.hand, look: i == guide.current ? .now : .plain, height: height)
            }
        }
    }

    /// "Left hand. Bar 2 of 4: G."
    private func spoken(_ strip: TeachStrip) -> String {
        let hand = strip.hand == .left ? "Left hand" : "Right hand"
        if !guide.isNumbered { return "\(hand). " + (guide.current.map { "Find \(strip.cells[$0].label)." } ?? strip.cells.map(\.label).joined(separator: ", ")) }
        guard let now = guide.current, let n = strip.bars.firstIndex(where: { $0.cells.contains(now) }) else {
            return "\(hand). " + strip.bars.map { TeachStripWords.spoken($0, strip, guide.names) }.joined(separator: ". ")
        }
        return "\(hand). Bar \(n + 1) of \(strip.bars.count): \(strip.cells[now].label)."
    }
}

enum TeachStripWords {
    /// "bar 3"; "start" for the notes before the first full bar.
    static func bar(_ bar: Int, _ names: [Int: String]) -> String {
        guard let name = names[bar], name != "0" else { return "start" }
        return "bar \(name)"
    }
    static func spoken(_ bar: TeachStrip.Bar, _ strip: TeachStrip, _ names: [Int: String], now: Int? = nil, filled: [Bool]? = nil) -> String {
        let boxes = bar.cells.map { i in filled.map { $0.indices.contains(i) && !$0[i] } ?? false ? "not filled in yet" : strip.cells[i].label }
        return "\(self.bar(bar.bar, names)): \(boxes.joined(separator: ", then "))\(now.map(bar.cells.contains) ?? false ? ", playing now" : "")"
    }
}

/// Each shape on a few keys with its fingers, side by side. All in one row wherever that can be read, smaller the more keys
/// there are, so that the button to go on is not pushed out of sight (picture 85c of build 641); in a narrow window under
/// each other.
struct TeachShapes: View {
    let shapes: [TeachShape]
    let hand: Hand

    private struct Size: Hashable { var white, height, finger: CGFloat }
    private static let large = Size(white: 34, height: 110, finger: 20), middle = Size(white: 26, height: 84, finger: 20), small = Size(white: 20, height: 74, finger: 16)
    private var first: Size { shapes.count > 2 ? Self.middle : Self.large }

    /// The sizes for one row, the largest first. The two smallest only for many keys: in a narrow window three chords are
    /// better under each other than tiny.
    private var sizes: [Size] {
        let keys = shapes.reduce(0) { $0 + Self.whites($1.keys.map(\.midi)) }
        return [Self.large, Self.middle, Self.small].filter { $0.white <= first.white }
            + (keys > 30 ? [Size(white: 16, height: 66, finger: 15), Size(white: 14, height: 62, finger: 14)] : [])
    }

    /// About how many white keys `KeysPicture` draws for these.
    private static func whites(_ keys: [Int]) -> Int { max(8, ((keys.max() ?? 0) - (keys.min() ?? 0) + 5) * 7 / 12 + 1) }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(sizes, id: \.self) { size in
                HStack(alignment: .top, spacing: 28) {
                    ForEach(shapes, id: \.label) { shape in named(shape) { keys(shape, size) } }
                }
            }
            SideBySideOrUnder(spacing: 28, lineSpacing: 16) {
                ForEach(shapes, id: \.label) { shape in
                    named(shape) { ViewThatFits(in: .horizontal) { keys(shape, first); keys(shape, Self.small) } }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func named<Picture: View>(_ shape: TeachShape, @ViewBuilder _ picture: () -> Picture) -> some View {
        VStack(spacing: 6) {
            Text(shape.label).font(.title3.weight(.bold)).foregroundStyle(hand.teachColor)
            picture()
        }
    }

    private func keys(_ shape: TeachShape, _ size: Size) -> some View {
        KeysPicture(keys: shape.keys.map { DrillKey(pitch: $0.pitch, finger: $0.finger) }, hand: hand, whiteWidth: size.white, height: size.height, fingerSize: size.finger)
    }
}
