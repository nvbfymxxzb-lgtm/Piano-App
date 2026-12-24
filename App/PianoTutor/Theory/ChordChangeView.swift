import SwiftUI
import PianoCore

@MainActor
struct ChordChangeView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scene
    @StateObject private var model: ChordChangeModel
    @State private var scripted = false

    init(app: AppModel) { _model = StateObject(wrappedValue: ChordChangeModel(app: app)) }

    private var showKeys: Bool { model.phase != .timed || model.options.guided }
    private var range: ClosedRange<Int> {
        let keys = model.drill.shapes.flatMap { $0.keys }
        return (keys.min()! - 2)...(keys.max()! + 2)
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    Color.clear.frame(height: 1).id("top")
                    if model.phase == .results { report }
                    else {
                        if model.phase == .ready { selection }
                        shapes
                        if model.running {
                            Button("Stop") { model.reset() }.secondaryButton()
                        } else { startButtons }
                    }
                }
                .padding(Space.l)
                .frame(maxWidth: 780)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: model.phase) { _, _ in reader.scrollTo("top", anchor: .top) }
        }
        .paperPage()
        .controlSize(.large)
        .navigationTitle("Chord changes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .onChange(of: scene) { _, phase in if phase != .active && model.running { model.reset("Paused. Start again when ready.") } }
        .onChange(of: model.options) { _, _ in model.saveOptions() }
        .onDisappear { model.reset() }
        .task {
            if let script = LaunchScreen.autoPlay, script.hasPrefix("changes-"), !scripted {
                scripted = true
                await model.simulate(script)
            }
        }
    }

    private var selection: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Menu {
                ForEach(model.library) { drill in
                    Button("\(drill.id + 1) · \(drill.title)") {
                        model.options.drill = drill.id
                        model.message = ""
                    }
                }
            } label: {
                Label(model.drill.title, systemImage: "chevron.down.circle")
                    .font(.serifTitle(.title2)).frame(minHeight: 44)
            }
            Picker("Hand", selection: $model.options.right) {
                Text("Left hand").tag(false)
                Text("Right hand").tag(true)
            }.pickerStyle(.segmented)
        }
    }

    private func chord(_ shape: ChordChangeDrill.Shape, now: Bool) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(now ? "Now" : "Next").font(.headline)
            Text(shape.symbol).font(.serifTitle(.largeTitle))
            if showKeys {
                Text(shape.names).font(.headline)
                Text(shape.bassCue).font(.subheadline)
            }
        }
        .foregroundStyle(now ? Color.brandDeep : Color.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var movement: String {
        let from = model.phase == .learning && model.index > 0 ? model.previous : model.current
        let to = model.phase == .learning && model.index > 0 ? model.current : model.next
        func names(_ shape: ChordChangeDrill.Shape, _ keys: Set<Int>) -> String {
            shape.pitches.filter { keys.contains($0.midi) }.map(\.description).joined(separator: ", ")
        }
        let keep = names(from, from.keys.intersection(to.keys))
        let lift = names(from, from.keys.subtracting(to.keys))
        let press = names(to, to.keys.subtracting(from.keys))
        return (keep.isEmpty ? "" : "Keep \(keep)   ·   ") + "Lift \(lift)   ·   Press \(press)"
    }

    private var keyboard: some View {
        let span = range
        var marks: [Int: KeyMark] = [:]
        for key in model.current.keys { marks[key] = .expected }
        for key in model.held { marks[key] = model.current.keys.contains(key) ? .correct : .wrong }
        let labels = Dictionary(uniqueKeysWithValues: model.current.pitches.map { ($0.midi, $0.name) })
        // The keys to press in the colour of the hand being practised, with its L or R, as on the practice screen.
        let hands = Dictionary(uniqueKeysWithValues: model.current.keys.map { ($0, model.options.right ? Hand.right : .left) })
        return KeyboardView(lowest: span.lowerBound, highest: span.upperBound, marks: marks,
                            labels: labels, keyHands: hands, onTap: { key in model.tap(key) })
            .frame(height: 148)
            .accessibilityRepresentation {
                if model.phase == .learning && model.screen {
                    ForEach(span, id: \.self) { n in
                        Button(MIDINote.name(n)) { model.tap(n) }
                            .accessibilityValue(model.held.contains(n) ? "Down" : "Up")
                    }
                } else { Text(model.current.names) }
            }
    }

    private var shapes: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if model.phase == .timed {
                HStack {
                    Text(model.message).font(.headline)
                    Spacer()
                    Text(model.beat == 0 ? "–" : "\(model.beat)").font(.serifTitle(.largeTitle))
                }
            }
            HStack(alignment: .top, spacing: Space.m) {
                chord(model.current, now: true)
                if model.phase != .timed || model.index < model.drill.changes {
                    Image(systemName: "arrow.right").foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    chord(model.next, now: false)
                }
            }
            if showKeys {
                keyboard
                if model.phase != .timed {
                    Text(model.phase == .learning && model.index > 0 ? "Move to the current shape" : "For the next change").font(.subheadline).foregroundStyle(Color.readableSecondary)
                    Text(movement).font(.headline)
                }
            }
            if !model.message.isEmpty && model.phase != .timed {
                Text(model.message).font(.title3.weight(.medium))
            }
            if model.phase == .learning {
                if model.screen { Text("Tap a key to hold it. Tap again to lift it.") }
                if model.repair != nil { Text("Return to the starting shape between tries · \(model.index / 2 + 1) of 3") }
            }
        }.pageCard()
    }

    private var startButtons: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ViewThatFits(in: .horizontal) {
                HStack { learningButtons }
                VStack(alignment: .leading) { learningButtons }
            }
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Play in time").font(.serifTitle(.title2))
                Stepper("\(model.options.bpm) BPM", value: $model.options.bpm, in: 40...100, step: 5)
                Picker("Change every", selection: $model.options.beats) {
                    Text("4 beats").tag(4)
                    Text("2 beats").tag(2)
                }.pickerStyle(.segmented)
                Toggle("Show keys during the round", isOn: $model.options.guided)
                if let best = model.best { Text("Best steady tempo · \(best) BPM").font(.headline) }
                Text("Count four clicks. Play the first chord, then change every \(model.options.beats) beats. Leave the pedal up.")
                if app.isPianoConnected {
                    Button("Start \(model.drill.changes) changes") { model.timed() }.primaryButton()
                } else { Text("Connect your piano for timing. You can learn the shapes on the iPad now.") }
            }.pageCard()
        }
    }

    @ViewBuilder private var learningButtons: some View {
        Button("Hear it") { model.demo() }.secondaryButton()
        if app.isPianoConnected {
            Button("Learn on piano") { model.learn() }.primaryButton()
        }
        Button("Try iPad keys") { model.learn(onScreen: true) }.secondaryButton()
    }

    private var report: some View {
        let total = model.results.count
        let correct = model.results.filter(\.correct).count
        let timed = model.results.filter(\.onBeat).count
        let together = model.results.filter { $0.together && $0.correct }.count
        return VStack(alignment: .leading, spacing: Space.l) {
            Text(model.drill.title).font(.serifTitle(.title))
            Text(model.options.right ? "Right hand" : "Left hand").fontWeight(.semibold)
                .foregroundColor(Color.hand(model.options.right ? .right : .left))
                + Text(" · \(model.options.bpm) BPM · every \(model.options.beats) beats · \(model.options.guided ? "Guided" : "Symbols only")")
            VStack(alignment: .leading, spacing: Space.m) {
                Text("\(correct) of \(total) correct").font(.serifTitle(.title2))
                Text("\(timed) on the beat · \(together) together")
                Text(model.message).font(.headline)
                if let pair = model.focus {
                    Button("Practise \(model.drill.pair(pair))") { model.learn(pair: pair) }.primaryButton()
                }
                if model.faster && (model.options.bpm < 100 || model.options.beats == 4) {
                    Button(model.options.bpm < 100 ? "Try \(model.options.bpm + 5) BPM" : "Try 2 beats at 60 BPM") {
                        if model.options.bpm < 100 { model.options.bpm += 5 }
                        else { model.options.bpm = 60; model.options.beats = 2 }
                        model.timed()
                    }.primaryButton()
                }
                Button("Repeat round") { model.timed() }.secondaryButton()
                if !model.faster && model.options.bpm > 40 {
                    Button("Slow to \(model.options.bpm - 5) BPM") { model.options.bpm -= 5; model.timed() }.secondaryButton()
                }
                Button("Change settings or drill") { model.reset() }.secondaryButton()
            }.pageCard()
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Each change").font(.headline)
                ForEach(model.results.indices, id: \.self) { i in
                    let result = model.results[i]
                    HStack {
                        Text(model.drill.pair(i))
                        Spacer()
                        Text(result.detail).foregroundStyle(result.onBeat && result.together ? Color.correct : Color.timing)
                    }.accessibilityElement(children: .combine)
                }
            }.pageCard()
        }
    }
}
