import SwiftUI
import PianoCore

/// Only used in Drawn hands. No run-time mesh, lighting calculations or continuous animation.
private final class PoseImages {
    static let shared = PoseImages()
    private let cache = NSCache<NSString, UIImage>()

    private init() { cache.totalCostLimit = 18 * 1024 * 1024 }

    func image(for part: PracticeHands.Part) -> UIImage? {
        guard let asset = part.asset else { return nil }
        if let image = cache.object(forKey: asset as NSString) { return image }
        guard let url = part.imageURL, let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: asset as NSString, cost: Int(image.size.width * image.size.height) * 4)
        return image
    }
}

struct DrawnKeyboard: View, Equatable {
    let frame: PracticeHands
    let range: ClosedRange<Int>
    var marks: [Int: KeyMark] = [:]
    var labels: [Int: String] = [:]
    var rest: CGFloat = 0
    var inspecting: Hand?

    private var accessibilityText: String {
        var words = ["Piano keyboard."]
        for part in frame.parts where inspecting == nil || part.hand == inspecting {
            let side = part.hand == .left ? "Left" : "Right"
            for target in part.targets {
                let number = target.finger.map { "finger \($0)" } ?? "finger unspecified"
                let played = marks[target.midi] == .correct ? ", played" : ""
                words.append("\(side) hand, \(number) on \(MIDINote.name(target.midi))\(played).")
            }
        }
        for pitch in marks.keys.sorted() where marks[pitch] == .wrong {
            words.append("Wrong key held, \(MIDINote.name(pitch)).")
        }
        words += frame.cues.filter { !$0.isEmpty && (inspecting == nil || $0.hand == inspecting) }.map(\.sentence)
        return words.joined(separator: " ")
    }

