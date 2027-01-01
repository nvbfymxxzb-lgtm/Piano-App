import SwiftUI
import PianoCore

/// The Theory page's two tracks as a large two-way switch (docs/UX-PLAN.md 7.5): each half shows the track's colour
/// and picture, as on its lesson pages. With the largest text sizes the halves stack.
struct TrackSwitch: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var track: Track
    /// One above the other, in a narrow window.
    let stacked: Bool

    init(track: Binding<Track>, stacked: Bool = false) {
        _track = track
        self.stacked = stacked
    }

    var body: some View {
        let layout = stacked || typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            half(.pianoTechnique)
            half(.musicTheory)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Theory track")
    }

    private func half(_ option: Track) -> some View {
        let look = LessonTrackLook(option)
        let chosen = option == track
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button { track = option } label: {
            HStack(spacing: 12) {
                Image(systemName: look.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(chosen ? look.color : Color.white)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(chosen ? Color.white : look.color))
                    .accessibilityHidden(true)
                Text(option.tabTitle)
                    .font(.headline)
                    .foregroundStyle(chosen ? Color.white : Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if chosen {
                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(Color.white)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(shape.fill(chosen ? look.color : Color(.systemBackground)))
            .overlay(shape.stroke(chosen ? Color.clear : Color.primary.opacity(0.12), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.tabTitle)
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
        .accessibilityHint(chosen ? "" : "Shows the \(option.tabTitle) lessons.")
    }
}

/// One unit of the Theory page as a card: the track's coloured square, the unit's name, "3 lessons · 1 finished" with a
/// thin bar, the unit's summary, then its lessons as rows. Every lesson opens from here, finished or not.
struct UnitCard: View {
    @EnvironmentObject private var app: AppModel
    let unit: Curriculum.Unit
    let nextLessonId: String?

    init(unit: Curriculum.Unit, nextLessonId: String?) {
        self.unit = unit
        self.nextLessonId = nextLessonId
    }

    var body: some View {
        let look = LessonTrackLook(unit.track)
        let overview = app.pack.overview(of: unit) { app.progress.lessons[$0]?.completed == true }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                CardHeading(unit.title, line: overview.line) {
                    LessonCover(track: unit.track, done: overview.count > 0 && overview.finished == overview.count, size: 52,
                                symbol: LessonTrackLook.symbol(unitTitle: unit.title, track: unit.track))
                }
                ThinProgressBar(fraction: overview.fraction, color: look.color)
                Text(unit.summary).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(unit.title). \(overview.line.replacingOccurrences(of: " · ", with: ", ")). \(unit.summary)")
            .accessibilityAddTraits(.isHeader)
            CardRows(unit.lessons) { lesson in
                NavigationLink { LessonView(lesson: lesson) } label: {
                    LessonRow(lesson: lesson, isNext: lesson.id == nextLessonId)
                }
                .buttonStyle(.plain)
            }
        }
        .pageCard()
    }
}

/// The Theory page's four short exercises, in one treatment (docs/design/practice-pages): a small picture of what is
/// practised, the name, and where the learner is. In a narrow window or with large text, rows in one card.
struct ShortExercises: View {
    @EnvironmentObject private var app: AppModel
    let compact: Bool

    init(compact: Bool) { self.compact = compact }

    var body: some View {
        if compact {
            CardRows(Array(0..<4), id: \.self) { i in link(i) { row(i) } }.pageCard(padding: Space.m)
        } else {
            // All four in one row on an iPad held either way, so that the lessons stay as near the top as they were.
            BalancedCards(minWidth: 180, spacing: CardStyle.spacing) {
                ForEach(0..<4, id: \.self) { i in link(i) { card(i) } }
            }
        }
    }

    private func link<Look: View>(_ i: Int, @ViewBuilder _ look: () -> Look) -> some View {
        NavigationLink { page(i) } label: { look().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name(i)). \(line(i).replacingOccurrences(of: "↔", with: "to"))")
            .accessibilityHint(["Hear and tap short patterns on the iPad or piano.", "Listen to a melody, then play it back on the piano or iPad.",
                                "Learn which keys to keep, then change chords on the beat.", "All the warm-ups, to play again or to begin with."][i])
            .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private func page(_ i: Int) -> some View {
        switch i {
        case 0: RhythmPracticeView()
        case 1: PlayByEarView(app: app)
        case 2: ChordChangeView(app: app)
        default: WarmUpsPage()
        }
    }

    private func name(_ i: Int) -> String { ["Rhythm practice", "Play by ear", "Chord changes", "Warm-ups"][i] }
    private func symbol(_ i: Int) -> String { ["metronome", "ear", "pianokeys", "list.number"][i] }

    private func card(_ i: Int) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Group {
                switch i {
                case 0: RhythmPictureView(nextRhythm.picture, look: .init(counts: false, onlyBar: 1, scale: 0.8)).padding(.horizontal, Space.xs)
                case 1: EarPicture()
                case 2: ChordChangePicture()
                default: WarmUpPicture()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 82)
            .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
            .padding(.bottom, Space.s)
            HStack {
                Text(name(i)).font(.headline).foregroundStyle(Color.ink)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.headline).foregroundStyle(Color.brand)
            }
            Text(line(i)).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.leading)
        }
        .rowCard()
    }

    private func row(_ i: Int) -> some View {
        HStack(spacing: Space.m) {
            CardSymbol(systemName: symbol(i), color: .ink, size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(name(i)).font(.headline).foregroundStyle(Color.ink)
                Text(line(i)).foregroundStyle(Color.readableSecondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.headline).foregroundStyle(Color.brand)
        }
        .padding(.vertical, Space.m)
    }

    private var nextRhythm: RhythmExercise {
        let id = app.progress.rhythm.next()?.exerciseID
        return RhythmExercise.all.first { $0.id == id } ?? RhythmExercise.all[1]
    }

    /// Where the learner is, from what is saved; what the exercise is until there is something.
    private func line(_ i: Int) -> String {
        switch i {
        case 0:
            let saved = app.progress.rhythm
            if saved.isEmpty { return "Tap short patterns in time" }
            return saved.next() == nil ? "Every pattern tapped in time" : "Next: \(nextRhythm.song.title)"
        case 1:
            let ear = app.progress.ear
            guard ear.elapsed > 0, ear.day == PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) else { return "Listen, then play it back" }
            return ear.elapsed >= 300 ? "Today’s 5 minutes are done" : "Today: \(max(1, ear.elapsed / 60)) of 5 minutes"
        case 2:
            let changes = app.progress.chordChanges, drills = ChordChangeDrill.library(right: changes.options.right)
            guard let best = changes.bestTempo(strict: app.tolerances.strictChords), drills.indices.contains(changes.options.drill) else {
                return "Change chords on the beat"
            }
            return "\(drills[changes.options.drill].title), best \(best) BPM"
        default:
            return app.progress.wholeLesson.nextRung(touch: TouchLessons.pack != nil).map { "Next: \($0.title)" } ?? "Any of them, to play again"
        }
    }
}

/// Play by ear: the first note is given, the rest are found by listening.
private struct EarPicture: View {
    var body: some View {
        Canvas { context, size in
            let heights: [CGFloat] = [0.66, 0.56, 0.46, 0.56, 0.46, 0.36]
            for (i, height) in heights.enumerated() {
                let x = size.width * (0.11 + 0.156 * CGFloat(i)), r: CGFloat = 7
                let dot = Path(ellipseIn: CGRect(x: x - r, y: size.height * height - r, width: 2 * r, height: 2 * r))
                if i == 0 { context.fill(dot, with: .color(.ink)) }
                else { context.stroke(dot, with: .color(Color.ink.opacity(0.5)), style: StrokeStyle(lineWidth: 1.6, dash: [3.5, 2.5])) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Warm-ups: the five fingers, thumb to little finger, each a step higher.
private struct WarmUpPicture: View {
    var body: some View {
        Canvas { context, size in
            for i in 0..<5 {
                let r: CGFloat = 9, x = size.width * (0.14 + 0.18 * CGFloat(i)), y = size.height * (0.72 - 0.11 * CGFloat(i))
                context.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(.ink), lineWidth: 1.6)
                context.draw(Text("\(i + 1)").font(.system(size: 11, weight: .bold)).foregroundColor(Color.ink), at: CGPoint(x: x, y: y))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Chord changes: C, then F with C kept at the bottom.
private struct ChordChangePicture: View {
    var body: some View {
        Canvas { context, size in
            let wide = min(76, size.width * 0.38), y = (size.height - 42) / 2
            keyboard(&context, CGRect(x: size.width / 2 - 17 - wide, y: y, width: wide, height: 42), [0, 2, 4])
            keyboard(&context, CGRect(x: size.width / 2 + 17, y: y, width: wide, height: 42), [0, 3, 5])
            var arrow = Path()
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            arrow.move(to: CGPoint(x: mid.x - 9, y: mid.y))
            arrow.addLine(to: CGPoint(x: mid.x + 9, y: mid.y))
            arrow.move(to: CGPoint(x: mid.x + 3, y: mid.y - 6))
            arrow.addLine(to: CGPoint(x: mid.x + 9, y: mid.y))
            arrow.addLine(to: CGPoint(x: mid.x + 3, y: mid.y + 6))
            context.stroke(arrow, with: .color(.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }

    private func keyboard(_ context: inout GraphicsContext, _ box: CGRect, _ dots: [Int]) {
        let key = box.width / 7
        context.fill(Path(box), with: .color(.white))
        context.stroke(Path(box), with: .color(.ink), lineWidth: 1.2)
        for i in 1..<7 {
            let line = CGRect(x: box.minX + key * CGFloat(i) - 0.5, y: box.minY, width: 1, height: box.height)
            context.fill(Path(line), with: .color(.ink))
        }
        for i in [1, 2, 4, 5, 6] {
            let black = CGRect(x: box.minX + key * CGFloat(i) - key * 0.29, y: box.minY, width: key * 0.58, height: box.height * 0.55)
            context.fill(Path(black), with: .color(.ink))
        }
        for i in dots {
            let at = CGPoint(x: box.minX + key * (CGFloat(i) + 0.5), y: box.minY + box.height * 0.77)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 3.6, y: at.y - 3.6, width: 7.2, height: 7.2)), with: .color(.ink))
        }
    }
}
