import SwiftUI
import PianoCore

@MainActor
struct PlayByEarView: View {
    @Environment(\.scenePhase) private var scene
    @EnvironmentObject private var app: AppModel
    @StateObject private var model: PlayByEarModel
    @State private var freeLevel = 0
    @State private var hints = false
    @State private var scripted = false

    /// One melody of today's lesson (docs/WHOLE-LESSON.md): which, and what to do once it is over.
    var one: (level: Int, index: Int, then: (Bool) -> Void)?

    init(app: AppModel, one: (level: Int, index: Int, then: (Bool) -> Void)? = nil) {
        self.one = one
        _model = StateObject(wrappedValue: PlayByEarModel(app: app))
    }

    private var progress: EarProgress { model.progress }
    private var melody: EarMelody { model.melody }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                if model.phase == .menu { if one == nil { menu } }
                else if model.phase == .summary {
                    Text("Five minutes complete").font(.serifTitle(.title))
                    totals
                    Text(progress.assisted > 0 ? "Tomorrow, try the first melody without a hint." : "Tomorrow, listen for the direction of each step.")
                    Button("Free practice") { model.start(free: progress.level) }.primaryButton()
                    Button("Back to choices") { model.menu() }.secondaryButton()
                } else { roundView }
            }
            .padding(Space.l)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .paperPage()
        .controlSize(.large)
        .navigationTitle("Play by ear")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in model.tick() }
        .onChange(of: scene) { _, phase in if phase != .active { model.pause() } }
        .onChange(of: app.isPianoConnected) { _, connected in
            if !connected && !model.screen && model.active { model.pause("Reconnect the piano to try again.") }
        }
        .onDisappear { model.pause() }
        .task {
            if let one {
                // The screen before this one lets go of the piano first.
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled, model.phase == .menu { model.hear(level: one.level, index: one.index, then: one.then) }
                while LaunchScreen.autoPlay?.hasPrefix("whole-") == true, !Task.isCancelled, model.phase != .won {
                    try? await Task.sleep(for: .milliseconds(300))
                    if model.phase == .answer { model.playItself() }
                }
                return
            }
            if LaunchScreen.autoPlay == "ear-test", !scripted {
                scripted = true
                await model.simulate()
            }
        }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Image(systemName: "ear").font(.largeTitle).foregroundStyle(Color.brand)
            Text("Listen, then play it back").font(.serifTitle(.title))
            Text("We’ll show the first key. Wait for your turn, then play the whole melody at your own pace.")
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Today’s five minutes").font(.title2.bold())
                Text(EarMelody.titles[app.progress.ear.level]).foregroundStyle(Color.readableSecondary)
                Button {
                    model.start()
                } label: {
                    Label(dailyLabel, systemImage: "play.fill").frame(maxWidth: .infinity)
                }.primaryButton()
            }.pageCard()
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Free practice").font(.title2.bold())
                Text("Choose any level. Your daily results stay the same.")
                Picker("Level", selection: $freeLevel) {
                    ForEach(0..<5, id: \.self) { i in Text("\(i + 1) · \(EarMelody.titles[i])").tag(i) }
                }.pickerStyle(.menu)
                Button("Hear a melody") { model.start(free: freeLevel) }.secondaryButton()
            }.pageCard()
            Text(app.isPianoConnected ? "Use your piano or switch to the iPad keys." : "Use the iPad keys or connect your piano.")
                .foregroundStyle(Color.readableSecondary)
        }
    }

    private var dailyLabel: String {
        let saved = app.progress.ear
        if saved.day != PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) { return "Start listening" }
        return saved.finished ? "See today’s results" : "Resume"
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Today").font(.headline)
            Text("\(progress.first) first try · \(progress.retried) after practice · \(progress.assisted) with help")
            if progress.skipped > 0 { Text("\(progress.skipped) skipped") }
        }.pageCard()
    }

    @ViewBuilder private var roundView: some View {
        if model.daily {
            ProgressView(value: Double(progress.elapsed), total: 300) {
                Text("Today · \(progress.elapsed / 60) of 5 minutes")
            }
        }
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Level \(progress.level + 1) · \(EarMelody.titles[progress.level])").font(.headline)
            Text("Start on \(melody.notes[0] == 60 ? "middle C" : melody.names[0])").font(.serifTitle(.title2))
            HStack(spacing: Space.s) {
                ForEach(melody.notes.indices, id: \.self) { i in
                    let hit = i < model.matched
                    let missed = model.phase == .missed && i == model.matched
                    Image(systemName: missed ? "xmark.circle.fill" : hit ? "checkmark.circle.fill" : "circle")
                        .resizable().scaledToFit().frame(maxWidth: 36, maxHeight: 36)
                        .foregroundStyle(missed ? Color.wrong : hit ? Color.correct : Color.readableSecondary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.matched) of \(melody.notes.count) notes correct")
            Text(model.message).font(.title3.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            if progress.helped { Label("With help", systemImage: "lightbulb") }
        }.pageCard()

        if one == nil && model.phase != .timed && model.phase != .demo && model.phase != .won {
            Picker("Play on", selection: Binding(get: { model.screen }, set: { value in
                model.pause(); model.screen = value; model.answer()
            })) {
                Text("Piano").tag(false)
                Text("iPad").tag(true)
            }.pickerStyle(.segmented)
            if model.screen {
                KeyboardView(lowest: 60, highest: 72, marks: [melody.notes[0]: .shown],
                             labels: [melody.notes[0]: melody.names[0]], onTap: model.tap)
                    .frame(height: 165)
                    .accessibilityRepresentation {
                        ForEach(60...72, id: \.self) { key in
                            Button(SpelledPitch.from(midi: key).description) { model.tap(key) }
                        }
                    }
            }
        }
        if one == nil { actions } else if model.phase == .ready || model.phase == .answer {
            Button("Hear it again") { model.play() }.secondaryButton().disabled(!app.isPianoConnected)
        }
        if let xml = model.revealed {
            NotationSnippet(xml: xml, height: 220).id(xml)
            Text(melody.names.joined(separator: "  ·  ")).font(.headline)
        }
        if model.daily && !model.active { totals }
        if one == nil { Button("Back to choices") { model.menu() }.secondaryButton() }
    }

    @ViewBuilder private var actions: some View {
        if model.phase == .won {
            if model.daily && progress.elapsed >= 300 {
                Button("See today’s results") { model.start() }.primaryButton()
            } else {
                if model.daily && progress.promote {
                    Button("Move up to \(EarMelody.titles[progress.level + 1])") { model.next(advance: true) }.primaryButton()
                }
                Button("Next melody") { hints = false; model.next() }.primaryButton()
                if !model.screen && app.isPianoConnected {
                    Button("Play in time · 80 BPM") { model.answer(timed: true) }.secondaryButton()
                }
            }
        } else if model.phase == .demo || model.phase == .timed {
            Button("Stop") { model.pause() }.secondaryButton()
        } else {
            if model.phase != .answer {
                Button("Try again") { model.answer() }.primaryButton()
            }
            Button("Hear again") { model.play() }.secondaryButton()
            DisclosureGroup("Get a hint", isExpanded: $hints) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Button("Listen slowly") { model.play(.slow) }
                    Button("Hear the tricky pair") { model.play(.pair) }
                    Button(model.revealed == nil ? "Show music" : "Hide music") {
                        if model.revealed == nil { model.reveal() } else { model.revealed = nil }
                    }
                }.secondaryButton().padding(.vertical, Space.s)
            }.pageCard()
            if model.daily && progress.simplify {
                Button("Try an easier level in free practice") { model.start(free: progress.level - 1) }.secondaryButton()
            }
            Button("Skip melody") { hints = false; model.next() }.secondaryButton()
        }
    }
}
