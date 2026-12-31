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
            // Smaller rather than cut off, in a narrow window.
            ToolbarItem(placement: .principal) { Text("Today\u{2019}s lesson").font(.headline).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader) }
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

/// The warm-ups that grow, one after the other over the weeks. Any of them can be opened now. Under each a quiet line says
/// which lesson it comes from, and opens it.
struct WarmUpList: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    /// Worked out once, when the list opens.
    @State private var from: [String: (line: String, lesson: Lesson)] = [:]
    @State private var opened: Lesson?
    let session: WholeLessonSession
    let open: (WarmUpRung) -> Void

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        CardRows(WarmUpRung.all) { rung in
                            VStack(alignment: .leading, spacing: 0) {
                                row(rung)
                                // Under the title, past the number.
                                if let from = from[rung.id] { PathLine(text: from.line) { opened = from.lesson }.font(.subheadline).padding(.leading, 28 + Space.l) }
                            }
                            .id(rung.id)
                        }
                            .padding(.horizontal, 20).padding(.vertical, Space.xs)
                            .pageCard(padding: 0)
                        CardFootnote("A draft: the order and the speeds are our choice. Not checked by a teacher.")
                    }
                    .padding(Space.l)
                }
                // Only for the cloud build's picture of one row.
                .onAppear {
                    guard let id = LaunchScreen.warmUpRow else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { reader.scrollTo(id, anchor: .center) }
                }
            }
            .background(Color.paper)
            .navigationTitle("Warm-ups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .onAppear {
            guard from.isEmpty else { return }
            let path = app.path
            for r in WarmUpRung.all {
                if let id = path.lesson(of: r), let lesson = app.pack.lesson(id) { from[r.id] = (path.line(from: id), lesson) }
            }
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

    private func said(_ r: WarmUpRung) -> String {
        if session.saved.isInTime(r) { return "Done, in time" }
        if session.saved.isSure(r) { return "The notes are sure" }
        if session.saved.rungs[r.id]?.isSkipped == true { return "Passed over" }
        return session.saved.nextRung(touch: true) == r ? "Next" : ""
    }

    /// Its number in a circle. The system has a picture for each whole number, and none for 6b.
    @ViewBuilder private func mark(_ r: WarmUpRung, done: Bool) -> some View {
        if done { Image(systemName: "checkmark.circle.fill") }
        else if r.number == .sixB { Image(systemName: "circle").overlay { Text("\(r.number)").font(.caption2.weight(.medium)).fixedSize() } }
        else { Image(systemName: "\(r.number).circle") }
    }

    private func row(_ r: WarmUpRung) -> some View {
        let state = said(r), done = session.saved.isDone(r)
        return Button { dismiss(); open(r) } label: {
            HStack(spacing: Space.l) {
                mark(r, done: done).font(.title2).foregroundStyle(done ? Color.correct : Color.brand).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.title).font(.headline).foregroundStyle(Color.ink)
                    if !state.isEmpty { Text(state).foregroundStyle(Color.readableSecondary) }
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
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
