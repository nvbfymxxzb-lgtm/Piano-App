import SwiftUI
import UIKit
import PianoCore

/// "Tap the changes" (docs/PLAY-FROM-CHORDS.md): the learner plays the recording and taps, first with its beat, then once
/// at each chord change. Fills the screen, to be read from the piano; then shows what the taps come to. The app hears
/// nothing, and says so.
struct TapChangesView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var tapper: ChangeTapper
    let done: () -> Void

    var body: some View {
        // Not a Group: its content changes at the result, and the page must not count as closed then.
        ZStack {
            if let result = tapper.result {
                TapResultPage(tapper: tapper, result: result, done: done)
            } else {
                TappingPage(tapper: tapper, done: done)
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .appLook()
        .onAppear { tapper.open() }
        .onDisappear { tapper.close() }
        // The piano coming or going sets whether the iPad may go dark.
        .onChange(of: app.isPianoConnected) { _, _ in tapper.stayAwake() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { tapper.left() } }
    }
}

// MARK: - Tapping

private struct TappingPage: View {
    @ObservedObject var tapper: ChangeTapper
    let done: () -> Void
    @State private var width: CGFloat = 820

    private var taps: TapChanges { tapper.taps }
    private var narrow: Bool { width < 600 }

    var body: some View {
        VStack(spacing: Space.m) {
            top
            area
            bottom
        }
        .padding(narrow ? Space.m : Space.xl)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, now in width = now }
            }
        }
        // Nothing here can scroll, as every place is one to tap. Larger than this, the words would push the chord out.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var top: some View {
        HStack(spacing: Space.m) {
            Button { leave() } label: { Text(taps.partsDone > 0 ? "Finish here" : "Close").font(.headline).frame(minHeight: 30) }
                .secondaryButton()
                .accessibilityHint(taps.partsDone > 0 ? "Keeps the parts you finished and shows their lengths." : "The song stays as it is.")
            Spacer(minLength: 0)
            Text(taps.stage == .beat ? "First, the beat" : "Parts done: \(taps.partsDone) of \(taps.partsToTap)")
                .font(.headline).foregroundStyle(Color.readableSecondary)
                .multilineTextAlignment(.trailing)
        }
    }

    private func leave() {
        if taps.partsDone > 0 { tapper.finish() } else { done() }
    }

    // MARK: The large area

    private var area: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.card, style: .continuous)
        return ZStack {
            shape.fill(Color(.systemBackground))
            shape.fill(Color.brand)
                .phaseAnimator([0.0, 0.18], trigger: tapper.flashes) { view, strength in
                    view.opacity(strength)
                } animation: { strength in
                    strength > 0 ? Animation.linear(duration: 0.03) : Animation.easeOut(duration: 0.35)
                }
            shape.stroke(Color.brand.opacity(0.4), lineWidth: 2)
            Group {
                if let coming = taps.coming { changes(coming) } else { beat }
            }
            .padding(narrow ? Space.m : Space.xl)
            .accessibilityHidden(true)
            TapPad(label: taps.coming?.spoken ?? "Tap with the beat") { tapper.tap(at: $0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var beat: some View {
        VStack(spacing: Space.l) {
            Spacer(minLength: 0)
            Text("Start the recording, on your phone or in the Music app. Tap with the beat.")
                .font(.title.weight(.semibold)).foregroundStyle(Color.ink)
            HStack(spacing: narrow ? 10 : Space.l) {
                ForEach(0..<TapChanges.beatTaps, id: \.self) { i in
                    Circle()
                        .fill(i < taps.beatsTapped ? Color.brand : Color.brand.opacity(0.14))
                        .frame(maxWidth: 44, maxHeight: 44)
                }
            }
            .padding(.vertical, Space.l)
            line("Eight taps: here, on any key of the piano, or with the space bar. The app cannot hear the recording. It goes by your taps alone.")
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.6)
    }

    private func changes(_ coming: TapChanges.Coming) -> some View {
        VStack(spacing: narrow ? Space.s : Space.m) {
            Text(coming.part).font(.serifTitle(.largeTitle)).foregroundStyle(Color.ink).lineLimit(2)
            dots(coming)
            Spacer(minLength: 0)
            Text(coming.line).font(.title.weight(.semibold)).foregroundStyle(Color.ink)
            Text(coming.chord)
                .font(.system(size: narrow ? 130 : 190, weight: .bold, design: .rounded))
                .foregroundStyle(Color.brand)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .layoutPriority(1)
            // Always there, so that the chord above it stays in its place.
            Text(coming.after.isEmpty ? " " : "then " + coming.after.joined(separator: ", "))
                .font(.system(narrow ? .title : .largeTitle, design: .rounded).weight(.semibold))
                .foregroundStyle(Color.readableSecondary).lineLimit(1)
            Spacer(minLength: 0)
            if let hint = hint(coming) { line(hint) }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.6)
    }

    /// How far along the part is: one mark for each chord.
    private func dots(_ coming: TapChanges.Coming) -> some View {
        HStack(spacing: coming.of > 16 ? 3 : 6) {
            ForEach(0..<coming.of, id: \.self) { i in
                Capsule().fill(i < coming.tapped ? Color.brand : Color.brand.opacity(0.16)).frame(maxWidth: 34).frame(height: 8)
            }
        }
    }

    private func hint(_ coming: TapChanges.Coming) -> String? {
        if taps.stopped { return "That was a long wait, so this part starts again. Go back to it in the recording." }
        if tapper.wasLeft { return "You left the app, so this part starts again. Go back to it in the recording if it has begun." }
        guard taps.stage == .changes, coming.tapped == 0, taps.partsDone == 0, let speed = taps.tappedSpeed else { return nil }
        return "You tapped about \(speed) beats a minute. Has the song begun already? Start the recording again."
    }

    private func line(_ text: String) -> some View {
        Text(text).font(.title3).foregroundStyle(Color.readableSecondary)
    }

    // MARK: Slips

    private var bottom: some View {
        let layout = narrow ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            Button { tapper.takeBack() } label: { slip("Take back the last tap", "arrow.uturn.backward") }
                .disabled(!taps.canTakeBack)
            Button { tapper.again() } label: { slip(taps.stage == .beat ? "The beat again" : "This part again", "arrow.counterclockwise") }
                .disabled(taps.stage == .beat ? taps.beatsTapped == 0 : !taps.canStartPartAgain)
        }
        .secondaryButton()
    }

    private func slip(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.headline).frame(maxWidth: .infinity, minHeight: 36)
    }
}

