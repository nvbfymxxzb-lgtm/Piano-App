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
    /// The zoom a score was drawn at after shrinking to fit its window (an iPad held sideways), per window size, kept
    /// while the app runs: drawing the same score again in a window of the same size (opening the piece again, turning
    /// the iPad back) starts at that zoom, one drawing instead of two to five (UX plan 6.5). The page checks it fits.
    private struct FitKey: Hashable { let xml: Int; let zoom: Double; let floor: Double }
    private static var fitted: [FitKey: [[String: Double]]] = [:]
    /// The fit of the drawing in progress, recorded once the page reports it drawn.
    private var drawingFit: FitKey?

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
        loadWork?.cancel()
        pageReady = false
        scoreLoaded = false
        if let (xml, zoom, fit) = lastLoad { load(xml: xml, zoom: zoom, fitFloor: fit) }
        webView.reload()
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
        if let motionObserver { NotificationCenter.default.removeObserver(motionObserver) }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "loaded":
            scoreLoaded = true
            isDrawing = false
            rememberFit(body)
            errorMessage = nil
            drawSignpost?.drawn()
            drawSignpost = nil
            let calls = queued
            queued = []
            for (script, arguments) in calls { run(script, arguments) }
        case "error":
            isDrawing = false
            drawSignpost?.failed(body["message"] as? String ?? "")
            drawSignpost = nil
            errorMessage = (body["message"] as? String).map { "This score could not be drawn: \($0)" } ?? "This score could not be drawn."
        case "measureTapped":
            if let measure = body["measure"] as? Int { onMeasureTapped?(measure) }
        default: break
        }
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
    /// every line fit (an iPad held sideways). Nil keeps the zoom as given.
    func load(xml: String, zoom: Double = 1.0, fitFloor: Double? = nil) {
        scoreLoaded = false
        queued = []
        // A redraw (Music size, text size, hand guide) keeps the outline around the measure to work on,
        // and an easier version's grey notes, painted once as soon as the drawing is done.
        if !droppedKeys.isEmpty { queued.append(("window.notation.setDropped(keys);", ["keys": droppedKeys])) }
        if let outlined { queued.append(("window.notation.outline(m);", ["m": outlined])) }
        if !isDrawing { isDrawing = true }
        lastLoad = (xml, zoom, fitFloor)
        guard pageReady else { pendingXML = (xml, zoom, fitFloor); return }
        loadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.startLoad(xml: xml, zoom: zoom, fitFloor: fitFloor) }
        loadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    /// Draws the score; commands queued since `load` was called run once drawing finishes.
    private func startLoad(xml: String, zoom: Double, fitFloor: Double?) {
        drawSignpost = ScoreDrawSignpost()
        let key = fitFloor.map { FitKey(xml: xml.hashValue, zoom: zoom, floor: $0) }
        drawingFit = key
        var arguments: [String: Any] = ["xml": xml, "zoom": zoom]
        arguments["fit"] = fitFloor ?? NSNull()
        arguments["example"] = exampleFloor ?? NSNull()
        arguments["before"] = key.flatMap { Self.fitted[$0] } ?? NSNull()
        run("window.notation.load(xml, zoom, fit, example, before);", arguments)
    }

    /// A drawing shrunk to fit: keep its zoom for this window size (`fitted`). Only the newest load reports.
    private func rememberFit(_ body: [String: Any]) {
        defer { drawingFit = nil }
        guard let key = drawingFit, let zoom = body["zoom"] as? Double, zoom < key.zoom,
              let width = body["width"] as? Double, let height = body["view"] as? Double else { return }
        var sizes = (Self.fitted[key] ?? []).filter { $0["width"] != width || $0["height"] != height }
        sizes.append(["width": width, "height": height, "zoom": zoom])
        if Self.fitted[key] == nil, Self.fitted.count >= 60 { Self.fitted.removeAll() }
        Self.fitted[key] = sizes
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
    /// Notes an easier version leaves out, greyed after every load. Set before `load`; never changed during a run.
    var droppedKeys: [String] = []
    func setRange(first: Int, last: Int) { call("window.notation.setRange(first, last);", ["first": first, "last": last]) }
    func clearRange() { call("window.notation.setRange(null, null);") }
    func scrollToMeasure(_ index: Int) { call("window.notation.scrollToMeasure(m);", ["m": index]) }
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
    @StateObject private var controller = NotationController()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(xml: String, height: CGFloat = 190, scale: Double = 1) { self.xml = xml; self.height = height; self.scale = scale }

    /// Lesson examples follow the iPad's text size. The practice screen uses the Music size setting as well.
    /// They are drawn larger than before 5.7, but shrink back, never below the old size (the floor), when the larger
    /// size would wrap them onto another line.
    private func draw(_ size: DynamicTypeSize) {
        let factor = NotationScale.factor(for: size)
        let oldSize = min(0.9 * factor, 1.7)
        controller.exampleFloor = oldSize
        controller.load(xml: xml, zoom: max(oldSize, min(1.3 * scale * factor, 2.4)))
    }

    var body: some View {
        NotationView(controller: controller)
            .frame(height: height * NotationScale.factor(for: dynamicTypeSize))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25)))
            .onAppear { draw(dynamicTypeSize) }
            .onChange(of: dynamicTypeSize) { _, size in draw(size) }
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
