import SwiftUI
import PianoCore

/// The offer before a step-up song (docs/UX-PLAN.md, "Learn the hard parts first"): shown once per song, when Start is
/// pressed on a song above the player's level whose steps are not started (`HardParts.offerBeforeStarting`). Either
/// answer marks it offered (`AppProgress.markHardPartsOffered`), so it does not come again for that song. The owner
/// left the choice of offering it to the app (15 December 2026); "Skip: play the song" starts the song as Start always has.
struct HardPartsOfferSheet: View {
    let song: SongEntry
    let plan: HardPartsPlan
    /// The hardest level among songs with a finished step; nil when none has one yet.
    let playedLevel: Int?
    /// The placement's starting level, when the player answered the placement questions.
    let startLevel: Int?
    let learn: () -> Void
    let skip: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("A step up").font(.serifTitle(.largeTitle)).accessibilityAddTraits(.isHeader)
                Text(levelLine).font(.body)
                Text("You could learn its \(HardPartsWords.count(plan.parts.count, "hard part").lowercased()) first, each one on its own, then put them back together. About \(plan.minutes) minutes in all, a part at a time.")
                    .font(.body)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(plan.parts.enumerated()), id: \.element.id) { i, part in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(Color.readableSecondary)
                                .frame(width: 26, height: 26)
                                .background(Color.paperDeep, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            Text(part.title).font(.body)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
                VStack(spacing: 12) {
                    Button(action: learn) {
                        Text("Learn the hard parts first").font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .primaryButton()
                    .controlSize(.large)
                    Button(action: skip) {
                        Text("Skip: play the song").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .secondaryButton()
                    .controlSize(.large)
                }
                Text("This is offered once for this song. The hard parts stay on the song page.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
            }
            .padding(Space.xxl)
        }
        .appLook()
        .presentationDetents([.large])
    }

    /// Why this is a step up, in what is known: the songs played, else the starting point, else the song's level.
    private var levelLine: String {
        if let playedLevel { return "\(song.title) is level \(song.level). The songs you have played go up to level \(playedLevel)." }
        if let startLevel { return "\(song.title) is level \(song.level). Your starting point is level \(startLevel)." }
        return "\(song.title) is level \(song.level), one of the harder pieces."
    }
}
