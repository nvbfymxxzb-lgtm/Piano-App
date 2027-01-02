import SwiftUI
import PianoCore

/// The Learn page, called Theory until January 2027 (docs/UX-PLAN.md, "The Learn page"; drawn in
/// docs/design/easier-screens). On top what comes next to read, to feel and to warm up with; under it one line for each
/// group of lessons, for the touch lessons and the warm-ups, and for the short exercises. A line opens a page with what
/// is in it. The search finds a lesson, a touch lesson or a warm-up by its words. What is said is the core's (`LearnPage`).
struct LearnView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Measured from the page itself (as on the Songs page); the common width until then.
    @State private var pageWidth: CGFloat = 820
    private var narrow: Bool { pageWidth < 600 }
    /// Side by side: three columns sideways, two upright, one in a narrow window and with the largest text.
    private var columns: Int { narrow || typeSize.isAccessibilitySize ? 1 : pageWidth >= 1100 ? 3 : 2 }
    @State private var searchText = ""
    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
    @State private var warmUp: WarmUpRung?

    var body: some View {
        if LaunchScreen.autoPlay == "ear-test" {
            NavigationStack { PlayByEarView(app: app) }
        } else if LaunchScreen.autoPlay?.hasPrefix("changes-") == true {
            NavigationStack { ChordChangeView(app: app) }
        } else { library }
    }

    private var library: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) { if !query.isEmpty { matches } else { home } }
                    .padding(.horizontal, narrow ? Space.l : Space.xl)
                    .padding(.top, Space.s)
                    .padding(.bottom, Space.xl)
                    .frame(maxWidth: 1180)
                    .frame(maxWidth: .infinity)
            }
            .background(CardStyle.page)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
            .navigationTitle("Learn")
            // As on the Songs page: in a narrow window the field has a line of its own.
            .searchable(text: $searchText, placement: narrow ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: "Find a lesson")
            // For the cloud build's pictures only: `-uiLessonSearch <words>`.
            .onAppear { if let words = LaunchScreen.lessonSearch, searchText.isEmpty { searchText = words } }
            .onAppear { RhythmSample.apply(to: app) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
            // A warm-up is played in today's lesson, which begins with it, as from the list of the warm-ups.
            .fullScreenCover(item: $warmUp) { WholeLessonView(app: app, warmUp: $0) }
        }
    }

    // MARK: The page

    @ViewBuilder private var home: some View {
        let next = LearnPage.next(pack: app.pack, touch: TouchLessons.pack?.lessons ?? [], progress: app.progress)
        if !next.isEmpty { nextCard(next) }
        switch columns {
        case 1:
            group(.pianoTechnique)
            group(.musicTheory)
            touchAndWarmUps
            shortExercises
        case 2:
            HStack(alignment: .top, spacing: Space.l + 4) {
                group(.pianoTechnique)
                VStack(alignment: .leading, spacing: Space.xl) { group(.musicTheory); touchAndWarmUps; shortExercises }
            }
        default:
            HStack(alignment: .top, spacing: Space.l + 4) {
                group(.pianoTechnique)
                group(.musicTheory)
                VStack(alignment: .leading, spacing: Space.xl) { touchAndWarmUps; shortExercises }
            }
        }
        VStack(alignment: .leading, spacing: Space.s) {
            CardFootnote("These lessons were written for this app and have not been reviewed by a piano teacher. The musical facts and every exercise answer are checked by the app's own tests. Treat the technique advice as a starting point, and have a teacher look at your playing when you can.")
            CardFootnote(LearnPage.oldName)
        }
    }

    /// One thing of each kind, on the brand's blue as today's lesson is on Songs. Each opens with one tap.
    private func nextCard(_ next: LearnPage.Next) -> some View {
        let tiles = ForEach(0..<3, id: \.self) { i in
            switch i {
            case 0:
                if let lesson = next.lesson {
                    NavigationLink { LessonView(lesson: lesson) } label: { tile("Read", lesson.title, "\(lesson.minutes) min") }.buttonStyle(.plain)
                }
            case 1:
                if let lesson = next.touch, let pack = TouchLessons.pack {
                    NavigationLink { TouchLessonView(app: app, pack: pack, lesson: lesson) } label: {
                        tile("Feel", lesson.title, "Touch lesson \u{00B7} \(lesson.minutes) min")
                    }
                    .buttonStyle(.plain)
                }
            default:
                if let rung = next.warmUp {
                    Button { warmUp = rung } label: { tile("Warm up", rung.title, "Warm-up \(rung.number.ofAll)") }.buttonStyle(.plain)
                        .accessibilityHint("Begins today\u{2019}s lesson with it.")
                }
            }
        }
        return VStack(alignment: .leading, spacing: Space.m) {
            Text("Next for you")
                .font(.caption.weight(.bold)).tracking(1.2).textCase(.uppercase)
                .foregroundStyle(Color.white.opacity(0.85))
                .accessibilityAddTraits(.isHeader)
            if columns == 1 { VStack(spacing: Space.s) { tiles } } else { BalancedCards(minWidth: 200, spacing: Space.m) { tiles } }
        }
        .padding(Space.l + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func tile(_ kind: String, _ title: String, _ line: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Text(kind).font(.subheadline.weight(.semibold)).foregroundStyle(Color.white.opacity(0.9))
            Text(title).font(.serifTitle(.title3)).foregroundStyle(Color.white)
            Text(line).font(.subheadline).foregroundStyle(Color.white.opacity(0.9))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(Space.m + 2)
        .frame(maxWidth: .infinity, maxHeight: columns == 1 ? nil : .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.12), in: shape)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind): \(title). \(line.replacingOccurrences(of: " \u{00B7} ", with: ", "))")
        .accessibilityAddTraits(.isButton)
    }

    /// Half of the page: its name, how many lessons it has, and a line for each group of them.
    private func group(_ track: Track) -> some View {
        let units = app.pack.units(in: track), finished = { (id: String) in app.progress.lessons[id]?.completed == true }
        let lessons = units.flatMap(\.lessons)
        return section(track.tabTitle, line: LearnPage.heading(UnitOverview(count: lessons.count, finished: lessons.filter { finished($0.id) }.count))) {
            CardRows(units) { unit in
                let overview = app.pack.overview(of: unit, finished: finished)
                NavigationLink { UnitPage(unit: unit) } label: {
                    LearnRow(title: unit.title, line: LearnPage.line(overview, next: unit.nextLesson(finished: finished)?.title),
                             done: overview.finished == overview.count)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var touchAndWarmUps: some View {
        section("Touch and warm-ups") {
            CardRows([0, 1], id: \.self) { i in
                if i == 0, let pack = TouchLessons.pack {
                    let left = pack.lessons.filter { app.progress.touch[$0.id] == nil }
                    NavigationLink { TouchLessonsPage() } label: {
                        LearnRow(title: "Touch lessons",
                                 line: LearnPage.line(UnitOverview(count: pack.lessons.count, finished: pack.lessons.count - left.count), next: left.first?.title),
                                 done: left.isEmpty)
                    }
                    .buttonStyle(.plain)
                } else if i == 1 {
                    NavigationLink { WarmUpsPage() } label: {
                        LearnRow(title: "Warm-ups", line: LearnPage.line(app.progress.wholeLesson, touch: TouchLessons.pack != nil))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("All the warm-ups, to play again or to begin with.")
                }
            }
        }
    }

    private var shortExercises: some View {
        section("Short exercises") {
            CardRows([0, 1, 2], id: \.self) { i in
                NavigationLink {
                    switch i {
                    case 0: RhythmPracticeView()
                    case 1: PlayByEarView(app: app)
                    default: ChordChangeView(app: app)
                    }
                } label: { LearnRow(title: ["Rhythm practice", "Play by ear", "Chord changes"][i], line: exerciseLine(i)) }
                .buttonStyle(.plain)
                .accessibilityHint(["Hear and tap short patterns on the iPad or piano.", "Listen to a melody, then play it back on the piano or iPad.",
                                    "Learn which keys to keep, then change chords on the beat."][i])
            }
        }
    }

    /// Where the learner is, from what is saved; what the exercise is until there is something.
    private func exerciseLine(_ i: Int) -> String {
        switch i {
        case 0:
            let saved = app.progress.rhythm
            if saved.isEmpty { return "Tap short patterns in time" }
            guard let next = saved.next() else { return "Every pattern tapped in time" }
            return "Next: \((RhythmExercise.all.first { $0.id == next.exerciseID } ?? RhythmExercise.all[1]).song.title)"
        case 1:
            let ear = app.progress.ear
            guard ear.elapsed > 0, ear.day == PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) else { return "Listen, then play it back" }
            return ear.elapsed >= 300 ? "Today\u{2019}s 5 minutes are done" : "Today: \(max(1, ear.elapsed / 60)) of 5 minutes"
        default:
            let changes = app.progress.chordChanges, drills = ChordChangeDrill.library(right: changes.options.right)
            guard let best = changes.bestTempo(strict: app.tolerances.strictChords), drills.indices.contains(changes.options.drill) else {
                return "Change chords on the beat"
            }
            return "\(drills[changes.options.drill].title), best \(best) BPM"
        }
    }

    /// A part of the page: its name, a line beside it, and its card. VoiceOver goes through one part before the next.
    private func section<Rows: View>(_ title: String, line: String? = nil, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SideBySideOrUnder(spacing: Space.s + 2, lineSpacing: 2) {
                heading(title)
                if let line { Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            rows().padding(.horizontal, Space.l).padding(.vertical, Space.xs).pageCard(padding: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(.serifTitle(.title2)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    /// What the search finds, in place of the page.
    @ViewBuilder private var matches: some View {
        let found = app.lessonFinder.find(query)
        if found.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Nothing here is called \u{201C}\(query)\u{201D}, or is about it.")
                Text("Try one word, such as pedal, scale or chord. Songs are on the Songs page.").foregroundStyle(Color.readableSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pageCard()
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                heading(found.count == 1 ? "1 found" : "\(found.count) found")
                FoundLessons(found: found)
            }
        }
    }
}

/// One line of the Learn page: a name, where the learner is in it, and a tick once all of it is finished.
private struct LearnRow: View {
    let title: String
    let line: String
    var done = false

    var body: some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Color.ink)
                Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if done { Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Color.correct) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.brand)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(line.replacingOccurrences(of: " \u{00B7} ", with: ", ").replacingOccurrences(of: "↔", with: "to"))")
        .accessibilityAddTraits(.isButton)
    }
}

/// A group of lessons on a page of its own, one tap from Learn. Every lesson opens from here, finished or not.
struct UnitPage: View {
    @EnvironmentObject private var app: AppModel
    let unit: Curriculum.Unit

    var body: some View {
        CardPage(title: unit.track.tabTitle) {
            UnitCard(unit: unit, nextLessonId: unit.nextLesson { app.progress.lessons[$0]?.completed == true }?.id)
        }
    }
}

/// The touch lessons on a page of their own, one tap from Learn.
struct TouchLessonsPage: View {
    var body: some View { CardPage(title: "Touch lessons") { TouchLessonsCard() } }
}

private struct CardPage<Card: View>: View {
    let title: String
    @ViewBuilder let card: Card

    var body: some View {
        ScrollView {
            card.padding(Space.l).frame(maxWidth: 860).frame(maxWidth: .infinity)
        }
        .background(CardStyle.page)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
    }
}
