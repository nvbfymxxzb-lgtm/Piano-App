import SwiftUI
import PianoCore

/// The colour and picture for a lesson's track (docs/UX-PLAN.md 6.3): teal for At the piano, plum for Music theory,
/// apart from the four song styles' colours. Dark enough that the white picture on them passes contrast.
struct LessonTrackLook {
    let color: Color
    let symbol: String

    init(_ track: Track?) {
        switch track {
        case .pianoTechnique: color = Color(red: 0.05, green: 0.40, blue: 0.50); symbol = "pianokeys"
        case .musicTheory: color = Color(red: 0.45, green: 0.22, blue: 0.50); symbol = "book.closed.fill"
        case nil: color = Color(red: 0.38, green: 0.41, blue: 0.46); symbol = "book"
        }
    }
}

/// A lesson's picture in its heading: the track's colour and picture, and a tick in a white disc once the lesson is
/// finished (the heading also says "Finished" in words). Plain shapes drawn by SwiftUI, like the song covers.
struct LessonCover: View {
    let track: Track?
    let done: Bool
    let size: CGFloat

    init(track: Track?, done: Bool, size: CGFloat) {
        self.track = track
        self.done = done
        self.size = size
    }

    var body: some View {
        let look = LessonTrackLook(track)
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        ZStack {
            shape.fill(look.color)
            Image(systemName: look.symbol)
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
            LessonCover(track: place?.track, done: done, size: stacked ? 64 : 88)
            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title)
                    .font(.largeTitle.weight(.bold))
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