/// Catches taps over the whole area, with the time the finger landed as the iPad noted it, and the space bar.
private struct TapPad: UIViewRepresentable {
    let label: String
    /// Seconds on the iPad's clock.
    let tap: (Double) -> Void

    final class Pad: UIView {
        var tap: ((Double) -> Void)?

        override var canBecomeFirstResponder: Bool { true }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // For the space bar. Afterwards, because the field chords are typed in may still have the keyboard.
            if window != nil { DispatchQueue.main.async { [weak self] in _ = self?.becomeFirstResponder() } }
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let first = touches.map(\.timestamp).min() { tap?(first) }
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            if let space = presses.first(where: { $0.key?.keyCode == .keyboardSpacebar }) { tap?(space.timestamp) } else { super.pressesBegan(presses, with: event) }
        }

        override func accessibilityActivate() -> Bool {
            tap?(ProcessInfo.processInfo.systemUptime)
            return true
        }
    }

    func makeUIView(context: Context) -> Pad {
        let pad = Pad()
        pad.backgroundColor = .clear
        pad.isMultipleTouchEnabled = true
        pad.isAccessibilityElement = true
        pad.accessibilityTraits = .button
        return pad
    }

    func updateUIView(_ pad: Pad, context: Context) {
        pad.tap = tap
        pad.accessibilityLabel = label
    }
}

// MARK: - The result

/// What the taps come to, before anything in the song changes.
private struct TapResultPage: View {
    @ObservedObject var tapper: ChangeTapper
    let result: TapResult
    let done: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 820

