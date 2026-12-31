import SwiftUI
import PianoCore

/// Today's lesson (docs/WHOLE-LESSON.md): its opening page, then one screen after the other, each the one it has elsewhere
/// in the app. Over them one quiet line says where you are, and opens the list of the parts.
struct WholeLessonView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: WholeLessonModel
    @State private var showsParts = false

    /// The lesson begins with this one, as when it is tapped in the list of the warm-ups.
    private let warmUp: WarmUpRung?

    init(app: AppModel, warmUp: WarmUpRung? = nil) {
        self.warmUp = warmUp
        _model = StateObject(wrappedValue: WholeLessonModel(app: app))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let s = model.session, showsPlace {
                    WholePlace(line: s.placeLine, short: s.shortPlaceLine, rows: s.rows, here: s.here, skips: skips, open: { showsParts = true }, skip: { model.skipPart() }).equatable()
                }
                page.id(model.screen)
            }
            .background(Color.paper)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(isEnd ? "Done" : "Leave") { dismiss() } } }
        }
        .onAppear {
            if model.session == nil { model.make(warmUp: warmUp) }
            model.scripted()
        }
        .onDisappear { model.close() }
        .onChange(of: app.isPianoConnected) { _, _ in model.connected() }
        .sheet(isPresented: $showsParts) { if let s = model.session { WholeParts(session: s) { model.go(to: $0) } } }
        .sheet(isPresented: $model.asksForPiano) { NavigationStack { ConnectionView() } }
    }

    private var isEnd: Bool { if case .end = model.stage { return true }; return false }
    private var showsPlace: Bool { switch model.stage { case .opening, .end: return false; default: return true } }
    /// The practice screen has its own "Skip this"; these screens have none for the part.
    private var skips: Bool { switch model.stage { case .rhythm, .ear, .touch: return true; default: return false } }

    @ViewBuilder private var page: some View {
        switch model.stage {
        case .opening: WholeOpening(model: model)
        case .gap: Color.paper.frame(maxWidth: .infinity, maxHeight: .infinity)
        case .between(let b): WholeBetween(between: b) { model.goOn() }
        case .practice(let turn): PracticeView(app: app, song: turn.song, whole: (model, turn))
        case .rhythm(let e, let bpm):
            RhythmTapView(song: e.song, first: 0, last: e.song.score.measures.count - 1, hand: .right, tempoPercent: 100, exercise: e,
                          exerciseInput: .constant(.piano), exerciseSlower: .constant(bpm != RhythmExercise.fullBPM), startsByItself: true) { model.rhythmDone($0, e, bpm: bpm) }
        case .ear(let level, let index): PlayByEarView(app: app, one: (level, index, { model.earDone($0) }))
        case .touch(let lesson): if let pack = TouchLessons.pack { TouchLessonView(app: app, pack: pack, lesson: lesson, song: model.session?.goal) { model.touchDone($0) } }
        case .end(let end): WholeEndPage(model: model, end: end) { dismiss() }
        }
    }
}

/// "The song · about 9 minutes left", with a short bar for each part. The whole line opens the list of the parts.
struct WholePlace: View, Equatable {
    let line: String
    /// The same in fewer words, where the window is narrow.
    let short: String
    let rows: [WholeRow]
    let here: WholePart?
    let skips: Bool
    let open: () -> Void
    let skip: () -> Void

    static func == (a: WholePlace, b: WholePlace) -> Bool { a.line == b.line && a.short == b.short && a.rows == b.rows && a.here == b.here && a.skips == b.skips }

