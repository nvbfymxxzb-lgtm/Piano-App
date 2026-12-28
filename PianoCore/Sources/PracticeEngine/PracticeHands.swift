import Foundation
import MusicModel

/// A frame is built when the group changes. The entire chord stays still as its keys are pressed one by one.
public struct PracticeHands: Equatable, Sendable {
    public struct Target: Equatable, Sendable {
        public let hand: Hand
        public let midi: Int
        public let finger: Int?
    }

    public struct Part: Equatable, Sendable {
        public let hand: Hand
        public let thumb: Int
        public let targets: [Target]
        public let asset: String?

        public var imageURL: URL? {
            guard let asset else { return nil }
            return PracticeHands.resource(asset)
        }

        /// Where the picture has its fingertips, thumb first, on the scale of `HandShape.centre`; nil without a picture.
        public var tips: [Double]? {
            PracticeHands.tips(hand: hand, thumb: thumb, targets: targets).map { tips in (1...5).map { tips[$0] } }
        }
    }

    private static let indexURL = Bundle.module.url(forResource: "index", withExtension: "json", subdirectory: "HandPoses")

    static func resource(_ name: String) -> URL? {
        indexURL?.deletingLastPathComponent().appendingPathComponent(name + ".png")
    }

    public let parts: [Part]
    public let cues: [HandCueLine]
    public static let empty = PracticeHands(parts: [], cues: [])

    /// The same picture with nothing said about it: after the last notes.
    public var withoutCues: PracticeHands { PracticeHands(parts: parts, cues: []) }

    /// The same moment with less shown (docs/THE-APP-LEADS.md, "Help on the keys"): `bare` hands without their keys and
    /// numbers, `gone` ones not at all.
    public func showing(bare: Set<Hand>, gone: Set<Hand>) -> PracticeHands {
        guard !bare.isEmpty || !gone.isEmpty else { return self }
        return PracticeHands(parts: parts.compactMap { part in
            if gone.contains(part.hand) { return nil }
            guard bare.contains(part.hand), !part.targets.isEmpty else { return part }
            return Part(hand: part.hand, thumb: part.thumb, targets: [], asset: Self.art(hand: part.hand, thumb: part.thumb, targets: [])?.name)
        }, cues: cues.filter { !gone.contains($0.hand) })
    }

    private init(parts: [Part], cues: [HandCueLine]) {
        self.parts = parts
        self.cues = cues
    }

    public init(shapes: [HandShape], due: [ExpectedAttack], cues: [HandCueLine],
                chordNumbers: @autoclosure () -> [String: Int] = [:]) {
        var parts: [Part] = []
        for hand in [Hand.left, .right] {
            let shape = shapes.first { $0.hand == hand }
            let place = cues.first { $0.hand == hand && !$0.handGoesAhead }?.place
            let targets = due.isEmpty ? [] : Self.targets(hand: hand, due: due[...], shape: shape, chordNumbers: chordNumbers())
            guard shape != nil || !targets.isEmpty else { continue }
            let thumb = place?.thumbMidi ?? shape.map(HandPlaces.thumbKey) ?? targets[0].midi
            let art = Self.art(hand: hand, thumb: thumb, targets: targets)
            parts.append(Part(hand: hand, thumb: thumb, targets: targets, asset: art?.name))
        }
        self.parts = parts
        self.cues = cues
    }

    /// One hand's keys among `due`, each once, with the number shown on it.
    static func targets(hand: Hand, due: ArraySlice<ExpectedAttack>, shape: @autoclosure () -> HandShape?, chordNumbers: [String: Int]) -> [Target] {
        var targets: [Target] = []
        for i in due.indices where due[i].hand == hand && !targets.contains(where: { $0.midi == due[i].midi }) {
            // The number the music shows: the written one, or the chord's (`ChordFingers`). A note of a chord with
            // neither has no number anywhere. A note by itself with neither (an imported file's, drawn as it came)
            // takes the finger the guide put on its key.
            var finger = due[i].finger ?? chordNumbers[due[i].noteId]
            if finger == nil, !due.contains(where: { $0.hand == hand && $0.midi != due[i].midi }) {
                finger = shape()?.keys.firstIndex(of: due[i].midi).map { $0 + 1 }
            }
            targets.append(Target(hand: hand, midi: due[i].midi, finger: finger))
        }
        return targets
    }

