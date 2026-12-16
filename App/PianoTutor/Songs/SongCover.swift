import SwiftUI
import PianoCore

/// The look shared by the song covers and cards (docs/UX-PLAN.md 5.2): one colour and one music shape per style,
/// drawn by the app (no pictures to license). Dark enough that white marks on them pass contrast.
struct SongStyleLook {
    let color: Color
    let symbol: String
    let name: String

    init(_ style: SongStyle?) {
        switch style {
        case .classical: color = Color(red: 0.25, green: 0.28, blue: 0.56); symbol = "music.quarternote.3"; name = "Classical"
        case .folk: color = Color(red: 0.16, green: 0.43, blue: 0.32); symbol = "music.note"; name = "Folk and hymns"
        case .jazz: color = Color(red: 0.62, green: 0.34, blue: 0.08); symbol = "music.note.list"; name = "Ragtime and jazz"
        case .rock: color = Color(red: 0.64, green: 0.17, blue: 0.20); symbol = "bolt.fill"; name = "Rock and blues"
        case nil: color = Color(red: 0.38, green: 0.41, blue: 0.46); symbol = "doc.richtext"; name = "Imported"
        }
    }
}

/// A song's cover (UX plan 8.6): its opening notes drawn as notes on faint staff lines, rising and falling as the tune
/// does, on its style's colour, with the level in a white disc, so no two songs look alike. One Canvas of plain shapes
/// from notes worked out once per song (`CoverMelodies`); never on screen during a run. A cover with no notes (an empty
/// import) keeps its style's music shape.
struct SongCover: View {
    let style: SongStyle?
    let level: Int
    let size: CGFloat
    /// The opening notes, as MIDI numbers.
    let melody: [Int]

    init(style: SongStyle?, level: Int, size: CGFloat, melody: [Int] = []) {
        self.style = style
        self.level = level
        self.size = size
        self.melody = melody
    }

    /// The song's own cover, drawn from its opening notes.
    init(song: SongEntry, size: CGFloat) {
        self.init(style: song.style, level: song.level, size: size, melody: CoverMelodies.shared.notes(for: song))
    }

    var body: some View {
        let look = SongStyleLook(style)
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        // Fewer notes on a small cover, so each stays a note.
        let notes = Array(melody.prefix(size >= 90 ? 8 : (size >= 50 ? 7 : 6)))
        ZStack {
            shape.fill(look.color)
            shape.fill(LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0), Color.black.opacity(0.14)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            if notes.count >= 2 {
                Canvas { context, canvasSize in CoverDrawing.draw(notes, in: &context, size: canvasSize) }
            } else {
                StaffLines()
                    .stroke(Color.white.opacity(0.18), lineWidth: max(1, size / 70))
                    .padding(.vertical, size * 0.3)
                Image(systemName: look.symbol)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .offset(x: -size * 0.06, y: -size * 0.04)
            }
            Text("\(level)")
                .font(.system(size: size * 0.18, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(look.color)
                .frame(width: size * 0.26, height: size * 0.26)
                .background(Circle().fill(Color.white))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(size * 0.05)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level), \(look.name)")
    }
}

/// A cover's notes, laid out on the unit square and scaled to the cover: five staff lines, the tune's line, and each
/// note as a tilted head with its stem up. The notes keep clear of the level disc in the corner (the mockup's numbers,
/// docs/ux-audit/phase8/8.6-covers-and-icon.png).
private enum CoverDrawing {
    static func draw(_ notes: [Int], in context: inout GraphicsContext, size: CGSize) {
        let s = min(size.width, size.height)
        func point(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * s, y: p.y * s) }
        var staff = Path()
        for i in 0..<5 {
            let y = 0.22 + CGFloat(i) * 0.12
            staff.move(to: point(CGPoint(x: 0, y: y)))
            staff.addLine(to: point(CGPoint(x: 1, y: y)))
        }
        context.stroke(staff, with: .color(Color.white.opacity(0.16)), lineWidth: max(0.75, s / 90))
        // Higher notes higher, over at least a fifth, so a tune of three notes is not stretched across the cover.
        let low = notes.min() ?? 60, high = notes.max() ?? 60
        let span = CGFloat(max(high - low, 7)), middle = CGFloat(low + high) / 2
        let x0: CGFloat = 0.13, x1: CGFloat = 0.80
        let step = (x1 - x0) / CGFloat(max(1, notes.count - 1))
        let places = notes.enumerated().map { index, midi in
            CGPoint(x: x0 + CGFloat(index) * step, y: 0.47 - (CGFloat(midi) - middle) / span * 0.34)
        }
        var tune = Path()
        tune.addLines(places.map(point))
        context.stroke(tune, with: .color(Color.white.opacity(0.4)), style: StrokeStyle(lineWidth: max(1, s * 0.012), lineJoin: .round))
        let headWidth = min(0.11, step * 0.95), headHeight = headWidth * 0.72
        let stemWidth = max(1 / s, 0.014), stemLength: CGFloat = 0.22
        let head = Path(ellipseIn: CGRect(x: -headWidth * s / 2, y: -headHeight * s / 2, width: headWidth * s, height: headHeight * s))
            .applying(CGAffineTransform(rotationAngle: -.pi / 9))
        for place in places {
            let stem = CGRect(x: (place.x + headWidth * 0.45 - stemWidth) * s, y: (place.y - stemLength) * s,
                              width: stemWidth * s, height: stemLength * s)
            context.fill(Path(stem), with: .color(.white))
            context.fill(head.applying(CGAffineTransform(translationX: place.x * s, y: place.y * s)), with: .color(.white))
        }
    }
}

/// Each song's opening notes for its cover, worked out the first time its cover is drawn and kept while the app runs.
final class CoverMelodies: @unchecked Sendable {
    static let shared = CoverMelodies()
    private var known: [String: [Int]] = [:]
    private let lock = NSLock()

    func notes(for song: SongEntry) -> [Int] {
        // The note count is in the key, so a song imported again under the same name is worked out again.
        let key = "\(song.id)|\(song.score.notes.count)"
        lock.lock()
        defer { lock.unlock() }
        if let notes = known[key] { return notes }
        let notes = song.score.openingMelody(count: 8)
        known[key] = notes
        return notes
    }
}

/// Five evenly spaced lines across the cover, like a staff.
private struct StaffLines: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for i in 0..<5 {
            let y = rect.minY + rect.height * CGFloat(i) / 4
            p.move(to: CGPoint(x: rect.minX, y: y))
            p.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return p
    }
}

/// A ring for the steps done, with the count in the middle ("4 of 29" read out in words).
struct StepsRing: View {
    let done: Int
    let total: Int
    let size: CGFloat

    init(done: Int, total: Int, size: CGFloat) {
        self.done = done
        self.total = total
        self.size = size
    }

    var body: some View {
        let fraction = total > 0 ? Double(done) / Double(total) : 0
        let finished = total > 0 && done == total
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: size * 0.1)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(finished ? Color.correct : Color.accentColor, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if finished {
                    Image(systemName: "checkmark").font(.system(size: size * 0.3, weight: .bold)).foregroundStyle(Color.correct)
                } else {
                    Text("\(done)").font(.system(size: size * 0.28, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("of \(total)").font(.system(size: size * 0.15, weight: .medium)).foregroundStyle(Color.readableSecondary).monospacedDigit()
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(finished ? "All \(total) steps done" : "\(done) of \(total) steps done")
    }
}

extension Font {
    /// Song titles in the iPad's built-in serif type, like a printed score.
    static func songTitle(_ style: Font.TextStyle) -> Font { .serifTitle(style) }
}
