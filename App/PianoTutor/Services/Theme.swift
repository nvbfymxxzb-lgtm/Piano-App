import SwiftUI
import UIKit
import PianoCore

// The app's look in one place (docs/UX-PLAN.md, Phase 8.2): named colours, each with one job, the serif titles, the
// spacing and corner steps, and the one button family. Constants only: nothing here is worked out per note, and the
// music page's marks use the same colours (`COLORS` in Resources/notation/notation.js, `.pt-outline` in notation.html).

extension Color {
    /// Text (#1B2233). Second lines use `readableSecondary` (#545459, in CardStyle.swift).
    static let ink = Color(red: 0.106, green: 0.133, blue: 0.200)
    /// The page behind cards, and the practice screen's bands around the music: warm paper (#F6F4EF).
    static let paper = Color(red: 0.965, green: 0.957, blue: 0.937)
    /// A step darker than the paper: the neutral connection pill and quiet fills (#ECE9E2).
    static let paperDeep = Color(red: 0.925, green: 0.914, blue: 0.886)
    /// Only what can be tapped or is chosen (#28588F, the AccentColor asset; white on it is 7.3 : 1).
    static let brand = Color(red: 0.157, green: 0.345, blue: 0.561)
    /// A deeper shade of the brand blue (#1C406E): the far end of the Songs page's today card, as in the welcome picture.
    static let brandDeep = Color(red: 0.110, green: 0.251, blue: 0.431)
    /// Only the note and keys to play now, on the music and the keyboard (#1F64B5, 5.9 : 1 on white).
    static let now = Color(red: 0.122, green: 0.392, blue: 0.710)
    /// Right notes, a pass, a finished step, the piano connected (#2E7D32, 5.1 : 1 on white).
    static let correct = Color(red: 0.180, green: 0.490, blue: 0.196)
    /// Wrong notes only (#C62828).
    static let wrong = Color(red: 0.776, green: 0.157, blue: 0.157)
    /// Early, late, not yet (#B35A00, 4.8 : 1 on white).
    static let timing = Color(red: 0.702, green: 0.353, blue: 0.0)
    /// Celebration only (#F2C14E).
    static let gold = Color(red: 0.949, green: 0.757, blue: 0.306)
    /// The left hand and nothing else: its words, keys and finger numbers on every screen (plum #692854, 10.3 : 1 on white).
    static let leftHand = Color(red: 0.412, green: 0.157, blue: 0.329)
    /// The right hand and nothing else (teal #005F5B, 7.5 : 1 on white).
    static let rightHand = Color(red: 0, green: 0.373, blue: 0.357)

    /// The colour of whichever hand plays; ink for both hands together.
    static func hand(_ hand: HandSelection) -> Color {
        switch hand {
        case .left: return .leftHand
        case .right: return .rightHand
        case .both: return .ink
        }
    }
}

/// Spacing steps (points). New layouts use these; older ones move to them as each screen is reworked.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// Three corner sizes: chips, buttons, cards and sheets.
enum Corner {
    static let chip: CGFloat = 8
    static let button: CGFloat = 14
    static let card: CGFloat = 20
}

extension Font {
    /// Titles of songs, lessons and results, and the welcome's headline, in the iPad's serif (New York), bold, at a
    /// text style's size so it follows the iPad's text-size setting.
    static func serifTitle(_ style: Font.TextStyle) -> Font { .system(style, design: .serif).weight(.bold) }
}

/// The one button on the brand's blue (the Songs page's today card): white, its words in the brand blue (7.3 : 1).
struct OnBrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        return configuration.label
            .font(.headline)
            .foregroundStyle(Color.brand)
            .padding(.horizontal, Space.l + 4)
            .padding(.vertical, Space.s + 2)
            .frame(minHeight: 44)
            .background(Color.white.opacity(configuration.isPressed ? 0.82 : 1), in: shape)
            .contentShape(shape)
    }
}

/// The second button on the brand's blue ("Just carry on"): its words in white inside a light outline.
struct OutlineOnBrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        return configuration.label
            .font(.headline)
            .foregroundStyle(Color.white)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s + 2)
            .frame(minHeight: 44)
            .background(Color.white.opacity(configuration.isPressed ? 0.18 : 0), in: shape)
            .overlay(shape.stroke(Color.white.opacity(0.6), lineWidth: 1.5))
            .contentShape(shape)
    }
}

extension View {
    /// The one filled button of a screen (Start, Next step, Continue): the app's blue.
    func primaryButton() -> some View {
        buttonStyle(.borderedProminent).tint(Color.brand)
    }

    /// Every other button: the app's blue on a pale blue.
    func secondaryButton() -> some View {
        buttonStyle(.bordered).tint(Color.brand)
    }

    /// The app's look for a whole tree of views (the root, and each sheet that is not inside it): the app's blue as the
    /// tint, so bordered buttons get the pale blue fill and switches turn blue, and one corner size for buttons.
    func appLook() -> some View {
        tint(Color.brand)
            .buttonBorderShape(.roundedRectangle(radius: Corner.button))
    }

    /// A list or scroll page on the warm paper instead of the system's grey.
    func paperPage() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.paper)
    }
}

/// Large screen titles ("Songs", "Theory", "Progress", "Settings") in the iPad's serif, bold, as in the brochure. Set
/// once at launch, at the size the iPad's text setting gives a large title then (a change of text size while the app
/// runs applies from the next launch). Inline titles keep the system font.
enum NavigationTitleLook {
    static func apply() {
        let base = UIFont.preferredFont(forTextStyle: .largeTitle)
        guard let serif = base.fontDescriptor.withDesign(.serif),
              let bold = serif.withSymbolicTraits(.traitBold) else { return }
        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: UIFont(descriptor: bold, size: 0),
            .foregroundColor: UIColor(Color.ink),
        ]
    }
}
