import SwiftUI
import PianoCore

/// The first-run welcome: three short pages (what the app does, connect, where to start).
/// "Continue without the piano for now" is on every page, and every way out calls `done`, which marks the welcome as seen.
///
/// Speed: this view does not observe `AppModel`. Only the small views at the bottom of this file do,
/// so a key press redraws the key check and a few small views, not the whole page.
struct WelcomeView: View {
    let done: () -> Void
    @State private var page: Page
    @State private var forward = true
    @State private var showPlacement = false
    @AccessibilityFocusState private var headingFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(done: @escaping () -> Void) {
        self.done = done
        _page = State(initialValue: Page.launchPage)
    }

    enum Page: Int, CaseIterable {
        case about, connect, start

        /// Used in VoiceOver hints.
        var title: String {
            switch self {
            case .about: return "What the app does"
            case .connect: return "Connect your piano"
            case .start: return "Where to start"
            }
        }

        var name: String {
            switch self {
            case .about: return "about"
            case .connect: return "connect"
            case .start: return "start"
            }
        }

        /// `-uiWelcomePage connect` (or `start`) opens that page first, so the cloud build can take a screenshot of it.
        /// It has no effect in normal use.
        static var launchPage: Page {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-uiWelcomePage"), i + 1 < args.count else { return .about }
            return allCases.first { $0.name == args[i + 1] } ?? .about
        }
    }

    /// At the largest text sizes the buttons scroll with the page instead of staying pinned, so the text keeps the room.
    private var inlineFooter: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        pageBody(page)
                        if inlineFooter { footer.padding(.top, 12) }
                    }
                    .padding(28)
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                // A new page starts at the top.
                .id(page)
                .transition(pageTransition)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !inlineFooter {
                    footer
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .frame(maxWidth: 720)
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                        .overlay(alignment: .top) { Divider() }
                }
            }
            .navigationTitle("Welcome")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPlacement) { PlacementView() }
        }
        .interactiveDismissDisabled()
    }

    // MARK: Pages

    @ViewBuilder private func pageBody(_ page: Page) -> some View {
        switch page {
        case .about: aboutPage
        case .connect: connectPage
        case .start: startPage
        }
    }

    /// A picture and larger type, so the first page is not three lines on an empty screen (UX plan 5.7).
    private var aboutPage: some View {
        VStack(alignment: .leading, spacing: 26) {
            WelcomePicture(height: dynamicTypeSize.isAccessibilitySize ? 160 : 240)
            heading("Learn pieces step by step on your own piano.", large: true)
            VStack(alignment: .leading, spacing: 22) {
                aboutLine("Songs in small steps: one hand, then both, slowly, then up to speed.", "music.note.list")
                aboutLine("Theory is practised at the piano. Most answers are played, not typed.", "book")
                aboutLine("The app hears your keys and the pedal. It cannot see your hands, so finger numbers and the hand guide are only suggestions.", "ear")
            }
            .font(.title2)
        }
    }

    private func aboutLine(_ text: String, _ symbol: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.accentColor)
        }
    }

    private var connectPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Connect your piano")
            VStack(alignment: .leading, spacing: 12) {
                Text("Press any key")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                WelcomeKeyCheck()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button))
            Text("How to connect")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            WelcomeConnectionSteps()
        }
    }

    private var startPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Where to start")
            Text("A few questions about what you can already play suggest where to begin.")
                .font(.title3)
            Button { showPlacement = true } label: {
                Label("Find my starting point (about a minute)", systemImage: "scope")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            // The page's own step is the main button; the way out below is the plain one (UX plan 7.8).
            .buttonStyle(.borderedProminent)
            WelcomePlacementNote()
            Text("Or skip it and start with the first songs. You can find your starting point later in Settings.")
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
        }
    }

    private func heading(_ text: String, large: Bool = false) -> some View {
        Text(text)
            .font(large ? .serifTitle(.largeTitle) : .serifTitle(.title))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($headingFocused)
    }

    // MARK: Back, Next and the way out

    private var footer: some View {
        VStack(spacing: 12) {
            // The first layout that fits the width: one row, one row with a shorter page indicator, or a column.
            ViewThatFits(in: .horizontal) {
                navigationRow(compactIndicator: false)
                navigationRow(compactIndicator: true)
                VStack(spacing: 12) {
                    WelcomePageIndicator(current: page.rawValue + 1, count: Page.allCases.count, compact: false)
                    if next != nil { nextButton }
                    if previous != nil { backButton }
                }
            }
            WelcomeFinishButton(lastPage: next == nil, done: done)
        }
    }

    /// Back on the left, Next on the right. A button with nowhere to go is kept invisible so the indicator stays centred.
    private func navigationRow(compactIndicator: Bool) -> some View {
        HStack(spacing: 12) {
            backButton.opacity(previous == nil ? 0 : 1).accessibilityHidden(previous == nil)
            Spacer(minLength: 8)
            WelcomePageIndicator(current: page.rawValue + 1, count: Page.allCases.count, compact: compactIndicator)
            Spacer(minLength: 8)
            nextButton.opacity(next == nil ? 0 : 1).accessibilityHidden(next == nil)
        }
    }

    private var next: Page? { Page(rawValue: page.rawValue + 1) }
    private var previous: Page? { Page(rawValue: page.rawValue - 1) }

    private var backButton: some View {
        Button { if let previous { go(to: previous) } } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").accessibilityHidden(true)
                Text("Back")
            }
            .font(.headline)
            .frame(minWidth: 100, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(previous == nil)
        .accessibilityHint(Text(verbatim: previous.map { "Goes back to \($0.title)." } ?? ""))
    }

    private var nextButton: some View {
        Button { if let next { go(to: next) } } label: {
            HStack(spacing: 6) {
                Text("Next")
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .font(.headline)
            .frame(minWidth: 100, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .disabled(next == nil)
        .accessibilityHint(Text(verbatim: next.map { "Goes to \($0.title)." } ?? ""))
    }

    private var pageTransition: AnyTransition {
        // Reduce Motion: a plain fade instead of sliding.
        if reduceMotion { return .opacity }
        return .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                           removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private func go(to newPage: Page) {
        guard newPage != page else { return }
        forward = newPage.rawValue > page.rawValue
        headingFocused = false
        // Let the direction settle first, so the old page leaves on the correct side.
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.3)) { page = newPage }
            // VoiceOver starts reading the new page at its heading.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { headingFocused = true }
        }
    }
}

