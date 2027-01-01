import SwiftUI
import UIKit
import WebKit
import PianoCore

/// Controls the sheet-music display. The score is drawn by a web page bundled inside the app (no network is used).
final class NotationController: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler {
    let webView: WKWebView
    @Published private(set) var errorMessage: String?
    /// True from a load until the score is drawn (or fails). A long piece can take seconds on an iPad; the practice
    /// screen shows "Drawing the music…" meanwhile instead of a blank page.
    @Published private(set) var isDrawing = false
    var onMeasureTapped: ((Int) -> Void)?
    /// Points at the bottom of the music covered by the practice screen's fade (UX plan 7.7); the page keeps the line
    /// being played above them. Zero (no fade) everywhere else. Changes only while no run is going.
    var bottomFade: Int = 0 {
        didSet { if bottomFade != oldValue { applyBottomFade() } }
    }

    private var pageReady = false
    private var motionObserver: NSObjectProtocol?
    private var scoreLoaded = false
    private var pendingXML: (String, Double, Double?)?
    /// The practice screen asks to draw when it opens and again once it has measured its size; drawing The Entertainer
    /// twice took seconds of blank page. Requests that close together become one drawing, the newest.
    private var loadWork: DispatchWorkItem?
    /// The last score asked for, so it can be drawn again if iOS stops the page's process.
    private var lastLoad: (String, Double, Double?)?
    private var queued: [(String, [String: Any])] = []
    /// The MIDI time stamp (Clock µs) of the key press being handled, set by the practice screen while it handles one,
    /// so the repaint that key causes can be timed (`PerfSignpost`).
    var keyStampUs: Int64?
    private var drawSignpost: ScoreDrawSignpost?
    private var firstNote = FirstNoteSignpost()
    /// Which score a drawing is, for the fits remembered on this iPad (`NotationFits`): `key` names the score as drawn
    /// here (song, chord names, and the length of its MusicXML, which changes with its fingers), `hints` the shipped
    /// hints to try, best first ("the-entertainer-chords", then "the-entertainer").
    struct FitName: Equatable { let key: String; let hints: [String] }
    private var pendingFit: FitName?
    /// The fit of the drawing in progress, recorded once the page reports it drawn.
    private struct DrawingFit { let name: FitName; let asked: Double; let floor: Double }
    private var drawingFit: DrawingFit?
    /// The last drawing the page reported: how many drawings it took, at which zoom, whether a hint gave the zoom, and how
    /// long it took. Read by the cloud build's scripted check of a sideways drawing (audit finding 4).
    private(set) var lastDrawing: [String: Any]?
    private var drawStartedUs: Int64 = 0

    // Never stuck drawing (16 December 2026). Since audit finding 4's fix, Start waits until the music is drawn, so a
    // drawing that never reports would leave Start grey for good: main's build of e260dda showed it once in the
    // simulator, "Drawing the music…" for 30 s and more. The page now answers every request at once, again after every
    // drawing, and with the result, each with the request's number (`drawGen`). Nothing heard for a while: the request
    // is sent once more (the page loaded again first if it is not there); nothing heard again: Start is let go and the
    // music area offers Try again. A drawing that is merely long keeps saying so, and is never asked for twice.
    private var pageURL: URL?
    /// Each request to the page (`startLoad`), numbered; only the newest one's answers count. `load` raises it as well,
    /// so between asking and sending no answer counts.
    private var drawGen = 0
    /// Each score asked for (`load`); a watchdog left from an older one does nothing.
    private var drawRequest = 0
    /// How many times the score being drawn has been asked for again: 0 or 1. Read by the cloud build's checks.
    private(set) var drawResent = 0
    private var watchdog: DispatchWorkItem?
    /// Seconds to wait for the page to take a request, and for its next word while it draws (a drawing of the longest
    /// piece takes about 3 s in the cloud simulator, five of them at most); and for the page itself to load, which a
    /// cold start of WebKit makes slower (never shortened, so a slow start is never mistaken for a lost one).
    private static let answerSeconds = 8.0, quietSeconds = 20.0, pageSeconds = 15.0
    /// What the music area says when it gives up: Start works again, and Try again draws once more.
    static let notFinishedLine = "The music did not finish drawing."
    /// The cloud build's checks (`-uiAutoPlay draw-lost-answer` or `draw-lost-requests`): the page's first answer, or
    /// every request, is lost on the way, with the waits four times shorter.
    private static var answersToLose = LaunchScreen.autoPlay == "draw-lost-answer" ? 1 : 0
    /// `draw-replaced`: the music is asked for again when the page has just drawn it, before it says so.
    private static var replacesDrawing = LaunchScreen.autoPlay == "draw-replaced"
    static var drawingReplaced: Bool { !replacesDrawing }
    private var drawnGen: Int?
    /// A request is asked for and not yet sent (the 0.12 s in `load`).
    private var waitingToSend = false
    private static let losesRequests = LaunchScreen.autoPlay == "draw-lost-requests"
    private static let watchdogScale = LaunchScreen.autoPlay?.hasPrefix("draw-lost") == true ? 0.25 : 1.0

