import SwiftUI
import PianoCore

/// One bar of a way of playing as a picture: time from left to right, higher notes higher up, teal for the right hand and
/// plum for the left.
struct WayPicture: View {
    let way: ChordWay
    let beats: ChordSheet.Beats

    var body: some View {
        let dashes = way.picture(beats)
        Canvas { context, size in
            let thick = min(5, size.height / 11), wide = size.width - 12
            for dash in dashes {
                // Three rows for each hand, with a gap between the hands.
                let row = CGFloat(dash.height + (dash.isRight ? 4 : 0))
                let y = size.height - 8 - thick - row * (size.height - 16 - thick) / 6
                let bar = CGRect(x: 6 + dash.start * wide + 1, y: y, width: max(3, dash.length * wide - 2), height: thick)
                context.fill(Path(roundedRect: bar, cornerRadius: thick / 2.5), with: .color(dash.isRight ? .rightHand : .leftHand))
            }
        }
        .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// One way of playing: its picture, name and level, and a button to hear it. The rest of the card chooses it.
struct WayCard: View {
    let way: ChordWay
    let beats: ChordSheet.Beats
    /// What the hands do; left out where the card is only a switch.
    var line: String?
    /// "Level 2", "Level 2 · fits you", "Level 2 · 6 steps done".
    let badge: String?
    var goodBadge = false
    let chosen: Bool
    let playing: Bool
    let choose: () -> Void
    let play: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        HStack(spacing: Space.m) {
            Button(action: choose) {
                HStack(spacing: Space.m) {
                    if !typeSize.isAccessibilitySize {
                        WayPicture(way: way, beats: beats).frame(width: line == nil ? 84 : 104, height: line == nil ? 56 : 62)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(way.title).font(.headline).foregroundStyle(Color.ink)
                        if let line { Text(line).font(.footnote).foregroundStyle(Color.readableSecondary) }
                        if let badge {
                            Text(badge).font(.footnote.weight(.semibold))
                                .foregroundStyle(goodBadge ? Color.correct : Color.ink)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(goodBadge ? Color.correct.opacity(0.13) : Color.paperDeep, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
                                .padding(.top, 2)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([way.title, line, badge].compactMap { $0 }.joined(separator: ". "))
            .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { choose() }
            PlayCircle(playing: playing, name: way.title, action: play)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(chosen ? Color.brand.opacity(0.06) : Color(.systemBackground), in: shape)
        .overlay(shape.stroke(chosen ? Color.brand : Color.primary.opacity(0.1), lineWidth: chosen ? 2.5 : 1))
    }
}

/// A round play or stop button.
struct PlayCircle: View {
    let playing: Bool
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: playing ? "stop.fill" : "play.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.brand)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.brand.opacity(0.15)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playing ? "Stop" : "Hear \(name)")
    }
}

/// What the colours of the pictures mean.
struct WayLegend: View {
    var body: some View {
        SideBySideOrUnder(spacing: Space.l, lineSpacing: Space.xs) {
            hand("Right hand", .rightHand)
            hand("Left hand", .leftHand)
            Text("One bar of each, higher notes higher up")
        }
        .font(.footnote).foregroundStyle(Color.readableSecondary)
        .accessibilityHidden(true)
    }

    private func hand(_ name: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2.5).fill(color).frame(width: 16, height: 5)
            Text(name)
        }
    }
}

/// The ways of playing on a saved song's page: another one can be taken at any time, and each keeps its own steps done.
struct ChordWaysSection: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let made: ChordSong
    /// Opens the lesson about the chosen way.
    let openLesson: (Lesson) -> Void
    @State private var badges: [ChordWay: String] = [:]
    @State private var playing: ChordWay?
    @State private var width: CGFloat = 700

    private var way: ChordWay { made.notes?.way ?? .held }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How to play it").font(.serifTitle(.title2)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                    Text("Change it whenever you like. The steps you finish are kept for each way.").font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
                Grid(horizontalSpacing: Space.m, verticalSpacing: Space.m) {
                    let ways = ChordWay.inOrder(made.sheet.beats), columns = width > 560 ? 2 : 1
                    ForEach(Array(stride(from: 0, to: ways.count, by: columns)), id: \.self) { row in
                        GridRow {
                            ForEach(ways[row..<min(row + columns, ways.count)]) { way in card(way) }
                            if row + columns > ways.count { Color.clear.gridCellUnsizedAxes(.vertical) }
                        }
                    }
                }
                if let lesson = way.lessonId.flatMap(app.pack.lesson) {
                    Button { app.silence(); openLesson(lesson) } label: {
                        Label("Lesson that helps: \(lesson.title)", systemImage: "book").frame(minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, Space.s)
            .background(GeometryReader { proxy in
                Color.clear.onAppear { width = proxy.size.width }.onChange(of: proxy.size.width) { _, now in width = now }
            })
        }
        .task(id: made) { await work() }
        .onDisappear { stop() }
    }

    private func card(_ each: ChordWay) -> some View {
        WayCard(way: each, beats: made.sheet.beats, badge: badges[each], goodBadge: each == way, chosen: each == way, playing: playing == each,
                choose: {
                    guard each != way else { return }
                    stop()
                    app.playChordSong(made.id, way: each)
                }, play: { play(each) })
    }

    private func stop() {
        guard playing != nil else { return }
        playing = nil
        app.silence()
    }

    private func play(_ each: ChordWay) {
        if playing == each { return stop() }
        guard let score = made.sheet.firstBars(each, count: 2)?.score else { return }
        playing = each
        app.play(score) { if playing == each { playing = nil } }
    }

    private func work() async {
        let made = self.made, progress = app.progress
        badges = await Task.detached(priority: .userInitiated) {
            var out: [ChordWay: String] = [:]
            for (way, level) in made.sheet.levels() {
                let done = progress.ticks(made, way: way)?.done ?? 0
                out[way] = "Level \(level)" + (done == 0 ? "" : " \u{00B7} \(done) step\(done == 1 ? "" : "s") done")
            }
            return out
        }.value
    }
}
