import Foundation
import MusicModel

/// The drawn hands' pictures, kept for reuse and worked out ahead of time.
///
/// A picture takes about half a millisecond to work out (`HandPicture` fits a real hand's pose to the keys), several
/// times that in an unoptimised build such as the app run from Xcode or the cloud speed check, and a run can need a
/// new one on every note. That is too much for the screen's main thread while the music plays (speed budget,
/// `docs/UX-PLAN.md`). So as soon as the keyboard's size is known, `prepare` works out every picture the passage will
/// need on another thread, in the order they come, and during a run the screen only looks them up (`picture`).
///
/// Safe to use from any thread.
public final class HandPictureCache: @unchecked Sendable {
    /// The keyboard a picture is drawn for: where its lowest white key starts, the keys' size, and the strip below them.
    public struct Geometry: Hashable, Sendable {
        public var lowestWhite: Double
        public var whiteWidth: Double
        public var keyHeight: Double
        public var rest: Double

        public init(lowestWhite: Double, whiteWidth: Double, keyHeight: Double, rest: Double) {
            self.lowestWhite = lowestWhite
            self.whiteWidth = whiteWidth
            self.keyHeight = keyHeight
            self.rest = rest
        }
    }

    private struct Key: Hashable {
        var hand: Hand
        var positions: [Double]
        /// The fingers that play nothing: they pull the hand toward their places only a little, so they change the
        /// picture wherever they are.
        var resting: Set<Int>
        /// The line between the hands, when the other is near: the hand keeps to its side of it.
        var room: Double?
        init(_ shape: HandShape) {
            hand = shape.hand
            positions = shape.positions
            resting = shape.resting
            room = shape.room
        }
    }

    /// More than the longest piece needs on one keyboard (Clair de Lune, whole: 410 shapes); past it the pictures are
    /// dropped and worked out again. A picture is about 7 KB, so at most about 7 MB.
    static let most = 1000

    private let lock = NSLock()
    private var geometry: Geometry?
    private var kept: [Key: HandPicture] = [:]
    /// Raised by each `prepare` and each change of keyboard, so an earlier `prepare` still running stops.
    private var generation = 0

    /// For the tests only: called after each picture a `prepare` works out, with how many that `prepare` has worked
    /// out so far, outside the lock. Lets a test hold an older `prepare` part way while a newer one starts.
    var afterEachPrepared: ((Int) -> Void)?

    public init() {}

    /// How many pictures are kept.
    public var count: Int { locked { kept.count } }

    /// The picture for `shape` on this keyboard: the one kept, or worked out now (on the caller's thread) and kept.
    public func picture(for shape: HandShape, in geometry: Geometry) -> HandPicture {
        let key = Key(shape)
        if let picture = locked({ () -> HandPicture? in
            use(geometry)
            return kept[key]
        }) {
            return picture
        }
        let picture = Self.draw(shape, in: geometry)
        locked { keep(picture, as: key, in: geometry) }
        return picture
    }

    /// Works out, one at a time and in order, the pictures of `shapes` not kept yet. Stops early when a later `prepare`
    /// starts or the keyboard changes. Call it off the main thread: a long piece takes a few hundred milliseconds.
    public func prepare(_ shapes: [HandShape], in geometry: Geometry) {
        let mine = locked { () -> Int in
            use(geometry)
            generation += 1
            return generation
        }
        var made = 0
        for shape in shapes {
            let key = Key(shape)
            let wanted = locked { generation == mine && kept[key] == nil }
            if !wanted {
                if locked({ generation != mine }) { return }
                continue
            }
            let picture = Self.draw(shape, in: geometry)
            locked { keep(picture, as: key, in: geometry) }
            made += 1
            afterEachPrepared?(made)
        }
    }

    // MARK: - Inside the lock

    /// A different keyboard: the pictures kept are for the old one.
    private func use(_ geometry: Geometry) {
        guard geometry != self.geometry else { return }
        self.geometry = geometry
        kept = [:]
        generation += 1
    }

    private func keep(_ picture: HandPicture, as key: Key, in geometry: Geometry) {
        guard geometry == self.geometry else { return }
        if kept.count >= Self.most { kept = [:] }
        kept[key] = picture
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private static func draw(_ shape: HandShape, in g: Geometry) -> HandPicture {
        HandPicture(hand: shape.hand, positions: shape.positions, lowestWhite: g.lowestWhite, whiteWidth: g.whiteWidth,
                    keyHeight: g.keyHeight, rest: g.rest, resting: shape.resting, room: shape.room)
    }
}
