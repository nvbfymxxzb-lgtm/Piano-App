import SwiftUI
import CoreAudioKit
import PianoCore

/// Shows Apple's Bluetooth MIDI pairing screen, with a Close button so it can always be left.
struct BluetoothMIDIPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UINavigationController {
        let nav = UINavigationController(rootViewController: CABTMIDICentralViewController())
        nav.topViewController?.navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close, target: context.coordinator, action: #selector(Coordinator.close))
        return nav
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {
        context.coordinator.onClose = { dismiss() }
    }

    final class Coordinator: NSObject {
        var onClose: (() -> Void)?
        @objc func close() { onClose?() }
    }
}

/// Step-by-step help for connecting the Roland, plus a live test of what arrives.
struct ConnectionHelp: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: app.isPianoConnected ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(app.isPianoConnected ? Color.correct : Color.readableSecondary).font(.title2)
                    .accessibilityHidden(true)
                Text(app.isPianoConnected ? "Piano connected" : "Not connected yet").font(.headline)
            }
            ConnectionSteps(midi: app.midi)
        }
    }
}

/// The Bluetooth and cable steps with the Pair button. It holds the MIDI manager without observing it,
/// so it is not redrawn on every key. The welcome uses it without the status line above.
struct ConnectionSteps: View {
    let midi: MIDIManager
    @State private var showPairing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By Bluetooth").font(.subheadline.weight(.semibold))
            Text("1. Turn the piano on. If its Bluetooth has a mode setting, choose MIDI (not page turn or audio).")
            Text("2. Close Roland's Piano Partner app or any other app that might already be connected to the piano.")
            Text("3. Tap Pair below, choose your piano in the list, and wait until it says Connected.")
            Button { showPairing = true } label: {
                // The icon drawn white like the title: as a Label it took the button's own blue and vanished, leaving a
                // gap (screenshot 10; the same fault as the Today card's).
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right").accessibilityHidden(true)
                    Text("Pair Bluetooth MIDI")
                }
                .foregroundStyle(.white)
                .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            Text("By cable").font(.subheadline.weight(.semibold)).padding(.top, 6)
            Text("Connect the piano's USB \"Computer\" port to the iPad with a USB-B to USB-C cable. It is found automatically.")
        }
        .font(.subheadline)
        .sheet(isPresented: $showPairing, onDismiss: { midi.refresh() }) { BluetoothMIDIPicker() }
    }
}

struct MIDIStatusRows: View {
    @ObservedObject var midi: MIDIManager
    var body: some View {
        LabeledContent("Last message", value: midi.lastMessageText)
        LabeledContent("Messages received", value: "\(midi.messageCount)")
        LabeledContent("Pedal", value: midi.pedalValue >= 64 ? "Down (\(midi.pedalValue))" : "Up (\(midi.pedalValue))")
    }
}

struct ConnectionView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var keys: HeldKeys
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section { ConnectionHelp() }
            PianoChoiceSection(midi: app.midi)
            Section {
                MIDIStatusRows(midi: app.midi)
                KeyboardView(lowest: 21, highest: 108, marks: Dictionary(uniqueKeysWithValues: keys.notes.map { ($0, KeyMark.correct) }))
                    .frame(height: 70)
                Text("Play a few keys and press the pedal. Every key you press should light up above, and the pedal should change between Up and Down.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
                Button("Play a test note through the \(app.playsThroughPiano ? "piano" : "iPad")") { app.playNotes([60, 64, 67], together: false, gap: 0.3) }
            } header: { SettingsHeading("Test") }
            Section {
                Toggle("Play demonstrations on the piano", isOn: $app.progress.settings.demoThroughPiano)
                Text(app.midi.canSend
                     ? "When this is on, the app sends notes to the piano so you hear its own sound. Turn it off to hear them from the iPad instead."
                     : "The piano is not accepting notes from the app, so demonstrations play from the iPad.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
            } header: { SettingsHeading("Sound") }
            Section {
                Button("Look for the piano again") { app.midi.refresh() }
            }
        }
        .paperPage()
        .navigationTitle("Piano connection")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}


/// Which MIDI input is the piano, and where demonstrations go. Shown whenever there is more than one choice.
struct PianoChoiceSection: View {
    @ObservedObject var midi: MIDIManager

    var body: some View {
        if midi.inputs.count > 1 || midi.choice.needsChoice || (midi.choice.input == nil && !midi.inputs.isEmpty) {
            Section {
                ForEach(midi.inputs, id: \.id) { input in
                    Button { midi.selectInput(input.id) } label: {
                        HStack {
                            Image(systemName: midi.choice.input == input.id ? "largecircle.fill.circle" : "circle")
                            VStack(alignment: .leading) {
                                Text(input.name)
                                Text(midi.routeName(input.route)).font(.footnote).foregroundStyle(Color.readableSecondary)
                            }
                        }
                    }
                }
                if midi.outputs.count > 1 {
                    Picker("Demonstrations play on", selection: Binding(get: { midi.choice.output ?? -1 }, set: { midi.selectOutput($0 == -1 ? nil : $0) })) {
                        Text("The iPad").tag(Int32(-1))
                        ForEach(midi.outputs, id: \.id) { Text("\($0.name) (\(midi.routeName($0.route)))").tag($0.id) }
                    }
                }
            } header: { SettingsHeading("Which one is your piano?") } footer: {
                SettingsFooter(midi.choice.needsChoice
                     ? "More than one MIDI input is available, for example the piano over both USB and Bluetooth. Choose one, so no note is counted twice."
                     : "The app listens only to the input you choose. If it disappears, practice pauses even if other MIDI devices are still there.")
            }
        }
    }
}
