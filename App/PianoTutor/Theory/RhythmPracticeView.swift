import SwiftUI
import UIKit
import PianoCore

/// The rhythm exercises (docs/design/practice-pages): each with its rhythm drawn, what is new in it, and the best result
/// at each speed. The one to carry on with is outlined, and has the page's one filled button.
struct RhythmPracticeView: View {
    @EnvironmentObject private var app: AppModel
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 500
    @State private var pageWidth: CGFloat = 820

    var body: some View {
        let saved = app.progress.rhythm, next = saved.next()
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Hear the pattern, then tap it in time with the clicks.")
                    .font(.title3).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                BalancedCards(minWidth: cardWidth, spacing: CardStyle.spacing) {
                    ForEach(RhythmExercise.all) { exercise in
                        let here = next?.exerciseID == exercise.id ? next : nil
                        NavigationLink {
                            RhythmExerciseView(exercise: exercise, slower: here?.bpm == RhythmExercise.slowBPM)
                        } label: {
                            RhythmExerciseCard(exercise: exercise, saved: saved, next: here)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, pageWidth < 600 ? Space.l : Space.xl)
            .padding(.vertical, Space.xl)
            .frame(maxWidth: 1180)
            .frame(maxWidth: .infinity)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
        }
        .background(CardStyle.page)
        .navigationTitle("Rhythm practice")
        .onAppear { RhythmSample.apply(to: app) }
    }
}

private struct RhythmExerciseCard: View {
    let exercise: RhythmExercise
    let saved: RhythmProgress
    /// Set on the exercise to carry on with.
    let next: RhythmProgress.Next?

    private var about: String { "\(exercise.adds) · \(exercise.picture.tapCount) taps" }
    private var goOn: String? { next.map { $0.started ? "Carry on at \($0.bpm) BPM" : "Start here" } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.song.title).font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                    Text(about).foregroundStyle(Color.readableSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if next == nil { RoundSign(symbol: "chevron.right") }
            }
            RhythmPictureView(exercise.picture, look: .init(counts: false))
            // Nothing tapped yet at all: a first day, with nothing to report.
            if !saved.isEmpty {
                SideBySideOrUnder(spacing: 28, lineSpacing: Space.s) {
                    result(RhythmExercise.slowBPM)
                    result(RhythmExercise.fullBPM)
                }
            }
            Spacer(minLength: 0)
            if let goOn {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                    Text(goOn)
                }
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(Color.brand, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
            }
        }
        .rowCard()
        .overlay {
            if next != nil {
                RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).stroke(Color.brand, lineWidth: 2.5)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(goOn ?? "Opens this exercise.")
        .accessibilityAddTraits(.isButton)
    }

    private func result(_ bpm: Int) -> some View {
        let best = saved.best(exercise.id, bpm: bpm), clean = best?.clean == true
        return HStack(spacing: Space.s) {
            Image(systemName: clean ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(clean ? Color.correct : (best == nil ? Color.secondary : Color.timing))
            Text("\(bpm) BPM").fontWeight(.semibold).foregroundStyle(Color.ink)
            Text(best?.line ?? "Not tried yet")
                .foregroundStyle(clean ? Color.correct : (best == nil ? Color.readableSecondary : Color.timing))
        }
        .frame(minHeight: 32)
    }

    private var spoken: String {
        var said = ["\(exercise.song.title). \(exercise.adds), \(exercise.picture.tapCount) taps."]
        if !saved.isEmpty {
            for bpm in [RhythmExercise.slowBPM, RhythmExercise.fullBPM] {
                said.append("\(bpm) beats a minute: \(saved.best(exercise.id, bpm: bpm)?.line ?? "Not tried yet").")
            }
        }
        return said.joined(separator: " ")
    }
}

struct RhythmExerciseView: View {
    @EnvironmentObject private var app: AppModel
    @State private var exercise: RhythmExercise
    @State private var input = RhythmTapView.Input.screen
    @State private var slower: Bool

    init(exercise: RhythmExercise, slower: Bool = false) {
        _exercise = State(initialValue: exercise)
        _slower = State(initialValue: slower)
    }

    var body: some View {
        RhythmTapView(song: exercise.song, first: 0, last: exercise.song.score.measures.count - 1,
                      hand: .right, tempoPercent: 100, exercise: exercise, nextExercise: next.map { next in { exercise = next } },
                      exerciseInput: $input, exerciseSlower: $slower) { report in keep(report) }
            .id(exercise.id)
    }

    private var next: RhythmExercise? { RhythmExercise.after(exercise.id) }

    /// The best result per exercise and speed; a run that is no better, or was not graded, saves nothing.
    private func keep(_ report: AttemptReport) {
        var best = app.progress.rhythm
        if best.record(exercise.id, bpm: slower ? RhythmExercise.slowBPM : RhythmExercise.fullBPM, report: report) {
            app.progress.rhythm = best
        }
    }
}

extension RhythmExercise {
    /// The exercise after this one in the list; nil after the last.
    static func after(_ id: String) -> RhythmExercise? { all.drop { $0.id != id }.dropFirst().first }
}

/// `-uiRhythmSample`: made-up results for the cloud build's pictures of the list and of the Theory page.
@MainActor
enum RhythmSample {
    static func apply(to app: AppModel) {
        guard ProcessInfo.processInfo.arguments.contains("-uiRhythmSample") else { return }
        var sample = RhythmProgress()
        for (id, bpm, late) in [("steady", 60, 0), ("steady", 80, 0), ("eighths", 60, 0), ("eighths", 80, 2)] {
            guard let exercise = RhythmExercise.all.first(where: { $0.id == id }) else { continue }
            let taps = exercise.picture.tapCount
            sample.record(id, bpm: bpm, report: AttemptReport(
                mode: .rhythm, evaluations: [], scoredCount: taps, matchedCount: taps, missedCount: 0, extraCount: 0, wrongCount: 0,
                onTimeCount: taps - late, excludedCount: 0, assisted: false, result: .pass, troubleMeasures: [], meanOnsetErrorUs: nil))
        }
        if app.progress.rhythm != sample { app.progress.rhythm = sample }
    }
}

/// Starts the tap on touch-down so the score measures when the player struck the pad. Clear: the page draws the pad
/// under it, and this only catches the taps, over all of it.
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
        pad.accessibilityLabel = "Tap here"
        pad.accessibilityHint = "Records one tap in the rhythm exercise."
        pad.addTarget(pad, action: #selector(Pad.touchBegan), for: .touchDown)
        return pad
    }

    func updateUIView(_ pad: Pad, context: Context) {
        pad.tap = enabled ? tap : nil
        pad.isEnabled = enabled
    }

    /// All the room it is given: a button without words has no size of its own.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Pad, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 200, height: 66))
    }
}