    private var narrow: Bool { width < 600 }
    private var large: Bool { typeSize.isAccessibilitySize }
    private var barsToALine: Int { narrow || large ? 2 : 4 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("What your taps come to").font(.serifTitle(.largeTitle)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                    Text("Nothing in the song has changed yet. The app worked this out from your taps alone.")
                        .font(.title3).foregroundStyle(Color.readableSecondary)
                    if tapper.taps.partsDone < tapper.taps.partsToTap {
                        Text("The parts you did not finish stay as they were.").font(.title3).foregroundStyle(Color.readableSecondary)
                    }
                }
                speed
                if result.unsureCount > 0 {
                    Label("The app is unsure how long \(result.unsureCount == 1 ? "one chord lasts. It is" : "\(result.unsureCount) chords last. They are") marked \u{201C}Check\u{201D}. After \u{201C}Use these\u{201D}, tap a box to change its length.",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Color.ink)
                }
                ForEach(result.parts) { part in card(part) }
            }
            .padding(narrow ? Space.l : Space.xl)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, now in width = now }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { choices }
    }

    private var speed: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            (Text("\(result.speed)").font(.title.weight(.bold)).monospacedDigit() + Text(" beats a minute").font(.title3))
                .foregroundStyle(Color.ink)
            Text("Are all the chords too short or too long? Then you tapped every other beat, or twice to a beat.")
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
            SideBySideOrUnder(spacing: Space.m, lineSpacing: Space.s) {
                Button { tapper.twiceAsLong() } label: { Text("All twice as long").font(.headline).frame(minHeight: 30) }
                    .disabled(result.twiceAsLong == nil)
                Button { tapper.halfAsLong() } label: { Text("All half as long").font(.headline).frame(minHeight: 30) }
                    .disabled(result.halfAsLong == nil)
            }
            .secondaryButton()
        }
        .pageCard()
    }

    private func card(_ part: TapResult.Part) -> some View {
        let bars = ChordSheet.Part(id: part.id, name: part.name, boxes: part.boxes)
        return TappedPartCard(part: part, bars: tapper.layout(of: bars), barsToALine: barsToALine, isPlaying: tapper.playing == part.id,
                              play: tapper.canPlay(part) ? { tapper.play(part.id) } : nil)
    }

    private var choices: some View {
        VStack(spacing: Space.s) {
            if let problem = result.problem {
                Label(problem, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Color.ink)
            }
            let layout = narrow || large ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
            layout {
                Button { done() } label: { Text("Leave it as it was").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .secondaryButton()
                Button { tapper.use(); done() } label: { Text("Use these").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .primaryButton()
                    .disabled(result.problem != nil)
            }
        }
        .padding(.horizontal, narrow ? Space.m : Space.xl)
        .padding(.vertical, Space.m)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.985, green: 0.98, blue: 0.97), ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1) }
    }
}

/// One part of the result: its bars as on the making page, with the lengths the app is unsure of marked.
private struct TappedPartCard: View {
    let part: TapResult.Part
    let bars: [[ChordSheet.Slot]]
    let barsToALine: Int
    let isPlaying: Bool
    /// Nil when there is nothing to hear.
    let play: (() -> Void)?
    @ScaledMetric(relativeTo: .title3) private var boxHeight: CGFloat = 62

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SideBySideOrUnder(spacing: Space.m, lineSpacing: Space.s) {
                Text(part.name).font(.serifTitle(.title2)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                Text("\(bars.count) bar\(bars.count == 1 ? "" : "s")").font(.subheadline).foregroundStyle(Color.readableSecondary)
                if let play {
                    Button(action: play) {
                        Label(isPlaying ? "Stop" : "Play this part", systemImage: isPlaying ? "stop.fill" : "play.fill").font(.headline).frame(minHeight: 30)
                    }
                    .secondaryButton()
                    .accessibilityHint("Plays its chords at this speed. Start it together with the recording to compare them.")
                }
            }
            VStack(spacing: Space.s) {
                ForEach(Array(stride(from: 0, to: bars.count, by: barsToALine)), id: \.self) { row in line(row) }
            }
        }
        .pageCard()
    }

    private func line(_ row: Int) -> some View {
        HStack(spacing: Space.s) {
            ForEach(0..<barsToALine, id: \.self) { column in
                if row + column < bars.count {
                    bar(row + column).frame(maxWidth: .infinity)
                } else {
                    Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
                }
            }
        }
        .frame(height: boxHeight)
    }

    private func bar(_ index: Int) -> some View {
        BarRow(shares: bars[index].map { CGFloat($0.length) }, spacing: 5) {
            ForEach(Array(bars[index].enumerated()), id: \.offset) { _, slot in
                box(slot.box, bar: index + 1, goesOn: index > 0 && bars[index - 1].last?.box == slot.box)
            }
        }
    }

    private func box(_ index: Int, bar: Int, goesOn: Bool) -> some View {
        let box = part.boxes[index], unsure = part.unsure.contains(index)
        let shape = RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous)
        return VStack(spacing: 0) {
            Text(goesOn ? "\u{2014}" : box.shown).font(.title3.weight(.bold)).foregroundStyle(goesOn ? Color.readableSecondary : Color.ink)
            if unsure && !goesOn { Text("Check").font(.footnote.weight(.semibold)).foregroundStyle(Color.timing) }
        }
        .lineLimit(1).minimumScaleFactor(0.45)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(unsure ? Color(red: 0.995, green: 0.953, blue: 0.898) : Color.brand.opacity(goesOn ? 0.02 : 0.06), in: shape)
        .overlay(shape.stroke(unsure ? Color.timing : Color.brand.opacity(0.25), lineWidth: unsure ? 2 : 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bar \(bar), \(box.shown)\(goesOn ? " goes on" : "")\(unsure ? ", check its length" : "")")
    }
}
