import SwiftUI
import PianoCore

/// Under "More ways to practise" on the song's page: the one most telling thing about the song, and the way to all its
/// lessons (docs/TEACH-ME.md). The page's big button opens the next one by itself.
struct TeachMeSection: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let color: Color
    let open: () -> Void
    @State private var plan: TeachPlan?
    @State private var lead: LeadPlan?
    /// A song it cannot teach (nothing to play, or bars that cannot be told apart by their numbers) has no card.
    @State private var hasNone = false

    var body: some View {
        if !hasNone {
            Section {
                SongCardHeading(title: "Teach me this song", systemImage: "graduationcap", color: color,
                                line: lead.map(count) ?? "Short lessons, one part at a time",
                                info: SettingInfo(title: "Teach me this song", lines: TeachMePage.about))
                // A line's room is there from the start, so that little moves when the words come.
                Text((plan?.headline?.full ?? plan?.lessons.first?.summary ?? " ").barsTogether).font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowSeparator(.hidden)
                    // On a row, not on the section: a list gives a section's modifiers to each of its rows.
                    .task(id: "\(song.id) \(app.progress.settings.handSize.rawValue)") {
                        plan = await TeachPlans.plan(for: song, handSize: app.progress.settings.handSize)
                        lead = await LeadPlans.plan(for: song, handSize: app.progress.settings.handSize)
                        hasNone = plan == nil
                    }
                Button(action: open) {
                    Text("See all the lessons").font(.headline).frame(minHeight: 44)
                }
                .secondaryButton()
                .accessibilityHint("Opens any lesson, or any part of one.")
            }
        }
    }

    private func count(_ plan: LeadPlan) -> String {
        let n = plan.lessons.count, done = app.lessonsDone(plan)
        return done > 0 ? "\(done) of \(n) lessons done" : n == 1 ? "One short lesson" : "\(n) short lessons, one part at a time"
    }
}

