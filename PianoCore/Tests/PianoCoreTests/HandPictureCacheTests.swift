import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The drawn hands worked out ahead of a run (`HandPictureCache`), so the screen only looks them up while it plays.
final class HandPictureCacheTests: XCTestCase {
    let geometry = HandPictureCache.Geometry(lowestWhite: HandShape.centre(of: 36) - 0.5, whiteWidth: 37, keyHeight: 130, rest: 46)

    private func prepared(_ id: String) throws -> HandGuide.Prepared {
        let song = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == id })
        return HandGuide.Prepared(attacks: song.score.timeline(passage: song.score.wholePassage).attacks)
    }

    /// What tells two pictures apart: the hand, the places, and the fingers that play nothing.
    static func pictureKey(_ shape: HandShape) -> [Double] {
        // The line between the hands (`HandShape.room`) changes the picture too.
        [shape.hand == .right ? 1 : 0] + shape.positions + shape.resting.sorted().map { 10 + Double($0) } + [shape.room ?? -1000]
    }

    private func direct(_ shape: HandShape, _ g: HandPictureCache.Geometry) -> HandPicture {
        HandPicture(hand: shape.hand, positions: shape.positions, lowestWhite: g.lowestWhite, whiteWidth: g.whiteWidth,
                    keyHeight: g.keyHeight, rest: g.rest, resting: shape.resting, room: shape.room)
    }

    /// Every shape the run shows, at every note, is in the list worked out ahead, and the list has each shape once.
    func testThePassageListHasEveryShapeTheRunShows() throws {
        for id in ["ode-to-joy", "clair-de-lune", "the-entertainer"] {
            let guide = try prepared(id)
            let all = Set(guide.allShapes)
            XCTAssertEqual(all.count, guide.allShapes.count, "\(id): each shape once")
            let times = Set(guide.shapeTable.right.times + guide.shapeTable.left.times + [guide.openingUs])
            var shown = 0
            for time in times {
                for shape in guide.shapes(atUs: time) {
                    XCTAssertTrue(all.contains(shape), "\(id) at \(time): \(shape.positions)")
                    shown += 1
                }
            }
            XCTAssertGreaterThan(shown, 10, id)
        }
    }

    /// The list starts with the shapes the passage opens with, so the first ones worked out are the first ones needed.
    func testThePassageListStartsWithTheOpeningShapes() throws {
        let guide = try prepared("clair-de-lune")
        let opening = guide.shapes(atUs: guide.openingUs)
        XCTAssertFalse(opening.isEmpty)
        for shape in opening {
            let index = try XCTUnwrap(guide.allShapes.firstIndex(of: shape))
            XCTAssertLessThan(index, 2)
        }
    }

    /// A picture from the cache is the picture drawn directly; once worked out ahead, nothing is worked out again.
    func testPreparedPicturesAreTheDirectOnes() throws {
        let guide = try prepared("ode-to-joy")
        let cache = HandPictureCache()
        cache.prepare(guide.allShapes, in: geometry)
        let unique = Set(guide.allShapes.map(Self.pictureKey)).count
        XCTAssertEqual(cache.count, unique)
        for shape in guide.allShapes {
            XCTAssertEqual(cache.picture(for: shape, in: geometry), direct(shape, geometry))
        }
        XCTAssertEqual(cache.count, unique, "looking up added nothing")
    }

    /// A different keyboard (the iPad turned, Split View) drops the old pictures: they would be the wrong size.
    func testAnotherKeyboardStartsAfresh() throws {
        let guide = try prepared("ode-to-joy")
        let cache = HandPictureCache()
        cache.prepare(guide.allShapes, in: geometry)
        XCTAssertGreaterThan(cache.count, 1)
        var smaller = geometry
        smaller.whiteWidth = 30
        smaller.keyHeight = 96
        let shape = guide.allShapes[0]
        XCTAssertEqual(cache.picture(for: shape, in: smaller), direct(shape, smaller))
        XCTAssertEqual(cache.count, 1)
    }

    /// Worked out on another thread while the screen looks pictures up: every answer is still the right picture.
    func testPreparingWhileLookingUp() throws {
        let guide = try prepared("clair-de-lune")
        let shapes = guide.allShapes
        let cache = HandPictureCache()
        let done = expectation(description: "prepared")
        DispatchQueue.global(qos: .utility).async {
            cache.prepare(shapes, in: self.geometry)
            done.fulfill()
        }
        for shape in shapes.reversed().prefix(40) {
            XCTAssertEqual(cache.picture(for: shape, in: geometry), direct(shape, geometry))
        }
        wait(for: [done], timeout: 120)
        let unique = Set(shapes.map(Self.pictureKey)).count
        XCTAssertEqual(cache.count, unique)
    }

    /// A newer request stops an older one still running: only the newer passage's pictures are worked out after it.
    func testANewerPrepareStopsAnOlderOne() throws {
        let long = try prepared("clair-de-lune").allShapes
        let short = try prepared("ode-to-joy").allShapes
        let cache = HandPictureCache()
        // The older request is held after its tenth picture, so it is certainly part way through when the newer one
        // starts (letting the threads race made the test fail on a slow machine: the older one could finish first).
        let partWay = DispatchSemaphore(value: 0)
        let goOn = DispatchSemaphore(value: 0)
        let held = NSLock()
        var holding = true
        cache.afterEachPrepared = { made in
            held.lock()
            let hold = holding && made == 10
            if hold { holding = false }
            held.unlock()
            guard hold else { return }
            partWay.signal()
            goOn.wait()
        }
        let done = expectation(description: "older stopped")
        DispatchQueue.global(qos: .utility).async {
            cache.prepare(long, in: self.geometry)
            done.fulfill()
        }
        partWay.wait()
        cache.prepare(short, in: geometry)
        goOn.signal()
        wait(for: [done], timeout: 120)
        for shape in short { XCTAssertEqual(cache.picture(for: shape, in: geometry), direct(shape, geometry)) }
        // Counted with the cache's own key (the line between the hands and the resting fingers change a picture too):
        // a coarser key undercounted the pictures both passages need, so even a request that stopped could seem not to.
        let all = Set((long + short).map(Self.pictureKey)).count
        XCTAssertLessThan(cache.count, all, "the older request stopped before working out all of its pictures")
        // Exactly: the older request's ten pictures, and the newer passage's.
        XCTAssertLessThanOrEqual(cache.count, 10 + Set(short.map(Self.pictureKey)).count,
                                 "the older request worked out nothing after the newer one started")
    }
}
