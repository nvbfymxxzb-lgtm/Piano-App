import SwiftUI
import PianoCore

// How a hand gets along the keys (docs/TEACH-ME.md, "How the hands move"): the sentence on a card, the picture of its
// places, and the whole song's on the page with the lessons. `TeachRoutePicture` has the sizes.

/// The places over the keys, one under the other, with an arrow from each to the next: as wide as there is room for.
struct TeachRouteView: View {
    let route: TeachRoute
    let names: [Int: String]
    /// The most room it takes.
    var widest = 460.0
    /// Larger than on a card, where it stands alone.
    var large = 1.0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !route.marks.isEmpty {
            ViewThatFits(in: .horizontal) {
                picture(widest * large, large)
                picture(widest)
                picture(min(widest, 340))
                picture(250)
            }
        }
    }

    @ViewBuilder private func picture(_ room: Double, _ large: Double = 1) -> some View {
        let scale = max(large, typeSize.isAccessibilitySize ? 1.35 : 1.0)
        // Many places stand a little closer together.
        if let p = TeachRoutePicture(route, room: room, line: (route.marks.count > 4 ? 28 : 34) * scale, keyHeight: 64 * large, barRoom: 54 * scale, widest: 30 * large, fingerLine: 22 * scale) {
            Canvas { context, _ in draw(p, in: &context, scale) }
                .frame(width: p.width + 1, height: p.height)
                .accessibilityElement()
                .accessibilityLabel("The way: \(route.spoken).")
        }
    }

    private func draw(_ p: TeachRoutePicture, in context: inout GraphicsContext, _ scale: Double) {
        let color = p.hand.teachColor
        func line(_ a: TeachRoutePicture.Arrow) -> Path { Path { $0.move(to: CGPoint(x: a.x1, y: a.y1)); $0.addLine(to: CGPoint(x: a.x2, y: a.y2)) } }
        for t in p.threads { context.stroke(line(t), with: .color(color.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [2, 4])) }
        for k in p.whites {
            let path = Path(roundedRect: CGRect(x: k.x, y: k.y, width: k.width, height: k.height), cornerRadius: 3)
            context.fill(path, with: .color(k.isPlace ? color : .white))
            context.stroke(path, with: .color(Color.readableSecondary.opacity(0.6)), lineWidth: 1)
        }
        for k in p.blacks {
            let path = Path(roundedRect: CGRect(x: k.x, y: k.y, width: k.width, height: k.height), cornerRadius: 2)
            context.fill(path, with: .color(k.isPlace ? color : Color.ink))
            // A white edge, as in `KeysPicture`: the hand's dark colour would run into the keys beside it.
            if k.isPlace { context.stroke(path, with: .color(.white), lineWidth: 1.5) }
        }
        for k in p.whites + p.blacks where !k.fingers.isEmpty {
            context.draw(Text(k.fingers).font(.system(size: 15 * scale, weight: .bold)).foregroundColor(color), at: CGPoint(x: k.x + k.width / 2, y: p.height - p.fingerRoom / 2))
        }
        for a in p.arrows {
            let dx = a.x2 - a.x1, dy = a.y2 - a.y1, far = max(1, (dx * dx + dy * dy).squareRoot()), x = dx / far, y = dy / far
            var path = line(a)
            path.move(to: CGPoint(x: a.x2 - 7 * x - 4 * y, y: a.y2 - 7 * y + 4 * x))
            path.addLine(to: CGPoint(x: a.x2, y: a.y2))
            path.addLine(to: CGPoint(x: a.x2 - 7 * x + 4 * y, y: a.y2 - 7 * y - 4 * x))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        for (i, d) in p.discs.enumerated() {
            context.fill(Path(ellipseIn: CGRect(x: d.x - d.radius, y: d.y - d.radius, width: d.radius * 2, height: d.radius * 2)), with: .color(color))
            context.draw(Text(d.name).font(.system(size: 14 * scale, weight: .bold)).foregroundColor(.white), at: CGPoint(x: d.x, y: d.y))
            if p.isNamed(i) {
                context.draw(Text(TeachStripWords.bar(d.bar, names)).font(.system(size: 13 * scale)).foregroundColor(Color.readableSecondary), at: CGPoint(x: 0, y: d.y), anchor: .leading)
            }
        }
    }
}

