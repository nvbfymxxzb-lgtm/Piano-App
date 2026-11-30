# Status

Replace the text in each section when it changes. Don't add a log underneath. Last updated 30 November 2026.

## Where the code is

- `main` holds everything built so far: all five Cursor feature branches, Claude's converted pieces, and the audit fixes 1–6. Pull requests #1–#7 are closed. The nine older `claude/...` and `cursor/...` branches are fully contained in `main` and can be deleted from GitHub's Branches page (this session's access can't delete branches). Keep `ci-screenshots` for the cloud build.
- Core tests: 277 pass on Linux; 14 damaged-file probes, 0 crashes. Cloud build of `4b51d97`: iPad build, every scripted run and screenshots passed; the macOS core-test job was cancelled by GitHub (no Mac runner free), not by a failure.

## Exact next action

1. The owner installs the app from `main` on the iPad (Xcode, ⌘R).
2. Plays The Entertainer, In time, with Hand guide set to Full, and says whether the music draws and scrolls smoothly.
3. Works through `docs/PIANO-SESSION.md` with the Roland FRP-1.

## Open questions for a teacher (details in `docs/TEACHER-AUDIT.md`)

- Converted pieces: keep the draft fingers, or use a printed edition's?
- Repeated notes: one finger, or a planned change of finger?
- Amazing Grace: hop the pinky to the high D, or stretch?
- Eliyahu HaNavi: one hand shape both times through?
- Adon Olam and Hevenu Shalom: fewer moves, or keep the leaps?
- Shalom Aleichem and Dust and Diesel: thumb on a black key, or retake?
- Minuet: mark the short quarters in the score, or leave it as words?
- Canon in D: thumb on both notes, or the small cross?
- Ember Hymn and Iron Hooves: the mild fourths between neighbouring fingers.

## Known issues

- Cloud build: the scripted run `rhythm-pedal-held` once saved no result (build of `0bc3ad0`, a docs-only change; the same code passed before and after). Probably a timing flake in the simulator. Watch for it; if it repeats, look at that script's wait time.
- Chords have no finger numbers, so a left hand of only chords shows no dashed hand box.
- Nothing has been tried on the real piano or checked by a teacher.

## Wishlist (owner's order)

0. **Hand guide.** Off / Light / Full built. Fingerings are unchecked drafts. Next: a teacher's answers to the questions above.
1. **Recognisable music.** 33 songs (see `docs/SONGS.md`). Next candidates from Mutopia, public domain only: more Tchaikovsky *Album for the Young*, more Schumann *Kinderszenen*, Joplin rags, Grieg, Debussy *Arabesques*. *In the Hall of the Mountain King* is parked: Mutopia's MIDI doesn't match the printed rhythm.
2. **Original rock and metal pieces.** Seven built. A musician's check is still to do.

## Key decisions

- No microphone: the app listens to the piano's keys over MIDI.
- Public domain or original music only.
- Pushing is allowed without asking. `main` is the one complete version; merged branches are deleted.

## Who owns what

Claude leads from 30 November (the owner's other assistant is out of usage until next week). Any other agent: claim a task here before starting it, so two agents don't edit the same file.
