import SwiftUI
import UIKit
import PianoCore

// "Something's off" on the practice screen (docs/SOMETHING-OFF.md): the flag in the top bar, its tick, and the small sheet
// after a tap while nothing plays. What a tap notes is in `PracticeViewModel.noteSpot`; the list is NotedSpotsPage.swift.

/// The flag's own state, so that a tap redraws the flag and not the practice screen.
final class SpotFlag: ObservableObject {
    /// For a moment after a tap.
    @Published private(set) var ticked = false
    /// The note the sheet asks about. Only ever set while nothing plays.
    @Published var asksAbout: Asked?
    private var taps = 0

    struct Asked: Identifiable {
        let id: String
        /// "Für Elise, bar 5".
        let heading: String
    }

    func tap() {
        taps += 1
        let tap = taps
        if !ticked { ticked = true }
        UIAccessibility.post(notification: .announcement, argument: "Noted")
        guard LaunchScreen.flag != "tick" else { return }   // the cloud build's picture of the tick
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, self.taps == tap else { return }
            self.ticked = false
        }
    }
}

/// The flag: 44 points to press, left of the connection pill, the same size and place with the tick as without.
struct SpotFlagButton: View, Equatable {
    let model: PracticeViewModel
    let app: AppModel
    /// "Something's off" beside the flag, where the top bar has room for it.
    let words: Bool
    @ObservedObject private var flag: SpotFlag

    init(model: PracticeViewModel, app: AppModel, words: Bool) {
        self.model = model
        self.app = app
        self.words = words
        _flag = ObservedObject(wrappedValue: model.flag)
    }

    static func == (a: SpotFlagButton, b: SpotFlagButton) -> Bool { a.model === b.model && a.words == b.words }

    var body: some View {
        Button { model.noteSpot() } label: {
            HStack(spacing: 2) {
                Image(systemName: flag.ticked ? "checkmark" : "flag")
                    .fontWeight(.semibold)
                    .frame(width: 44, height: 44)
                if words { Text("Something\u{2019}s off").font(.subheadline.weight(.semibold)).padding(.trailing, 8).fixedSize() }
            }
            .foregroundStyle(Color.brand)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Something\u{2019}s off")
        .accessibilityHint("Notes this spot for later.")
        .sheet(item: $flag.asksAbout) { asked in
            SpotWordsSheet(title: "Noted", heading: asked.heading, asksWhat: true) { about, words in
                app.say(about, words, ofNote: asked.id)
            }
        }
    }
}

/// What was off, in one tap or a few words, both optional. After a tap on the flag while nothing plays, and from the list.
struct SpotWordsSheet: View {
    let title: String
    /// Which spot it is about.
    let heading: String
    /// Offers the choices as well as the text field.
    let asksWhat: Bool
    let save: (NotedSpot.About?, String) -> Void
    @State private var about: NotedSpot.About?
    @State private var words: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(title: String, heading: String, asksWhat: Bool, about: NotedSpot.About? = nil, words: String = "", save: @escaping (NotedSpot.About?, String) -> Void) {
        self.title = title
        self.heading = heading
        self.asksWhat = asksWhat
        self.save = save
        _about = State(initialValue: about)
        _words = State(initialValue: words)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if asksWhat {
                        ForEach(NotedSpot.About.allCases, id: \.self) { choice in
                            Button { about = about == choice ? nil : choice } label: {
                                HStack {
                                    Text(choice.title).foregroundStyle(Color.ink)
                                    Spacer()
                                    if about == choice { Image(systemName: "checkmark").foregroundStyle(Color.brand).accessibilityHidden(true) }
                                }
                                .contentShape(Rectangle())
                            }
                            .accessibilityAddTraits(about == choice ? .isSelected : [])
                        }
                    }
                    TextField(asksWhat ? "What was off? (optional)" : "What did you notice?", text: $words, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text(heading).font(.headline).foregroundStyle(Color.ink).textCase(nil)
                } footer: {
                    if asksWhat { Text("Saying what was off is optional. Your notes are in Settings, under \u{201C}\(SettingsMore.noted.title)\u{201D}.") }
                }
            }
            .paperPage()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .frame(maxWidth: LaunchScreen.narrow ? 400 : LaunchScreen.sidewaysSheet?.width ?? .infinity,
               maxHeight: LaunchScreen.sidewaysSheet?.height ?? .infinity)
        // Kept however the sheet goes away, and when the app does.
        .onDisappear { save(about, words) }
        .onChange(of: scenePhase) { _, phase in if phase != .active { save(about, words) } }
    }
}

extension LaunchScreen {
    /// `-uiFlag`, for the cloud build: `run` taps the flag in the middle of a scripted run, `tick` during a held run and
    /// keeps the tick up for a picture, `sheet` before a run.
    static var flag: String? { value(after: "-uiFlag") }
    /// `-uiNoted three` (or `none`): made-up notes in the list, for the pictures.
    static var noted: String? { value(after: "-uiNoted") }

    private static func value(after option: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: option), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}
