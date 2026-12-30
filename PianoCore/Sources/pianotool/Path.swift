import Foundation
import Curriculum

/// `pianotool path [-coming]`: every line of the one path (docs/technique/ONE-PATH.md), as a learner reads it who takes the lessons in order.
/// `-coming` adds the lessons and warm-ups that are still being made, by their draft titles.
enum Path {
    static func run(_ args: [String], pack: ContentPack) throws {
        let touch = try TouchPack.load().lessons
        let path = OnePath(pack: pack, touch: touch, coming: args.contains("-coming"))
        func title(_ id: String) -> String { pack.lesson(id)?.title ?? OnePath.coming[.lesson(id)].map { $0 + " (being made)" } ?? id }

        print("AT THE END OF EACH LESSON\n")
        var finished: Set<OnePath.Stop> = []
        for stage in OnePath.stages {
            print("--- \(stage.name) ---\n")
            for step in path.steps where stage.steps.contains(where: { $0.lesson == step.lesson }) {
                print(title(step.lesson))
                // One line at a time: each thing tried makes room for the next.
                var tried = finished
                while let line = path.line(after: step.lesson, tried: tried.contains) {
                    print("    \(line)")
                    guard let stop = path.next(after: step.lesson, tried: tried.contains) else { break }
                    if case .lesson = stop { break }
                    tried.insert(stop)
                }
                finished.insert(.lesson(step.lesson))
                print("")
            }
        }
        print("ON EACH TOUCH LESSON\n")
        for t in touch { print("\(t.title)\n    \(path.lesson(of: t.kind).map(path.line(from:)) ?? "no line")\n") }
        print("UNDER EACH WARM-UP\n")
        for r in WarmUpRung.all { print("\(r.number). \(r.title)\n    \(path.lesson(of: r).map(path.line(from:)) ?? "no line yet: its lesson is being made")\n") }
        guard args.contains("-coming") else { return }
        for n in OnePath.comingWarmUps {
            guard let from = path.steps.first(where: { $0.warmUps.contains(n) })?.lesson else { continue }
            print("\(n). \(OnePath.coming[.warmUp(n)] ?? "") (being made)\n    \(path.line(from: from))\n")
        }
    }
}
