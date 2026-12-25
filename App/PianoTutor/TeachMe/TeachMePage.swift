import SwiftUI
import PianoCore

/// The song page's card, right under the header: the one most telling thing about the song, and the way in. Pressing it
/// is the only way Teach me ever opens (docs/TEACH-ME.md).
struct TeachMeSection: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let color: Color
    let open: () -> Void
    @State private var plan: TeachPlan?
    /// A song it cannot teach (nothing to play, or bars that cannot be told apart by their numbers) has no card.
    @State private var hasNone = false

    var body: some View {
        if !hasNone {
            Section {
                SongCardHeading(title: "Teach me this song", systemImage: "graduationcap", color: color,
                                line: plan.map(count) ?? "Short lessons, one part at a time",
                                info: SettingInfo(title: "Teach me this song", lines: TeachMePage.about))
                // A line's room is there from the start, so that little moves when the words come.
                Text(plan?.headline?.text ?? plan?.lessons.first?.summary ?? " ").font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowSeparator(.hidden)
                    // On a row, not on the section: a list gives a section's modifiers to each of its rows.
                    .task(id: "\(song.id) \(app.progress.settings.handSize.rawValue)") {
                        plan = await TeachPlans.plan(for: song, handSize: app.progress.settings.handSize)
                        hasNone = plan == nil
                    }
                Button(action: open) {
                    Text(title).font(.headline).frame(minHeight: 44)
                }
                .secondaryButton()
                .accessibilityHint("Opens the song's lessons.")
            }
        }
    }

    private func count(_ plan: TeachPlan) -> String {
        let n = plan.lessons.count, done = app.teachPlace(plan, song).lessonsDone
        return done > 0 ? "\(done) of \(n) lessons done" : n == 1 ? "One short lesson" : "\(n) short lessons, one part at a time"
    }

    private var title: String { plan.map { TeachMePage.way(app.teachPlace($0, song)) } ?? "Start lesson 1" }
}

