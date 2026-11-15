import SwiftUI
import PianoCore

/// A short self-assessment that suggests where to start in each section.
struct PlacementView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var answers: [Int: Bool] = [:]

    init() {}

    struct Question { let text: String; let level: Int; let lesson: String }

    static let questions: [Question] = [
        Question(text: "I can play a simple melody with block chords in the left hand.", level: 1, lesson: "p3.1"),
        Question(text: "I can play the C, G and F major scales with the right fingering.", level: 2, lesson: "p2.1"),
        Question(text: "I know what a chord inversion is and can play one.", level: 2, lesson: "p3.2"),
        Question(text: "I can name the key signature of G, D and F major.", level: 2, lesson: "m3.2"),
        Question(text: "I can play a broken-chord pattern in the left hand under a tune.", level: 3, lesson: "p3.4"),
        Question(text: "I can play a piece where the two hands have different rhythms.", level: 3, lesson: "p4.4"),
        Question(text: "I use the right pedal and change it cleanly between chords.", level: 4, lesson: "p4.3"),
        Question(text: "I can tell which chord is I, IV and V in a key.", level: 3, lesson: "m4.2"),
    ]

    private var suggestedLevel: Int {
        var level = 1
        for q in PlacementView.questions.sorted(by: { $0.level < $1.level }) where answers[PlacementView.questions.firstIndex { $0.text == q.text }!] == true {
            level = max(level, q.level)
        }
        return level
    }

    private var suggestedLessons: [Lesson] {
        PlacementView.questions.enumerated().filter { answers[$0.offset] != true }.compactMap { app.pack.lesson($0.element.lesson) }.prefix(3).map { $0 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(PlacementView.questions.enumerated()), id: \.offset) { i, q in
                        Toggle(q.text, isOn: Binding(get: { answers[i] ?? false }, set: { answers[i] = $0 }))
                    }
                } header: { Text("Switch on what you can already do") } footer: {
                    Text("This only suggests a starting point. Every song and lesson stays open to you.")
                }
                Section("Suggested start") {
                    if let song = app.songs.first(where: { $0.level == suggestedLevel }) {
                        LabeledContent("Songs", value: "Level \(suggestedLevel), for example \(song.title)")
                    }
                    ForEach(suggestedLessons) { lesson in
                        Label(lesson.title, systemImage: "book")
                    }
                }
            }
            .navigationTitle("Where to start")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
