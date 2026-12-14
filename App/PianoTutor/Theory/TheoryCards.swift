import SwiftUI
import PianoCore

/// The Theory page's two tracks as a large two-way switch (docs/UX-PLAN.md 7.5): each half shows the track's colour
/// and picture, as on its lesson pages. With the largest text sizes the halves stack.
struct TrackSwitch: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var track: Track

    init(track: Binding<Track>) { _track = track }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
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