    override init() {
        let configuration = WKWebViewConfiguration()
        let controller = WKUserContentController()
        configuration.userContentController = controller
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        motionObserver = NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.applyReducedMotion()
        }
        controller.add(WeakMessageHandler(self), name: "notation")
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .white
        webView.scrollView.bounces = true
        if let page = Bundle.main.url(forResource: "notation", withExtension: "html")
            ?? Bundle.main.url(forResource: "notation", withExtension: "html", subdirectory: "notation") {
            pageURL = page
            webView.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        } else {
            errorMessage = "The notation page is missing from the app bundle."
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pageReady = true
        applyReducedMotion()
        applyBottomFade()
        if let (xml, zoom, fit) = pendingXML { pendingXML = nil; startLoad(xml: xml, zoom: zoom, fitFloor: fit) }
    }

    /// iOS can stop the page's process (to free memory, mostly), which leaves a blank white page: load the page
    /// again and redraw the last score, with its grey notes and outline queued as before.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Self.log("the page's process stopped; loading the page again")
        loadWork?.cancel()
        pageReady = false
        scoreLoaded = false
        if let (xml, zoom, floor) = lastLoad { load(xml: xml, zoom: zoom, fitFloor: floor, fit: pendingFit) }
        // Loaded again, not `reload()`: a process stopped before the page had loaded once leaves nothing to reload.
        reloadPage()
    }

    /// The page did not load (WebKit's own failure, not one of ours): the drawing waiting for it is asked for again
    /// at once, which loads the page again, and then given up if that fails too. A load we replaced is not a failure.
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { pageFailed(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        pageFailed(error)
    }

    private func pageFailed(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        Self.log("the page did not load: \(error.localizedDescription)")
        pageReady = false
        if isDrawing { drawTimedOut(drawRequest, reason: error.localizedDescription) }
    }

    private func reloadPage() {
        pageReady = false
        guard let pageURL else { return }
        webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
    }

    /// Waits `seconds` for the page's next word about the score being drawn; then `drawTimedOut`. `scaled`: false for
    /// the page's own load, which the cloud build's checks do not shorten.
    private func armWatchdog(_ seconds: Double, scaled: Bool = true) {
        watchdog?.cancel()
        let request = drawRequest
        let work = DispatchWorkItem { [weak self] in self?.drawTimedOut(request) }
        watchdog = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds * (scaled ? Self.watchdogScale : 1), execute: work)
    }

    private func disarmWatchdog() {
        watchdog?.cancel()
        watchdog = nil
    }

    /// Rare events only, so the cloud build can say why a drawing was stuck ("notation:" in the app's log).
    private static func log(_ text: String) { NSLog("notation: %@", text) }

    /// No word from the page: ask once more (loading the page again first if it is not there), then give up.
    private func drawTimedOut(_ request: Int, reason: String? = nil) {
        guard request == drawRequest, isDrawing else { return }
        guard drawResent == 0, let (xml, zoom, floor) = lastLoad else { giveUpDrawing(reason); return }
        Self.log("no answer to drawing request \(drawGen)\(reason.map { " (\($0))" } ?? ""); asking again, the page \(pageReady ? "ready" : "loaded again")")
        drawResent += 1
        loadWork?.cancel()
        if pageReady {
            startLoad(xml: xml, zoom: zoom, fitFloor: floor)
        } else {
            pendingXML = (xml, zoom, floor)
            reloadPage()
            armWatchdog(Self.pageSeconds, scaled: false)
        }
    }

    /// As before audit finding 4's fix: Start works whether or not the music shows. The music area says so and offers
    /// Try again; an answer that comes after all still draws the music and clears the message.
    private func giveUpDrawing(_ reason: String?) {
        Self.log("no answer to drawing request \(drawGen) after asking again\(reason.map { " (\($0))" } ?? ""); Start works without it")
        disarmWatchdog()
        isDrawing = false
        drawSignpost?.failed(reason ?? "no answer from the page")
        drawSignpost = nil
        errorMessage = reason.map { "\(Self.notFinishedLine) \($0)" } ?? Self.notFinishedLine
    }

    /// The page already scrolls without animation when this is set. It does not change taps on the music.
    private func applyReducedMotion() {
        let flag = UIAccessibility.isReduceMotionEnabled ? "true" : "false"
        webView.evaluateJavaScript("window.notationReducedMotion = \(flag);")
    }

    /// Tells the page how much of its bottom edge the fade covers. Before the page is ready, `didFinish` sends it.
    private func applyBottomFade() {
        guard pageReady else { return }
        webView.evaluateJavaScript("window.notationBottomFade = \(bottomFade);")
    }

    deinit {
        watchdog?.cancel()
        if let motionObserver { NotificationCenter.default.removeObserver(motionObserver) }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        // An answer to an older request (one asked for again, or replaced): the newest request's answer is the one.
        let current = (body["gen"] as? Int).map { $0 == drawGen } ?? true
        switch type {
        case "drawing":
            // At work, on this request or on an older one it will finish first: either way the page is alive.
            if isDrawing { armWatchdog(Self.quietSeconds) }
            if Self.replacesDrawing, current, let (xml, zoom, floor) = lastLoad {
                // The page's first word about a request comes before the drawing, its second after it.
                if drawnGen != drawGen { drawnGen = drawGen } else {
                    Self.replacesDrawing = false
                    load(xml: xml, zoom: zoom, fitFloor: floor, fit: pendingFit)
                }
            }
        case "loaded":
            // An older drawing finished: the newest request comes next.
            guard current else { if isDrawing { armWatchdog(Self.answerSeconds) }; return }
            if Self.answersToLose > 0 { Self.answersToLose -= 1; return }
            disarmWatchdog()
            scoreLoaded = true
            isDrawing = false
            rememberFit(body)
            lastDrawing = ["drawings": body["drawings"] ?? 0, "zoom": body["zoom"] ?? 0, "predicted": body["predicted"] ?? false,
                           "drawMs": Int((Clock.nowUs - drawStartedUs) / 1000), "shownMs": body["shownMs"] ?? NSNull(),
                           "beforeSending": waitingToSend]
            recordShown(body)
            errorMessage = nil
            if let height = body["exampleHeight"] as? Int { onExampleHeight?(CGFloat(height)) }
            drawSignpost?.drawn()
            drawSignpost = nil
            let calls = queued
            queued = []
            for (script, arguments) in calls { run(script, arguments) }
        case "error":
            guard current else { if isDrawing { armWatchdog(Self.answerSeconds) }; return }
            disarmWatchdog()
            isDrawing = false
            drawSignpost?.failed(body["message"] as? String ?? "")
            drawSignpost = nil
            errorMessage = (body["message"] as? String).map { "This score could not be drawn: \($0)" } ?? "This score could not be drawn."
        case "measureTapped":
            if let measure = body["measure"] as? Int { onMeasureTapped?(measure) }
        default: break
        }
    }

    /// The cloud build only: how long after each drawing the page showed it, one line each in Documents, printed in the log.
    private func recordShown(_ body: [String: Any]) {
        guard let screen = LaunchScreen.requested, PerfProbe.shared == nil,
              let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let shown = (body["shownMs"] as? Int).map { "shown \($0) ms after drawn" } ?? "no frame came"
        let file = folder.appendingPathComponent("drawings.txt")
        // The launch's own words tell one picture from another of the same screen.
        let launch = ProcessInfo.processInfo.arguments.dropFirst().filter { $0 != "-uiScreen" && $0 != screen }.joined(separator: " ")
        let line = "\(screen) \(launch): \(shown), \((Clock.nowUs - drawStartedUs) / 1000) ms in all\n"
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (old + line).write(to: file, atomically: true, encoding: .utf8)
    }

    /// `done` is given only for calls timed in a performance run (`PerfProbe`). Those return a value,
    /// so the completion always has a result to report.
    private func run(_ script: String, _ arguments: [String: Any], done: (() -> Void)? = nil) {
        guard let done else {
            webView.callAsyncJavaScript(script, arguments: arguments, in: nil, in: .page, completionHandler: nil)
            return
        }
        webView.callAsyncJavaScript(script + " return 1;", arguments: arguments, in: nil, in: .page, completionHandler: { _ in done() })
    }

    private func call(_ script: String, _ arguments: [String: Any] = [:]) {
        if scoreLoaded { run(script, arguments) } else { queued.append((script, arguments)) }
    }

    /// `fitFloor`: when a line of music is taller than the view, draw it smaller, down to this zoom, so both staves of
    /// every line fit (an iPad held sideways). Nil keeps the zoom as given. `fit`: which score this is, so a fit found
    /// before (on this iPad, or shipped with the app) lets the page draw it once (audit finding 4).
    func load(xml: String, zoom: Double = 1.0, fitFloor: Double? = nil, fit: FitName? = nil) {
        pendingFit = fit
        scoreLoaded = false
        queued = []
        // A redraw (Music size, text size, hand guide) keeps the outline around the measure to work on,
        // and an easier version's grey notes, painted once as soon as the drawing is done.
        if !droppedKeys.isEmpty { queued.append(("window.notation.setDropped(keys);", ["keys": droppedKeys])) }
        if let outlined { queued.append(("window.notation.outline(m);", ["m": outlined])) }
        // Learn it by heart: a hidden bar must not come back with a new drawing.
        if !covered.isEmpty { queued.append(("window.notation.cover(bars, []);", ["bars": covered])) }
        if !moves.isEmpty { queued.append((Self.movesCall, Self.arguments(moves))) }
        if let here { queued.append(("window.notation.here(m, true);", ["m": here])) }
        if !isDrawing { isDrawing = true }
        // Try again after giving up: "Drawing the music…" again, not the message about the last try.
        if errorMessage?.hasPrefix(Self.notFinishedLine) == true { errorMessage = nil }
        lastLoad = (xml, zoom, fitFloor)
        drawRequest += 1
        drawResent = 0
        // Raised here too, not only when the request is sent 0.12 s later: the answer to the drawing this one replaces
        // must not count as this one's in between (it took "Drawing the music…" away over a page about to be cleared).
        drawGen += 1
        guard pageReady else {
            pendingXML = (xml, zoom, fitFloor)
            armWatchdog(Self.pageSeconds, scaled: false)
            return
        }
        armWatchdog(Self.answerSeconds)
        loadWork?.cancel()
        waitingToSend = true
        let work = DispatchWorkItem { [weak self] in self?.startLoad(xml: xml, zoom: zoom, fitFloor: fitFloor) }
        loadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    /// Draws the score; commands queued since `load` was called run once drawing finishes.
    private func startLoad(xml: String, zoom: Double, fitFloor: Double?) {
        waitingToSend = false
        drawSignpost = ScoreDrawSignpost()
        drawStartedUs = Clock.nowUs
        let name = fitFloor == nil ? nil : pendingFit
        if let name, let fitFloor { drawingFit = DrawingFit(name: name, asked: zoom, floor: fitFloor) } else { drawingFit = nil }
        var arguments: [String: Any] = ["xml": xml, "zoom": zoom]
        arguments["fit"] = fitFloor ?? NSNull()
        arguments["example"] = exampleFloor ?? NSNull()
        // The zoom fitted before in a window of exactly this size, and the hints for the first drawing in another one.
        let kept = name.map { NotationFits.remembered($0.key) } ?? NotationFits.Kept()
        let before = kept.fits.filter { $0.asked == zoom && $0.floor == fitFloor }
        arguments["before"] = before.isEmpty ? NSNull() as Any : before.map { ["width": $0.width, "height": $0.height, "zoom": $0.zoom] } as Any
        let hints = kept.drawings.map { ["width": $0.width, "zoom": $0.zoom, "tallest": $0.tallest] }
            + (name.map { NotationFits.shippedHints(for: $0.hints) } ?? [])
        arguments["hints"] = hints.isEmpty ? NSNull() as Any : hints as Any
        drawGen += 1
        arguments["gen"] = drawGen
        armWatchdog(Self.answerSeconds)
        if Self.losesRequests { return }
        // The page's script failed before it could answer (it was not there, say): as no answer, at once.
        let gen = drawGen, request = drawRequest
        webView.callAsyncJavaScript("window.notation.load(xml, zoom, fit, example, before, hints, gen);", arguments: arguments,
                                    in: nil, in: .page) { [weak self] result in
            guard case .failure(let error) = result, let self, gen == self.drawGen else { return }
            self.drawTimedOut(request, reason: error.localizedDescription)
        }
    }

    /// Keeps on this iPad (`NotationFits`) each drawing's zoom and tallest line, and, for a drawing shrunk to fit, the
    /// zoom it fitted at in this window. Only the newest load reports.
    private func rememberFit(_ body: [String: Any]) {
        defer { drawingFit = nil }
        guard let fit = drawingFit, let zoom = body["zoom"] as? Double,
              let width = body["width"] as? Double, let height = body["view"] as? Double else { return }
        let drawings = ((body["measured"] as? [[String: Any]]) ?? []).compactMap { d -> NotationFits.Drawing? in
            guard let z = d["zoom"] as? Double, let tallest = d["tallest"] as? Double, z > 0, tallest > 0 else { return nil }
            return NotationFits.Drawing(width: width, zoom: z, tallest: tallest)
        }
        let fitted = zoom < fit.asked ? NotationFits.Fit(width: width, height: height, asked: fit.asked, floor: fit.floor, zoom: zoom) : nil
        NotationFits.remember(fit: fitted, drawings: drawings, key: fit.name.key)
    }

    func setCurrent(_ keys: [String], scroll: Bool = true) {
        let script = "window.notation.setCurrent(keys, scroll);", arguments: [String: Any] = ["keys": keys, "scroll": scroll]
        if scoreLoaded, firstNote.isOpen, !keys.isEmpty { run(script, arguments, done: firstNote.noteShown()) } else { call(script, arguments) }
    }
    func mark(_ keys: [String], state: String) {
        guard !keys.isEmpty else { return }
        let script = "window.notation.mark(keys, state);", arguments: [String: Any] = ["keys": keys, "state": state]
        if scoreLoaded, let stamp = keyStampUs { run(script, arguments, done: PerfSignpost.keyRepaint(stampUs: stamp)) } else { call(script, arguments) }
    }
    /// Start was pressed: times how long until the first note to play is shown.
    func runStarted() { firstNote.begin() }
    /// Also removes the outline around the measure to work on, in the same call.
    func clearMarks() {
        outlined = nil
        call("window.notation.clearMarks(); window.notation.setCurrent([], false); window.notation.outline(-1);")
    }
    /// After a run: outlines the measure to work on (a measure index), or removes the outline for nil.
    func outlineMeasure(_ index: Int?) {
        outlined = index
        call("window.notation.outline(m);", ["m": index ?? -1])
    }
    /// The measure outlined now, so a redraw can put the outline back.
    private var outlined: Int?
    /// A lesson example (UX plan 5.7): drawn in the middle of its box, and smaller, down to this zoom, when the zoom
    /// asked for would put it on more lines. Set before `load`; nil on the practice screen.
    var exampleFloor: Double?
    /// Told how tall an example turned out, for a box that fits its music. Nil for every other drawing.
    var onExampleHeight: ((CGFloat) -> Void)?
    /// Notes an easier version leaves out, greyed after every load. Set before `load`; never changed during a run.
    var droppedKeys: [String] = []
    func clearDroppedNotes() {
        droppedKeys = []
        call("window.notation.setDropped([]);")
    }
    func setRange(first: Int, last: Int) { call("window.notation.setRange(first, last);", ["first": first, "last": last]) }
    func clearRange() { call("window.notation.setRange(null, null);") }
    /// Learn it by heart (docs/BY-HEART.md): the bars whose notes are off the page, and the bar being played. Never
    /// called on another screen, so an ordinary run does nothing for them.
    private var covered: [Int] = []
    private var here: Int?
    /// Takes the notes of these bars off the page and puts every other bar's back. `fading` ones fade, the rest go at once.
    func cover(_ bars: Set<Int>, fading: Set<Int>) {
        covered = bars.sorted()
        call("window.notation.cover(bars, fading);", ["bars": covered, "fading": fading.sorted()])
    }
    /// A soft edge around the bar being played, nil for none. `scroll`: bring its line into view, as the current note does.
    func markBar(_ index: Int?, scroll: Bool) {
        here = index
        call("window.notation.here(m, scroll);", ["m": index ?? -1, "scroll": scroll])
    }
    /// A small dashed arrow beside each hand's next move in the music (`HandMove`); none for an empty list. Called only when
    /// they change.
    func setMoves(_ new: [HandMove]) {
        guard new != moves else { return }
        moves = new
        call(Self.movesCall, Self.arguments(new))
    }
    private var moves: [HandMove] = []
    private static let movesCall = "window.notation.setMoves(keys, rights, ways);"
    private static func arguments(_ moves: [HandMove]) -> [String: Any] {
        ["keys": moves.map(\.matchKey), "rights": moves.map { $0.hand == .right }, "ways": moves.map(\.direction)]
    }
    func scrollToMeasure(_ index: Int) { call("window.notation.scrollToMeasure(m);", ["m": index]) }
}

