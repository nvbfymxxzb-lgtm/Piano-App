import SwiftUI
import UIKit
import PianoCore

struct RhythmPracticeView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CardStyle.spacing) {
                Text("Hear the pattern, then tap it in time with the clicks.")
                    .foregroundStyle(Color.readableSecondary)
                CardRows(RhythmExercise.all) { exercise in
                    NavigationLink {
                        RhythmExerciseView(exercise: exercise)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.song.title).font(.headline)
                                Text(exercise.instruction).font(.subheadline)
                                    .foregroundStyle(Color.readableSecondary)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 8)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .pageCard()
            }
            .padding(16)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(CardStyle.page)
        .navigationTitle("Rhythm practice")
    }
}

struct RhythmExerciseView: View {
    @State var exercise: RhythmExercise
    @State private var input = RhythmTapView.Input.screen
    @State private var slower = false

    var body: some View {
        RhythmTapView(song: exercise.song, first: 0, last: exercise.song.score.measures.count - 1,
                      hand: .right, tempoPercent: 100, exercise: exercise, nextExercise: nextAction,
                      exerciseInput: $input, exerciseSlower: $slower) { _ in }
            .id(exercise.id)
    }

    private var nextAction: (() -> Void)? {
        guard let next = RhythmExercise.all.drop(while: { $0.id != exercise.id }).dropFirst().first else { return nil }
        return { exercise = next }
    }
}

/// Starts the tap on touch-down so the score measures when the player struck the pad.
struct RhythmTapPad: UIViewRepresentable {
    let enabled: Bool
    let tap: () -> Void

    final class Pad: UIButton {
        var tap: (() -> Void)?

        @objc func touchBegan() { tap?() }

        override func accessibilityActivate() -> Bool {
            guard let tap else { return false }
            tap()
            return true
        }
    }

    func makeUIView(context: Context) -> Pad {
        let pad = Pad(frame: .zero)
        var appearance = UIButton.Configuration.tinted()
        appearance.title = "Tap here"
        appearance.image = UIImage(systemName: "hand.tap")
        appearance.imagePadding = 8
        appearance.buttonSize = .large
        pad.configuration = appearance
        pad.accessibilityLabel = "Tap here"
        pad.accessibilityHint = "Records one tap in the rhythm exercise."
        pad.addTarget(pad, action: #selector(Pad.touchBegan), for: .touchDown)
        return pad
    }

    func updateUIView(_ pad: Pad, context: Context) {
        pad.tap = enabled ? tap : nil
        pad.isEnabled = enabled
        pad.tintColor = UIColor(Color.brand)
    }
}
