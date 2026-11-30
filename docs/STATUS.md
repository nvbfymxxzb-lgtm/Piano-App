# Status

Replace the words in each section when they change. Do not add a new log underneath.

## Current goal

The owner tries pull request #6 on the iPad, then decides whether to merge it. Do not merge it before that.

## Last completed steps

- #1 Hand guide, Full level, and draft finger numbers.
- #2 Easier screens, and a Music size control for the staff.
- #3 Tap a measure to go back in the song.
- #4 Eight Jewish songs.
- #5 Seven original rock and metal pieces.
- #6 Those five branches combined, fingerings reviewed, cloud build green. Not merged.

## Open blockers and questions

The review in `docs/TEACHER-AUDIT.md` is not a teacher's sign-off. Still open:

- Converted pieces (Clair de Lune, Träumerei, Turkish March, The Entertainer, Morning Prayer, Old French Song, March of the Wooden Soldiers): keep this draft, or use a printed edition's fingers?
- Repeated notes: one finger, or a planned change of finger?
- Amazing Grace: hop the pinky to the high D, or stretch?
- Eliyahu HaNavi: one hand shape both times through?
- Adon Olam and Hevenu Shalom: fewer moves, or keep the leaps?
- Shalom Aleichem and Dust and Diesel: thumb on a black key, or retake?
- Minuet: mark the short quarters in the score, or leave it as words?
- Canon in D: thumb on both notes, or the small cross?
- Ember Hymn and Iron Hooves: the mild fourths between neighbouring fingers.
- Chords have no finger numbers, so a chord-only left hand has no dashed box.

Claude's branch `claude/piano-tutor` moved from `c48b1d5` to `fef5048` on 2026-11-30 at 04:19 UTC ("Add five more public-domain pieces and a running plan"). A read-only check shows `fef5048` is already inside PR #6. This branch was started from that commit, not from `c48b1d5`. Merging `fef5048` in again would not conflict, and it would not change `docs/WORKING-PLAN.md`, the song files, or anything else. Not merged. The owner decides.

## Key decisions

- No microphone. The app uses the piano keys, not the room.
- Public domain only. No copyrighted song written out from memory.
- Cursor uses its own branch and a pull request, and does not merge until the owner says so.
- Never change Claude's branches, and never edit files Claude is working on.

## Who owns what

- Cursor: branches named `cursor/`, including `cursor/combined-install` (pull request #6).
- Claude: `claude/piano-tutor`.

## Exact next action

The owner installs `cursor/combined-install`, runs it on the iPad from Xcode, and says whether to merge pull request #6. Leave `fef5048` where it is.
