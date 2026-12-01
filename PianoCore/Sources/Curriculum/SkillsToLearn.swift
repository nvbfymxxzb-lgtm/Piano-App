import Foundation

/// A skill a song uses that the learner has not secured yet, with a lesson for it (UX plan 1.4).
public struct SkillToLearn: Hashable, Sendable, Identifiable {
    public var skill: Skill
    public var lesson: Lesson
    /// True when the skill has some progress ("Learning"), false when it is not started.
    public var started: Bool
    public var id: String { skill.id }
}

extension ContentPack {
    /// The song's skills that are not yet Secure on the Progress screen, in the song's order, each with a lesson that
    /// teaches it: the first such lesson not yet finished, else the first. Skills with no lesson are left out.
    public func skillsToLearn(in song: SongEntry, progress: AppProgress) -> [SkillToLearn] {
        let all = lessons
        var seen: Set<String> = []
        var out: [SkillToLearn] = []
        for id in song.skillIds where seen.insert(id).inserted {
            guard let skill = skill(id) else { continue }
            let state = progress.skills[id]
            if state?.isSecure == true { continue }
            let teaching = all.filter { $0.skillIds.contains(id) }
            guard let lesson = teaching.first(where: { !(progress.lessons[$0.id]?.completed ?? false) }) ?? teaching.first else { continue }
            out.append(SkillToLearn(skill: skill, lesson: lesson, started: state != nil))
        }
        return out
    }
}
