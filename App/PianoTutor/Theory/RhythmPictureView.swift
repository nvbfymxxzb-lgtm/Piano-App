import SwiftUI
import PianoCore

/// A rhythm exercise's picture (`RhythmPicture`): notes, tap dots and the count, painted once by SwiftUI. No web view, so
/// a page of them opens at once. VoiceOver hears it as one line.
struct RhythmPictureView: View, Equatable {
    let picture: RhythmPicture
    let look: RhythmPicture.Look
    let marks: [RhythmPicture.Mark]?

    init(_ picture: RhythmPicture, look: RhythmPicture.Look = .init(), marks: [RhythmPicture.Mark]? = nil) {
        self.picture = picture
        self.look = look
        self.marks = marks
    }

    var body: some View {
        Canvas { context, size in
            for shape in picture.shapes(width: Double(size.width), look: look, marks: marks) { Self.paint(shape, in: &context) }
        }
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(picture.height(look)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(picture.spoken(marks: marks))
        .accessibilityAddTraits(.isImage)
    }

    private static func paint(_ shape: RhythmPicture.Shape, in context: inout GraphicsContext) {
        switch shape {
        case .line(let points, let width, let ink):
            context.stroke(path(points), with: .color(color(ink)), lineWidth: CGFloat(width))
        case .fill(let points, let ink):
            context.fill(path(points), with: .color(color(ink)))
        case .head(let at, let width, let height):
            let oval = Path(ellipseIn: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
            let place = CGAffineTransform(translationX: CGFloat(at.x), y: CGFloat(at.y)).rotated(by: -.pi / 9)
            context.fill(oval.applying(place), with: .color(.ink))
        case .disc(let at, let radius, let ink):
            context.fill(circle(at, radius), with: .color(color(ink)))
        case .ring(let at, let radius, let width, let ink, let dashed):
            let dash: [CGFloat] = dashed ? [CGFloat(width) * 1.6, CGFloat(width) * 1.4] : []
            context.stroke(circle(at, radius), with: .color(color(ink)), style: StrokeStyle(lineWidth: CGFloat(width), dash: dash))
        case .text(let words, let at, let size, let bold, let serif, let ink):
            let font = Font.system(size: CGFloat(size), weight: bold ? .bold : .medium, design: serif ? .serif : .default)
            context.draw(Text(words).font(font).foregroundColor(color(ink)), at: CGPoint(x: at.x, y: at.y), anchor: .center)
        }
    }

    private static func path(_ points: [RhythmPicture.Point]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        return path
    }

    private static func circle(_ at: RhythmPicture.Point, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
    }

    private static func color(_ ink: RhythmPicture.Ink) -> Color {
        switch ink {
        case .ink: return .ink
        case .quiet: return .readableSecondary
        case .faint: return Color.ink.opacity(0.38)
        case .correct: return .correct
        case .timing: return .timing
        case .white: return .white
        }
    }
}

/// A choice of two or three across the width it is given ("Time you have", "Tap on", "Speed"), 50 points high for a tap
/// from the piano bench. The chosen one is white with its words in blue and bold; VoiceOver hears it as selected.
struct WideChoice<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, selection: Binding<Value>, options: [(value: Value, label: String)]) {
        self.title = title
        self._selection = selection
        self.options = options
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i], chosen = option.value == selection
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                Button { selection = option.value } label: {
                    Text(option.label)
                        .font(.body.weight(chosen ? .bold : .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(chosen ? Color.brand : Color.readableSecondary)
                        .padding(.horizontal, Space.s)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(chosen ? Color.white : Color.clear, in: shape)
                        .overlay(shape.stroke(Color.ink.opacity(chosen ? 0.14 : 0), lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title): \(option.label)")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.paperDeep, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .opacity(isEnabled ? 1 : 0.55)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// The words and picture of a wide button (Start, Try again, Hear the pattern), 60 points high.
struct WideButtonLabel: View {
    let title: String
    let symbol: String
    var symbolLast = false
    /// White on a filled button, blue on a pale one: said here because a Label's icon can take the button's own blue and
    /// vanish. Grey when the button is greyed out, where white would not show.
    var filled = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 10) {
            if !symbolLast { Image(systemName: symbol).accessibilityHidden(true) }
            Text(title).multilineTextAlignment(.center)
            if symbolLast { Image(systemName: symbol).accessibilityHidden(true) }
        }
        .font(.title3.weight(.semibold))
        .foregroundStyle(!isEnabled ? Color.secondary : (filled ? Color.white : Color.brand))
        .frame(maxWidth: .infinity, minHeight: 48)
    }
}

/// The round blue arrow, play or repeat sign on a card that is itself the button.
struct RoundSign: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Color.brand)
            .frame(width: 48, height: 48)
            .background(Color.brand.opacity(0.15), in: Circle())
            .accessibilityHidden(true)
    }
}
