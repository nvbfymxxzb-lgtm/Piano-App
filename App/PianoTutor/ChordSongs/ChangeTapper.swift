import SwiftUI
import UIKit
import PianoCore

/// What "Tap the changes" holds while it is open: the taps so far and, once they are done, what they come to. The working
/// out is `TapChanges` in the core; this gives it the times of the taps, from the glass, the piano and the space bar.
final class ChangeTapper: ObservableObject, Identifiable {
    @Published private(set) var taps: TapChanges
    /// The lengths found, looked at before they go into the song. Nil while tapping.
    @Published private(set) var result: TapResult?
    /// The app was left while a part was tapped, so that part starts again.
    @Published private(set) var wasLeft = false
    /// Counts the taps, for the flash.
    @Published private(set) var flashes = 0
    /// The part being played, on the result.
    @Published private(set) var playing: String?

    private let app: AppModel
    private let maker: ChordMaker
    private var listens = false

    /// Nil when the song has no chords to tap yet.
    init?(app: AppModel, maker: ChordMaker) {
        guard let taps = TapChanges(maker.sheet) else { return nil }
        self.taps = taps
        self.app = app
        self.maker = maker
    }

    // MARK: Opening and closing

    /// Any key on the piano is a tap from now on, and the iPad stays awake.
    func open() {
        maker.stopPlaying()
        stayAwake()
        guard !listens, app.practiceHandler == nil else { return }
        listens = true
        app.practiceHandler = { [weak self] message, timeUs in
            if message.type == .noteOn { self?.tap(at: Double(timeUs) / 1_000_000) }
        }
    }

    func stayAwake() { UIApplication.shared.isIdleTimerDisabled = true }

    func close() {
        stopPlaying()
        if listens { app.practiceHandler = nil; listens = false }
        UIApplication.shared.isIdleTimerDisabled = app.isPianoConnected
    }

    // MARK: Tapping

    /// A tap when a finger landed or a key went down, in seconds on the iPad's own clock, which touches, keys and Core
    /// MIDI share.
    func tap(at time: Double) {
        guard result == nil, taps.tap(at: time) else { return }
        wasLeft = false
        flashes += 1
        if taps.stage == .done { finish() }
    }

    func takeBack() { wasLeft = false; taps.takeBack() }
    func again() { wasLeft = false; taps.again() }

    /// The app went out of sight, to start the recording perhaps: a part half tapped would have a hole in it.
    func left() {
        stopPlaying()
        guard result == nil, taps.canStartPartAgain || taps.stage == .beat else { return }
        wasLeft = taps.canStartPartAgain
        taps.again()
    }

    /// Goes on to the result with the parts that are finished.
    func finish() { result = taps.result }

    // MARK: The result

    func twiceAsLong() { change(result?.twiceAsLong) }
    func halfAsLong() { change(result?.halfAsLong) }
    private func change(_ to: TapResult?) {
        guard let to else { return }
        stopPlaying()
        result = to
    }

    /// Puts the lengths and the speed into the song, as one change that Undo takes back.
    func use() {
        guard let result, result.problem == nil else { return }
        maker.use(result)
    }

    /// Plays one part's chords at the speed found, from the moment it is pressed.
    func play(_ part: String) {
        if playing == part { stopPlaying(); return }
        stopPlaying()
        guard let score = score(part) else { return }
        playing = part
        app.play(score) { [weak self] in if self?.playing == part { self?.playing = nil } }
    }

    func layout(of part: ChordSheet.Part) -> [[ChordSheet.Slot]] { maker.sheet.layout(of: part) }

    func canPlay(_ part: TapResult.Part) -> Bool {
        part.boxes.allSatisfy { $0.reading.help == nil } && part.boxes.contains { $0.reading.chord != nil }
    }

    private func score(_ part: String) -> Score? {
        guard var sheet = result?.applied(to: maker.sheet) else { return nil }
        sheet.order = [part]
        return sheet.preview(.held)?.score
    }

    func stopPlaying() {
        guard playing != nil else { return }
        playing = nil
        app.silence()
    }
}