/// What the song is made of, and its lessons.
struct TeachMePage: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    @State private var plan: TeachPlan?
    @State private var lead: LeadPlan?
    @State private var hardParts: HardPartsPlan?
    /// The lessons whose parts are listed.
    @State private var unfolded: Set<String>
    @State private var opened: Opened?
    @State private var skipsLookBack = false
    @State private var hearing = false
    @State private var showsMoves: Bool

    enum Opened: Hashable { case lesson(LeadOpening), lookBack(TeachLesson, TeachStep), hardPart(String) }

    /// `unfolded`: this lesson's parts are listed from the start, `showsMoves`: how the hands move too, for pictures.
    init(song: SongEntry, unfolded: String? = nil, showsMoves: Bool = false) {
        self.song = song
        _showsMoves = State(initialValue: showsMoves)
        _unfolded = State(initialValue: unfolded.map { Set([$0]) } ?? [])
    }

    static let about = [
        "The app reads the notes and says what they are made of: chords that alternate, bars that come back, five keys side by side. Each lesson takes one part of the song, one hand and then the other.",
        "In a lesson the app says what comes next: it plays a few bars, then you do. It stays with a bar that keeps slipping, and shows less on the keys once a bar is right.",
        "What you play of the song here ticks the song's own steps, so nothing is done twice. You can skip anything, and open any part of a lesson.",
        "Worked out by rules, not by a teacher, and no teacher has checked it."]

    var body: some View {
        ScrollViewReader { page in
            list.onChange(of: lead == nil) {
                // For a picture: the page opened at the moves.
                if showsMoves, lead != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { page.scrollTo("moves", anchor: .top) } }
            }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let plan, let lead {
                    let place = app.teachPlace(plan, song)
                    if !skipsLookBack, let last = place.lookBack(today: AppModel.teachToday) { lookBack(last.lesson, last.step) }
                    let offer = app.leadOffer(lead)
                    map(plan, lead, offer)
                    TeachWholeWay(plan: plan, song: song, isOpen: $showsMoves).id("moves")
                    lessons(lead, next: offer?.lesson.id)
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
        .navigationTitle("Teach me this song")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // A narrow window cut the last word off (picture 85j of build 641).
            ToolbarItem(placement: .principal) { Text("Teach me this song").font(.headline).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader) }
            ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() }
        }
        .task(id: "\(song.id) \(app.progress.settings.handSize.rawValue)") {
            plan = await TeachPlans.plan(for: song, handSize: app.progress.settings.handSize)
            lead = await LeadPlans.plan(for: song, handSize: app.progress.settings.handSize)
            guard plan?.lessons.contains(where: { $0.hardPart != nil }) == true else { return }
            let song = self.song, handSize = app.progress.settings.handSize
            hardParts = await Task.detached(priority: .utility) { HardParts.plan(for: song, handSize: handSize) }.value
        }
        .onDisappear { stopHearing() }
        .navigationDestination(item: $opened) { target in
            if let plan {
                switch target {
                case .lesson(let opening): PracticeView(app: app, song: song, lead: opening)
                case .hardPart(let id): if let hardParts, let part = hardParts.parts.first(where: { $0.id == id }) { HardPartView(song: song, plan: hardParts, part: part) }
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

    private func map(_ plan: TeachPlan, _ lead: LeadPlan, _ offer: LeadOffer?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(lead.lessons.count == 1 ? "\(song.title), in one lesson" : "\(song.title), in \(lead.lessons.count) lessons")
                .font(.serifTitle(.largeTitle)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text(plan.intro.barsTogether).font(.title3).fixedSize(horizontal: false, vertical: true)
            ForEach(plan.map, id: \.full) { line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("•").accessibilityHidden(true)
                    mapLine(line).fixedSize(horizontal: false, vertical: true)
                }
                .font(.title3)
            }
            SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                Button {
                    stopHearing()
                    opened = .lesson(LeadOpening(plan: lead, lesson: offer == nil ? lead.lessons.first?.id : nil))
                } label: {
                    Text(offer?.title.barsTogether ?? "Lesson 1 again").font(.title3.weight(.bold)).padding(.horizontal, 8).frame(minHeight: 50)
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
        guard let hand = line.hand, let name = line.handName else { return Text(line.text.barsTogether) }
        return Text(name).fontWeight(.semibold).foregroundColor(hand.teachColor) + Text(" \(line.text.barsTogether)")
    }

    private func lessons(_ lead: LeadPlan, next: String?) -> some View {
        let progress = app.progress.lead[song.id] ?? LeadProgress(), done = lead.needs.settled(app.songProgress(song.id).completedSteps)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Lessons").font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            CardRows(lead.lessons) { lesson in
                let isDone = progress.isDone(lesson, in: lead, settled: done), isOpen = unfolded.contains(lesson.id)
                let state = isDone ? "done" : progress.skipped.contains(lesson.id) ? "skipped" : nil
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 4) {
                        Button { stopHearing(); opened = .lesson(LeadOpening(plan: lead, lesson: lesson.id)) } label: {
                            HStack(alignment: .top, spacing: 14) {
                                StageNumber(number: lesson.number, credit: isDone ? .full : nil, isNext: lesson.id == next)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(lesson.title.barsTogether).font(.headline).foregroundStyle(Color.ink)
                                    Text(lesson.summary.barsTogether).font(.body).foregroundStyle(Color.ink)
                                    Text("About \(lesson.minutes) min\(state.map { " · \($0)" } ?? "")").font(.subheadline).foregroundStyle(Color.readableSecondary)
                                }
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Lesson \(lesson.number), \(lesson.title). \(lesson.summary) About \(lesson.minutes) minutes\(state.map { ", \($0)" } ?? "").")
                        Button { if isOpen { unfolded.remove(lesson.id) } else { unfolded.insert(lesson.id) } } label: {
                            HStack(spacing: 6) {
                                Text("Parts").font(.subheadline.weight(.semibold))
                                Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                            }
                            .foregroundStyle(Color.brand)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .accessibilityLabel("Parts of lesson \(lesson.number)")
                        .accessibilityValue(isOpen ? "Open" : "Closed")
                    }
                    if isOpen { parts(lesson, of: lead, done: done) }
                }
                .padding(.vertical, 12)
            }
        }
        .pageCard(padding: 22)
    }

    /// Any part of a lesson, in any order.
    private func parts(_ lesson: LeadLesson, of lead: LeadPlan, done: Set<String>) -> some View {
        let cards = app.progress.teachMe[song.id]?.done ?? []
        // A finished lesson does not look half done: a card nobody opened has no empty circle there.
        let isFinished = (app.progress.lead[song.id] ?? LeadProgress()).isDone(lesson, in: lead, settled: done)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(lesson.items) { item in
                let isDone = item.songStep.map(done.contains) ?? item.teach.map { cards.contains($0.id) } ?? false
                Button { stopHearing(); opened = .lesson(LeadOpening(plan: lead, lesson: lesson.id, part: item.id)) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle").foregroundStyle(isDone ? Color.correct : Color.readableSecondary).accessibilityHidden(true)
                            .opacity(!isDone && isFinished && item.songStep == nil ? 0 : 1)
                        Text(lead.name(of: item).barsTogether).font(.body).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(lead.name(of: item))\(isDone ? ", done" : "")")
            }
            // One line that opens the hard part in these bars. It is not taught here as well.
            if let own = plan?.lessons.first(where: { $0.id == lesson.id }), let line = own.hardLine, let id = own.hardPart {
                Button { if hardParts?.parts.contains(where: { $0.id == id }) == true { stopHearing(); opened = .hardPart(id) } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle").foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                        Text(line.text.barsTogether).font(.body).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(hardParts == nil)
            }
        }
        .padding(.leading, 48).padding(.top, 6)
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
                Text(title.barsTogether).font(.serifTitle(.title))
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
