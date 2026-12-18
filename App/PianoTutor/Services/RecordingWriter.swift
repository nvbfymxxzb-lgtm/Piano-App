import Foundation
import UIKit
import PianoCore

/// Saves each run's recording off the main thread, so the result card is not held up (audit finding 11).
///
/// One save at a time, in the order the runs ended, on a serial queue. Each save asks iOS for time to finish if the
/// app leaves the screen meanwhile (`beginBackgroundTask`), and `flush()` waits for any save still under way: the app
/// calls it when it leaves the screen and before anything reads the recordings folder. The files themselves are written
/// whole or not at all (`TraceStore.save`), so a recording is never half-written.
final class RecordingWriter {
    let store: TraceStore
    private let queue = DispatchQueue(label: "recordings", qos: .utility)

    init(store: TraceStore) { self.store = store }

    /// Makes and saves the recording later. `done` is called on the main thread with the error, if the save failed.
    func save(_ draft: TraceDraft, songId: String, at date: Date, protecting: Set<String>, done: @escaping (Error?) -> Void) {
        let store = store
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask(withName: "Save recording") {
            // Out of time: the queue still finishes the write if iOS lets the app run; nothing is left half-written.
            UIApplication.shared.endBackgroundTask(task)
            task = .invalid
        }
        queue.async {
            var failure: Error?
            do { try store.save(draft.make(), songId: songId, at: date, protecting: protecting) } catch { failure = error }
            DispatchQueue.main.async {
                done(failure)
                if task != .invalid { UIApplication.shared.endBackgroundTask(task); task = .invalid }
            }
        }
    }

    /// Waits until every recording handed over so far is on disk.
    func flush() { queue.sync {} }
}