    /// Poses are portable between songs and octaves. Offsets are measured in half white keys from the thumb.
    /// A missing or unplayable pose always uses the exact key map. Never stretch an image to make it fit.
    static func art(hand: Hand, thumb: Int, targets: [Target]) -> (name: String, pose: Pose)? {
        artKey(hand: hand, thumb: thumb, targets: targets).flatMap { poseArt[$0] }
    }

    private static func artKey(hand: Hand, thumb: Int, targets: [Target]) -> Int? {
        var key = artKey(black: HandPlaces.isBlack(thumb), left: hand == .left)
        let origin = HandShape.centre(of: thumb)
        for target in targets {
            guard let f = target.finger, (1...5).contains(f) else { return nil }
            let dx = (HandShape.centre(of: target.midi) - origin) * (hand == .left ? -2 : 2)
            guard put(Int(dx.rounded()), on: f, in: &key) else { return nil }
        }
        return key
    }

    /// A pose's name as one number, to look it up without spelling the name out: seven bits for each finger (0: idle),
    /// then the thumb's kind of key and the hand.
    private static func artKey(black: Bool, left: Bool) -> Int { (black ? 1 << 35 : 0) | (left ? 1 << 36 : 0) }
    /// False when the finger has a key already, or one no pose reaches.
    private static func put(_ offset: Int, on finger: Int, in key: inout Int) -> Bool {
        let shift = 7 * (finger - 1)
        guard abs(offset) < 60, (key >> shift) & 127 == 0 else { return false }
        key |= (offset + 64) << shift
        return true
    }
    private static let poseArt: [Int: (name: String, pose: Pose)] = {
        var out: [Int: (name: String, pose: Pose)] = [:]
        for (name, pose) in poses {
            let parts = name.dropLast().split(separator: "_")
            var key = artKey(black: parts.first == "B", left: name.hasSuffix("L"))
            guard parts.count == 6,
                  (1...5).allSatisfy({ f in parts[f] == "x" || Int(parts[f]).map { put($0, on: f, in: &key) } == true }) else { continue }
            out[key] = (name, pose)
        }
        return out
    }()

    /// Where a picture has its fingertips, by finger (1 to 5), on the scale of `HandShape.centre`.
    typealias Tips = SIMD8<Double>

    /// The fingertips of the picture of a hand on these keys; nil when there is none.
    static func tips(hand: Hand, thumb: Int, targets: [Target]) -> Tips? {
        guard let key = artKey(hand: hand, thumb: thumb, targets: targets), let across = poseTips[key] else { return nil }
        return HandShape.centre(of: thumb) + (hand == .left ? -1 : 1) * across
    }
    private static let poseTips: [Int: Tips] = poseArt.mapValues { art in
        var tips = Tips()
        for f in 1...5 { tips[f] = art.pose.tips[f - 1][0] }
        return tips
    }

    /// Whether there is a picture of a hand on these keys (key → finger), with the thumb on its own key or, when it
    /// plays none, resting anywhere it could be.
    static func hasPicture(_ fingers: [Int: Int], hand: Hand) -> Bool {
        guard let nearest = fingers.min(by: { $0.value < $1.value }) else { return true }
        let targets = fingers.map { Target(hand: hand, midi: $0.key, finger: $0.value) }
        let thumbs = nearest.value == 1 ? [nearest.key] : (0...16).map { nearest.key + (hand == .right ? -$0 : $0) }
        return thumbs.contains { art(hand: hand, thumb: $0, targets: targets) != nil }
    }

    struct Pose: Decodable, Sendable {
        let x, y, width, height: Double
        let tips: [[Double]]
    }

    static let poses: [String: Pose] = {
        guard let url = indexURL,
              let data = try? Data(contentsOf: url),
              let index = try? JSONDecoder().decode([String: Pose].self, from: data) else { return [:] }
        return index.filter { $0.value.tips.count == 5 && $0.value.tips.allSatisfy { $0.count == 2 } }
    }()

    public struct Picture: Equatable, Sendable {
        public let part: Part
        public let x, y, width, height: Double
    }

    public struct Key: Equatable, Sendable {
        public let midi: Int
        public var targets: [Target]
        public let x: Double
        public var y: Double
        public let diameter: Double
    }

    public struct Layout: Equatable, Sendable {
        public let pictures: [Picture]
        public let keys: [Key]
        public let blackHeight: Double
    }