/// "Page 2 of 3" in words, with dots that differ by shape (filled or outlined), not only by colour.
/// Compact shows only "2 of 3", for a narrow window. VoiceOver always hears "Page 2 of 3".
private struct WelcomePageIndicator: View {
    let current: Int
    let count: Int
    let compact: Bool

    var body: some View {
        HStack(spacing: 10) {
            if !compact {
                HStack(spacing: 6) {
                    ForEach(1...max(count, 1), id: \.self) { i in
                        Image(systemName: i == current ? "circle.fill" : "circle")
                            .imageScale(.small)
                    }
                }
            }
            Text(verbatim: compact ? "\(current) of \(count)" : "Page \(current) of \(count)")
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current) of \(count)")
    }
}

/// The way out, on every page. It observes the app only to say "Start" once the piano is connected.
private struct WelcomeFinishButton: View {
    @EnvironmentObject private var app: AppModel
    let lastPage: Bool
    let done: () -> Void

    private var title: String {
        if !app.isPianoConnected { return "Continue without the piano for now" }
        return lastPage ? "Start" : "Skip to the songs"
    }

    /// Always the plain style: on the last page the main button is "Find my starting point" (UX plan 7.8), and on the
    /// others it is Next.
    var body: some View {
        Button { done() } label: { label }.buttonStyle(.bordered)
    }

    private var label: some View {
        Text(title)
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 48)
    }
}

/// The connection steps, shared with the Piano connection screen. A thin wrapper so the welcome itself need not observe the app.
private struct WelcomeConnectionSteps: View {
    @EnvironmentObject private var app: AppModel
    var body: some View { ConnectionSteps(midi: app.midi) }
}

/// Shown after the starting-point check has been saved.
private struct WelcomePlacementNote: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        if let placement = app.progress.placement {
            Label("Saved: start songs at level \(placement.startLevel). You can change this in Settings.", systemImage: "checkmark.circle")
                .font(.subheadline)
        }
    }
}

/// "Press any key": a small keyboard that lights the keys being held, and a line that says what was heard.
/// This is the only part of the welcome that watches the keys.
private struct WelcomeKeyCheck: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var keys: HeldKeys
    /// The last keys pressed. Kept after they are let go, so the line does not disappear.
    @State private var lastHeard: [Int] = []

    var body: some View {
        let held = keys.notes
        let range = Self.range(for: Array(held) + lastHeard)
        VStack(alignment: .leading, spacing: 12) {
            KeyboardView(lowest: range.lowerBound, highest: range.upperBound,
                         marks: Dictionary(uniqueKeysWithValues: held.map { ($0, KeyMark.correct) }))
                .frame(height: 90)
                .frame(maxWidth: 640)
                .allowsHitTesting(false)
                // The line below says the same in words.
                .accessibilityHidden(true)
            status
        }
        .onChange(of: keys.notes) { old, new in
            // Only a newly pressed key changes the line, not letting go.
            guard !new.subtracting(old).isEmpty else { return }
            let first = lastHeard.isEmpty
            lastHeard = new.sorted()
            if first { UIAccessibility.post(notification: .announcement, argument: Self.heardText(lastHeard)) }
        }
        .onChange(of: app.isPianoConnected) { _, connected in
            if !connected { lastHeard = [] }
        }
    }

    private var status: some View {
        let heard = !lastHeard.isEmpty
        let symbol = heard ? "checkmark.circle.fill" : (app.isPianoConnected ? "pianokeys" : "circle.dashed")
        // Not connected is an ordinary state, said in words: a grey dashed circle, not an orange one (UX plan 8.2).
        let tint: Color = heard ? Color.correct : (app.isPianoConnected ? .primary : Color.readableSecondary)
        let text = heard ? Self.heardText(lastHeard)
            : (app.isPianoConnected ? "Your piano is connected. Press any key."
               : "Not connected yet. Follow the steps below, then press any key.")
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).font(.headline).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Three octaves around middle C, widened to show any key played outside them.
    static func range(for notes: [Int]) -> ClosedRange<Int> {
        var low = 48, high = 83
        if let lowest = notes.min(), lowest < low { low = max(21, lowest - lowest % 12) }
        if let highest = notes.max(), highest > high { high = min(108, highest + 11 - highest % 12) }
        return low...high
    }

    static func heardText(_ notes: [Int]) -> String {
        guard !notes.isEmpty else { return "" }
        if notes.count > 4 { return "Heard \(notes.count) keys together. Your piano is connected." }
        let names = notes.map { $0 == 60 ? "middle C (C4)" : MIDINote.name($0) }
        let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        return "Heard \(list). Your piano is connected."
    }
}

