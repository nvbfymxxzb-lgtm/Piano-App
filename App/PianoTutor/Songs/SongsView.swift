import SwiftUI
import PianoCore

/// One song: a header with its cover, facts, steps ring and one big Continue button (UX plan 5.2), then today's focus,
/// what is new, how it is built, the steps as a path folded by phrase, and the details folded away.
struct SongDetailView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    private let given: SongEntry
    /// A song made from chords is another entry once its notes change: the page follows it.
    private var song: SongEntry { given.origin == .chords ? app.song(given.id) ?? given : given }
    /// "Change the chords" open over this page, and a song made from chords about to be deleted.
    @State private var changingChords = false
    @State private var pendingDelete: SongEntry?
    /// A row to scroll to when the page opens (`-uiScreen song:<id>@easier` for a screenshot). Nil normally.
    private let scrollTarget: String?
    /// The easier ways in, worked out once when the page opens (cached per song in AppModel), never in `body`.
    @State private var easier: EasierVersions?
    /// "How this piece is built", worked out once off the main thread when the page opens.
    @State private var outline: PieceOutline?
    /// Where the header's buttons lead, and the hard parts' parts and lessons.
    enum HeaderTarget: Hashable { case step(LearningStep), justPlay, byHeart, teachMe, warmUp, hardPart(String), lesson(Lesson), lead(LeadOpening) }
    /// "Learn the hard parts first" (it took the place of "New in this piece", the owner, 15 December 2026): worked out
    /// once off the main thread when the page opens. The card waits for it.
    @State private var hardParts: HardPartsPlan?
    /// The once-per-song offer before a step-up song (`HardParts.offerBeforeStarting`), and where its answer leads.
    @State private var offerShown = false
    @State private var afterOffer: HeaderTarget?
    @State private var headerTarget: HeaderTarget?
    /// The song's lessons, which the big button opens (docs/THE-APP-LEADS.md), worked out off the main thread.
    @State private var lead: LeadPlan?
    /// Teach me has no plan for this song: the page keeps its steps, open.
    @State private var hasNoLessons = false
    /// "More ways to practise", folded to one row until it is opened, and open from then on, on every song's page.
    @AppStorage("moreWaysOpen") private var moreWaysOpen = false
    /// "By heart: 3 of 8 phrases", once it has been begun.
    @State private var byHeartLine: String?
    /// Phrases opened on the steps list. The phrase with the next step is always open.
    @State private var openGroups: Set<Int> = []
    /// "Part by part" under "How this piece is built" opened (closed normally; open for the `@parts` screenshot).
    @State private var partsOpen: Bool

    init(song: SongEntry, scrollTarget: String? = nil) {
        given = song
        self.scrollTarget = scrollTarget
        _partsOpen = State(initialValue: scrollTarget == "outline.parts")
    }

    static func draftNote(_ song: SongEntry) -> String {
        song.provenance?.referenceEdition != nil
            ? "Converted from a published public-domain edition and not yet checked by a musician. Suggested finger numbers are an unchecked draft, not the edition's. If something sounds wrong, trust the printed edition."
            : "Written out for this app and not yet checked against a printed edition. Suggested finger numbers are an unchecked draft. If something sounds wrong, trust the edition."
    }

    var body: some View {
        ScrollViewReader { proxy in
            page(proxy: proxy)
                .onAppear {
                    loadEasier()
                    if let scrollTarget, !scrollTarget.hasPrefix("outline"), scrollTarget != "new" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo(scrollTarget, anchor: .top) }
                    }
                }
                .onChange(of: app.progress.settings.easierWaysIn) { _, _ in loadEasier() }
                .task(id: "\(song.id) \(song.score.notes.count) \(app.progress.settings.handSize.rawValue)") {
                    lead = await LeadPlans.plan(for: song, handSize: app.progress.settings.handSize)
                    hasNoLessons = lead == nil
                }
                // Again when the hand size changes: the drills show the same chord fingers as the music.
                .task(id: "\(song.id) \(app.progress.settings.handSize.rawValue)") {
                    let song = self.song, handSize = app.progress.settings.handSize
                    let familiar = HardParts.familiarChords(progress: app.progress, except: song.id)
                    hardParts = await Task.detached(priority: .userInitiated) { HardParts.plan(for: song, familiarChords: familiar, handSize: handSize) }.value
                    // `-uiScreen song:<id>@offer` shows the offer as Start would, for a screenshot.
                    if scrollTarget == "offer" { offerShown = true }
                    if scrollTarget == "new" {
                        try? await Task.sleep(for: .milliseconds(500))
                        proxy.scrollTo("new", anchor: .top)
                    }
                    outline = await Task.detached(priority: .userInitiated) { PieceOutline.make(song) }.value
                    // The outline's screenshots scroll once it is there (it is worked out after the page opens).
                    if scrollTarget?.hasPrefix("outline") == true {
                        try? await Task.sleep(for: .milliseconds(500))
                        proxy.scrollTo("outline", anchor: .top)
                    }
                }
        }
        .navigationTitle(song.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .onChange(of: app.progress.byHeart[song.id], initial: true) { _, saved in
            // Worked out only for a song that has been begun, and only when that changes.
            byHeartLine = saved.map { $0.line(in: ByHeartPlan(song)) }
        }
        .fullScreenCover(isPresented: $changingChords) {
            if let id = ChordSong.songId(of: song.id) { ChordMakerView(app: app, id: id, back: "Back") { _ in } }
        }
        .deletesOwnSong($pendingDelete) { dismiss() }
        .navigationDestination(item: $headerTarget) { target in
            switch target {
            case .step(let step): PracticeView(app: app, song: song, step: step)
            case .lead(let opening): PracticeView(app: app, song: song, lead: opening)
            case .justPlay: PracticeView(app: app, song: song, justPlay: true)
            case .byHeart: PracticeView(app: app, song: song, byHeart: true)
            case .teachMe: TeachMePage(song: song)
            // Practised like a lesson's scale: the closure makes it an exercise, so nothing is saved to the song.
            case .warmUp: PracticeView(app: app, song: WarmUp.entry(for: song), onExerciseFinished: { _, _, _ in })
            case .hardPart(let id): hardPartDestination(id)
            case .lesson(let lesson): LessonView(lesson: lesson)
            }
        }
        .sheet(isPresented: $offerShown, onDismiss: {
            if let target = afterOffer { afterOffer = nil; headerTarget = target }
        }) {
            if let plan = hardParts {
                HardPartsOfferSheet(song: song, plan: plan,
                                    playedLevel: app.songs.filter { !(app.progress.songs[$0.id]?.completedSteps.isEmpty ?? true) }.map(\.level).max(),
                                    startLevel: app.progress.placement?.startLevel,
                                    learn: { answerOffer(plan.parts.first { !HardParts.isDone($0, done: app.progress.hardPartsDone[song.id] ?? []) }.map { HeaderTarget.hardPart($0.id) }) },
                                    skip: { answerOffer(lead.map { HeaderTarget.lead(LeadOpening(plan: $0)) } ?? app.songProgress(song.id).nextStep(in: song).map { HeaderTarget.step($0) }) })
            }
        }
    }

    /// Start, or the once-per-song offer of the hard parts first when this song is a step up (docs/UX-PLAN.md).
    private func start(_ next: HeaderTarget) {
        if let plan = hardParts, HardParts.offerBeforeStarting(song, plan: plan, progress: app.progress, songs: app.songs) {
            offerShown = true
        } else {
            headerTarget = next
        }
    }

    /// Either answer to the offer marks it offered for this song; the sheet closes, then the answer's screen opens.
    private func answerOffer(_ target: HeaderTarget?) {
        app.progress.markHardPartsOffered(songId: song.id)
        afterOffer = target
        offerShown = false
    }

    /// One hard part's page (`HardPartView`); its steps open the practice screen as exercises.
    @ViewBuilder private func hardPartDestination(_ id: String) -> some View {
        if let plan = hardParts, let part = plan.parts.first(where: { $0.id == id }) {
            HardPartView(song: song, plan: plan, part: part)
        }
    }

    /// Asks for the easier versions, worked out off the main thread the first time and cached after that.
    /// With the setting off the section goes away and nothing is worked out.
    private func loadEasier() {
        guard app.progress.settings.easierWaysIn else { easier = nil; return }
        app.loadEasierVersions(for: song) { easier = $0 }
    }

    /// The page in sections, each its own small view builder (keeps type-checking quick).
    private func page(proxy: ScrollViewProxy) -> some View {
        let progress = app.songProgress(song.id)
        let next = progress.nextStep(in: song)
        return List {
            headerSection(progress: progress, next: next)
            if let made = app.chordSong(song) {
                ChordWaysSection(song: song, made: made, openLesson: { headerTarget = .lesson($0) })
            }
            if !hasNoLessons { moreWaysHeading }
            if waysShown {
                // A choice: the big button opens the lesson itself (docs/TEACH-ME.md).
                TeachMeSection(song: song, color: cardColor) { headerTarget = .teachMe }
                if !hasNoLessons { otherButtons }
                focusSection(progress: progress)
                hardPartsCard
                if let easier { easierSection(easier, proxy: proxy) }
                if !song.phrases.isEmpty { Section { SongMasteryLink(song: song) } }
                stepsSection(progress: progress, next: next)
            }
            // A song made from chords is built of the parts the learner named: the steps say them already.
            if let outline, song.origin != .chords { outlineSection(outline) }
            ratingSection(progress: progress)
            chordsSection
            warningsSection
            aboutSection
            arrangementSection
            lessonsSection
            if song.origin == .chords {
                Section { Button("Delete this song", systemImage: "trash", role: .destructive) { pendingDelete = song }.frame(minHeight: 44) }
            }
        }
        .paperPage()
    }

    /// Every other way in is below. A picture of one of them opens the row.
    private var waysShown: Bool { hasNoLessons || moreWaysOpen || ["easy.melody", "new"].contains(scrollTarget ?? "") }

    /// "More ways to practise": one row that names what is in it, until it is opened.
    private var moreWaysHeading: some View {
        Section {
            Button { withAnimation { moreWaysOpen.toggle() } } label: {
                HStack(alignment: .center, spacing: 12) {
                    CardSymbol(systemName: "square.stack.3d.up", color: cardColor, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("More ways to practise").font(.title3.weight(.bold)).foregroundStyle(Color.ink)
                        if !waysShown {
                            Text(waysNamed).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: waysShown ? "chevron.up" : "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(waysShown ? "Open" : "Closed")
        }
    }

    /// What is in it for this song: "All the lessons, listen, warm up, by heart, hard parts and every step".
    private var waysNamed: String {
        var names = ["All the lessons", "listen", "warm up", byHeartLine.map { $0.prefix(1).lowercased() + $0.dropFirst() } ?? "by heart"]
        if app.songProgress(song.id).focusWindow(measureCount: song.score.measures.count) != nil { names.append("today\u{2019}s focus") }
        if hardParts?.parts.isEmpty == false { names.append("hard parts") }
        if easier != nil { names.append("melody first") }
        if !song.phrases.isEmpty { names.append("the map of the song") }
        return names.joined(separator: ", ") + " and every step"
    }

    /// Listen, Warm up and By heart, which stood in the header.
    private var otherButtons: some View {
        Section {
            SideBySideOrUnder(spacing: 10, lineSpacing: 10) { headerButtons(listen: song.steps.first { $0.kind == .listen }, key: keyName) }
                .padding(.vertical, 4)
        }
    }

    private var keyName: String { Theory.keyName(fifths: song.score.measures.first?.keyFifths ?? 0, minor: song.score.measures.first?.minor ?? false) }

    private var changeChordsButton: some View {
        Button { changingChords = true } label: {
            Label("Change the chords", systemImage: "square.and.pencil").font(.headline).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Opens the page where you put them in.")
    }

    /// The page's header: cover, title, composer, level, key and time; the steps ring and one big button that names the
    /// next step; Listen and Warm up beside each other. Buttons, not rows, so each is its own tap target.
    private func headerSection(progress: SongProgress, next: LearningStep?) -> some View {
        let far = progress.far(in: song)
        let first = song.score.measures.first
        let key = keyName
        let time = first.map { "\($0.time.beats)/\($0.time.beatType)" }
        let facts = ["Level \(song.level)\(song.levelIsEstimated ? " (estimate)" : "")", key, time].compactMap { $0 }.joined(separator: " · ")
        let listen = song.steps.first { $0.kind == .listen }
        return Section {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    SongCover(song: song, size: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.title).font(.songTitle(.largeTitle))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if !song.composer.isEmpty { Text(song.composer).font(.title3).foregroundStyle(Color.readableSecondary) }
                        if song.origin == .chords { Text("Made by the app from your chords").font(.title3).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true) }
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(facts).font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
                            if let draftInfo { DraftInfoTag(info: draftInfo) }
                        }
                    }
                    Spacer(minLength: 0)
                }
                if hasNoLessons {
                    // Two ways in, side by side where they fit: learn it by its steps, or just play it.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) {
                            learnButton(progress: progress, next: next, far: far)
                            justPlayButton(alone: next == nil)
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            learnButton(progress: progress, next: next, far: far)
                            justPlayButton(alone: next == nil)
                        }
                    }
                    if song.origin == .chords { playAlongButton }
                    // When Listen is already the next step, the big button says so: no second Listen button.
                    let extraListen = listen?.id == next?.id ? nil : listen
                    // Not ViewThatFits: in a narrow window it kept them on one line, and "By heart: 1 of 4 phrases" was cut short.
                    SideBySideOrUnder(spacing: 10, lineSpacing: 10) { headerButtons(listen: extraListen, key: key) }
                } else {
                    // The app leads (docs/THE-APP-LEADS.md), or just play it. Every other way in is one row further down.
                    let offer = lead.flatMap { app.leadOffer($0) }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) {
                            lessonButton(offer).frame(minWidth: 380)
                            justPlayButton(alone: lead != nil && offer == nil)
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            lessonButton(offer)
                            justPlayButton(alone: lead != nil && offer == nil)
                        }
                    }
                    if song.origin == .chords {
                        playAlongButton
                        changeChordsButton
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    /// The lessons' ring and the big button: which lesson comes, and what is in it. Its room is there while the lessons
    /// are worked out, so that nothing moves.
    @ViewBuilder private func lessonButton(_ offer: LeadOffer?) -> some View {
        let total = lead?.lessons.count ?? 0, done = lead.map { app.lessonsDone($0) } ?? 0
        HStack(spacing: 14) {
            StepsRing(StepsFar(done: done, total: max(1, total)), size: 60, words: "\(done) of \(total) lesson\(total == 1 ? "" : "s") done")
                .opacity(lead == nil ? 0 : 1)
            if let lead, offer == nil {
                Label((done >= total ? "Every lesson done." : "Nothing left to do here.") + " Play it through whenever you like.", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .accessibilityHint("The \(lead.lessons.count) lessons are under More ways to practise.")
            } else {
                Button { if let lead { start(.lead(LeadOpening(plan: lead))) } } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(offer?.title.barsTogether ?? (app.progress.lead[song.id] == nil ? "Start lesson 1" : "Go on")).font(.title3.weight(.bold))
                        Text(offer?.line.barsTogether ?? " ").font(.body).fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(lead == nil)
                .accessibilityHint("The app plays a few bars, then you do.")
            }
        }
    }

    /// The steps ring and the big button that names the next step.
    private func learnButton(progress: SongProgress, next: LearningStep?, far: StepsFar) -> some View {
        HStack(spacing: 14) {
            if far.total > 0 { StepsRing(far, size: 60) }
            if let next {
                Button { start(.step(next)) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(progress.completedSteps.isEmpty ? "Start" : "Continue").font(.title3.weight(.bold))
                        Text(next.title).font(.body).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityHint(next.detail)
            } else if far.total > 0 {
                Label((far.isAllDone ? "Every step done." : "Nothing left to do here.") + " Play it through whenever you like.", systemImage: "checkmark.seal.fill")
                    .font(.headline)
            }
        }
    }

    /// Straight to the music with no step: the hand guide and the waiting as set, and no result unless asked for
    /// (UX plan, "Just play"). It took the place of the "Free practice" row far down the page. The big blue button when
    /// there is no step left to do.
    @ViewBuilder private func justPlayButton(alone: Bool) -> some View {
        let label = HStack(spacing: 10) {
            Image(systemName: "pianokeys").font(.title3.weight(.semibold)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Just play").font(.title3.weight(.bold))
                Text("Any bars, no scores").font(.body).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        let button = Button { headerTarget = .justPlay } label: { label }
            .controlSize(.large)
            .accessibilityHint("Opens the whole piece to play at your own pace. Choose any bars there; no result shows unless you ask.")
        if alone { button.buttonStyle(.borderedProminent) } else { button.buttonStyle(.bordered) }
    }

    /// Just play, for the whole song and at the learner's own pace, so that the recording can lead. The app plays and
    /// clicks nothing, and its sound mixes with the music playing on the iPad (`SoundPlayer`).
    private var playAlongButton: some View {
        Button { headerTarget = .justPlay } label: {
            HStack(spacing: 14) {
                Image(systemName: "headphones").font(.title2.weight(.semibold)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Play along with the recording").font(.title3.weight(.bold))
                    Text("Start the recording, then play. Lost your place? Tap the bar you hear.").font(.body)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityHint("Opens the whole song to play. The music waits for you, with no clicks and no scores.")
    }

    /// The page's one "Draft" tag (UX plan 8.7): an arrangement not yet checked, and the app's own notes on this page,
    /// said once at the top instead of on each card. Nil for a checked arrangement; each card's ⓘ still says who made it.
    private var draftInfo: SettingInfo? {
        if song.origin == .chords {
            return SettingInfo(title: "A draft", lines: [
                "The app made these notes from the chords you put in. It has not heard the recording: the chords fit it, and what its piano plays may be different.",
                "The notes, the finger numbers and the level are worked out by rules. No teacher has checked them."])
        }
        let draft = song.reviewState == .draft && song.origin == .bundled
        let pending = song.provenance.map { !$0.isChecked } ?? false
        guard draft || pending else { return nil }
        var lines: [String] = []
        if draft { lines.append(SongDetailView.draftNote(song)) }
        if let p = song.provenance, !p.isChecked, !p.pendingChecks.isEmpty {
            lines.append("Not yet checked by a musician: \(p.pendingChecks.map(SongsView.checkTitle).joined(separator: ", ")).")
        }
        lines.append("How the piece is built, its hard parts, its chords and the hand moves on this page are worked out by the app from the notes, not by a teacher.")
        return SettingInfo(title: "A draft", lines: lines)
    }

    @ViewBuilder private func headerButtons(listen: LearningStep?, key: String) -> some View {
        if let listen {
            Button { headerTarget = .step(listen) } label: {
                Label("Listen", systemImage: "ear").font(.headline).frame(minWidth: 120, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Opens the piece to hear it played.")
        }
        Button { headerTarget = .warmUp } label: {
            Label("Warm up in \(key)", systemImage: "flame").font(.headline).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint(warmUpText)
        // A choice, never a step: nothing else in the app opens it (docs/BY-HEART.md).
        Button { headerTarget = .byHeart } label: {
            Label(byHeartLine ?? "Learn it by heart", systemImage: "brain.head.profile").font(.headline).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("The music fades a few bars at a time as you play them right, until you play from memory.")
        if hasNoLessons, song.origin == .chords { changeChordsButton }
    }

    /// "Warm up in this key": the scale, then the chords the piece uses most. About a minute; nothing is saved.
    private var warmUpText: String {
        let chords = WarmUp.chords(for: song).map(\.symbol)
        let scale = WarmUp.scaleType(for: song)
        let kind = scale == .harmonicMinor ? "harmonic minor" : (scale == .naturalMinor ? "natural minor" : "major")
        return "The \(kind) scale up and down, then \(chords.joined(separator: ", ")): \(song.chordNames.isEmpty ? "the main chords of the key" : "the chords this piece uses most"). About a minute; nothing is saved."
    }

    @ViewBuilder private func focusSection(progress: SongProgress) -> some View {
        if let focus = progress.focusWindow(measureCount: song.score.measures.count) {
            let a = song.score.measures[focus.lowerBound].number, b = song.score.measures[focus.upperBound].number
            Section {
                SongCardHeading(title: "Today's focus", systemImage: "scope", color: cardColor)
                NavigationLink {
                    PracticeView(app: app, song: song, step: LearningStep(
                        id: "focus", kind: .trouble, title: "Today's focus: bars \(a)–\(b)",
                        detail: "Play bars \(a)–\(b) slowly in time until you get two clean runs in a row.",
                        firstMeasure: focus.lowerBound, lastMeasure: focus.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70))
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Bars \(a)–\(b)", systemImage: "scope").font(.headline)
                        Text("These bars have caught you most often in your recent runs. A few slow, clean repetitions here will do more than playing the whole piece again.")
                            .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                }
            }
        }
    }

    /// The steps as a path, folded by phrase (as the step strip does): the phrase with the next step open, every other
    /// phrase one row ("Phrase 2 · 0 of 5 done") that opens on a tap. The Entertainer's 216 steps were one long list.
    private func stepsSection(progress: SongProgress, next: LearningStep?) -> some View {
        let groups = StepGroup.make(song.steps)
        let done = progress.completedSteps, notNeeded = progress.notNeeded(in: song)
        let current = groups.firstIndex { group in group.steps.contains { $0.id == next?.id } } ?? 0
        let firstId = song.steps.first?.id, lastId = song.steps.last?.id
        return Section {
            SongCardHeading(title: "Learn it step by step", systemImage: "list.number", color: cardColor,
                            line: progress.far(in: song).line,
                            info: SettingInfo(title: "Learn it step by step", lines: [
                                "A step is ticked when you pass it (a slip or two is allowed), or, for Listen, when you hear it through.",
                                "\u{201C}Not needed\u{201D}: you passed something that asks for at least as much, such as the same bars with both hands. You can still open it.",
                                "Tap a phrase to see its steps; you can open any step in any order."]))
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if group.steps.count == 1 || index == current || openGroups.contains(index) {
                    ForEach(group.steps) { step in
                        NavigationLink {
                            PracticeView(app: app, song: song, step: step)
                        } label: {
                            StepPathRow(step: step, done: done.contains(step.id), notNeeded: notNeeded.contains(step.id), isNext: next?.id == step.id,
                                        isFirst: step.id == firstId, isLast: step.id == lastId)
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .listRowSeparator(.hidden)
                    }
                } else {
                    Button { openGroups.insert(index) } label: {
                        FoldedPhraseRow(summary: group.summary(done: done, notNeeded: notNeeded),
                                        allDone: group.steps.allSatisfy { done.contains($0.id) },
                                        isLast: group.steps.last?.id == lastId)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    .listRowSeparator(.hidden)
                }
            }
        }
    }

    @ViewBuilder private func ratingSection(progress: SongProgress) -> some View {
        if progress.far(in: song).fraction > 0.5 {
            Section {
                SongCardHeading(title: "How did this piece feel?", systemImage: "hand.thumbsup", color: cardColor)
                Picker("Difficulty for you", selection: Binding(get: { progress.userRating ?? 0 }, set: { app.rate(song: song, rating: $0) })) {
                    Text("Not rated").tag(0); Text("Too easy").tag(1); Text("Comfortable").tag(2); Text("About right").tag(3); Text("Hard").tag(4); Text("Too hard").tag(5)
                }
            }
        }
    }

    // MARK: How this piece is built

    private func bars(_ r: ClosedRange<Int>) -> String {
        let a = song.score.measures[r.lowerBound].number, b = song.score.measures[r.upperBound].number
        return a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
    }

    /// "Left hand: moves …", the hand's name in its colour, as on the practice screen.
    private func handLine(_ name: String, _ hand: HandSelection, _ moves: [Int]) -> Text {
        Text("\(name):").fontWeight(.semibold).foregroundColor(Color.hand(hand)) + Text(" " + movesLine(moves))
    }

    private func movesLine(_ moves: [Int]) -> String {
        guard let first = moves.first else { return "stays in one place." }
        let bar = song.score.measures.indices.contains(first) ? song.score.measures[first].number : "\(first + 1)"
        return moves.count == 1 ? "moves to a new place once, in bar \(bar)."
            : "moves to a new place \(moves.count) times, the first in bar \(bar)."
    }

    private func partLine(_ part: PieceOutline.Part, in outline: PieceOutline) -> String {
        switch part.kind {
        case .new:
            if let i = part.sameLeftHandAs { return "New tune over the same left hand as \(bars(outline.parts[i].measures).lowercased())" }
            return "New music"
        case .same(let i): return "The same as \(bars(outline.parts[i].measures).lowercased())"
        case .sameTune(let i): return "The same tune as \(bars(outline.parts[i].measures).lowercased()), with a different left hand"
        case .nearly(let i, let changed):
            return "Nearly the same as \(bars(outline.parts[i].measures).lowercased()): \(changed) note\(changed == 1 ? "" : "s") change"
        }
    }

    /// The colour of the song's cover, for the cards' squares (UX plan 7.6).
    private var cardColor: Color { SongStyleLook(song).color }

    private func outlineSection(_ outline: PieceOutline) -> some View {
        let twoHands = song.score.notes.contains { $0.hand == .left } && song.score.notes.contains { $0.hand == .right }
        let color = SongStyleLook(song).color
        var about = ["Worked out from the notes by the app, not by a teacher.",
                     "A part you already know still needs a run or two, but much less work than new music.",
                     "Hand moves follow the suggested finger numbers, which are an unchecked draft."]
        // The key is in the page's header; what its signature means is kept here (UX plan 7.6).
        if let line = outline.keySignature { about.insert("Key: \(outline.keyName). \(line)", at: 0) }
        return Section {
            SongCardHeading(title: "How this piece is built", systemImage: "square.grid.2x2", color: color,
                            line: "Its parts, from the notes",
                            info: SettingInfo(title: "How this piece is built", lines: about))
            VStack(alignment: .leading, spacing: 10) {
                Text(outline.summary).font(.body)
                if outline.parts.count > 1 { PartsOverview(outline: outline, color: color) }
            }
            .padding(.vertical, 4)
            .id("outline")
            VStack(alignment: .leading, spacing: 4) {
                Text("Hand moves").font(.headline)
                if twoHands {
                    handLine("Right hand", .right, outline.handMoves[.right] ?? []).font(.subheadline)
                    handLine("Left hand", .left, outline.handMoves[.left] ?? []).font(.subheadline)
                } else {
                    handLine("The hand", .both, outline.handMoves[.right] ?? []).font(.subheadline)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
            if outline.parts.count > 1 {
                DisclosureGroup(isExpanded: $partsOpen) {
                    ForEach(Array(outline.parts.enumerated()), id: \.offset) { _, part in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 10) {
                                PartBlock(letter: part.letter, isNew: part.kind == .new, color: color)
                                    .frame(minWidth: 34, alignment: .leading)
                                Text(bars(part.measures)).font(.headline)
                            }
                            Text(partLine(part, in: outline).barsTogether).font(.subheadline)
                                .foregroundStyle(part.kind == .new ? Color.primary : Color.readableSecondary)
                            if !part.chords.isEmpty {
                                Text(part.chords.joined(separator: "  ·  ")).font(.subheadline).foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                } label: {
                    Text("Part by part").frame(minHeight: 44, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var chordsSection: some View {
        if !song.chordNames.isEmpty && song.origin != .chords {
            let symbols = song.chordNames.reduce(into: [String]()) { list, item in if !list.contains(item.chord.symbol) { list.append(item.chord.symbol) } }
            let hasInversions = song.chordNames.contains { $0.chord.inversion > 0 }
            let hasSevenths = song.chordNames.contains { $0.chord.quality.isSeventh }
            Section {
                SongCardHeading(title: "Chords in this piece", systemImage: "pianokeys", color: cardColor,
                                info: SettingInfo(title: "Chords in this piece", lines: [
                                    "Worked out from the notes, and shown above the music while you practise. You can turn them off in Settings."]))
                Text(symbols.joined(separator: "  ·  ")).font(.title3.weight(.semibold))
                if hasInversions {
                    Text("A slash means a different note is at the bottom: G/B is a G chord with B as its lowest note.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    if let lesson = app.pack.lesson("p3.2") { NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") } }
                }
                if hasSevenths, let lesson = app.pack.lesson("m4.4") {
                    NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                }
                if let lesson = app.pack.lesson("p5.1") {
                    NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                }
            }
        }
    }

    @ViewBuilder private var warningsSection: some View {
        if !song.score.warnings.isEmpty {
            Section("Import notes") {
                ForEach(song.score.warnings, id: \.self) { warning in
                    Label(warning.message, systemImage: "exclamationmark.triangle").font(.subheadline)
                }
            }
        }
    }

    private var aboutSection: some View {
        Section {
            // The full "What makes it hard" line stays visible; the song list shows only two short tags.
            if !song.difficulty.topReasons.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("What makes it hard").font(.subheadline).foregroundStyle(Color.readableSecondary)
                    Text(song.difficulty.topReasons.joined(separator: "; "))
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
            DisclosureGroup {
                if !song.about.isEmpty { Text(song.about) }
                LabeledContent("Level", value: "\(song.level)\(song.levelIsEstimated ? " (estimated from the notes)" : "")")
                LabeledContent("Key", value: Theory.keyName(fifths: song.score.measures.first?.keyFifths ?? 0, minor: song.score.measures.first?.minor ?? false))
                LabeledContent("Tempo", value: song.score.tempoText)
            } label: {
                Text("About this piece").frame(minHeight: 44, alignment: .leading)
            }
        }
    }

    @ViewBuilder private var lessonsSection: some View {
        let lessons = app.pack.lessons(for: song)
        if !lessons.isEmpty {
            Section {
                SongCardHeading(title: "Lessons that help with this piece", systemImage: "book", color: cardColor)
                ForEach(lessons) { lesson in
                    NavigationLink { LessonView(lesson: lesson) } label: {
                        HStack {
                            Image(systemName: (app.progress.lessons[lesson.id]?.completed ?? false) ? "checkmark.circle.fill" : "book")
                            Text(lesson.title)
                        }
                    }
                }
            }
        }
    }

    /// Melody only, then melody and bass, then the full version (the steps below). Only for eligible songs, and only
    /// with the setting on. Their ticks are their own: they never count towards the song's steps, level or reviews.
    @ViewBuilder private func easierSection(_ versions: EasierVersions, proxy: ScrollViewProxy) -> some View {
        let done = app.progress.easierStepsDone[song.id] ?? []
        Section {
            SongCardHeading(title: "Melody first", systemImage: "music.note", color: cardColor, line: "Easier versions",
                            info: SettingInfo(title: "Melody first (easier versions)", lines: [
                                "The same music, key, speed and finger numbers as the full piece, with some notes left out.",
                                "Left-out notes are not graded, and playing one is neither a mistake nor credit. They are grey on the music, except some that are drawn in one chord with a kept note, which may stay black.",
                                "Finger numbers are the same unchecked draft.",
                                "These ticks are separate from the steps below and do not change the song's level, steps or reviews."]))
            ForEach(versions.steps) { step in
                NavigationLink {
                    PracticeView(app: app, song: song, easier: step)
                } label: {
                    EasierStepRow(number: step.number, title: step.title, done: done.contains(step.id),
                                  lines: [step.leftOutText, step.blackText, step.estimateText, step.note].compactMap { $0 })
                }
            }
            Button {
                if let first = song.steps.first?.id { withAnimation { proxy.scrollTo(first, anchor: .top) } }
            } label: {
                EasierStepRow(number: 3, title: "Full version", done: false,
                              lines: ["Every note, with the steps below.", "Level \(song.level)\(song.levelIsEstimated ? ", the app's estimate" : "")"])
            }
            .accessibilityHint("Scrolls to the steps of the full piece.")
        }
    }

    /// "Learn the hard parts first" (`HardPartsCard.swift`), with the skills "New in this piece" named as lesson links.
    @ViewBuilder private var hardPartsCard: some View {
        if let plan = hardParts, !plan.parts.isEmpty {
            HardPartsSection(song: song, plan: plan, done: app.progress.hardPartsDone[song.id] ?? [],
                             skills: app.pack.skillsToLearn(in: song, progress: app.progress), color: cardColor,
                             openPart: { headerTarget = .hardPart($0.id) }, openLesson: { headerTarget = .lesson($0) })
        }
    }

    /// Review T13: where the arrangement comes from and what a musician has checked, folded closed.
    /// A badge only with a sign-off. The label says when it is an unchecked draft, so that stays visible when folded.
    @ViewBuilder private var arrangementSection: some View {
        let draft = song.reviewState == .draft && song.origin == .bundled
        if song.provenance != nil || draft {
            let unchecked = draft || !(song.provenance?.isChecked ?? true)
            Section {
                DisclosureGroup {
                    if let p = song.provenance {
                        if p.isChecked, let who = p.signedOffBy {
                            Label("Checked against \(p.referenceEdition ?? "a printed edition") by \(who)\(p.signedOffOn.map { " on \($0)" } ?? "").", systemImage: "checkmark.seal.fill")
                        }
                        Text(p.melodySource)
                        ForEach(p.arrangementChanges, id: \.self) { Text($0).font(.subheadline) }
                        if !song.rights.isEmpty { Text(song.rights).font(.footnote).foregroundStyle(Color.readableSecondary) }
                        if !p.isChecked {
                            Text("Not yet checked by a musician: \(p.pendingChecks.map(SongsView.checkTitle).joined(separator: ", ")).")
                                .font(.footnote).foregroundStyle(Color.readableSecondary)
                        }
                    }
                    if draft {
                        Text(SongDetailView.draftNote(song)).font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                } label: {
                    // Whether it is a draft is the header's "Draft" tag (UX plan 8.7); here, where it comes from.
                    VStack(alignment: .leading, spacing: 2) {
                        Text("About this arrangement")
                        Text(unchecked ? "Where it comes from, and what is still to check" : "Where it comes from, and who checked it")
                            .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
            }
        }
    }
}

/// One easier way into a song: its number, what is left out and the app's estimate, in words for VoiceOver too.
/// The first row of a section of the song page, so the section reads as a card like the header (UX plan 7.6): the
/// song's coloured square with a picture, the title, one short line, and an ⓘ with the explanation that used to sit
/// under the section in small grey type. Nothing of that text is dropped: it is all behind the ⓘ.
struct SongCardHeading: View {
    let title: String
    let systemImage: String
    let color: Color
    var line: String? = nil
    var info: SettingInfo? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CardSymbol(systemName: systemImage, color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let line {
                    Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let info { InfoButton(info: info) }
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden, edges: .bottom)
    }
}

struct EasierStepRow: View {
    let number: Int
    let title: String
    let done: Bool
    let lines: [String]
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    init(number: Int, title: String, done: Bool, lines: [String]) {
        self.number = number; self.title = title; self.done = done; self.lines = lines
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
                .font(.title3)
                .foregroundStyle(done ? Color.correct : Color.secondary)
                .frame(width: markWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(number)  \(title)").font(.body.weight(.semibold)).foregroundStyle(.primary)
                ForEach(lines, id: \.self) { Text($0).font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
            .padding(.vertical, 8)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(number). \(title)\(done ? ", done" : ""). \(lines.joined(separator: ". "))")
    }
}

/// One step on the song page, drawn as a point on a vertical path: a tick when done, an arrow on the next step.
/// Done and not done are said in words for VoiceOver, and the next step is also in bold, so colour is never the only sign.
struct StepPathRow: View {
    let step: LearningStep
    let done: Bool
    let notNeeded: Bool
    let isNext: Bool
    let isFirst: Bool
    let isLast: Bool
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : (isNext ? "arrow.right.circle.fill" : "circle"))
                .font(.title3)
                .foregroundStyle(done ? Color.correct : (isNext ? Color.brand : Color.secondary))
                .frame(width: markWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if isNext { Text("Next").font(.caption.weight(.semibold)).foregroundStyle(Color.brand) }
                else if notNeeded { Text("Not needed any more").font(.caption.weight(.semibold)).foregroundStyle(Color.readableSecondary) }
                Text(step.title).font(.body.weight(isNext ? .bold : .regular))
                Text(step.detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .padding(.vertical, 12)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .background(alignment: .leading) {
            // The path: a line above and below the mark, joining the rows.
            VStack(spacing: 0) {
                Rectangle().fill(isFirst ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
                Color.clear.frame(height: markWidth + 4)
                Rectangle().fill(isLast ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
            }
            .frame(width: markWidth)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(done ? "Done" : notNeeded ? "Not needed any more" : "Not done")\(isNext ? ", next step" : ""). \(step.title). \(step.detail)")
    }
}

/// A folded phrase on the song page's path: one row for its steps, with how many are done. A tap shows them.
struct FoldedPhraseRow: View {
    let summary: String
    let allDone: Bool
    let isLast: Bool
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: allDone ? "checkmark.circle.fill" : "circle.dashed")
                .font(.title3)
                .foregroundStyle(allDone ? Color.correct : Color.secondary)
                .frame(width: markWidth)
                .accessibilityHidden(true)
            Text(summary).font(.body.weight(.medium)).foregroundStyle(.primary)
                .padding(.vertical, 12)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .background(alignment: .leading) {
            VStack(spacing: 0) {
                Rectangle().fill(Color.secondary.opacity(0.35)).frame(width: 2)
                Color.clear.frame(height: markWidth + 4)
                Rectangle().fill(isLast ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
            }
            .frame(width: markWidth)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityHint("Shows the steps of this phrase.")
    }
}

/// What an imported file contains, before it is added to the library.
struct ImportPreviewSheet: View {
    let preview: PendingImport
    let onAdd: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let song = preview.song
        NavigationStack {
            List {
                Section {
                    Text(song.title).font(.title2.weight(.semibold))
                    if !song.composer.isEmpty { Text(song.composer).foregroundStyle(Color.readableSecondary) }
                    LabeledContent("File", value: preview.filename)
                    LabeledContent("Level", value: "\(song.level) (estimated from the notes)")
                    LabeledContent("Bars", value: "\(song.score.measures.count)")
                    if !song.difficulty.topReasons.isEmpty {
                        Text("What makes it hard: " + song.difficulty.topReasons.joined(separator: "; "))
                    }
                }
                Section {
                    if song.score.warnings.isEmpty {
                        Label("No import notes. The app can practise this score.", systemImage: "checkmark.circle")
                    } else {
                        ForEach(Array(song.score.warnings.enumerated()), id: \.offset) { _, warning in
                            Label(warning.message, systemImage: "exclamationmark.triangle")
                        }
                        Text("You can still add it. Bars the app cannot check are left out of the grade.")
                            .font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                } header: { Text("Before you add it") }
            }
            .paperPage()
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add to my songs", action: onAdd).font(.headline)
                }
            }
        }
    }
}

/// Its children side by side, centred on one line; a child that would not fit beside the one before goes under it, no
/// wider than the row (a long lesson name wraps). ViewThatFits kept "New in this piece" side by side at one-third
/// width with every label squeezed onto two lines (screenshot 34e of f55487a); this decides from each child's width
/// when offered the whole row.
struct SideBySideOrUnder: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat?) -> (frames: [CGRect], size: CGSize) {
        // Measured at the row's width, never with no width: a bordered button in a list row asked for its size with
        // no width answers tall, thin and without its words (screenshots 34d, 34e and 03 of 9e193e7 and 5634755).
        let limit = width ?? 1000
        var lines: [[(index: Int, size: CGSize)]] = []
        var used: CGFloat = 0
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(ProposedViewSize(width: limit, height: nil))
            size.width = min(size.width, limit)
            if let last = lines.indices.last, !lines[last].isEmpty, used + spacing + size.width <= limit {
                lines[last].append((index, size))
                used += spacing + size.width
            } else {
                lines.append([(index, size)])
                used = size.width
            }
        }
        var frames = Array(repeating: CGRect.zero, count: subviews.count)
        var y: CGFloat = 0, widest: CGFloat = 0
        for (n, line) in lines.enumerated() {
            let height = line.map(\.size.height).max() ?? 0
            var x: CGFloat = 0
            for item in line {
                frames[item.index] = CGRect(x: x, y: y + (height - item.size.height) / 2,
                                            width: item.size.width, height: item.size.height)
                x += item.size.width + spacing
            }
            widest = max(widest, x - spacing)
            y += height + (n < lines.count - 1 ? lineSpacing : 0)
        }
        return (frames, CGSize(width: widest, height: y))
    }
}