    var body: some View {
        HStack(spacing: 14) {
            Button(action: open) {
                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        ForEach(rows) { row in
                            Capsule().fill(row.part == here ? Color.brand : row.isOver ? Color.correct.opacity(0.75) : Color.ink.opacity(0.18))
                                .frame(width: row.part == here ? 26 : 14, height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                    ViewThatFits(in: .horizontal) {
                        Text(line).lineLimit(1)
                        Text(short).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
                }
                .foregroundStyle(Color.readableSecondary)
                .frame(minHeight: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(line)
            .accessibilityHint("Opens the parts of today\u{2019}s lesson.")
            Spacer(minLength: 0)
            if skips { Button("Skip this part", action: skip).font(.subheadline.weight(.semibold)).lineLimit(1).frame(minHeight: 34) }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.paper)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// The parts of the lesson. A tap goes there: those before it are passed over, and each can be opened again.
struct WholeParts: View {
    @Environment(\.dismiss) private var dismiss
    let session: WholeLessonSession
    let choose: (WholePart) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    CardRows(session.rows) { row in WholeRowButton(row: row, isHere: row.part == session.here) { dismiss(); choose(row.part) } }
                        .padding(.horizontal, 20).padding(.vertical, Space.xs)
                        .pageCard(padding: 0)
                    Text("Tap a part to go there. The ones before it are passed over, and you can open them again.")
                        .foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(Space.l)
            }
            .background(Color.paper)
            .navigationTitle("Today\u{2019}s lesson")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct WholeRowButton: View {
    let row: WholeRow
    var isHere = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: Space.l) {
                Image(systemName: row.isOver ? "checkmark.circle.fill" : isHere ? "play.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(row.isOver ? Color.correct : isHere ? Color.brand : Color.readableSecondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.part.title).font(.headline).foregroundStyle(Color.ink)
                    Text(row.what.barsTogether).foregroundStyle(Color.readableSecondary)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text("\(row.minutes) min").fontWeight(.semibold).foregroundStyle(Color.readableSecondary).monospacedDigit().fixedSize()
            }
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.part.title): \(row.what). \(row.minutes) minute\(row.minutes == 1 ? "" : "s").")
        .accessibilityValue(row.isOver ? "Over" : isHere ? "You are here" : "")
        .accessibilityHint("Goes to this part.")
        .accessibilityAddTraits(.isButton)
    }
}

/// Between two parts: what happened and what comes now, never in one line, and a moment to breathe.
struct WholeBetween: View {
    @EnvironmentObject private var app: AppModel
    let between: WholeLessonModel.Between
    let goOn: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !between.over.isEmpty {
                    Text(between.over.barsTogether).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                    Divider()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(between.title).font(.headline).foregroundStyle(Color.readableSecondary)
                    Text((between.intro.isEmpty ? between.title : between.intro).barsTogether).font(.serifTitle(.title)).foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                Button(action: goOn) { Text("Go on").font(.title3.weight(.bold)).padding(.horizontal, 12).frame(minHeight: 50) }.primaryButton()
                if app.isPianoConnected { Text("Any key on the piano goes on too.").font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
            .pageCard(padding: 22)
            .padding(16)
            .frame(maxWidth: 860).frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.paper)
        .navigationTitle("Today\u{2019}s lesson")
    }
}

/// The end: true sentences about today, the time, and how it felt.
struct WholeEndPage: View {
    @ObservedObject var model: WholeLessonModel
    let end: WholeEnd
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Color.correct).accessibilityHidden(true)
                    Text("That was today\u{2019}s lesson").font(.serifTitle(.title)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 8) {
                    if !model.happened.isEmpty, !end.lines.contains(model.happened) { line(model.happened) }
                    ForEach(end.lines, id: \.self) { line($0) }
                    Text(end.time).font(.body).foregroundStyle(Color.readableSecondary)
                    if let rest = end.rest { Text(rest).font(.body).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true).padding(.top, 4) }
                }
                Divider()
                if let felt = model.reflection {
                    Text("You chose \u{201C}\(felt.title)\u{201D}.").font(.title3).foregroundStyle(Color.readableSecondary)
                } else {
                    Text("How did it go?").font(.headline).foregroundStyle(Color.ink)
                    SideBySideOrUnder(spacing: 12, lineSpacing: 10) {
                        ForEach(SessionReflection.allCases, id: \.self) { r in
                            Button { model.felt(r) } label: { Text(r.title).font(.title3.weight(.semibold)).padding(.horizontal, 10).frame(minHeight: 46) }.secondaryButton()
                        }
                    }
                }
                Button(action: done) { Text("Done").font(.title3.weight(.bold)).frame(minWidth: 118, minHeight: 50) }.primaryButton()
            }
            .pageCard(padding: 22)
            .padding(16)
            .frame(maxWidth: 860).frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.paper)
        .navigationTitle("Today\u{2019}s lesson")
    }

    private func line(_ text: String) -> some View { Text(text.barsTogether).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
}
