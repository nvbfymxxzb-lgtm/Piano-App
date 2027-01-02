import SwiftUI
import PianoCore

/// The Theory section: four short exercises as cards of one kind (docs/design/practice-pages), then two tracks, each a set of units shown as cards (docs/UX-PLAN.md 7.5), like the Songs page.
/// Every lesson opens from its unit's card; the first unfinished one in the track is marked "Next", as a suggestion, and
/// stands above the cards too. The search finds a lesson, a touch lesson or a warm-up by its words.
struct TheoryView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var track: Track = .pianoTechnique
    /// Measured from the page itself (as on the Songs page); the common width until then.
    @State private var pageWidth: CGFloat = 820
    private var narrow: Bool { pageWidth < 600 }
    @State private var searchText = ""
    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Two columns where they fit (an iPad held either way), one at one-third width and with the largest text.
    private var columns: [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: CardStyle.spacing, alignment: .top)]
            : [GridItem(.adaptive(minimum: 340), spacing: CardStyle.spacing, alignment: .top)]
    }

    var body: some View {
        if LaunchScreen.autoPlay == "ear-test" {
            NavigationStack { PlayByEarView(app: app) }
        } else if LaunchScreen.autoPlay?.hasPrefix("changes-") == true {
            NavigationStack { ChordChangeView(app: app) }
        } else { library }
    }

    private var library: some View {
        let units = app.pack.units(in: track)
        let next = app.pack.nextLesson(in: track) { app.progress.lessons[$0]?.completed == true }
        return NavigationStack {
            ScrollViewReader { scroll in ScrollView {
                VStack(alignment: .leading, spacing: CardStyle.spacing) { if !query.isEmpty { matches } else {
                    heading("Short exercises")
                    ShortExercises(compact: narrow || typeSize.isAccessibilitySize)
                    heading("Lessons").padding(.top, Space.s)
                    TrackSwitch(track: $track, stacked: narrow)
                    if let next {
                        // The same lesson as the one marked below, which may be some screens down.
                        NavigationLink { LessonView(lesson: next) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                                Text("Next: \(next.title) \u{00B7} \(next.minutes) min").multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                            }
                            .font(.headline).foregroundStyle(Color.brand).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Next lesson: \(next.title), \(next.minutes) minutes")
                    } else {
                        Text("You have finished every lesson here. Open any of them again.").foregroundStyle(Color.readableSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    LazyVGrid(columns: columns, alignment: .leading, spacing: CardStyle.spacing) {
                        ForEach(units) { unit in UnitCard(unit: unit, nextLessonId: next?.id) }
                    }
                    if track == .pianoTechnique { TouchLessonsCard().id("touch") }
                    CardFootnote("These lessons were written for this app and have not been reviewed by a piano teacher. The musical facts and every exercise answer are checked by the app's own tests. Treat the technique advice as a starting point, and have a teacher look at your playing when you can.")
                } }
                .padding(16)
                // At most two columns: a wide iPad held sideways keeps two wider cards rather than three narrow ones.
                .frame(maxWidth: 1000)
                .frame(maxWidth: .infinity)
                // For the cloud build's pictures only: `theory:touch`, or a group of lessons, `theory:P1`.
                .task {
                    guard let page = LaunchScreen.requested, page.hasPrefix("theory:") else { return }
                    let card = String(page.dropFirst(7))
                    try? await Task.sleep(for: .seconds(1)); scroll.scrollTo(card, anchor: card == "touch" ? .center : .top)
                }
            } }
            .background(CardStyle.page)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
            .navigationTitle("Theory")
            // As on the Songs page: in a narrow window the field has a line of its own.
            .searchable(text: $searchText, placement: narrow ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: "Find a lesson")
            // For the cloud build's pictures only: `-uiLessonSearch <words>`.
            .onAppear { if let words = LaunchScreen.lessonSearch, searchText.isEmpty { searchText = words } }
            .onAppear { RhythmSample.apply(to: app) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        }
    }
}

extension TheoryView {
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
            heading(found.count == 1 ? "1 found" : "\(found.count) found")
            FoundLessons(found: found)
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(.serifTitle(.title2)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
    }
}

/// A lesson's row in its unit's card: a tick once finished, an arrow and "Next" on the suggested one, the title and
/// summary, "In progress" or what it builds on, and the minutes.
struct LessonRow: View {
    @EnvironmentObject private var app: AppModel
    let lesson: Lesson
    let isNext: Bool

    init(lesson: Lesson, isNext: Bool = false) {
        self.lesson = lesson
        self.isNext = isNext
    }

    /// ", in Music theory" when the skill is taught on the other tab of the Theory page.
    static func tab(_ track: Track?, besides lesson: Lesson, in pack: ContentPack) -> String {
        guard let track, let home = pack.units.first(where: { $0.lessons.contains { $0.id == lesson.id } })?.track,
              track != home else { return "" }
        return track == .musicTheory ? ", in Music theory" : ", in At the piano"
    }

    var body: some View {
        let saved = app.progress.lessons[lesson.id]
        let done = saved?.completed ?? false
        let started = !done && !(saved?.taskResults.isEmpty ?? true)
        // Only what the list does not already show above this lesson (UX plan 5.7), and not yet practised.
        let missing = app.pack.prerequisitesWorthNaming(for: lesson).filter { !(app.progress.skills[$0]?.correct ?? 0 > 0) }
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : (isNext ? "arrow.right.circle.fill" : "circle"))
                .font(.title3)
                .foregroundStyle(done ? Color.correct : (isNext ? Color.brand : Color.secondary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if isNext { Text("Next").font(.caption.weight(.semibold)).foregroundStyle(Color.brand) }
                Text(lesson.title).font(.headline)
                Text(lesson.summary).font(.subheadline).foregroundStyle(Color.readableSecondary)
                if started { Text("In progress: your answers are saved").font(.subheadline) }
                if !done, let first = missing.first, let skill = app.pack.skill(first) {
                    Text("Builds on: \(skill.title)\(Self.tab(app.pack.track(teaching: first), besides: lesson, in: app.pack))")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text("\(lesson.minutes) min").font(.subheadline).foregroundStyle(Color.readableSecondary).monospacedDigit()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                .padding(.top, 3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(isNext ? "Next. " : "")\(lesson.title). \(lesson.summary). \(done ? "Finished" : started ? "In progress" : "Not started"). \(lesson.minutes) minutes.")
    }
}

/// A repeatable number from text, so generated questions stay the same between launches.
func stableSeed(_ text: String) -> UInt64 {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in text.utf8 { hash ^= UInt64(byte); hash = hash &* 0x0000_0100_0000_01B3 }
    return hash
}

/// What a block reports back to its lesson.
enum BlockOutcome {
    case task(TaskResult)
    case checklist(done: Bool)
}

/// A lesson, and the lessons its path line leads on to, each in the place of the one before.
struct LessonView: View {
    @State private var now: Lesson

    init(lesson: Lesson) { _now = State(initialValue: lesson) }

    var body: some View { LessonPage(lesson: now) { now = $0 }.id(now.id).atBlockForPicture() }
}

struct LessonPage: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let lesson: Lesson
    let goOn: (Lesson) -> Void
    @State private var results: [Int: TaskResult] = [:]
    @State private var checklistsDone: Set<Int> = []
    @State private var restored = false
    /// Bumped to clear the questions for a fresh round of answers (review R2: only fresh answers count again).
    @State private var round = 0

    init(lesson: Lesson, goOn: @escaping (Lesson) -> Void) { self.lesson = lesson; self.goOn = goOn }

    /// Before the path's line leads away: the answers are kept as the button above it keeps them, but never fewer than
    /// were saved before (after "Answer the questions again").
    private func keep() {
        let saved = app.progress.lessons[lesson.id]
        guard Set(results.keys).isSuperset(of: (saved?.results ?? [:]).keys), checklistsDone.isSuperset(of: saved?.checklistsDone ?? []) else { return }
        app.saveLesson(lesson, results: results, checklistsDone: checklistsDone)
    }

    /// Skills from this lesson that are due for review.
    private var reviewDue: Bool {
        lesson.skillIds.contains { app.progress.skills[$0]?.isDue() ?? false }
    }

    private func needsPiano(_ block: LessonBlock) -> Bool {
        if let e = block.exercise { return e.usesPiano && e.kind != .playScale }
        if let g = block.generator { return [.chordPlay, .intervalPlay, .romanPlay, .staffNote].contains(g.kind) }
        return false
    }

    /// Only one keyboard question listens at a time: the first one not yet answered.
    private var activePianoBlock: Int? {
        lesson.blocks.indices.first { needsPiano(lesson.blocks[$0]) && results[$0] == nil }
    }

    private var outcome: LessonScoring.Outcome { LessonScoring.evaluate(lesson, results: results, checklistsDone: checklistsDone) }

    var body: some View {
        let finished = app.progress.lessons[lesson.id]?.completed == true
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // The heading block is the column's first item, so the text lines up with it (UX plan 6.3); the title
                // in the bar is small, and stays there once the heading scrolls away.
                LessonHeading(lesson: lesson, place: app.pack.place(of: lesson), done: finished)
                Divider()
                Text(lesson.summary).font(.title3).foregroundStyle(Color.readableSecondary)
                if finished && !LessonScoring.requiredTasks(lesson).isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(reviewDue
                             ? "Time to review: answer the questions again. Saved answers from last time show what you did, but only new answers count."
                             : "You have finished this lesson. Your saved answers are shown; answering again is practice, and counts once a review is due.")
                            .font(.subheadline)
                        Button("Answer the questions again") { results = [:]; round += 1 }.buttonStyle(.bordered)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.brand.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
                ForEach(Array(lesson.blocks.enumerated()), id: \.offset) { index, block in
                    BlockView(lessonId: lesson.id, index: index, block: block, isActive: activePianoBlock == index,
                              saved: results[index], checklistDone: checklistsDone.contains(index)) { result in
                        switch result {
                        case .task(let r): results[index] = r
                        case .checklist(let done): if done { checklistsDone.insert(index) } else { checklistsDone.remove(index) }
                        }
                    }
                    .id("\(round)-\(index)")
                }
                if let sources = lesson.sources, !sources.isEmpty {
                    Text("Sources: " + sources.joined(separator: " ")).font(.footnote).foregroundStyle(Color.readableSecondary)
                }
                let o = outcome
                VStack(alignment: .leading, spacing: 6) {
                    // Questions and exercises to play are counted together, so the words name neither.
                    if o.required > 0 { Text("Done: \(o.answered) of \(o.required)").font(.subheadline) }
                    if o.selfChecks > 0 { Text("Checklists ticked: \(o.selfChecksDone) of \(o.selfChecks)").font(.subheadline) }
                }
                .foregroundStyle(Color.readableSecondary)
                Button {
                    app.saveLesson(lesson, results: results, checklistsDone: checklistsDone)
                    dismiss()
                } label: {
                    Label(o.isComplete ? "Finish lesson" : "Save and leave", systemImage: o.isComplete ? "checkmark" : "tray.and.arrow.down")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
                if !o.isComplete {
                    Text("Your answers so far are kept. The lesson counts as done once every question is answered, every exercise is played and every checklist is ticked.")
                        .font(.footnote).foregroundStyle(Color.readableSecondary)
                }
                PathNextLine(lesson: lesson, keep: keep, goOn: goOn)
            }
            .padding(24)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        // For the cloud build's picture of the end of a lesson only.
        .defaultScrollAnchor(LaunchScreen.lessonEnd ? .bottom : nil)
        // The paper page, with each question a white card on it (UX plan 8.8).
        .background(Color.paper)
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .onAppear {
            guard !restored else { return }
            restored = true
            app.lessonViewed(lesson)
            if let saved = app.progress.lessons[lesson.id] {
                results = saved.results
                checklistsDone = saved.checklistsDone
            }
        }
        .onDisappear { app.silence() }
    }
}

struct BlockView: View {
    @EnvironmentObject private var app: AppModel
    let lessonId: String
    let index: Int
    let block: LessonBlock
    let isActive: Bool
    /// An answer saved earlier, shown so a resumed lesson does not look blank.
    var saved: TaskResult? = nil
    var checklistDone: Bool = false
    let onResult: (BlockOutcome) -> Void
    @State private var checked: Set<Int> = []
    @State private var restoredChecklist = false

    var body: some View {
        switch block.type {
        case .text:
            Text(block.text ?? "").font(.body).fixedSize(horizontal: false, vertical: true)
        case .keyboard:
            let keys = block.keys ?? []
            VStack(alignment: .leading, spacing: 8) {
                KeyboardView(lowest: (keys.min() ?? 60) - 5, highest: (keys.max() ?? 72) + 7,
                             marks: Dictionary(uniqueKeysWithValues: Array(Set(keys)).map { ($0, KeyMark.shown) }),
                             labels: labels(for: keys), onTap: { note in app.playNotes([note], together: true) })
                    .frame(height: 120).frame(maxWidth: 560)
                HStack {
                    Button { app.playNotes(keys, together: false, gap: 0.5) } label: { Label("Listen", systemImage: "speaker.wave.2") }
                        .buttonStyle(.bordered)
                    if let caption = block.text { Text(caption).font(.subheadline).foregroundStyle(Color.readableSecondary) }
                }
            }
        case .scale:
            let tonic = NoteName(block.scaleTonic ?? "C") ?? NoteName(.c)
            let type = block.scaleType ?? .major
            let score = TheoryScores.scale(tonic: tonic, type: type, hand: block.hand ?? .right)
            VStack(alignment: .leading, spacing: 8) {
                NotationSnippet(xml: MusicXMLWriter.write(score, singleStaff: (block.hand ?? .right) != .both, showTempo: false),
                                height: (block.hand ?? .right) == .both ? 270 : 170)
                HStack {
                    Button { playLine(score) } label: { Label("Listen", systemImage: "speaker.wave.2") }.buttonStyle(.bordered)
                    Text(block.text ?? "\(tonic) \(type.title): \(Theory.scale(tonic, type).prefix(7).map { $0.description }.joined(separator: " "))")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
            }
        case .chords, .listen:
            let specs = block.chords ?? []
            VStack(alignment: .leading, spacing: 8) {
                if !specs.isEmpty { NotationSnippet(xml: MusicXMLWriter.write(TheoryScores.chords(specs), showTempo: false), height: 240) }
                HStack(spacing: 10) {
                    Button { playChords(specs) } label: { Label("Listen", systemImage: "speaker.wave.2") }.buttonStyle(.bordered)
                    ForEach(Array(specs.enumerated()), id: \.offset) { i, spec in
                        Text((block.chordLabels?.indices.contains(i) ?? false) ? block.chordLabels![i] : spec.symbol)
                            .font(.subheadline.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                }
                if let caption = block.text { Text(caption).font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
        case .checklist:
            VStack(alignment: .leading, spacing: 10) {
                if let caption = block.text { Text(caption).font(.headline) }
                ForEach(Array((block.items ?? []).enumerated()), id: \.offset) { i, item in
                    Button {
                        if checked.contains(i) { checked.remove(i) } else { checked.insert(i) }
                        onResult(.checklist(done: checked.count == (block.items ?? []).count))
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: checked.contains(i) ? "checkmark.square.fill" : "square").font(.title3)
                                .accessibilityHidden(true)
                            Text(item).multilineTextAlignment(.leading).foregroundStyle(.primary)
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(item)
                        .accessibilityAddTraits(checked.contains(i) ? .isSelected : [])
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Corner.card, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
            .onAppear {
                guard !restoredChecklist else { return }
                restoredChecklist = true
                if checklistDone { checked = Set((block.items ?? []).indices) }
            }
        case .songLink:
            if let song = app.song(block.songId ?? "") {
                NavigationLink { SongDetailView(song: song) } label: {
                    HStack {
                        Image(systemName: "music.note").font(.title3)
                        VStack(alignment: .leading) {
                            Text("In a piece: \(song.title)").font(.headline)
                            if let caption = block.text { Text(caption).font(.subheadline).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.leading) }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Color.readableSecondary)
                    }
                    .padding(14)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Corner.card, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        case .exercise:
            if let exercise = block.exercise {
                VStack(alignment: .leading, spacing: 6) {
                    if let saved { SavedAnswerBadge(result: saved) }
                    ExerciseCard(exercise: exercise, music: QuestionMusic(block) { app.song($0) }, isActive: isActive) { firstTry, assisted in
                        onResult(.task(TaskResult(score: firstTry ? 1 : 0, assisted: assisted)))
                    }
                }
            }
        case .phrase:
            PhraseBlockView(block: block, saved: saved) { onResult(.task($0)) }
        case .generated:
            if let generator = block.generator {
                VStack(alignment: .leading, spacing: 6) {
                    if let saved { SavedAnswerBadge(result: saved) }
                    GeneratedSet(spec: generator, baseSeed: stableSeed("\(lessonId)#\(index)"), caption: block.text, isActive: isActive) { r in
                        onResult(.task(r))
                    }
                }
            }
        }
    }

    private func labels(for keys: [Int]) -> [Int: String] {
        var result: [Int: String] = [:]
        for (i, key) in keys.enumerated() {
            result[key] = (block.labels?.indices.contains(i) ?? false) ? block.labels![i] : SpelledPitch.from(midi: key).name
        }
        return result
    }

    private func playLine(_ score: Score) {
        let timeline = score.timeline(passage: score.wholePassage, tempoPercent: 130)
        for a in timeline.attacks {
            let start = Double(a.timeUs) / 1_000_000
            app.scheduleDemo(after: start) { app.noteOn(a.midi, velocity: 70) }
            app.scheduleDemo(after: start + Double(a.durationUs) / 1_000_000 * 0.9) { app.noteOff(a.midi) }
        }
    }

    private func playChords(_ specs: [ChordSpec]) {
        for (i, spec) in specs.enumerated() {
            let notes = spec.pitches(above: 55).map { $0.midi }
            let start = Double(i) * 1.3
            app.scheduleDemo(after: start) { for n in notes { app.noteOn(n, velocity: 68) } }
            app.scheduleDemo(after: start + 1.1) { for n in notes { app.noteOff(n) } }
        }
    }
}

/// A run of generated questions, shown one at a time.
struct GeneratedSet: View {
    let spec: GeneratorSpec
    let baseSeed: UInt64
    let caption: String?
    let isActive: Bool
    let onResult: (TaskResult) -> Void
    @State private var round: UInt64 = 0
    @State private var position = 0
    @State private var firstTryCorrect = 0
    @State private var anyAssisted = false
    @State private var currentSolved = false

    private var exercises: [Exercise] { ExerciseGenerator.make(spec, seed: baseSeed &+ round, idPrefix: "g\(baseSeed % 100_000).\(round)") }

    var body: some View {
        let list = exercises
        VStack(alignment: .leading, spacing: 10) {
            if let caption { Text(caption).font(.headline) }
            if position < list.count {
                Text(spec.kind.count(position + 1, of: list.count)).font(.footnote).foregroundStyle(Color.readableSecondary)
                ExerciseCard(exercise: list[position], isActive: isActive) { firstTry, assisted in
                    if firstTry { firstTryCorrect += 1 }
                    if assisted { anyAssisted = true }
                    currentSolved = true
                }
                .id(list[position].id)
                if currentSolved {
                    Button(position + 1 < list.count ? "Next question" : "Finish these") {
                        position += 1
                        currentSolved = false
                        // Only a finished set counts; an unfinished one stays unanswered.
                        if position >= list.count { onResult(TaskResult(score: Double(firstTryCorrect) / Double(max(list.count, 1)), assisted: anyAssisted)) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                HStack {
                    Label("\(firstTryCorrect) of \(list.count) right first time", systemImage: "checkmark.seal").font(.headline)
                    Spacer()
                    Button("More questions") { round += 1; position = 0; firstTryCorrect = 0; anyAssisted = false; currentSolved = false }.buttonStyle(.bordered)
                }
                .padding(14).background(Color.correct.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

/// One question, answered by tapping or on the piano.
struct ExerciseCard: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var keys: HeldKeys
    let exercise: Exercise
    /// The bars it asks about, for a question that has some.
    var music: QuestionMusic? = nil
    let isActive: Bool
    /// Called once when the question is answered: whether the first answer was right, and whether the answer was revealed.
    let onSolved: (_ firstTry: Bool, _ assisted: Bool) -> Void

    @State private var wrongPicks: Set<Int> = []
    @State private var solved = false
    @State private var hadMistake = false
    @State private var revealed = false
    @State private var status = ""
    @State private var chordIndex = 0
    @State private var showScale = false
    @State private var scaleResult: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: exercise.usesPiano ? "pianokeys" : "questionmark.circle").font(.title3).foregroundStyle(Color.brand)
                Text(promptText).font(.headline).fixedSize(horizontal: false, vertical: true)
            }
            if let notes = exercise.staffNotes, !notes.isEmpty { StaffQuestionPicture(notes: notes, clef: exercise.clef) }
            if let music { QuestionMusicView(music: music, answered: solved).onAppear { if LaunchScreen.questionsAnswered { finish() } } }
            content
            if solved, let explanation = exercise.explanation {
                Label {
                    Text(explanation)
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct)
                }
                .foregroundStyle(.primary)
                .font(.subheadline)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // A white card on the lesson's paper page (UX plan 8.8): a hairline, green once solved, blue while it listens.
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Corner.card, style: .continuous)
            .stroke(solved ? Color.correct.opacity(0.6) : (isActive && exercise.usesPiano ? Color.brand.opacity(0.6) : Color.primary.opacity(0.08)),
                    lineWidth: solved || (isActive && exercise.usesPiano) ? 2 : 1))
        .onChange(of: keys.notes) { _, held in pianoChanged(held) }
        .sheet(isPresented: $showScale) { scaleSheet }
    }

    private var promptText: String {
        if exercise.kind == .playProgression, let chords = exercise.chords, chordIndex < chords.count, !solved {
            let label = (exercise.labels?.indices.contains(chordIndex) ?? false) ? exercise.labels![chordIndex] : chords[chordIndex].symbol
            return "\(exercise.prompt)\nNow play: \(label) (\(chordIndex + 1) of \(chords.count))"
        }
        return exercise.prompt
    }

    @ViewBuilder
    private var content: some View {
        switch exercise.kind {
        case .choice, .earInterval, .earChord:
            if exercise.kind != .choice {
                Button { listen() } label: { Label("Play it", systemImage: "speaker.wave.2.fill").frame(minHeight: 44) }.buttonStyle(.borderedProminent)
            }
            let options = exercise.options ?? []
            VStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                    Button { pick(i) } label: {
                        HStack {
                            Text(option).multilineTextAlignment(.leading)
                            Spacer()
                            if solved && i == exercise.answer { Image(systemName: "checkmark").accessibilityLabel("Correct") }
                            if wrongPicks.contains(i) { Image(systemName: "xmark").accessibilityLabel("Not this one") }
                        }
                        .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 46)
                        .background((solved && i == exercise.answer) ? Color.correct.opacity(0.18) : (wrongPicks.contains(i) ? Color.wrong.opacity(0.14) : Color(.systemBackground)),
                                    in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(solved || wrongPicks.contains(i))
                }
            }
        case .playChord, .playInterval, .playProgression, .playNote:
            if !solved {
                if !isActive {
                    Text("Answer the earlier keyboard question first.").font(.subheadline).foregroundStyle(Color.readableSecondary)
                } else if !app.isPianoConnected {
                    Label {
                        Text("Connect your piano to answer this on the keys.")
                    } icon: {
                        Image(systemName: "cable.connector").foregroundStyle(Color.readableSecondary)
                    }
                    .font(.subheadline).foregroundStyle(.primary)
                    Button("Show me the answer") { reveal() }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                } else {
                    Text(status.isEmpty ? "Play it on your piano and hold the keys." : status).font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
            }
        case .playScale:
            HStack {
                Button { showScale = true } label: { Label(solved ? "Play it again" : "Open the scale", systemImage: "play.fill").frame(minHeight: 40) }
                    .buttonStyle(.borderedProminent)
                if let scaleResult { Text(scaleResult).font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
        }
    }

    private func listen() {
        if exercise.kind == .earInterval, let root = exercise.rootMidi, let semis = exercise.semitones {
            app.playNotes([root, root + semis], together: false)
        } else if let chord = exercise.chord {
            app.playNotes(chord.pitches(above: 55).map { $0.midi }, together: true)
        }
    }

    private func pick(_ i: Int) {
        if ExerciseChecker.choice(exercise, picked: i) { finish() } else { wrongPicks.insert(i); hadMistake = true }
    }

    private func reveal() {
        hadMistake = true
        revealed = true
        if let chord = exercise.chord { app.playNotes(chord.pitches(above: 55).map { $0.midi }, together: true) }
        if exercise.kind == .playNote, let note = exercise.rootMidi { app.playNotes([note], together: true) }
        finish()
    }

    private func finish() {
        guard !solved else { return }
        solved = true
        onSolved(!hadMistake, revealed)
    }

    private func pianoChanged(_ held: Set<Int>) {
        guard isActive, !solved, exercise.usesPiano, exercise.kind != .playScale else { return }
        let answer: ChordAnswer
        switch exercise.kind {
        case .playChord:
            guard let chord = exercise.chord else { return }
            answer = ExerciseChecker.chord(held: held, spec: chord, requireInversion: exercise.requireInversion ?? false)
        case .playInterval:
            answer = ExerciseChecker.interval(held: held, rootMidi: exercise.rootMidi ?? 60, semitones: exercise.semitones ?? 0)
        case .playNote:
            answer = ExerciseChecker.note(held: held, midi: exercise.rootMidi ?? 60)
        case .playProgression:
            guard let chords = exercise.chords, chordIndex < chords.count else { return }
            answer = ExerciseChecker.chord(held: held, spec: chords[chordIndex], requireInversion: chords[chordIndex].inversion != 0)
        default: return
        }
        switch answer {
        case .correct:
            if exercise.kind == .playProgression, let chords = exercise.chords, chordIndex + 1 < chords.count {
                chordIndex += 1
                status = "Good. Next chord."
            } else { finish() }
        case .incomplete(let missing):
            status = "Keep going: still needs \(missing.joined(separator: ", "))."
        case .wrongNotes(let extra):
            hadMistake = true
            status = "\(extra.map { MIDINote.name($0) }.joined(separator: ", ")) \(extra.count == 1 ? "does" : "do") not belong. Let go and try again."
        case .wrongInversion(let bass):
            hadMistake = true
            status = "Right notes, but \(bass) should be the lowest."
        case .nothing:
            break
        }
    }

    private var scaleSheet: some View {
        let tonic = NoteName(exercise.scaleTonic ?? "C") ?? NoteName(.c)
        let type = exercise.scaleType ?? .major
        let hand = exercise.hand ?? .right
        let score = TheoryScores.scale(tonic: tonic, type: type, hand: hand, octaves: exercise.octaves ?? 1)
        // Scales are legato and meant at one even level, so both are checked.
        let entry = SongEntry(id: "scale-\(tonic.ascii)-\(type.rawValue)-\(hand.rawValue)", origin: .bundled, level: 1, score: score,
                              intent: MusicalIntent(melody: MusicalIntent.Melody.none, touch: .legato, dynamics: .even))
        return NavigationStack {
            PracticeView(app: app, song: entry) { report, technique, spec in
                // Review R1: only the whole scale with the asked hand answers the question.
                let task = TaskAssignment(songId: entry.id, firstMeasure: 0, lastMeasure: max(0, score.measures.count - 1),
                                          hand: hand, mode: .wait, minTempoPercent: 0)
                guard task.isSatisfied(by: spec) else {
                    if report.result.isGraded { scaleResult = "That was practice on part of the scale. Play all of it with the \(hand == .both ? "two hands" : "\(hand.rawValue) hand") to answer." }
                    return
                }
                if report.result == .pass {
                    if !report.isErrorFree { hadMistake = true }
                    var parts: [String] = [RunLabel(report).title + "."]
                    if let spread = technique?.timingSpreadMs { parts.append(String(format: "Timing spread %.0f ms.", spread)) }
                    if let share = technique?.legatoShare { parts.append(String(format: "%.0f%% of notes joined.", share * 100)) }
                    scaleResult = parts.joined(separator: " ")
                    finish()
                } else if report.result == .fail {
                    hadMistake = true
                    scaleResult = "Not clean yet. Try again slowly."
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showScale = false } } }
        }
    }
}

/// Shows that a question was answered in an earlier visit.
struct SavedAnswerBadge: View {
    let result: TaskResult
    var body: some View {
        Label(result.assisted ? "Answered before, with help" : (result.score >= 1 ? "Answered before: right first time" : String(format: "Answered before: %.0f%% first time", result.score * 100)),
              systemImage: "clock.arrow.circlepath")
            .font(.footnote).foregroundStyle(Color.readableSecondary)
    }
}