/// Fits of the music to its window, so a score held sideways is drawn once, not two or three times (audit finding 4,
/// 16 December 2026). Every drawing the page makes of a score held to a fit tells its zoom and its tallest line, and
/// each fit the window's size and the zoom it ended at; this iPad keeps them (UserDefaults, a few hundred bytes a
/// score). The same window then draws at the zoom it fitted before; another one draws at the largest zoom whose line
/// is known to fit (a line's height depends on the window's width and the zoom, not its height). A song that comes with
/// the app and has not been drawn here yet uses `fit-hints.json`: its tallest line at each zoom in the 11-inch iPad's
/// width, measured in a browser (`tools/notation-test/test.js --write-hints`). The page checks every predicted zoom
/// fits, and draws again if it does not.
enum NotationFits {
    /// One drawing: the window's width, the zoom, and the tallest line as drawn.
    struct Drawing: Codable, Equatable { var width: Double; var zoom: Double; var tallest: Double }
    /// A fit: the window's size, the zoom asked for and the fit's floor, and the zoom the score was fitted to.
    struct Fit: Codable, Equatable { var width: Double; var height: Double; var asked: Double; var floor: Double; var zoom: Double }
    struct Kept: Codable, Equatable { var fits: [Fit] = []; var drawings: [Drawing] = [] }

