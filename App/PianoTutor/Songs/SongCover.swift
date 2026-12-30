import SwiftUI
import UIKit
import PianoCore

/// The look shared by the song covers and cards (docs/UX-PLAN.md 5.2): one colour and one music shape per style,
/// drawn by the app (no pictures to license). Dark enough that white marks on them pass contrast.
struct SongStyleLook {
    let color: Color
    let symbol: String
    let name: String

    init(_ song: SongEntry) { self.init(song.style, fromChords: song.origin == .chords) }

    init(_ style: SongStyle?, fromChords: Bool = false) {
        if fromChords {
            color = Color(red: 0.36, green: 0.29, blue: 0.54); symbol = "square.and.pencil"; name = "From its chords"
            return
        }
        switch style {
        case .classical: color = Color(red: 0.25, green: 0.28, blue: 0.56); symbol = "music.quarternote.3"; name = "Classical"
        case .folk: color = Color(red: 0.16, green: 0.43, blue: 0.32); symbol = "music.note"; name = "Folk and hymns"
        case .jazz: color = Color(red: 0.62, green: 0.34, blue: 0.08); symbol = "music.note.list"; name = "Ragtime and jazz"
        case .pop: color = Color(red: 0.66, green: 0.18, blue: 0.47); symbol = "music.mic"; name = "Pop and film"
        case .rock: color = Color(red: 0.64, green: 0.17, blue: 0.20); symbol = "bolt.fill"; name = "Rock and blues"
        case nil: color = Color(red: 0.38, green: 0.41, blue: 0.46); symbol = "doc.richtext"; name = "Imported"
        }
    }
}

/// A song's cover (UX plan 8.6): its opening notes drawn as notes on faint staff lines, rising and falling as the tune
/// does, on its style's colour, with the level in a white disc, so no two songs look alike. A song made from chords has no
/// tune: its first chord's name stands there instead. Drawn once into a picture and
/// kept (`CoverPictures`), so a page of covers scrolls without drawing them again. A cover with no notes (an empty
/// import) keeps its style's music shape.
struct SongCover: View {
    @Environment(\.displayScale) private var displayScale
    let style: SongStyle?
    let level: Int
    let size: CGFloat
    /// The opening notes, as MIDI numbers.
    let melody: [Int]
    /// The first chord's name, for a song made from chords.
    let chord: String?

    init(style: SongStyle?, level: Int, size: CGFloat, melody: [Int] = [], chord: String? = nil) {
        self.chord = chord
        self.style = style
        self.level = level
        self.size = size
        self.melody = melody
    }

    /// The song's own cover, drawn from its opening notes.
    init(song: SongEntry, size: CGFloat) {
        self.init(style: song.style, level: song.level, size: size, melody: song.origin == .chords ? [] : CoverMelodies.shared.notes(for: song),
                  chord: song.origin == .chords ? song.coverName : nil)
    }

    var body: some View {
        // Fewer notes on a small cover, so each stays a note.
        CoverPicture(style: style, level: level, notes: Array(melody.prefix(size >= 90 ? 8 : (size >= 50 ? 7 : 6))), chord: chord,
                     size: CGSize(width: size, height: size), scale: displayScale)
    }
}

/// The same cover stretched to a wide picture, as wide as it is given room ("Good next pieces").
struct WideSongCover: View {
    @Environment(\.displayScale) private var displayScale
    let song: SongEntry
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            CoverPicture(style: song.style, level: song.level, notes: song.origin == .chords ? [] : CoverMelodies.shared.notes(for: song),
                         chord: song.origin == .chords ? song.coverName : nil,
                         size: CGSize(width: max(height, proxy.size.width.rounded(.down)), height: height), scale: displayScale)
        }
        .frame(height: height)
    }
}

private struct CoverPicture: View {
    let style: SongStyle?
    let level: Int
    let notes: [Int]
    let chord: String?
    let size: CGSize
    let scale: CGFloat