/// What the song is made of, and its lessons.
struct TeachMePage: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    @State private var plan: TeachPlan?
    @State private var opened: Opened?
    @State private var skipsLookBack = false
    @State private var hearing = false

    enum Opened: Hashable { case lesson(TeachLesson, at: Int), lookBack(TeachLesson, TeachStep) }

    static let about = [
        "The app reads the notes and says what they are made of: chords that alternate, bars that come back, five keys side by side. Each lesson takes one part of the song, one hand and then the other.",
        "What you play of the song here ticks the song's own steps, so nothing is done twice. You can skip anything.",
        "Worked out by rules, not by a teacher, and no teacher has checked it."]

    /// "Start lesson 1", "Go on: lesson 2".
    static func way(_ place: TeachPlace) -> String {
        guard let next = place.next else { return "See the lessons again" }
        return place.hasBegun || place.lessonsDone > 0 ? "Go on: lesson \(next.number)" : "Start lesson \(next.number)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let plan {
                    let place = app.teachPlace(plan, song)
                    if !skipsLookBack, let last = place.lookBack(today: AppModel.teachToday) { lookBack(last.lesson, last.step) }
                    map(plan, place)
                    lessons(plan, place)
                    CardFootnote("Worked out by the app from the notes. Not checked by a teacher.")
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                }
            }
            .padding(16)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper)
        .navigationTitle("Teach me")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .task(id: "\(song.id) \(app.progress.settings.handSize.rawValue)") { plan = await TeachPlans.plan(for: song, handSize: app.progress.settings.handSize) }
        .onDisappear { stopHearing() }
        .navigationDestination(item: $opened) { target in
            if let plan {
                switch target {
                case .lesson(let lesson, let at): TeachLessonView(song: song, plan: plan, lesson: lesson, at: at)
                case .lookBack(let lesson, let step): TeachLookBackView(song: song, plan: plan, lesson: lesson, step: step)
                }
            }
        }
    }

    // MARK: Cards

    /// On a new day, a minute with the last lesson's pattern. One tap skips it.
    private func lookBack(_ lesson: TeachLesson, _ step: TeachStep) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("First, one minute from memory").font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("The pattern of lesson \(lesson.number) again, to see what stayed.").font(.body).fixedSize(horizontal: false, vertical: true)
            SideBySideOrUnder(spacing: 12, lineSpacing: 10) {
                Button { stopHearing(); opened = .lookBack(lesson, step) } label: { Text("Try it").font(.headline).frame(minWidth: 90, minHeight: 44) }.secondaryButton()
                Button { skipsLookBack = true } label: { Text("Skip").font(.headline).frame(minWidth: 70, minHeight: 44) }.buttonStyle(.borderless)
            }
        }
        .pageCard()
    }

    private func map(_ plan: TeachPlan, _ place: TeachPlace) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(plan.lessons.count == 1 ? "\(song.title), in one lesson" : "\(song.title), in \(plan.lessons.count) lessons")
                .font(.serifTitle(.largeTitle)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text(plan.intro).font(.title3).fixedSize(horizontal: false, vertical: true)
            ForEach(plan.map, id: \.text) { line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("•").accessibilityHidden(true)
                    mapLine(line).fixedSize(horizontal: false, vertical: true)
                }
                .font(.title3)
            }
            SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                Button {
                    stopHearing()
                    let next = place.next ?? plan.lessons[0]
                    opened = .lesson(next, at: place.opensAt(next))
                } label: {
                    Text(Self.way(place)).font(.title3.weight(.bold)).padding(.horizontal, 8).frame(minHeight: 50)
                }
                .primaryButton()
                Button { hearing ? stopHearing() : hear() } label: {
                    Label(hearing ? "Stop" : "Hear the song", systemImage: hearing ? "stop.fill" : "ear").font(.title3.weight(.semibold)).frame(minHeight: 50)
                }
                .secondaryButton()
            }
            .padding(.top, 4)
        }
        .pageCard(padding: 22)
    }

    /// "Left hand:" in the hand's colour, as on the practice screen.
    private func mapLine(_ line: TeachLine) -> Text {
        guard let hand = line.hand, let colon = line.text.range(of: ": ") else { return Text(line.text) }
        let name = String(line.text[..<colon.upperBound]), rest = String(line.text[colon.upperBound...])
        return Text(name).fontWeight(.semibold).foregroundColor(hand.teachColor) + Text(rest)
    }

    private func lessons(_ plan: TeachPlan, _ place: TeachPlace) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Lessons").font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            CardRows(plan.lessons) { lesson in
                Button { stopHearing(); opened = .lesson(lesson, at: place.opensAt(lesson)) } label: {
                    HStack(alignment: .top, spacing: 14) {
                        StageNumber(number: lesson.number, credit: place.isDone(lesson) ? .full : nil, isNext: lesson.id == place.next?.id)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(lesson.title).font(.headline).foregroundStyle(Color.ink)
                            Text(lesson.summary).font(.body).foregroundStyle(Color.ink)
                            Text("About \(lesson.minutes) min\(place.isDone(lesson) ? " · done" : "")").font(.subheadline).foregroundStyle(Color.readableSecondary)
                        }
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary).padding(.top, 8).accessibilityHidden(true)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Lesson \(lesson.number), \(lesson.title). \(lesson.summary) About \(lesson.minutes) minutes\(place.isDone(lesson) ? ", done" : "").")
            }
        }
        .pageCard(padding: 22)
    }

    // MARK: Hear the song

    private func hear() {
        app.sound.start()
        hearing = true
        app.play(song.score) { hearing = false }
    }
    private func stopHearing() {
        guard hearing else { return }
        app.silence()
        hearing = false
    }
}

/// A new day's minute: the last lesson's pattern once more, then back to the lessons.
struct TeachLookBackView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let song: SongEntry
    let plan: TeachPlan
    let lesson: TeachLesson
    let step: TeachStep
    @State private var done = false

    /// "From memory: bars 1–4"
    private var title: String { "From memory: " + lesson.title.prefix(1).lowercased() + lesson.title.dropFirst() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(title).font(.serifTitle(.title))
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                TeachTurnView(step: step, names: song.barNames) { done = true }
                Button { finish() } label: { Text(done ? "Back to the lessons" : "Skip").font(.title3.weight(.bold)).padding(.horizontal, 8).frame(minHeight: 50) }
                    .buttonStyle(.bordered)
            }
            .pageCard(padding: 22)
            .padding(16)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper)
        .navigationTitle("From memory")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
    }

    /// Offered once a day: the lesson was looked at today.
    private func finish() {
        dismiss()
        var place = app.teachPlace(plan, song)
        place.open(lesson, today: AppModel.teachToday)
        app.saveTeach(place, song)
    }
}