/// On a lesson's card: the trick and the way. In one box, with the picture beside both, where there is room.
struct TeachTrickAndWay: View {
    let card: TeachCard
    let names: [Int: String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let trick = card.trick, let move = card.move, let route = card.route, !route.marks.isEmpty, !typeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 24) {
                    VStack(alignment: .leading, spacing: 14) { words("The trick: ", trick); words("The way: ", move) }
                        .frame(minWidth: 300, idealWidth: 340, maxWidth: .infinity, alignment: .leading)
                    TeachRouteView(route: route, names: names, widest: 380)
                }
                .cardBox()
                VStack(alignment: .leading, spacing: 18) {
                    words("The trick: ", trick).cardBox()
                    TeachWay(line: move, route: route, names: names)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 18) {
                if let trick = card.trick { words("The trick: ", trick).cardBox() }
                if let move = card.move { TeachWay(line: move, route: card.route, names: names) }
            }
        }
    }

    private func words(_ name: String, _ line: TeachLine) -> some View {
        (Text(name).fontWeight(.bold) + Text(line.text.barsTogether)).font(.title3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    func cardBox() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
    }
}

/// On a lesson's card: the sentence worth remembering about how the hand moves, and its picture.
struct TeachWay: View {
    let line: TeachLine
    let route: TeachRoute?
    let names: [Int: String]

    var body: some View {
        // Side by side where there is room, so that "Go on" is not pushed far down.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 24) {
                words.frame(minWidth: 300, idealWidth: 340, maxWidth: .infinity, alignment: .leading)
                if let route { TeachRouteView(route: route, names: names, widest: 380) }
            }
            VStack(alignment: .leading, spacing: 14) {
                words
                if let route { TeachRouteView(route: route, names: names) }
            }
        }
        .cardBox()
    }

    private var words: some View {
        (Text("The way: ").fontWeight(.bold) + Text(line.text.barsTogether)).font(.title3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// "Find the places": the same picture once more, larger, while the keys are found. Nothing where chords and shapes are asked for.
struct TeachWayToFind: View {
    let step: TeachStep
    let names: [Int: String]

    var body: some View {
        // What to do stands in the line over the keys (`PracticeLead`).
        // As large as the room over the keys holds without scrolling on the 11-inch iPad held sideways.
        if let route = step.route { TeachRouteView(route: route, names: names, large: [1.6, 1.6, 1.6, 1.6, 1.35, 1.3, 1.15][min(route.marks.count, 6)]) }
    }
}

/// The whole song's moves, each hand by itself, on the page with the lessons. Folded up until it is asked for.
struct TeachWholeWay: View {
    let plan: TeachPlan
    let song: SongEntry
    @Binding var isOpen: Bool

    private var hands: [Hand] { [Hand.left, .right].filter { !(plan.ways[$0] ?? []).isEmpty } }

    var body: some View {
        if !hands.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("How the hands move").font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text("Where each hand stays and where it goes, part by part. From one part to the next it can begin in a new place.").font(.body).fixedSize(horizontal: false, vertical: true)
                Button { isOpen.toggle() } label: {
                    Label(isOpen ? "Hide the moves" : "Show the moves", systemImage: isOpen ? "chevron.up" : "chevron.down").font(.headline).frame(minHeight: 44)
                }
                .secondaryButton()
                if isOpen {
                    let bars = TeachMeWords.names(song), names = song.barNames
                    ForEach(hands, id: \.self) { hand in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hand == .left ? "Left hand" : "Right hand").font(.title3.weight(.semibold)).foregroundStyle(hand.teachColor).accessibilityAddTraits(.isHeader)
                            CardRows(plan.ways[hand] ?? [], id: \.bars) { part in row(part, bars(part.bars), names) }
                        }
                        .padding(.top, 6)
                    }
                }
            }
            .pageCard(padding: 22)
        }
    }

    private func row(_ part: TeachWayPart, _ bars: String, _ names: [Int: String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text((bars.prefix(1).uppercased() + bars.dropFirst()).barsTogether).font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let route = part.route, !route.marks.isEmpty {
                // Side by side where there is room, as on a card: the whole song is a long list.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 24) {
                        sentence(part).frame(minWidth: 300, idealWidth: 340, maxWidth: .infinity, alignment: .leading)
                        TeachRouteView(route: route, names: names, widest: 380)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        sentence(part)
                        TeachRouteView(route: route, names: names)
                    }
                }
            } else {
                sentence(part)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sentence(_ part: TeachWayPart) -> some View {
        Text(part.line.text.barsTogether).font(.body).fixedSize(horizontal: false, vertical: true)
    }
}