    private static let defaultsKey = "notation.fits.1"
    /// Scores kept, the most recently drawn last: a few kilobytes in all.
    private static let keep = 60
    /// Saving waits for nothing on the main thread, and saves in order.
    private static let saving = DispatchQueue(label: "notation.fits.save", qos: .utility)

    private static var memory: [String: Kept] = {
        // `-uiForgetFits`: the cloud build's check of a first sideways drawing starts with nothing remembered.
        if ProcessInfo.processInfo.arguments.contains("-uiForgetFits") { UserDefaults.standard.removeObject(forKey: defaultsKey) }
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let saved = try? JSONDecoder().decode([String: Kept].self, from: data) else { return [:] }
        return saved
    }()
    private static var order: [String] = Array(memory.keys)

    static func remembered(_ key: String) -> Kept { memory[key] ?? Kept() }

    static func remember(fit: Fit?, drawings: [Drawing], key: String) {
        let old = memory[key]
        var kept = old ?? Kept()
        if let fit, !kept.fits.contains(fit) {
            kept.fits.removeAll { $0.width == fit.width && $0.height == fit.height && $0.asked == fit.asked && $0.floor == fit.floor }
            kept.fits = Array((kept.fits + [fit]).suffix(8))
        }
        for d in drawings where !kept.drawings.contains(d) {
            kept.drawings.removeAll { $0.width == d.width && $0.zoom == d.zoom }
            kept.drawings.append(d)
        }
        kept.drawings = Array(kept.drawings.suffix(24))
        if order.last != key {
            order.removeAll { $0 == key }
            order.append(key)
        }
        // Drawn again as before (the same window, the zoom it fitted at): nothing new to save.
        guard old == nil || old!.fits != kept.fits || old!.drawings != kept.drawings else { return }
        memory[key] = kept
        while order.count > keep { memory[order.removeFirst()] = nil }
        let snapshot = memory
        saving.async {
            if let data = try? JSONEncoder().encode(snapshot) { UserDefaults.standard.set(data, forKey: defaultsKey) }
        }
    }

