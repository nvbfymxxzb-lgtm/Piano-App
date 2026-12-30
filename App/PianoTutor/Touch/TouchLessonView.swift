import SwiftUI
import PianoCore

/// One touch lesson (docs/TOUCH-LESSONS.md): hear two versions, one sentence on how, a few notes, a picture of the sound, and
/// two bars of a song. The buttons are always in the same place, at most four on the screen.
@MainActor
struct TouchLessonView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @StateObject private var model: TouchLessonModel
    @State private var showConnection = false
    @State private var robot: TouchRobot?

    /// In today's lesson: what comes after it, told whether it was gone through or skipped.
    private let onDone: ((Bool) -> Void)?
    /// Opened by the line at the end of the lesson it comes from: Back leads there.
    private let isFromItsLesson: Bool

    init(app: AppModel, pack: TouchPack, lesson: TouchLesson, song: SongEntry? = nil, isFromItsLesson: Bool = false, onDone: ((Bool) -> Void)? = nil) {
        self.onDone = onDone
        self.isFromItsLesson = isFromItsLesson
        _model = StateObject(wrappedValue: TouchLessonModel(app: app, pack: pack, lesson: lesson, song: song))
    }

    private var session: TouchSession { model.session }
    private var words: TouchShared { session.shared }

    var body: some View {
        GeometryReader { page in
            VStack(spacing: 0) {
                ScrollView {
                    content(width: min(page.size.width, 1040) - 2 * Space.l)
                        .padding(Space.l)
                        .frame(maxWidth: 1040)
                        .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                buttons
            }
        }
        .background(Color.paper)
        .navigationTitle(session.lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .sheet(isPresented: $showConnection) { NavigationStack { ConnectionView() } }
        .onAppear {
            model.open()
            if robot == nil, let script = LaunchScreen.autoPlay, script.hasPrefix("touch-"), script != "touch-hint" {
                robot = TouchRobot(model, app, script)
                robot?.tick()
            }
        }
        .onDisappear { model.close() }
        .onChange(of: scene) { _, now in if now != .active { model.stopSound() } }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in model.tick() }
    }

    // MARK: What the page shows

    private func content(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: 18) {
                if session.lesson.turns.count > 1, session.now != .done, !isBars {
                    Text("Part \(session.turnIndex + 1) of \(session.lesson.turns.count)").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                }
                switch session.now {
                case .listen, .listened: listen
                case .how: how
                case .play: play
                case .ask: ask
                case .result: result(width: width - 44)
                case .bars(let bars): inTheSong(bars)
                case .done: done
                }
            }
            .pageCard(padding: 22)
            if showsPath { PathFromLine(kind: session.lesson.kind).padding(.horizontal, 22) }
            if TouchLimits.areDrafts { CardFootnote("A draft: how exact is exact enough is still our guess. Not checked by a teacher.") }
        }
    }

    /// The lesson it comes from, at the beginning and at the end: never while notes are played, and not in today's lesson,
    /// which goes on by itself.
    private var showsPath: Bool {
        guard onDone == nil, !isFromItsLesson else { return false }
        return session.now == .done || (session.now == .listen && session.turnIndex == 0)
    }

    private var isBars: Bool { if case .bars = session.now { return true }; return false }

    private func title(_ text: String) -> some View {
        Text(text.barsTogether).font(.serifTitle(.title)).foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }
    private func line(_ text: String) -> some View {
        Text(text.barsTogether).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
    }
    private func quiet(_ text: String) -> some View {
        Text(text.barsTogether).font(.body).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var listen: some View {
        title(session.turn.listen.ask)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.l) { version(true); version(false) }
            VStack(spacing: Space.m) { version(true); version(false) }
        }
        if case .listened(let found) = session.now {
            Label { line(session.line) } icon: {
                Image(systemName: found ? "checkmark.circle.fill" : "arrow.left.arrow.right.circle.fill").font(.title2)
                    .foregroundStyle(found ? Color.correct : Color.brand).accessibilityHidden(true)
            }
        } else {
            quiet(model.heardBoth ? "Tap the one you mean." : "Hear both, then tap the one you mean.")
        }
    }

    /// One of the two versions: filled in while it plays, and the answer once both were heard.
    private func version(_ first: Bool) -> some View {
        let plays = model.sound == (first ? .first : .second)
        var answered = false
        if case .listened = session.now { answered = true }
        let it = answered && session.turn.listen.goodFirst == first
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        return Button { model.answer(first: first) } label: {
            HStack(spacing: 12) {
                Image(systemName: plays ? "speaker.wave.2.fill" : it ? "checkmark.circle.fill" : first ? "1.circle" : "2.circle").font(.title2).accessibilityHidden(true)
                Text(first ? words.first : words.second).font(.title3.weight(.bold)).fixedSize()
                Spacer(minLength: 0)
            }
            .foregroundStyle(plays ? Color.white : Color.ink)
            .padding(.horizontal, 20)
            .frame(minWidth: 220, maxWidth: .infinity, minHeight: 84)
            .background(plays ? Color.brand : Color.paperDeep, in: shape)
            .overlay(shape.stroke(it ? Color.correct : model.heardBoth && !answered ? Color.brand : .clear, lineWidth: 2))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        // Not `disabled`, which pales the one that is sounding; the model takes no answer before both were heard.
        .allowsHitTesting(!answered && model.heardBoth)
        .accessibilityHint(model.heardBoth ? "" : "Hear both first.")
    }

    @ViewBuilder private var how: some View {
        title(session.turn.how)
        VStack(alignment: .leading, spacing: 4) {
            Text(words.moveLabel).font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            line(session.turn.move)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
        quiet("Next: " + session.turn.play)
    }

    @ViewBuilder private var play: some View {
        title(session.turn.play)
        line(session.turn.how)
        keys
        if session.turn.goal == .pedal { pedal }
        inARow
        if !app.isPianoConnected { quiet("Connect your piano to play these notes. The app listens to its keys\(session.turn.goal == .pedal ? " and its pedal" : "").") }
    }

    /// The notes of the exercise, with a dot on the ones to play now.
    private var keys: some View {
        let steps = session.turn.task.steps, all = steps.flatMap { $0.right + $0.left }
        let now = model.run.step.map { steps[$0] }
        var marks: [Int: KeyMark] = [:], hands: [Int: Hand] = [:]
        for hand in [Hand.right, .left] { for key in now?.keys(hand) ?? [] { marks[key] = .expected; hands[key] = hand } }
        return KeyboardView(lowest: (all.min() ?? 60) - 3, highest: (all.max() ?? 72) + 4, marks: marks,
                            labels: Dictionary(uniqueKeysWithValues: Set(all).map { ($0, SpelledPitch.from(midi: $0).name) }), keyHands: hands)
            .frame(height: 150)
            .frame(maxWidth: 720)
    }

    /// What the app hears of the pedal, before anything is judged.
    private var pedal: some View {
        HStack(spacing: 10) {
            Image(systemName: model.run.pedalDown ? "arrow.down.to.line" : model.run.pedalHeard ? "arrow.up.to.line" : "questionmark.circle")
                .font(.title3).foregroundStyle(model.run.pedalDown ? Color.brand : Color.readableSecondary).accessibilityHidden(true)
            Text(model.run.pedalDown ? "The pedal is down." : model.run.pedalHeard ? "The pedal is up." : "No pedal heard yet. Press it once to see that it arrives.")
                .font(.headline).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// The goal, twice in a row: words and circles with ticks.
    private var inARow: some View {
        let n = min(session.inARow, TouchLimits.inARow)
        return HStack(spacing: 8) {
            ForEach(0..<TouchLimits.inARow, id: \.self) { i in
                Image(systemName: i < n ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(i < n ? Color.correct : Color.readableSecondary)
            }
            .accessibilityHidden(true)
            Text("The goal, twice in a row: \(n) of \(TouchLimits.inARow)").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
        }
    }

    @ViewBuilder private var ask: some View {
        title(session.turn.ask)
        quiet("What did you hear? Then you will see it.")
        SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
            yesNo(words.yes, true)
            yesNo(words.no, false)
        }
    }
    private func yesNo(_ text: String, _ yes: Bool) -> some View {
        Button { model.judged(yes: yes) } label: { Text(text).font(.title2.weight(.bold)).frame(minWidth: 130, minHeight: 60) }.secondaryButton()
    }

    private var cannotTell: Bool { if case .cannotTell? = session.result?.outcome { return true }; return false }

    @ViewBuilder private func result(width: CGFloat) -> some View {
        if let r = session.result {
            let met = r.outcome == .met, unknown = cannotTell
            if let heard = r.heard { quiet(heard) }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: met ? "checkmark.circle.fill" : unknown ? "questionmark.circle.fill" : "scope").font(.title2)
                    .foregroundStyle(met ? Color.correct : unknown ? Color.readableSecondary : Color.timing).accessibilityHidden(true)
                Text(r.line).font(.serifTitle(.title2)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }
            if !unknown { TouchPictures(goal: session.turn.goal, task: session.turn.task, events: r.events, width: width).equatable() }
            inARow
            line(r.next)
            if session.nextIsATry, app.isPianoConnected { quiet("Or just play again, from the first note.") }
        }
    }

    @ViewBuilder private func inTheSong(_ bars: TouchBars) -> some View {
        title(session.line)
        if let song = model.song {
            line("\(song.title), \(bars.names(in: song.score))\(bars.hand == .both ? ", both hands" : bars.hand == .right ? ", right hand" : ", left hand").")
        }
        if let xml = model.barsXML { NotationSnippet(xml: xml, height: bars.hand == .both ? 270 : 180) }
        quiet(words.barsNotMarked)
    }

    @ViewBuilder private var done: some View {
        HStack(spacing: 12) {
            Image(systemName: session.skipped ? "flag.checkered.circle.fill" : "checkmark.circle.fill").font(.system(size: 34))
                .foregroundStyle(session.skipped ? Color.brand : Color.correct).accessibilityHidden(true)
            title(session.lesson.title)
        }
        line(session.line)
    }

    // MARK: The buttons

    private var buttons: some View {
        SideBySideOrUnder(spacing: 12, lineSpacing: 8) {
            switch session.now {
            case .listen:
                if model.sound != nil { big("Stop", "stop.fill") { model.stopSound() } } else if model.heardBoth {
                    small("Hear them again", "ear") { model.hearTheTwo() }
                } else { big("Hear the two", "play.fill") { model.hearTheTwo() } }
                skip
            case .listened: big("Go on", nil) { model.goOn() }; again
            case .how: big("Go on", nil) { model.goOn() }; again
            case .play: connect; again; skip
            case .ask: skip
            case .result:
                if session.inARow >= TouchLimits.inARow { big("Go on", nil) { model.goOn() }; again }
                else if session.nextIsATry { big("Once more", "arrow.counterclockwise") { model.goOn() }; again; skip }
                else { big("Hear the two again", "ear") { model.goOn() }; skip }
            case .bars:
                big("Done", nil) { model.goOn() }
                if model.sound == .bars { small("Stop", "stop.fill") { model.stopSound() } } else { small("Hear these bars", "ear") { model.hearBars() } }
            case .done:
                if let onDone { big("Go on", nil) { onDone(!session.skipped) } } else { big("Done", nil) { dismiss() } }
                small("The lesson again", "arrow.counterclockwise") { model.startAgain() }
            }
        }
        .padding(.horizontal, Space.l).padding(.vertical, 10)
        .frame(maxWidth: 1040 - 2 * Space.l, alignment: .leading)
        .frame(maxWidth: .infinity)
        .background(Color.paper)
        .overlay(alignment: .top) { Divider() }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder private var connect: some View {
        if !app.isPianoConnected {
            big("Connect piano", "cable.connector") { showConnection = true }
                .accessibilityHint("No piano is connected. Opens the connection steps. Hearing the two works without one.")
        }
    }
    private var again: some View { small("Hear the two again", "ear") { model.hearAgain() } }
    private var skip: some View { small("Skip this", nil) { model.skip() } }

    private func big(_ title: String, _ symbol: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) { if let symbol { Image(systemName: symbol).accessibilityHidden(true) }; Text(title).lineLimit(1) }
                .font(.title3.weight(.bold)).padding(.horizontal, 6).frame(minWidth: 118, minHeight: 46)
        }
        .primaryButton()
    }
    private func small(_ title: String, _ symbol: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) { if let symbol { Image(systemName: symbol).accessibilityHidden(true) }; Text(title).lineLimit(1) }
                .font(.headline).frame(minHeight: 46)
        }
        .secondaryButton()
    }
}
