import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand-position hints say what the drawn hands show (the owner, 14 December 2026, "make sure they're synced
/// up"): at every moment notes start, in every song and every song's warm-up, both hands and each hand alone, the
/// hint's thumb key (`HandPlaces.place(_:atUs:)`) is the key under the drawn thumb (`HandPlaces.thumbKey`), and a
/// hint's change starts exactly where the drawn thumb's key changes.
final class HandHintAgreesTests: XCTestCase {
    func testTheHintsSayWhatTheDrawnHandsShow() {
        var moments = 0, differ: [String] = []
        for song in ContentPack.loadBundled().songs {
            for (piece, name) in [(song, song.id), (WarmUp.entry(for: song), "warm-up of \(song.id)")] {
                let timeline = piece.score.timeline(passage: piece.score.wholePassage)
                for selection in [HandSelection.both, .right, .left] {
                    let attacks = timeline.attacks(for: selection)
                    let guide = HandGuide.Prepared(attacks: attacks)
                    let places = HandPlaces(attacks: attacks, guide: guide)
                    let starts = Set(places.all.map { "\($0.hand)\($0.timeUs)" })
                    var last: [Hand: Int] = [:]
                    for t in Set(attacks.map(\.timeUs)).sorted() {
                        for shape in guide.shapes(atUs: t) where attacks.contains(where: { $0.timeUs == t && $0.hand == shape.hand }) {
                            guard let place = places.place(shape.hand, atUs: t) else { continue }
                            moments += 1
                            let drawn = HandPlaces.thumbKey(shape)
                            let bar = (attacks.first { $0.timeUs == t }?.measureIndex ?? 0) + 1
                            if drawn != place.thumbMidi {
                                differ.append("\(name) \(selection) bar \(bar) \(shape.hand): hint thumb \(MIDINote.name(place.thumbMidi)), drawn \(MIDINote.name(drawn))")
                            }
                            if let before = last[shape.hand], before != drawn, !starts.contains("\(shape.hand)\(t)") {
                                differ.append("\(name) \(selection) bar \(bar) \(shape.hand): the drawn thumb moved, the hint has no change")
                            }
                            last[shape.hand] = drawn
                        }
                    }
                }
            }
        }
        print("Hint thumb vs drawn thumb: \(differ.count) of \(moments) differ")
        for d in differ.prefix(20) { print("DIFFER \(d)") }
        XCTAssertGreaterThan(moments, 30_000)
        XCTAssertEqual(differ.count, 0, "\(differ.prefix(5))")
    }
}