    /// The drawings measured in a browser for the songs that come with the app (`fit-hints.json`: song, then
    /// [width, zoom, tallest line] for each drawing), by name.
    private static let shipped: [String: [[Double]]] = {
        guard let url = Bundle.main.url(forResource: "fit-hints", withExtension: "json", subdirectory: "notation")
                ?? Bundle.main.url(forResource: "fit-hints", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: [[Double]]].self, from: data) else { return [:] }
        return table
    }()

    /// The shipped drawings of the first of `names` that has them ("the-entertainer-chords", then "the-entertainer").
    static func shippedHints(for names: [String]) -> [[String: Double]] {
        for name in names {
            let hints = (shipped[name] ?? []).filter { $0.count == 3 }
            if !hints.isEmpty { return hints.map { ["width": $0[0], "zoom": $0[1], "tallest": $0[2]] } }
        }
        return []
    }
}

/// Avoids the web view keeping its controller alive for ever.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

struct NotationView: UIViewRepresentable {
    let controller: NotationController
    func makeUIView(context: Context) -> WKWebView { controller.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// A short piece of notation inside a lesson, drawn in the middle of its box (UX plan 5.7).
struct NotationSnippet: View {
    let xml: String
    var height: CGFloat = 190
    /// How much larger than a lesson example to draw: the rhythm-tapping screen has the page to itself.
    var scale: Double = 1
    var maximumZoom: Double?
    @StateObject private var controller = NotationController()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(xml: String, height: CGFloat = 190, scale: Double = 1, maximumZoom: Double? = nil) {
        self.xml = xml
        self.height = height
        self.scale = scale
        self.maximumZoom = maximumZoom
    }

    /// Lesson examples follow the iPad's text size. The practice screen uses the Music size setting as well.
    /// They are drawn larger than before 5.7, but shrink back, never below the old size (the floor), when the larger
    /// size would wrap them onto another line.
    private func draw(_ size: DynamicTypeSize) {
        let factor = NotationScale.factor(for: size)
        let cap = maximumZoom ?? 2.4
        let oldSize = min(0.9 * factor, 1.7, cap)
        controller.exampleFloor = oldSize
        controller.load(xml: xml, zoom: max(oldSize, min(1.3 * scale * factor, cap)))
    }

    var body: some View {
        NotationView(controller: controller)
            .frame(height: height * NotationScale.factor(for: dynamicTypeSize))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25)))
            .onAppear { draw(dynamicTypeSize) }
            .onChange(of: dynamicTypeSize) { _, size in draw(size) }
            .onChange(of: maximumZoom) { _, _ in draw(dynamicTypeSize) }
            .accessibilityLabel("Music notation example")
    }
}

