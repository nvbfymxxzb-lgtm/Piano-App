import XCTest
@testable import PracticeEngine
import MusicModel
import Curriculum

final class PracticeHandsTests: XCTestCase {
    func testEverySongAndWarmUp() throws {
        var frames = 0, drawings = 0, shared = 0, unassigned = 0, failures: [String] = []
        let songs = ContentPack.loadBundled().songs
        let study = ["ode-to-joy 1.1", "maple-leaf-rag 2.3", "clair-de-lune 5.1",
                     "rondo-alla-turca 127.2", "minuet-in-g 6.5", "minuet-in-g 7.1"]
        // Hands that lie over one another, and whether the one behind is faint.
        let crossings = ["traumerei 2.2": false, "clair-de-lune 64.5": false, "clair-de-lune 65.5": true, "ode-to-joy 12.3": false]
        var faint = Set<String>(), offKey: [String: Int] = [:], nearest = Set<String>()
        var verified = Set<String>()
        for song in songs {
            for piece in [song, WarmUp.entry(for: song)] {
                let score = piece.score
                let timeline = score.timeline(passage: score.wholePassage)
                let range = KeyboardRange.forPassage(score, firstMeasure: 0, lastMeasure: score.measures.count - 1)
                for size in HandSize.allCases {
                    let numbers = ChordFingers.suggested(for: score, size: size)
                    for selection in HandSelection.allCases {
                        let attacks = timeline.attacks(for: selection)
                        let guide = HandGuide.Prepared(attacks: attacks, handSize: size)
                        let places = HandPlaces(attacks: attacks, handSize: size, guide: guide, level: piece.hintLevel)
                        let captions = HandCaptions(attacks: attacks, places: places, guide: guide, level: piece.hintLevel,
                                                    barStartsUs: timeline.measureStartsUs)
                        let groups = DueNow.groups(attacks)
                        var counts: [Int: Int] = [:]
                        for (i, group) in groups.enumerated() {
                            let due = group.attacks
                            let shapes = guide.shapes(atUs: group.timeUs)
                            let cues = captions.lines(atUs: group.timeUs, nextAtUs: i+1 < groups.count ? groups[i+1].timeUs : nil)
                            let frame = PracticeHands(shapes: shapes, due: due, cues: cues, chordNumbers: numbers)
                            let bar = due[0].measureIndex + 1
                            counts[bar, default: 0] += 1
                            let moment = "\(piece.id) \(bar).\(counts[bar]!)"
                            func problem(_ why: String) {
                                if failures.count < 10 { failures.append("\(moment) \(size) \(selection) \(why)") }
                            }
                            for part in frame.parts {
                                if let cue = cues.first(where: { $0.hand == part.hand && !$0.handGoesAhead }),
                                   cue.place.thumbMidi != part.thumb { problem("thumb hint") }
                                let source = shapes.first { $0.hand == part.hand }
                                for key in part.targets {
                                    if let f = source?.keys.firstIndex(of: key.midi), key.finger != f+1 { problem("changed finger") }
                                    if key.finger == nil { unassigned += 1 }
                                }
                            }
                            for (width, height) in [(1168.0, 96.0), (808.0, 116.0)] {
                                let keys = PracticeHands.keyboard(range, width: width, height: height)
                                let first = HandShape.centre(of: keys.lowerBound)
                                let w = width / (HandShape.centre(of: keys.upperBound) - first + 1)
                                let layout = frame.layout(lowest: keys.lowerBound, whiteWidth: w, keyHeight: height)
                                if size == .average, selection == .both, study.contains(moment) || crossings[moment] != nil {
                                    verified.insert(moment)
                                    if study.contains(moment) && layout.pictures.count != 2 { problem("lost a hand") }
                                    if let one = crossings[moment] {
                                        if layout.pictures.contains(where: \.isFaint) != one { problem("faint in a crossing") }
                                        for side in [Hand.left, .right] {
                                            let detail = frame.layout(lowest: keys.lowerBound, whiteWidth: 28,
                                                                      keyHeight: 145, inspecting: side)
                                            if detail.pictures.count != 1 || detail.keys.flatMap(\.targets).contains(where: { $0.hand != side }) {
                                                problem("missing detail")
                                            }
                                        }
                                    }
                                }
                                frames += 1
                                // A hand never vanishes (owner, 28 December 2026): every part has its picture, the
                                // hand that plays on top.
                                if layout.pictures.count != frame.parts.count { problem("a hand is missing") } else { drawings += 1 }
                                if layout.pictures.count == 2 {
                                    let (behind, front) = (layout.pictures[0], layout.pictures[1])
                                    if behind.part.targets.count > front.part.targets.count { problem("the resting hand lies on top") }
                                    if front.isFaint { problem("the playing hand is faint") }
                                    if behind.isFaint {
                                        faint.insert(moment)
                                        if frame.parts[0].tips!.max()! - frame.parts[1].tips!.min()! <= PracticeHands.interlocked { problem("faint apart") }
                                    }
                                } else if layout.pictures.contains(where: \.isFaint) { problem("one hand alone is faint") }
                                for note in due {
                                    guard let key = layout.keys.first(where: { $0.midi == note.midi }),
                                          let target = key.targets.first(where: { $0.hand == note.hand }) else {
                                        problem("missing key"); continue
                                    }
                                    if target.finger == nil, note.finger != nil || numbers[note.noteId] != nil {
                                        problem("missing written finger")
                                    }
                                    if key.targets.count > 1 { shared += 1 }
                                    let centre = (HandShape.centre(of: note.midi) - first + 0.5) * w
                                    let black = HandPlaces.isBlack(note.midi)
                                    if abs(key.x-centre) > 0.01 || key.x < 0 || key.x > width ||
                                        key.y < (black ? 0 : layout.blackHeight) || key.y > (black ? layout.blackHeight : height) {
                                        problem("badge outside key")
                                    }
                                    if let pic = layout.pictures.first(where: { $0.part.hand == note.hand }),
                                       let name = pic.part.asset, let pose = PracticeHands.poses[name], let f = target.finger {
                                        let tip = pose.tips[f-1]
                                        let x = pic.x + ((note.hand == .left ? -tip[0] : tip[0]) - pose.x) * w
                                        let y = pic.y - (pose.y + tip[1]) * w
                                        if abs(x-centre) > w * PracticeHands.onKey {
                                            // No picture has this finger there: the nearest is drawn, the number is on the key.
                                            offKey["\(name) finger \(f)", default: 0] += 1
                                            nearest.insert(moment)
                                        } else if y < (black ? 0 : height * 0.039) || y > (black ? layout.blackHeight : height) {
                                            problem("finger off key \(name)")
                                        }
                                    }
                                }
                                for (i, key) in layout.keys.enumerated() {
                                    for other in layout.keys.dropFirst(i+1) where abs(key.x-other.x) < key.diameter &&
                                        abs(key.y-other.y) + 0.001 < key.diameter { problem("badges collide") }
                                }
                            }
                        }
                    }
                }
            }
        }
        print("Practice hands: \(songs.count) songs and warm-ups, \(frames) layouts, \(drawings) illustrated, \(shared) shared assignments, \(unassigned) unnumbered.")
        XCTAssertEqual(verified, Set(study + crossings.keys))
        XCTAssertGreaterThan(frames, 100000)
        print("The hand behind is faint in \(faint.count) moments. A finger beside its key in \(nearest.count): \(nearest.sorted()) \(offKey)")
        XCTAssertLessThan(faint.count, 100)
        // Reaches no picture shows well. A new song that asks for another shape: make its picture (tools/hand-pictures/bend.py).
        XCTAssertLessThanOrEqual(nearest.count, 11, "\(nearest.sorted()) \(offKey.keys.sorted())")
        XCTAssertTrue(failures.isEmpty, "\(failures)")
    }

    func testAllRendersArePackaged() throws {
        XCTAssertGreaterThan(PracticeHands.poses.count, 400)
        for (name, pose) in PracticeHands.poses {
            // Spacing is measured after projection, including the idle fingers, in units of a white key.
            for (i, pad) in pose.tips.enumerated() {
                for other in pose.tips.dropFirst(i + 1) {
                    XCTAssertGreaterThanOrEqual(hypot(pad[0] - other[0], pad[1] - other[1]), pose.added == true ? 0.65 : 0.75, name)
                }
            }
            let url = try XCTUnwrap(PracticeHands.resource(name))
            let header = try Data(contentsOf: url).prefix(24)
            XCTAssertEqual(header.count, 24)
            func value(_ offset: Int) -> Int {
                header[offset..<(offset+4)].reduce(0) { ($0 << 8) + Int($1) }
            }
            XCTAssertEqual(value(16), Int(pose.width * 32))
            XCTAssertEqual(value(20), Int(pose.height * 32))
        }
    }
}
