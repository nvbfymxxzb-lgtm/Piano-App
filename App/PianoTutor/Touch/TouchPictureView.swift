import SwiftUI
import PianoCore

/// Your sound beside the one to aim for, from the core's shapes (`TouchPicture`). Every colour has a word, a shape or a
/// hatching with it.
struct TouchPictures: View, Equatable {
    let goal: TouchGoal
    let task: TouchTask
    let events: [PerformanceEvent]
    /// The room there is.
    let width: CGFloat

    static let gap: CGFloat = 16

    var body: some View {
        let beside = width >= 600
        let each = beside ? (width - Self.gap) / 2 : width
        // Never drawn for less than 400: in a narrow window the same picture a little smaller.
        let logical = max(400, each)
        if let pair = TouchPicture.pair(goal, task: task, events: events, width: Double(logical)) {
            let layout = beside ? AnyLayout(HStackLayout(spacing: Self.gap)) : AnyLayout(VStackLayout(spacing: Self.gap))
            layout {
                TouchPictureCanvas(picture: pair.mine, scale: each / logical)
                TouchPictureCanvas(picture: pair.aim, scale: each / logical)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.words(pair.mine))
        }
    }

    /// The picture's own words for what stands out: "gap, gap".
    private static func words(_ mine: TouchPicture) -> String {
        let marks = mine.words.filter { $0.kind == .mark }.map(\.text)
        return "A picture of your sound beside the one to aim for. " + (marks.isEmpty ? "Nothing stands out." : "Marked in yours: \(marks.joined(separator: ", ")).")
    }
}

private struct TouchPictureCanvas: View {
    let picture: TouchPicture
    let scale: CGFloat

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            draw(&context)
        }
        .frame(width: CGFloat(picture.width) * scale, height: CGFloat(picture.height) * scale)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Corner.button, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }

    private func draw(_ c: inout GraphicsContext) {
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x, y: y, width: max(w, 0), height: max(h, 0)) }
        for b in picture.blocks {
            let rect = box(b.x, b.y, b.width, b.height), colour = HandsLayer.colour(b.hand)
            switch b.kind {
            case .key:
                let shape = Path(roundedRect: rect, cornerRadius: 3)
                c.fill(shape, with: .color(colour)); c.stroke(shape, with: .color(.white), lineWidth: 1)
            case .ringing: c.fill(Path(rect), with: .color(colour.opacity(0.35)))
            case .pedal: c.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(.readableSecondary))
            }
        }
        for l in picture.lines {
            var line = Path()
            line.move(to: CGPoint(x: l.x1, y: l.y1)); line.addLine(to: CGPoint(x: l.x2, y: l.y2))
            switch l.kind {
            case .floor: c.stroke(line, with: .color(Color.ink.opacity(0.4)), lineWidth: 1.5)
            case .level:
                c.stroke(line, with: .color(.white), lineWidth: 3)
                c.stroke(line, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
            case .apart: c.stroke(line, with: .color(.ink), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
        }
        for z in picture.zones {
            let rect = box(z.x, z.y, z.width, z.height)
            c.fill(Path(rect), with: .color(.white.opacity(0.55)))
            var hatched = c
            hatched.clip(to: Path(rect))
            var lines = Path()
            for x in stride(from: rect.minX - rect.height, through: rect.maxX, by: 7) {
                lines.move(to: CGPoint(x: x, y: rect.maxY)); lines.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            }
            hatched.stroke(lines, with: .color(.timing), lineWidth: 2)
            c.stroke(Path(rect), with: .color(.timing), lineWidth: 1.5)
        }
        for w in picture.words {
            let at = CGPoint(x: w.x, y: w.y)
            switch w.kind {
            case .title: c.draw(Text(w.text).font(.system(size: 15, weight: .bold)).foregroundColor(.ink), at: at, anchor: .leading)
            case .lane: c.draw(Text(w.text).font(.system(size: 12)).foregroundColor(.readableSecondary), at: at, anchor: .leading)
            case .name: c.draw(Text(w.text).font(.system(size: 13)).foregroundColor(.ink), at: at)
            case .mark:
                let word = c.resolve(Text(w.text).font(.system(size: 12.5, weight: .bold)).foregroundColor(.timing))
                let size = word.measure(in: CGSize(width: 300, height: 40))
                let frame = Path(roundedRect: CGRect(x: at.x - size.width / 2 - 6, y: at.y - 9.5, width: size.width + 12, height: 19), cornerRadius: 5)
                c.fill(frame, with: .color(.white)); c.stroke(frame, with: .color(.timing), lineWidth: 1.5)
                c.draw(word, at: at)
            }
        }
    }
}