/// The first welcome page's picture (UX plan 5.7): a staff with a rising chord, C E G C, over a keyboard with the same
/// four keys lit, in the app's blue. Drawn by the app, so there is no picture to license. Decoration only: VoiceOver
/// skips it, and it is never on screen during a run.
struct WelcomePicture: View {
    var height: CGFloat = 240

    /// Two octaves of white keys from C.
    private static let whiteKeys = 15
    /// The lit keys, as white-key indexes: C, E, G and the next C.
    private static let lit: Set<Int> = [0, 2, 4, 7]
    /// The same notes on a treble staff, in steps above its bottom line (E): C below the staff, E, G, C.
    private static let steps: [CGFloat] = [-2, 0, 2, 5]
    /// The app's accent blue (Assets AccentColor) and a darker shade of it.
    private static let top = Color(red: 0.157, green: 0.345, blue: 0.56)
    private static let bottom = Color(red: 0.11, green: 0.25, blue: 0.43)
    private static let litKey = Color(red: 0.62, green: 0.80, blue: 1.0)
    private static let blackKey = Color(red: 0.086, green: 0.106, blue: 0.176)

    var body: some View {
        Canvas { context, size in draw(&context, size) }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Self.top, Self.bottom], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        let pad: CGFloat = 24
        // The keys run off the bottom edge, as if the keyboard went on.
        let keysTop = size.height * 0.58
        let keyWidth = (size.width - 2 * pad) / CGFloat(Self.whiteKeys)
        for i in 0..<Self.whiteKeys {
            let rect = CGRect(x: pad + CGFloat(i) * keyWidth + 1.5, y: keysTop, width: keyWidth - 3, height: size.height - keysTop + 12)
            context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(Self.lit.contains(i) ? Self.litKey : .white))
        }
        // Black keys after C, D, F, G and A.
        let blackWidth = keyWidth * 0.58
        for i in 0..<(Self.whiteKeys - 1) where [0, 1, 3, 4, 5].contains(i % 7) {
            let rect = CGRect(x: pad + CGFloat(i + 1) * keyWidth - blackWidth / 2, y: keysTop,
                              width: blackWidth, height: (size.height - keysTop) * 0.6)
            context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Self.blackKey))
        }
        // Five staff lines above, with room below them for middle C's short line.
        let limit = keysTop - 22
        let space = min(16, (limit - pad) / 6)
        let bottomLine = limit - space * 1.2
        var lines = Path()
        for k in 0..<5 {
            let y = bottomLine - CGFloat(k) * space
            lines.move(to: CGPoint(x: pad, y: y))
            lines.addLine(to: CGPoint(x: size.width - pad, y: y))
        }
        context.stroke(lines, with: .color(.white.opacity(0.35)), lineWidth: 1.5)
        let headWidth = space * 1.35, headHeight = space * 0.95
        for (n, step) in Self.steps.enumerated() {
            let x = pad + (size.width - 2 * pad) * (0.3 + 0.14 * CGFloat(n))
            let y = bottomLine - step * space / 2
            if step <= -2 {
                var ledger = Path()
                ledger.move(to: CGPoint(x: x - space * 1.1, y: y))
                ledger.addLine(to: CGPoint(x: x + space * 1.1, y: y))
                context.stroke(ledger, with: .color(.white), lineWidth: 1.5)
            }
            var head = context
            head.translateBy(x: x, y: y)
            head.rotate(by: .degrees(-20))
            head.fill(Path(ellipseIn: CGRect(x: -headWidth / 2, y: -headHeight / 2, width: headWidth, height: headHeight)), with: .color(.white))
            // Stems up on the right below the middle line, down on the left from it.
            var stem = Path()
            if step < 4 {
                stem.move(to: CGPoint(x: x + headWidth / 2 - 1.2, y: y - space * 0.2))
                stem.addLine(to: CGPoint(x: x + headWidth / 2 - 1.2, y: y - space * 3.5))
            } else {
                stem.move(to: CGPoint(x: x - headWidth / 2 + 1.2, y: y + space * 0.2))
                stem.addLine(to: CGPoint(x: x - headWidth / 2 + 1.2, y: y + space * 3.5))
            }
            context.stroke(stem, with: .color(.white), lineWidth: 2)
        }
    }
}
