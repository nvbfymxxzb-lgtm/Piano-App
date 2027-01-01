import SwiftUI
import PianoCore

/// "From memory": the pattern's boxes are empty, and the learner fills them in by playing what comes next. The rules are
/// `TeachTurn`'s. It listens to the keys held down (`HeldKeys`), as the theory exercises do, and to taps on its own
/// keyboard. Nothing is graded.
struct TeachTurnView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var held: HeldKeys
    let names: [Int: String]
    let strip: TeachStrip
    let finished: () -> Void
    @State private var turn: TeachTurn
    @State private var message = ""
    /// The keys of the last right answer, green until the next key goes down.
    @State private var right: Set<Int> = []
    @State private var wrong: Set<Int> = []
    @State private var tapped: Set<Int> = []

    init(step: TeachStep, names: [Int: String], finished: @escaping () -> Void) {
        self.names = names; self.finished = finished
        strip = TeachStrip(cells: step.drillCells, hand: step.hand == .left ? .left : .right, strikes: step.drillBox)
        _turn = State(initialValue: TeachTurn(step))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TeachStripOnCard(strip: strip, names: names, filled: strip.cells.indices.map(turn.isFilled), asked: turn.box)
            VStack(alignment: .leading, spacing: 6) {
                Text(turn.isFinished ? "That is the whole pattern." : turn.question).font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                // Its room is kept, so the keyboard under it stays where it is.
                Text(line.isEmpty ? " " : line).font(.title3).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
            KeyboardView(lowest: keys.lowerBound, highest: keys.upperBound, marks: marks, onTap: tap)
                .frame(height: 130)
            Button { if turn.isFinished { again() } else { turn.show(); message = turn.answer } } label: {
                Label(turn.isFinished ? "Once more" : "Show me", systemImage: turn.isFinished ? "arrow.counterclockwise" : "eye").font(.headline).frame(minHeight: 44)
            }
            .secondaryButton()
            .disabled(turn.isShown)
        }
        .onChange(of: held.notes) { _, notes in hear(notes) }
        .task { await followScript() }
    }

    private func again() {
        turn = TeachTurn(turn.step)
        right = []; wrong = []; message = ""
    }

    private var line: String {
        if turn.isFinished { return "" }
        if !message.isEmpty { return message }
        if turn.at > 0 { return "" }
        if turn.step.route != nil { return app.isPianoConnected ? "Think of the finger too, then play the key." : "Think of the finger too, then tap the key." }
        return app.isPianoConnected ? "Play it on the piano." : "Tap the keys, or connect the piano."
    }

    /// The keys of every answer with a few around them: the same all through, so that the range gives nothing away.
    private var keys: ClosedRange<Int> {
        let all = turn.step.drill.flatMap { $0.map(\.midi) }
        return ((all.min() ?? 48) - 5)...((all.max() ?? 72) + 5)
    }

    private var marks: [Int: KeyMark] {
        var out: [Int: KeyMark] = [:]
        if turn.isShown { for k in turn.wanted { out[k] = .shown } }
        for k in right { out[k] = .correct }
        for k in tapped where out[k] == nil { out[k] = .neutral }
        for k in wrong { out[k] = .wrong }
        return out
    }

    private func hear(_ notes: Set<Int>) {
        // "Yes, that was G.": the next question already stands above it.
        let wanted = turn.wanted, yes = turn.box.map { "Yes, that was \(strip.cells[$0].label)." } ?? "Yes."
        switch turn.hear(notes) {
        case .nothing: if notes.isEmpty { wrong = [] }
        case .right: right = wanted; wrong = []; message = yes; say("\(yes) \(turn.question)")
        case .finished: right = wanted; wrong = []; message = ""; say("That is the whole pattern."); finished()
        case .wrong: right = []; wrong = notes.subtracting(wanted); message = "Not that one. Lift, and try again."; say(message)
        case .shown: right = []; wrong = notes.subtracting(wanted); message = turn.answer; say(message)
        case .elsewhere: right = []; message = "Those are the notes, but the song plays them \((notes.min() ?? 0) > (wanted.min() ?? 0) ? "lower" : "higher")."
        }
    }

    private func tap(_ key: Int) {
        guard !turn.isFinished else { return }
        if tapped.remove(key) != nil { app.noteOff(key); return }
        app.sound.start()
        app.noteOn(key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [app] in app.noteOff(key) }
        tapped.insert(key)
        let before = turn.at, slips = !turn.wanted.contains(key)
        hear(tapped)
        // A chord is tapped key by key; it is let go as a whole once it is right, or wrong.
        if turn.at != before || slips { tapped = []; _ = turn.hear([]) }
    }

    /// The cloud build's scripted lessons (`LeadLaunchScreen`): every answer played right, or, where the picture is of this card,
    /// the first half of them.
    @MainActor private func followScript() async {
        guard let script = LaunchScreen.autoPlay, script.hasPrefix("lead") else { return }
        let drill = turn.step.drill
        for keys in script.contains("-memory") ? Array(drill.prefix(drill.count / 2)) : drill {
            for status: UInt8 in [0x90, 0x80] {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                for key in keys { if let m = MIDIDecoder.decode(status: status, data1: UInt8(key.midi), data2: 80) { app.receive(m, timeUs: Clock.nowUs) } }
            }
        }
    }

    private func say(_ text: String) { UIAccessibility.post(notification: .announcement, argument: text) }
}
