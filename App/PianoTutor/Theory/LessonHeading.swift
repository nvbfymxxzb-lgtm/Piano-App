import SwiftUI
import PianoCore

/// The colour and picture for a lesson's track (docs/UX-PLAN.md 6.3): olive for At the piano, walnut brown for Music
/// theory, apart from the four song styles' colours and from the hands' plum and teal. Dark enough that the white picture on them passes contrast.
struct LessonTrackLook {
    let color: Color
    let symbol: String

    init(_ track: Track?) {
        switch track {
        case .pianoTechnique: color = Color(red: 0.38, green: 0.37, blue: 0.12); symbol = "pianokeys"
        case .musicTheory: color = Color(red: 0.44, green: 0.28, blue: 0.20); symbol = "book.closed.fill"
        case nil: color = Color(red: 0.38, green: 0.41, blue: 0.46); symbol = "book"
        }
    }
}

extension LessonTrackLook {
    /// Each unit's own picture (UX plan 8.8), by the unit's title, so the cards of a track no longer all show the same
    /// keyboard; the track's picture for a unit not listed here.
    static func symbol(unitTitle: String?, track: Track?) -> String {
        let symbols = ["Reading and rhythm basics": "music.quarternote.3", "Setting up": "hand.raised",
                       "Hand positions and moving the hand": "arrow.left.and.right", "Scales and fingering": "chart.bar.fill",
                       "Chords on the keyboard": "pianokeys", "Touch, balance and pedal": "hand.tap",
                       "Playing from chord symbols": "textformat", "Rhythm and meter": "metronome", "Intervals": "ruler",
                       "Keys": "key.fill", "Chords": "square.stack.3d.up"]
        return unitTitle.flatMap { symbols[$0] } ?? LessonTrackLook(track).symbol
    }
}

/// A lesson's picture in its heading: the track's colour and its unit's picture, and a tick in a white disc once the
/// lesson is finished (the heading also says "Finished" in words). Plain shapes drawn by SwiftUI, like the song covers.
struct LessonCover: View {
    let track: Track?
    let done: Bool
    let size: CGFloat
    /// The unit's picture; the track's when nil.
    let symbol: String?

    init(track: Track?, done: Bool, size: CGFloat, symbol: String? = nil) {
        self.track = track
        self.done = done
        self.size = size
        self.symbol = symbol
    }

    var body: some View {
        let look = LessonTrackLook(track)
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        ZStack {
            shape.fill(look.color)
            Image(systemName: symbol ?? look.symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Color.white)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.15, weight: .heavy))
                    .foregroundStyle(look.color)
                    .frame(width: size * 0.3, height: size * 0.3)
                    .background(Circle().fill(Color.white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(size * 0.07)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}

/// The top of a lesson page, like the song page's header: the track's picture, the title, where the lesson sits
/// ("Lesson 2 of 3 in Reading and rhythm basics"), then the track, the minutes and "Finished" once done.
/// It is the first thing in the lesson's text column, so the text below lines up with it.
/// With the largest text sizes the picture goes above the title, smaller, so the title keeps the full width.
struct LessonHeading: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let lesson: Lesson
    let place: LessonPlace?
    let done: Bool

    init(lesson: Lesson, place: LessonPlace?, done: Bool) {
        self.lesson = lesson
        self.place = place
        self.done = done
    }

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
        let parts: [String?] = [place?.track.tabTitle, "\(lesson.minutes) min", done ? "Finished" : nil]
        let facts = parts.compactMap { $0 }.joined(separator: " · ")
        layout {
            LessonCover(track: place?.track, done: done, size: stacked ? 64 : 88,
                        symbol: LessonTrackLook.symbol(unitTitle: place?.unitTitle, track: place?.track))
            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title)
                    .font(.serifTitle(.largeTitle))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Group {
                    if let place { Text(place.line).font(.title3) }
                    Text(facts).font(.subheadline)
                }
                .foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