    var body: some View {
        Canvas { context, size in
            paint(in: &context, size: size)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func paint(in context: inout GraphicsContext, size: CGSize) {
        guard size.width > 1, size.height > rest else { return }
        let h = inspecting == nil ? size.height - rest : size.height * 0.48
        let notes = PracticeHands.keyboard(range, width: size.width, height: h, detail: inspecting != nil)
        let origin = HandShape.centre(of: notes.lowerBound) - 0.5
        let w = size.width / (HandShape.centre(of: notes.upperBound) + 0.5 - origin)
        let plan = frame.layout(lowest: notes.lowerBound, whiteWidth: w, keyHeight: h, inspecting: inspecting)
        func x(_ note: Int) -> CGFloat { (HandShape.centre(of: note) - origin) * w }
        let bare = plan.pictures.isEmpty
        let keyBed = CGRect(x: 0, y: 0, width: size.width, height: h + 2)
        context.fill(Path(keyBed), with: .color(Color.ink.opacity(0.18)))
        for dark in [false, true] {
            for note in notes where (HandShape.centre(of: note).rounded() == HandShape.centre(of: note)) == dark {
                let key = plan.keys.first { $0.midi == note }
                let mark = marks[note]
                let width = dark ? w * 0.61 : w - 0.8
                let height = dark ? plan.blackHeight : h
                let rect = CGRect(x: x(note) - width / 2, y: 0, width: max(width, 1), height: height)
                let path = Path(roundedRect: rect, cornerRadius: min(2, width / 4))
                var ink: Color = dark ? Color(red: 0.11, green: 0.12, blue: 0.16) : .white
                if let first = key?.targets.first {
                    let hand = HandsLayer.colour(first.hand)
                    ink = dark ? hand : hand.opacity(0.38)
                }
                switch mark {
                case .correct: ink = .correct
                case .wrong: ink = .wrong
                case .shown where key == nil, .expected where key == nil: ink = .now
                case .neutral: ink = .gray
                default: break
                }
                if dark {
                    context.fill(path.offsetBy(dx: 0, dy: 2), with: .color(.black.opacity(0.22)))
                }
                context.fill(path, with: .color(ink))
                if dark {
                    let lip = CGRect(x: rect.minX + 1, y: height - 4, width: max(1, width - 2), height: 3)
                    context.fill(Path(roundedRect: lip, cornerRadius: 1), with: .color(.white.opacity(0.15)))
                }
                context.stroke(path, with: .color(.black.opacity(dark ? 0.6 : 0.30)), lineWidth: 0.8)
                if let first = key?.targets.first, mark != .correct && mark != .wrong {
                    context.stroke(path, with: .color(HandsLayer.colour(first.hand)), lineWidth: min(1.8, w * 0.07))
                }
                if !dark && note % 12 == 0 && key == nil && w >= 15 {
                    draw("C\(note / 12 - 1)", in: &context, at: CGPoint(x: x(note), y: h - 10),
                         size: min(12, w * 0.39), color: .readableSecondary)
                }
            }
        }
        for picture in plan.pictures {
            guard let bitmap = PoseImages.shared.image(for: picture.part) else { continue }
            let rect = CGRect(x: picture.x, y: picture.y, width: picture.width, height: picture.height)
            var layer = context
            if picture.isFaint { layer.opacity = 0.45 }
            layer.draw(Image(uiImage: bitmap), in: rect)
        }
        // One target per physical key. A unison shows both assignments inside a single column.
        for key in plan.keys {
            let d = key.diameter
            let shared = key.targets.count > 1
            let mark = marks[key.midi]
            for (i, target) in key.targets.enumerated() {
                let flag = target.hand == .left ? "L" : "R"
                let number = target.finger.map(String.init) ?? ""
                let text = mark == .correct ? "✓" : mark == .wrong ? "×" : number.isEmpty ? flag : number
                let ink: Color = mark == .correct ? .correct : mark == .wrong ? .wrong : HandsLayer.colour(target.hand)
                let tall = bare && !shared && !number.isEmpty
                let height = shared ? min(d * 0.88, h * 0.21) : tall ? min(d * 1.7, h * 0.44) : d
                let y = key.y + (shared ? (i == 0 ? -0.5 : 0.5) * height : 0)
                let rect = CGRect(x: key.x - d / 2, y: y - height / 2, width: d, height: height)
                let path = Path(roundedRect: rect, cornerRadius: bare ? 4 : d / 2)
                context.fill(path, with: .color(ink))
                context.stroke(path, with: .color(.white), lineWidth: 1)
                if tall {
                    draw(flag, in: &context, at: CGPoint(x: key.x, y: y - height * 0.27),
                         size: min(12, height * 0.34), color: .white)
                }
                draw(shared && !number.isEmpty ? flag + text : text, in: &context,
                     at: CGPoint(x: key.x, y: y + (tall ? height * 0.15 : 0)),
                     size: d * (shared ? 0.52 : 0.72), color: .white)
            }
            if let label = labels[key.midi], mark == .expected {
                let offset = bare ? min(d * 0.85, h * 0.22) : d * 0.5
                let y = key.y - offset - 8
                if y > 6 {
                    draw(label, in: &context, at: CGPoint(x: key.x, y: y), size: min(12, w * 0.43), color: .white, tag: true)
                }
            }
        }
        // The key a hand goes to on the very next notes, while its line says "Then": dashed, as it is not yet time.
        for cue in frame.cues where inspecting == nil {
            guard let next = cue.comingKey, notes.contains(next.midi), marks[next.midi] == nil,
                  !plan.keys.contains(where: { $0.midi == next.midi }) else { continue }
            let black = HandShape.centre(of: next.midi).rounded() == HandShape.centre(of: next.midi)
            let d = min(w * 0.78, 26), y = black ? plan.blackHeight - d * 0.7 : h * 0.75
            let circle = Path(ellipseIn: CGRect(x: x(next.midi) - d / 2, y: y - d / 2, width: d, height: d))
            context.fill(circle, with: .color(.white))
            context.stroke(circle, with: .color(HandsLayer.colour(cue.hand)), style: StrokeStyle(lineWidth: 1.8, dash: [4, 2.5]))
            draw("\(next.finger ?? 0)", in: &context, at: CGPoint(x: x(next.midi), y: y), size: d * 0.66, color: HandsLayer.colour(cue.hand))
        }
        // Wrong notes can be underneath a hand. Keep the cross visible above it.
        for (note, mark) in marks where (mark == .wrong || mark == .correct) && notes.contains(note) &&
            !plan.keys.contains(where: { $0.midi == note }) {
            let y = HandShape.centre(of: note).rounded() == HandShape.centre(of: note) ? h * 0.25 : h * 0.75
            let rect = CGRect(x: x(note) - w * 0.42, y: y - w * 0.42, width: w * 0.84, height: w * 0.84)
            context.fill(Path(ellipseIn: rect), with: .color(mark == .wrong ? .wrong : .correct))
            draw(mark == .wrong ? "×" : "✓", in: &context, at: CGPoint(x: x(note), y: y),
                 size: w * 0.6, color: .white)
        }
    }

    private func draw(_ label: String, in context: inout GraphicsContext, at point: CGPoint,
                      size: CGFloat, color: Color, tag: Bool = false) {
        if tag {
            context.fill(Path(roundedRect: CGRect(x: point.x - size, y: point.y - 7, width: 2 * size, height: 14),
                              cornerRadius: 3), with: .color(.ink))
        }
        context.draw(Text(label).font(.system(size: size, weight: .bold, design: .rounded)).foregroundColor(color), at: point)
    }
}

/// Open between notes in Wait for me or before playing. Both panels use the same section of the keyboard.
struct HandInspection: View {
    let frame: PracticeHands
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let notes = frame.parts.flatMap { [$0.thumb] + $0.targets.map(\.midi) }
        let low = max(21, (notes.min() ?? 48) - 5)
        let high = min(108, (notes.max() ?? 72) + 5)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    ForEach(frame.parts, id: \.hand) { part in
                        Text(part.hand == .left ? "Left hand" : "Right hand")
                            .font(.headline).foregroundStyle(HandsLayer.colour(part.hand))
                        DrawnKeyboard(frame: frame, range: low...high, inspecting: part.hand)
                            .aspectRatio(1.78, contentMode: .fit)
                        if part.asset == nil {
                            Text("The key markers show the notes for this hand. A letter alone means the music gives no finger.")
                                .font(.footnote)
                        }
                    }
                }.padding()
            }
            .navigationTitle("Hand positions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