/// Sheet-music zoom. Music stand is the usual size; the iPad's text-size setting scales it.
enum NotationScale {
    static func zoom(for size: MusicSize) -> Double {
        min(max(size.zoom * textFactor, 0.85), 2.35)
    }

    static var textFactor: Double {
        switch UIApplication.shared.preferredContentSizeCategory {
        case .extraSmall: return 0.92
        case .small: return 0.96
        case .medium, .large: return 1
        case .extraLarge: return 1.06
        case .extraExtraLarge: return 1.12
        case .extraExtraExtraLarge: return 1.18
        case .accessibilityMedium: return 1.24
        case .accessibilityLarge: return 1.3
        case .accessibilityExtraLarge: return 1.36
        case .accessibilityExtraExtraLarge: return 1.42
        case .accessibilityExtraExtraExtraLarge: return 1.48
        default: return 1
        }
    }

    static func factor(for type: DynamicTypeSize) -> Double {
        switch type {
        case .xSmall: return 0.92
        case .small: return 0.96
        case .medium, .large: return 1
        case .xLarge: return 1.06
        case .xxLarge: return 1.12
        case .xxxLarge: return 1.18
        case .accessibility1: return 1.24
        case .accessibility2: return 1.3
        case .accessibility3: return 1.36
        case .accessibility4: return 1.42
        case .accessibility5: return 1.48
        default: return 1
        }
    }
}
