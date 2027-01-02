import SwiftUI
import PianoCore

/// The page a lesson opens with: the song, one large button, the time you have, and the parts, any of them to begin with.
struct WholeOpening: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject var model: WholeLessonModel
    @State private var pageWidth: CGFloat = 820
    @State private var showsWarmUps = false
    /// Tapped in the list of the warm-ups; it comes when the list has closed.
    @State private var warmUp: WarmUpRung?
    /// What was saved when the list opened: its lines lead to lessons, and from there to songs.
    @State private var before: AppProgress?

    private var narrow: Bool { pageWidth < 600 }
    private var sideways: Bool { pageWidth > 1000 && !typeSize.isAccessibilitySize }
    private var session: WholeLessonSession? { model.session }
    private var offer: WholeOffer { app.wholeOffer }
    private var song: SongEntry? { session?.goal ?? offer.songId.flatMap(app.song) }

    var body: some View {
        ScrollView {
            Group {
                if sideways {
                    HStack(alignment: .top, spacing: Space.xl) {
                        card.frame(width: min(640, (min(pageWidth, 1240) - 2 * Space.xl) * 0.55))
                        parts.frame(maxWidth: .infinity)
                    }
                } else { VStack(alignment: .leading, spacing: Space.l) { card; parts } }
            }
            .padding(.horizontal, narrow ? Space.l : Space.xl).padding(.vertical, Space.m)
            .frame(maxWidth: 1240).frame(maxWidth: .infinity)
        }
        .background(Color.paper)
        .background {
            GeometryReader { proxy in
                Color.clear.onAppear { pageWidth = proxy.size.width }.onChange(of: proxy.size.width) { _, width in pageWidth = width }
            }
        }
        .navigationTitle("Today\u{2019}s lesson")
        .toolbar {
            // In fewer words rather than cut off, in a narrow window with large text.
            ToolbarItem(placement: .principal) {
                Text(narrow && typeSize > .xLarge ? "Today" : "Today\u{2019}s lesson").font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityLabel("Today\u{2019}s lesson").accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() }
        }
        // For the cloud build's picture of the list; no effect in normal use.
        .onAppear { if LaunchScreen.openChoices { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showsWarmUps = true } } }
        .sheet(isPresented: $showsWarmUps, onDismiss: listClosed) { if let s = session { WarmUpList(session: s) { warmUp = $0 }.onAppear { before = app.progress } } }
    }

    /// The lesson is put together again when something was done meanwhile, so that it neither misses nor overwrites it.
    private func listClosed() {
        let rung = warmUp, isAsBefore = before == app.progress
        warmUp = nil; before = nil
        if !isAsBefore { model.make(song: model.isDoneAlready ? nil : session?.goal?.id, warmUp: rung) } else if let rung { model.open(rung) }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(alignment: narrow ? .top : .center, spacing: Space.l) {
                if let song { SongCover(song: song, size: narrow ? 64 : 92).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(song?.title ?? "Songs you know").font(.serifTitle(narrow ? .title : .largeTitle)).foregroundStyle(Color.ink)
                    Text(offer.line).font(.title3).foregroundStyle(Color.readableSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            big
            if !app.isPianoConnected {
                Text("No piano is connected. You can look and listen; the lesson waits for the piano, and no time is counted.")
                    .foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            }
            if !model.isBegun {
                let layout = narrow || typeSize >= .accessibility2 ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.l))
                layout {
                    Text("Time you have").foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    WideChoice("Time you have", selection: Binding(get: { model.length }, set: { model.make(length: $0, song: session?.goal?.id) }),
                               options: SessionPlan.Length.allCases.map { ($0, "\($0.rawValue) min") })
                }
                .disabled(session == nil || model.isDoneAlready)
            }
            SideBySideOrUnder(spacing: Space.l, lineSpacing: Space.xs) {
                changeSong
                Button { showsWarmUps = true } label: { Label("All the warm-ups", systemImage: "list.number").font(.headline).frame(minHeight: 44) }
                    .buttonStyle(.plain).foregroundStyle(Color.brand).disabled(session == nil)
            }
        }
        .pageCard(padding: narrow ? Space.l : 20)
    }

    private var big: some View {
        Button { if model.isDoneAlready { model.make(another: true, thenStarts: true) } else { model.start() } } label: {
            HStack(spacing: Space.m) {
                if session == nil { ProgressView().tint(.white) } else { Image(systemName: "play.fill").font(.title2).accessibilityHidden(true) }
                Text(model.isDoneAlready ? "One more lesson" : model.isBegun ? "Go on with the lesson" : "Start the lesson").font(.title2.weight(.semibold))
            }
            .foregroundStyle(Color.white).frame(maxWidth: .infinity, minHeight: 62)
        }
        .primaryButton()
        .disabled(session == nil)
    }

    private var changeSong: some View {
        Menu {
            Picker("Song", selection: Binding(get: { song?.id ?? "" }, set: { model.make(song: $0) })) {
                ForEach(app.songs) { Text("\($0.title) (level \($0.level))").tag($0.id) }
            }
        } label: {
            HStack(spacing: 6) { Text("Change song").font(.headline); Image(systemName: "chevron.up.chevron.down").font(.subheadline.weight(.semibold)) }
                .foregroundStyle(Color.brand).frame(minHeight: 44).contentShape(Rectangle())
        }
        .fixedSize()
        .disabled(session == nil)
        .accessibilityHint("The lesson takes the song you choose.")
    }

    @ViewBuilder private var parts: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("In this lesson").font(.serifTitle(.title2)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
            if let s = session {
                CardRows(s.rows) { row in WholeRowButton(row: row, isHere: row.part == s.here && !s.isEnd) { model.go(to: row.part) } }
                    .padding(.horizontal, narrow ? 14 : 20).padding(.vertical, Space.xs)
                    .pageCard(padding: 0)
                Text("The lesson goes from one part to the next by itself. Tap a part to begin there.")
                    .foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, Space.xs)
            } else {
                HStack(spacing: Space.m) { ProgressView(); Text("Putting the lesson together\u{2026}").foregroundStyle(Color.readableSecondary) }
                    .padding(20).frame(maxWidth: .infinity, minHeight: 200).pageCard(padding: 0)
            }
        }
    }
}