    /// The same coordinate system is used by the key painter, the hand textures and the number badges.
    /// Key depth is fixed for a keyboard size. Only whole hands translate, at one uniform scale.
    public func layout(lowest: Int, whiteWidth w: Double, keyHeight h: Double, inspecting: Hand? = nil) -> Layout {
        let black = h * 0.52
        let origin = HandShape.centre(of: lowest) - 0.5
        func x(_ pitch: Int) -> Double { (HandShape.centre(of: pitch) - origin) * w }
        let diameter = min(25, w * 0.91, h * 0.24)
        var pictures: [Picture] = []
        var keys: [Key] = []
        var mapOnly = false
        for part in parts where inspecting == nil || inspecting == part.hand {
            let pose = part.asset.flatMap { Self.poses[$0] }
            // Keep all active pads inside the exposed key surface, allowing the hand to move in for black keys.
            var lower = -Double.infinity, upper = Double.infinity
            for target in part.targets {
                guard let pose, let f = target.finger else { mapOnly = true; continue }
                let depth = pose.tips[f-1][1] * w
                let dark = HandPlaces.isBlack(target.midi)
                lower = max(lower, depth + (dark ? diameter * 0.62 : black + 1))
                upper = min(upper, depth + (dark ? black - 1 : h - 1))
            }
            // Give the palm room on a shallow strip. Leave room above a raised finger on black-key octaves.
            let top = pose.map { -$0.y * w + 1 } ?? 0
            let baseline = max(lower, min(max(top, h - w * 0.58), upper))
            if let pose, lower <= upper {
                pictures.append(Picture(part: part, x: x(part.thumb) + pose.x * w, y: baseline + pose.y * w,
                                        width: pose.width * w, height: pose.height * w))
            } else if !part.targets.isEmpty {
                mapOnly = true
            }
            for target in part.targets {
                if let index = keys.firstIndex(where: { $0.midi == target.midi }) {
                    keys[index].targets.append(target)
                    mapOnly = true
                    continue
                }
                let dark = HandPlaces.isBlack(target.midi)
                let top = dark ? 0 : black, bottom = dark ? black : h
                var y = (top + bottom) * 0.5
                if let pose, let f = target.finger {
                    let pad = baseline - pose.tips[f-1][1] * w
                    y = max(top + diameter * 0.5, min(bottom - diameter * 0.5, pad - diameter * 0.68))
                }
                keys.append(Key(midi: target.midi, targets: [target], x: x(target.midi), y: y, diameter: diameter))
            }
        }
        if pictures.count == 2 {
            let a = pictures[0], b = pictures[1]
            if a.x + a.width + 1 > b.x && b.x + b.width + 1 > a.x {
                // Let the playing hand take priority over an idle hand, including a rest at a crossing.
                if a.part.targets.isEmpty { pictures.removeFirst() }
                else if b.part.targets.isEmpty { pictures.removeLast() }
                else { mapOnly = true }
            }
        }
        if mapOnly {
            pictures = []
            for i in keys.indices {
                keys[i].y = (HandPlaces.isBlack(keys[i].midi) ? black : h + black) * 0.5
            }
        }
        return Layout(pictures: pictures, keys: keys, blackHeight: black)
    }
}

extension PracticeHands {
    /// Keep the keyboard stable for the passage. For a short loop add context on either side so the hands
    /// still fit vertically at the same scale as the keys. Leave the actual score and grading range alone.
    public static func keyboard(_ range: ClosedRange<Int>, width: Double, height: Double, detail: Bool = false) -> ClosedRange<Int> {
        var low = range.lowerBound, high = range.upperBound
        if HandPlaces.isBlack(low) { low -= 1 }
        if HandPlaces.isBlack(high) { high += 1 }
        // The detail sheet has room for the wrist. Leave five white keys of depth below the keys there.
        let count = width / max(1, height * (detail ? 0.20 : 0.248))
        var left = true
        while HandShape.centre(of: high) - HandShape.centre(of: low) + 1 < count, low > 21 || high < 108 {
            if (left && low > 21) || high >= 108 {
                low -= 1
                if HandPlaces.isBlack(low) { low -= 1 }
            } else {
                high += 1
                if HandPlaces.isBlack(high) { high += 1 }
            }
            left.toggle()
        }
        return low...high
    }
}
