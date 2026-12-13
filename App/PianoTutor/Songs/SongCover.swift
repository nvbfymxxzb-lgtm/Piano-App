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

/// A song's cover: its style's colour, five faint staff lines, the style's music shape, and the level in a white disc.
/// Plain shapes drawn by SwiftUI: cheap, and never on screen during a run.
struct SongCover: View {
    let style: SongStyle?
    let level: Int
    let size: CGFloat

    init(style: SongStyle?, level: Int, size: CGFloat) {
        self.style = style
        self.level = level
        self.size = size
    }

    var body: some View {
        let look = SongStyleLook(style)
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        ZStack {
            shape.fill(look.color)
            StaffLines()
                .stroke(Color.white.opacity(0.18), lineWidth: max(1, size / 70))
                .padding(.vertical, size * 0.3)
            Image(systemName: look.symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Color.white)
                .offset(x: -size * 0.06, y: -size * 0.04)
            Text("\(level)")
                .font(.system(size: size * 0.2, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(look.color)
                .frame(width: size * 0.3, height: size * 0.3)
                .background(Circle().fill(Color.white))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(size * 0.07)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level), \(look.name)")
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
                .stroke(finished ? Color.green : Color.accentColor, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if finished {
                    Image(systemName: "checkmark").font(.system(size: size * 0.3, weight: .bold)).foregroundStyle(Color.green)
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

/// The shared card look for the new parts of the Songs screens: a white rounded panel on the grouped background.
struct AppCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// A small tile inside a card: a light fill on the white card.
struct AppTile: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension Font {
    /// Song titles in the iPad's built-in serif type, like a printed score.
    static func songTitle(_ style: Font.TextStyle) -> Font { .system(style, design: .serif).weight(.bold) }
}