    var body: some View {
        let look = SongStyleLook(style, fromChords: chord != nil)
        ZStack {
            Image(uiImage: CoverPictures.shared.picture(style: style, level: level, notes: notes, chord: chord, size: size, scale: scale))
                .resizable()
            if notes.count < 2 && chord == nil {
                Image(systemName: look.symbol)
                    .font(.system(size: size.height * 0.4, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .offset(x: -size.height * 0.06, y: -size.height * 0.04)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level), \(look.name)")
    }
}

/// Covers already drawn, by what they show, their size and the screen's scale. The system may empty it when memory is
/// short; a cover is then drawn once more.
final class CoverPictures: @unchecked Sendable {
    static let shared = CoverPictures()
    private let cache = NSCache<NSString, UIImage>()

    func picture(style: SongStyle?, level: Int, notes: [Int], chord: String? = nil, size: CGSize, scale: CGFloat) -> UIImage {
        let key = "\(style?.rawValue ?? "-")|\(chord ?? "")|\(level)|\(notes)|\(size.width)x\(size.height)@\(scale)" as NSString
        if let known = cache.object(forKey: key) { return known }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            CoverDrawing.draw(notes, chord: chord, level: level, color: UIColor(SongStyleLook(style, fromChords: chord != nil).color), in: renderer.cgContext, size: size)
        }
        cache.setObject(picture, forKey: key)
        return picture
    }
}

/// A cover's drawing: the colour with a soft light across it, five staff lines, the tune's line, each note as a tilted
/// head with its stem up, and the level disc in the corner. Everything is measured from the height, so a wide cover is
/// the square one with its notes spread out. The notes keep clear of the disc (the mockups' numbers,
/// docs/ux-audit/phase8/8.6-covers-and-icon.png and docs/design/songs-page/mock.js).
private enum CoverDrawing {
    static func draw(_ notes: [Int], chord: String?, level: Int, color: UIColor, in context: CGContext, size: CGSize) {
        let s = size.height, wide = size.width > size.height
        let corner = wide ? min(16, s * 0.22) : s * 0.22
        let bounds = CGRect(origin: .zero, size: size)
        context.addPath(Path(roundedRect: bounds, cornerRadius: corner, style: .continuous).cgPath)
        context.clip()
        context.setFillColor(color.cgColor)
        context.fill(bounds)
        let shades = [UIColor(white: 1, alpha: 0.14), UIColor(white: 1, alpha: 0), UIColor(white: 0, alpha: 0), UIColor(white: 0, alpha: 0.14)]
        if let light = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: shades.map(\.cgColor) as CFArray,
                                  locations: [0, 0.5, 0.5, 1]) {
            context.drawLinearGradient(light, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }

        context.setStrokeColor(UIColor(white: 1, alpha: 0.16).cgColor)
        context.setLineWidth(max(0.75, s / 90))
        for i in 0..<5 {
            let y = (0.22 + CGFloat(i) * 0.12) * s
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.strokePath()

        if notes.count >= 2 { drawTune(notes, in: context, size: size, wide: wide) }
        if let chord { drawChord(chord, size: size) }
        drawLevel(level, color: color, in: context, size: size, wide: wide)
    }

    /// The chord's name in the serif, as large as it fits, clear of the level's disc.
    private static func drawChord(_ name: String, size: CGSize) {
        let s = size.height
        func text(_ points: CGFloat) -> NSAttributedString {
            let base = UIFont.systemFont(ofSize: points, weight: .bold)
            let font = base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: points) } ?? base
            return NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: UIColor.white])
        }
        let room = size.width - 0.26 * s, wanted = text(0.34 * s).size().width
        let line = text(0.34 * s * min(1, room / max(wanted, 1)))
        line.draw(at: CGPoint(x: 0.13 * s, y: 0.44 * s - line.size().height / 2))
    }

    private static func drawTune(_ notes: [Int], in context: CGContext, size: CGSize, wide: Bool) {
        let s = size.height
        // Higher notes higher, over at least a fifth, so a tune of three notes is not stretched across the cover.
        let low = notes.min() ?? 60, high = notes.max() ?? 60
        let span = CGFloat(max(high - low, 7)), middle = CGFloat(low + high) / 2
        let x0 = wide ? 0.16 * s : 0.13 * s, x1 = wide ? max(0.8 * s, size.width - 0.42 * s) : 0.80 * s
        let step = (x1 - x0) / CGFloat(notes.count - 1)
        let places = notes.enumerated().map { index, midi in
            CGPoint(x: x0 + CGFloat(index) * step, y: (0.47 - (CGFloat(midi) - middle) / span * 0.34) * s)
        }
        context.setStrokeColor(UIColor(white: 1, alpha: 0.4).cgColor)
        context.setLineWidth(max(1, s * 0.012))
        context.setLineJoin(.round)
        context.addLines(between: places)
        context.strokePath()

        context.setFillColor(UIColor.white.cgColor)
        let headWidth = min(0.11 * s, step * 0.95), headHeight = headWidth * 0.72
        let stemWidth = max(1, 0.014 * s), stemLength = 0.22 * s
        for place in places {
            context.fill(CGRect(x: place.x + headWidth * 0.45 - stemWidth, y: place.y - stemLength, width: stemWidth, height: stemLength))
            var turn = CGAffineTransform(translationX: place.x, y: place.y).rotated(by: -.pi / 9)
            context.addPath(CGPath(ellipseIn: CGRect(x: -headWidth / 2, y: -headHeight / 2, width: headWidth, height: headHeight), transform: &turn))
            context.fillPath()
        }
    }

    private static func drawLevel(_ level: Int, color: UIColor, in context: CGContext, size: CGSize, wide: Bool) {
        let s = size.height
        let side = (wide ? 0.24 : 0.26) * s, inset = 0.05 * s + (wide ? 3 : 0)
        let disc = CGRect(x: size.width - inset - side, y: size.height - inset - side, width: side, height: side)
        context.setFillColor(UIColor.white.cgColor)
        context.fillEllipse(in: disc)
        let base = UIFont.systemFont(ofSize: side * 0.69, weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
        let text = NSAttributedString(string: "\(level)", attributes: [.font: font, .foregroundColor: color])
        let box = text.size()
        text.draw(at: CGPoint(x: disc.midX - box.width / 2, y: disc.midY - box.height / 2))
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

/// A ring for the steps done, with the count in the middle ("4 of 29" read out in words).
struct StepsRing: View {
    let far: StepsFar
    let size: CGFloat
    /// Said by VoiceOver in place of the steps: "2 of 5 lessons done".
    let words: String?

    init(_ far: StepsFar, size: CGFloat, words: String? = nil) {
        self.words = words
        self.far = far
        self.size = size
    }

    var body: some View {
        let fraction = far.fraction, finished = far.isFinished
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: size * 0.1)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(finished ? Color.correct : Color.brand, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if finished {
                    Image(systemName: "checkmark").font(.system(size: size * 0.3, weight: .bold)).foregroundStyle(Color.correct)
                } else {
                    Text("\(far.settled)").font(.system(size: size * 0.28, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("of \(far.total)").font(.system(size: size * 0.15, weight: .medium)).foregroundStyle(Color.readableSecondary).monospacedDigit()
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words ?? (far.isAllDone ? "All \(far.total) steps done" : far.line))
    }
}

extension Font {
    /// Song titles in the iPad's built-in serif type, like a printed score.
    static func songTitle(_ style: Font.TextStyle) -> Font { .serifTitle(style) }
}