/// The list of the warm-ups over the opening page of today's lesson.
struct WarmUpList: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var opened: Lesson?
    let session: WholeLessonSession
    let open: (WarmUpRung) -> Void

    var body: some View {
        NavigationStack {
            WarmUpRows(saved: session.saved, line: "Tap a warm-up to begin the lesson with it.", play: { dismiss(); open($0) }, read: { opened = $0 })
                .navigationTitle("Warm-ups")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        // Over the whole screen, as a lesson is elsewhere. A warm-up its last line names is played in the lesson under the list.
        .fullScreenCover(item: $opened) { lesson in
            NavigationStack {
                LessonView(lesson: lesson)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back to the warm-ups") { opened = nil } } }
            }
            .environment(\.openWarmUp, { rung in open(rung); opened = nil; dismiss() })
            .environmentObject(app)
        }
    }
}

/// The warm-ups as a page of their own, one tap from Theory. One of them is played in today's lesson, which begins with it
/// and goes on from there.
struct WarmUpsPage: View {
    @EnvironmentObject private var app: AppModel
    @State private var opened: Lesson?
    @State private var warmUp: WarmUpRung?

    var body: some View {
        WarmUpRows(saved: app.progress.wholeLesson, line: "Tap one to play it. Today\u{2019}s lesson goes on from there; you can leave it when you like.",
                   play: { warmUp = $0 }, read: { opened = $0 })
            .navigationTitle("Warm-ups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
            .navigationDestination(item: $opened) { LessonView(lesson: $0) }
            .fullScreenCover(item: $warmUp) { WholeLessonView(app: app, warmUp: $0) }
            // For the cloud build's picture of a warm-up opened from here: `-uiWarmUpRow play:<id>`.
            .onAppear {
                guard let row = LaunchScreen.warmUpRow, row.hasPrefix("play:"), warmUp == nil else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { warmUp = WarmUpRung.of(String(row.dropFirst(5))) }
            }
    }
}

/// The warm-ups that grow, one after the other over the weeks. Any of them can be played now: the row with its play sign.
/// Under each, smaller, the lesson it comes from, to read.
struct WarmUpRows: View {
    @EnvironmentObject private var app: AppModel
    /// Worked out once, when the list opens.
    @State private var from: [String: Lesson] = [:]
    let saved: WholeLessonProgress
    let line: String
    let play: (WarmUpRung) -> Void
    let read: (Lesson) -> Void

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text(line).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, Space.xs)
                    CardRows(WarmUpRung.all) { rung in
                        VStack(alignment: .leading, spacing: 0) {
                            row(rung)
                            // Under the title, past the number.
                            if let lesson = from[rung.id] {
                                HStack(spacing: Space.l) {
                                    // The number's own width, at every text size.
                                    Image(systemName: "1.circle").font(.title2).hidden()
                                    PathLine(text: "Lesson: \(lesson.title)") { read(lesson) }.font(.subheadline)
                                        .accessibilityHint("The lesson this warm-up comes from.")
                                }
                            }
                        }
                        .id(rung.id)
                    }
                    .padding(.horizontal, 20).padding(.vertical, Space.xs)
                    .pageCard(padding: 0)
                    CardFootnote("A draft: the order and the speeds are our choice. Not checked by a teacher.")
                }
                .padding(Space.l)
                .frame(maxWidth: 860).frame(maxWidth: .infinity)
            }
            // Only for the cloud build's picture of one row.
            .onAppear {
                guard let id = LaunchScreen.warmUpRow else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { reader.scrollTo(id, anchor: .center) }
            }
        }
        .background(Color.paper)
        .onAppear {
            guard from.isEmpty else { return }
            let path = app.path
            for r in WarmUpRung.all { from[r.id] = path.lesson(of: r).flatMap { app.pack.lesson($0) } }
        }
    }

    private func said(_ r: WarmUpRung) -> String {
        if saved.isInTime(r) { return "Done, in time" }
        if saved.isSure(r) { return "The notes are sure" }
        if saved.rungs[r.id]?.isSkipped == true { return "Passed over" }
        return saved.nextRung(touch: true) == r ? "Next" : ""
    }

    /// Its number in a circle. The system has a picture for each whole number, and none for 6b.
    @ViewBuilder private func mark(_ r: WarmUpRung, done: Bool) -> some View {
        if done { Image(systemName: "checkmark.circle.fill") }
        else if r.number == .sixB { Image(systemName: "circle").overlay { Text("\(r.number)").font(.caption2.weight(.medium)).fixedSize() } }
        else { Image(systemName: "\(r.number).circle") }
    }

    private func row(_ r: WarmUpRung) -> some View {
        let state = said(r), done = saved.isDone(r)
        return Button { play(r) } label: {
            HStack(spacing: Space.l) {
                // Not blue: the play sign says what a tap does.
                mark(r, done: done).font(.title2).foregroundStyle(done ? Color.correct : Color.readableSecondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.title).font(.headline).foregroundStyle(Color.ink)
                    if !state.isEmpty { Text(state).foregroundStyle(Color.readableSecondary) }
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill").font(.title).foregroundStyle(Color.brand).accessibilityHidden(true)
            }
            .padding(.top, 10).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Warm-up \(r.number.ofAll): \(r.title)")
        .accessibilityValue(state)
        .accessibilityHint("Begins the lesson with it.")
        .accessibilityAddTraits(.isButton)
    }
}

extension AppModel {
    /// Today's card, from what is saved alone.
    var wholeOffer: WholeOffer { WholeOffer.make(songs: songs, progress: progress, now: Date()) }
    func todayLesson(_ choice: TodayChoice? = nil) -> TodayLesson? {
        let pick = choice ?? TodayChoice.make(songs: songs, progress: progress, lesson: { self.pack.lesson($0) })
        return TodayLesson.make(choice: pick, songs: songs, progress: progress)
    }
}
