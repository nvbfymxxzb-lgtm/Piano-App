# Status

Replace each section when it changes. Last updated 6 December 2026.

## Where the code is

- **Fingering (December 6, on `main`, `8e3441a`):** built from the owner's research guide (corrected version) and the research it cites. Details in `docs/FINGERING.md`; song notes in `docs/TEACHER-AUDIT.md`.
  - Finger numbers: `tools/draft_fingerings.py` now uses Parncutt et al.'s 1997 model (span table and twelve rules) with a level policy. Levels 1–3: five-finger positions, one finger on a repeated note, no thumb on a black key. All hand-made overrides are removed. The search remembers the last two fingers and is checked against trying every fingering (`tools/test_draft_fingerings.py`, also in the cloud build).
  - A left-hand bass note under a chord (waltz, stride, Gymnopédie) takes finger 5; the cloud build's Gymnopédie screenshot had shown the thumb on the bass.
  - Chord fingers for the drawn hand come from the same span table (`FingeringRules.swift`): 1 3 5 / 5 3 1 and the usual inversions in every key. They replace the old width rule.
  - Students: new lesson p2.5 "Choosing fingers" (seven rules, each tied to a song), left-hand inversion fingers in p3.2, and a fingering line in the hint box (where the hand moves, thumb passes, a chord's fingers the first time). Setting renamed "Show the hint box (chords and fingering) while practising".
  - Tests: every song passes the hard rules (`FingeringRulesTests`). `FingeringLockTests` keeps every song's finger numbers in `Fixtures/fingering-lock.txt`, so a change has to be made on purpose.
  - Also on this branch, merged to `main` earlier: the drawn thumb bends at a joint and joins the hand (`358d1b8`).
  - Checked on Linux: 384 core tests, the search check, and the notation browser test on every song. Cloud build of `8e3441a` passed: core tests, iPad build, scripted runs, screenshots (`04` and `37` show the fingering line in the hint box; `46` the Gymnopédie bass on finger 5) and the speed check (verdict passed; medians: The Entertainer 52 stutters over 50 ms, key to screen p95 65.6 ms; Clair de Lune 15 and 76.3 ms; more stutters than the `b7ba61c` build, within the baseline; the only app change is the hint box's fingering line, worked out once per song). All automated and teacher-unchecked. Not yet tried on the iPad.

- **Fingering follow-ups (December 6, on `main`):**
  - Hint box moved from over the music's lower right corner (it hid the last bar) to a fixed strip under the music. The music no longer changes size for it.
  - Lesson P3.4 shows the C major two-octave arpeggio fingering (right 1 2 3 1 2 3 5, left 5 4 2 1 4 2 1).
  - Scale check: `tools/test_scale_runs.py` (in the cloud build) fails if a song has a scale run of 8+ notes not fingered by the standard scale table. No song has one today. The generator alone does not match the table in black-key scales (`docs/FINGERING.md`).
  - Amazing Grace: its first phrase cannot share the later phrases' fingers (it dips to E); documented in `docs/TEACHER-AUDIT.md`.
  - Later the same day: the hint strip's text is one size larger (strip 66 points high, 56 on smaller screens); lesson P3.4 adds G, F, A minor and D major arpeggios; new lesson P4.5 "Changing fingers on a repeated note" (34 lessons). Then lesson P3.4 gained the black-key arpeggio groups (E♭, B♭ major and minor, F♯ major, E♭ minor), and the speed check's baseline was tightened (below). Cloud build of `a695157` passed (screenshot `04` shows the larger strip; speed verdict passed: The Entertainer 84 stutters, p95 71.1 ms, draw 3.3 s; Clair de Lune 15, 72.7 ms. Draw time doubled although nothing that draws the music changed, so this build ran on a slower machine; all still well under the baseline.) Merged to `main`.
  - New setting "Hand size: Average / Smaller" (0.9 times the stretches). Changes chord fingers in the hint box and drawn hand (25 of about 2,400 song chords); printed numbers stay the same.
  - Checked on Linux: 388 core tests, the search check and the scale check. Cloud build of `92fbd16` passed: core tests, iPad build, scripted runs, screenshots (`04` Minuet and `46` Gymnopédie: the hint strip sits under the music and every bar is visible) and the speed check (verdict passed; The Entertainer 11 stutters over 50 ms, key to screen p95 41.0 ms; Clair de Lune 1 and 42.0 ms; back to the `b7ba61c` numbers, so the previous build's 52 stutters were simulator noise). Merged to `main`. Simulator only; not yet tried on the iPad.

- **December 6 changes, on `main`:**
  - Practice screen: the music follows a whole line, both staves, into view (it used to put the note at 30% of the screen, so on a sideways iPad the keyboard hid the left hand). Browser test `tools/notation-test/test.js` now checks every measure of every song: 15 songs failed before, none after.
  - Hand guide Full: a see-through hand shape (fingers, palm, thumb) instead of the dashed box; each fingertip sits on the key its finger number gives, so a stretch shows spread fingers. Unfingered chords get suggested fingers (drawn fainter) so the hand moves to the chord. Each expected key's dot has its hand's colour and an R or L.
  - Owner reported Gymnopédie's opening asked for four spread notes in the right hand. The data was right (bass and chord are both left hand); the screen made it look wrong. New `HandAuditTests` checks every song: no hand strikes more than 5 keys or wider than 16 semitones at once, and hands do not cross. Exceptions written that way in the editions (Clair de Lune bars 17, 26, 64–67; Träumerei inner voice) are listed in `docs/TEACHER-AUDIT.md`.
  - Chord hint box (a fixed strip under the music, so it covers no notes): the chord, its number in the key and role ("Pulls back home to C"), the line's chords ("Am → F → C → G") and a tip (shared notes with the next chord, or "same chords as bars 1–4"). Songs without chord names show the key. `HarmonyHints` in Curriculum, worked out once per song. Setting: "Show the chord hint box while practising", on (now "Show the hint box (chords and fingering) while practising").
  - Songs: the eight Jewish songs are removed (written from memory; the owner found them wrong). New originals First Spark (L1), Night Drive (L2), Steel Horizon (L4). New converted *Für Elise (complete)* (L5, 104 measures) from Mutopia id 931, which the owner checked; the converter gained `cut` for a first ending shorter than a measure. 42 songs.
  - Fixed: the sideways-preview screenshot code did not compile on Xcode (`PianoTutorApp.swift`).
  - Checked: 371 core tests on Linux, the notation browser test on all songs. Cloud build of `b7ba61c` passed (core tests, iPad build, scripted runs, screenshots including `43`–`46` sideways, speed check). The Entertainer: stutters over 50 ms 11 (39 before), key to screen p95 47.8 ms; Clair de Lune: 1 stutter, 55.6 ms. Merged to `main` (`5f747a3`). Simulator and tests only; not yet tried on the iPad.

- `main` now includes **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme (commit `e2253b6`). See `docs/SONGS.md` for editions and arrangement changes.
- Cloud build of `e2253b6`: 280 core tests passed on macOS, the damaged-file probes ran, and the iPad simulator build, scripted runs and screenshots passed.
- `main` also has three level 3 pieces: the original *Cold Iron Signal* and short arrangements of Holst's *Mars* and Chopin's *Prelude in E minor* (commit `42f3de1`). See `docs/SONGS.md` for the editions and changes.
- Cloud build of `42f3de1`: 280 core tests passed on macOS, and the iPad simulator build, scripted runs and screenshots passed. Earlier, on Linux, the notation browser test matched every expected note for the three new pieces.
- The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the version before Continue practice (`780bde0` or earlier; the exact installed commit is unconfirmed).
- **UI plan, Phase 0 and Phase 1 (`docs/UX-PLAN.md`) are on `main`.** Cloud build of `f12732f` passed: iPad simulator build, scripted runs, screenshots and the speed check. Checked in the simulator only, not yet on the iPad.
  - Phase 0, speed check: with `-perfRun` the app plays the opening of *The Entertainer* and *Clair de Lune* (In time, Hand guide Full) with a simulated piano, five times each. `tools/perf/check.py` compares the medians with `tools/perf/baseline.json`. Replaced 7 December from three builds of the current practice screen (slowest of the three per measure): The Entertainer 85 ms key to screen (was 242), 108 stutters (was 174); Clair de Lune 78 ms (was 130), 22 stutters (was 58). A change now fails if it makes key to screen more than 20% slower than that. First build against it (`66819b0`) passed: The Entertainer 76.7 ms, 100 stutters; Clair de Lune 89.7 ms (limit 94), 21 stutters. The margin is small on a slow cloud machine: if the check fails with no practice-screen change, re-run the build once before treating it as a real slowdown. Budgets are in `docs/UX-PLAN.md`.
  - Phase 1: a Today card on Songs, song rows with "N of M steps" and short tags, search, a song page that starts with the steps, "New in this piece", Progress with a practice calendar (minutes per day from now on, saved in a new `practiceLog` field that older files load without), steps per song and a chart of later checks, and a three-page welcome with a live "Press any key" check.
- **Phase 2 (practice screen) and step 3.3 are on `main`.** The result sits under the music with the measure to work on outlined, the song's steps run along the top, hand/mode/speed are larger, measure numbers no longer overlap finger numbers, and a short "well done" follows a finished step. Cloud build of `3029b3d` passed. Its first version stuttered more and was held back; with the step strip and hidden controls kept out of the screen during a run, the speed check measured key press to score update 58 ms (baseline 242, The Entertainer) and 58 ms (130, Clair de Lune), and stutters over 50 ms 40 (174) and 11 (58). The simulator is not the iPad: the owner's check decides.
- Nine old `claude/…` and `cursor/…` branches are fully contained in `main`. Agent sessions can't delete branches (GitHub returns HTTP 403), so the owner deletes them on GitHub's Branches page. Keep `main` and `ci-screenshots`.

- **Chord fix (Wait for me):** after "play the notes of the chord together", the keyboard showed only some of the chord's keys (the late key lost its dot), and replaying the chord starting with that key counted it as a wrong note ("wrong octave"). Both reproduced in `WaitModeTests` and fixed: with strict chords every key of the chord keeps its dot, and striking an already-counted key of the current chord is never a mistake. The message now reads "Play all the notes of the chord at once: every key with a dot." Simulator and tests only; not yet tried on the piano.

## Next action

1. On the iPad, install the app from `main` (download the ZIP, run `./setup.sh`, choose the Team again in Xcode, then ⌘R).
2. Open a song sideways and check that both staves stay above the keyboard while playing.
3. Turn Hand guide to Full (Settings) and play Gymnopédie No. 1 and Minuet in G: say whether the drawn hands and the coloured dots help.
4. Look at the hint box in Night Drive or Ode to Joy and say whether it is useful or in the way.
5. Try Für Elise (complete).
6. In Settings, try Hand size: Smaller, and say whether the chord fingers in the hint box suit your hand.
7. Open the lesson "Choosing fingers" (Technique, unit P2). Then play Ode to Joy with Hand guide Full: say whether the fingering line in the hint box and the drawn hand's chord fingers (5 3 1) feel right.
8. At the piano, try the Für Elise opening with 5 4 and with 4 3 on E and D♯, and say which feels better.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. The open fingering questions are gathered at the end of `docs/TEACHER-AUDIT.md`; the guide's hypotheses to try at a keyboard are in `docs/FINGERING.md`.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources.

- **Step 3.1 and 3.4 are on `main`:** a calm blue accent (`AccentColor` in `App/PianoTutor/Assets.xcassets`) and the app icon from the illustration the owner chose (`AppIcon`), plus a "This week" row at the top of Songs, from `ProgressCharts.thisWeek` (the same practised-day rule as Progress).

- **Eight new songs (December 2):** Mutopia conversions Glückes genug (id 372, L6), Burgmüller Arabesque (203, L5), Musette in D (79, L5, da capo written out) and Minuet in G (complete) (75, L4), all cleared as public domain by the owner; originals Neon Pinwheel Boogie, Cypress Porch Shuffle, Rusted Weathervane Blues (L3) and Tidewater Lantern (L2). The converter gained per-piece `skip`, `grace_ticks` and `da_capo` options. Cloud build of `124ad76` passed. Add no other converted song until the owner checks it (Mutopia 931 was checked on December 6). Originals were asked for by the owner.
- Dark mode (UX plan 3.2) is dropped: the owner does not want it.
- **Easier ways in (UX plan Phase 4) is on `main`.** On six song pages a section offers 1 Melody only, 2 Melody + bass (one left-hand bass note per bar, at its written length) and 3 Full version. They are made automatically from the existing score; tempo, key and finger numbers stay the same, and no song, level or rating changed.
  - Songs: Für Elise (theme), Minuet in G (complete), In the Hall of the Mountain King, Greensleeves, Brahms Lullaby (Hava Nagila was removed with the Jewish songs). The Entertainer and Gymnopédie No. 1 failed the melody check (`EasierWaysTests`: inner-voice notes over 5%, and left-hand-only bars over 5%) and are left out rather than shipped with a wrong tune.
  - Left-out notes stay on the score in grey and are not graded: playing one is neither a mistake nor credit. Some drawn in one chord with a kept note may stay black (Greensleeves step 2: 16, Minuet in G up to 4, Brahms 2); the song page says so. Easier ticks are saved separately and change nothing else. Ordinary grading is unchanged (pinned report hashes from before the feature still match).
  - Setting: Settings → Practice → "Easier ways in", on by default. Off hides the section and nothing is worked out.
  - Cloud build of `6869bb3` passed: 355 core tests, iPad build, scripted runs (including `wait-easier-grey` on Für Elise), screenshots `41-song-easier`, `41b-practice-easier-melody`, `42-easier-grey-played`, and the speed check. The Entertainer, stutters over 50 ms: 39 (before: 35 and 109 on the two previous passing builds of the same practice code); key to screen p95 54.8 ms. Clair de Lune: 12 stutters, 65.2 ms. Simulator only; arrangements and finger numbers remain teacher-unchecked drafts.
  - Known, not fixed (it would change existing grades): in Wait for me, a wrong note exactly between two notes of a chord can be matched to either, so a replayed recording can save a slightly different report; pass or fail does not change.

## Who owns what

- No task is claimed. Start the next independent task from updated `main` and record its branch and file scope here. The fingering work (branch `claude/hopeful-fermat-3ppez5`) is merged; the owner can delete the branch on GitHub's Branches page.
