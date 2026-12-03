# Status

Replace each section when it changes. Last updated 2 December 2026.

## Where the code is

- `main` now includes **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme (commit `e2253b6`). See `docs/SONGS.md` for editions and arrangement changes.
- Cloud build of `e2253b6`: 280 core tests passed on macOS, the damaged-file probes ran, and the iPad simulator build, scripted runs and screenshots passed.
- `main` also has three level 3 pieces: the original *Cold Iron Signal* and short arrangements of Holst's *Mars* and Chopin's *Prelude in E minor* (commit `42f3de1`). See `docs/SONGS.md` for the editions and changes.
- Cloud build of `42f3de1`: 280 core tests passed on macOS, and the iPad simulator build, scripted runs and screenshots passed. Earlier, on Linux, the notation browser test matched every expected note for the three new pieces.
- The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the version before Continue practice (`780bde0` or earlier; the exact installed commit is unconfirmed).
- **UI plan, Phase 0 and Phase 1 (`docs/UX-PLAN.md`) are on `main`.** Cloud build of `f12732f` passed: iPad simulator build, scripted runs, screenshots and the speed check. Checked in the simulator only, not yet on the iPad.
  - Phase 0, speed check: with `-perfRun` the app plays the opening of *The Entertainer* and *Clair de Lune* (In time, Hand guide Full) with a simulated piano, five times each. `tools/perf/check.py` compares the medians with `tools/perf/baseline.json` (the median of three cloud builds of the same practice code). Budgets are in `docs/UX-PLAN.md`.
  - Phase 1: a Today card on Songs, song rows with "N of M steps" and short tags, search, a song page that starts with the steps, "New in this piece", Progress with a practice calendar (minutes per day from now on, saved in a new `practiceLog` field that older files load without), steps per song and a chart of later checks, and a three-page welcome with a live "Press any key" check.
- **Phase 2 (practice screen) and step 3.3 are on `main`.** The result sits under the music with the measure to work on outlined, the song's steps run along the top, hand/mode/speed are larger, measure numbers no longer overlap finger numbers, and a short "well done" follows a finished step. Cloud build of `3029b3d` passed. Its first version stuttered more and was held back; with the step strip and hidden controls kept out of the screen during a run, the speed check measured key press to score update 58 ms (baseline 242, The Entertainer) and 58 ms (130, Clair de Lune), and stutters over 50 ms 40 (174) and 11 (58). The simulator is not the iPad: the owner's check decides.
- Nine old `claude/…` and `cursor/…` branches are fully contained in `main`. Agent sessions can't delete branches (GitHub returns HTTP 403), so the owner deletes them on GitHub's Branches page. Keep `main` and `ci-screenshots`.

- **Chord fix (Wait for me):** after "play the notes of the chord together", the keyboard showed only some of the chord's keys (the late key lost its dot), and replaying the chord starting with that key counted it as a wrong note ("wrong octave"). Both reproduced in `WaitModeTests` and fixed: with strict chords every key of the chord keeps its dot, and striking an already-counted key of the current chord is never a mistake. The message now reads "Play all the notes of the chord at once: every key with a dot." Simulator and tests only; not yet tried on the piano.

## Next action

1. On the iPad, install the app from `main` (Xcode, ⌘R). Look at Songs (the Today card and "This week"), a song page, Progress, and the welcome if it shows.
2. Play The Entertainer, In time, Hand guide Full, and say whether it is at least as smooth as before.
3. Open Für Elise or Minuet in G (complete), try "Easier ways in" step 1 (Melody only), and say whether the song page or practice feels slower. If it does, turn it off in Settings → Practice → "Easier ways in" and tell the next agent.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources.

- **Step 3.1 and 3.4 are on `main`:** a calm blue accent (`AccentColor` in `App/PianoTutor/Assets.xcassets`) and the app icon from the illustration the owner chose (`AppIcon`), plus a "This week" row at the top of Songs, from `ProgressCharts.thisWeek` (the same practised-day rule as Progress).

- **Eight new songs (46 in all):** Mutopia conversions Glückes genug (id 372, L6), Burgmüller Arabesque (203, L5), Musette in D (79, L5, da capo written out) and Minuet in G (complete) (75, L4), all cleared as public domain by the owner; originals Neon Pinwheel Boogie, Cypress Porch Shuffle, Rusted Weathervane Blues (L3) and Tidewater Lantern (L2). The converter gained per-piece `skip`, `grace_ticks` and `da_capo` options. Cloud build of `124ad76` passed. Add no other song until the owner sends a verified list.
- Dark mode (UX plan 3.2) is dropped: the owner does not want it.
- **Easier ways in (UX plan Phase 4) is on `main`.** On six song pages a section offers 1 Melody only, 2 Melody + bass (one left-hand bass note per bar, at its written length) and 3 Full version. They are made automatically from the existing score; tempo, key and finger numbers stay the same, and no song, level or rating changed.
  - Songs: Für Elise, Minuet in G (complete), In the Hall of the Mountain King, Greensleeves, Hava Nagila, Brahms Lullaby. The Entertainer and Gymnopédie No. 1 failed the melody check (`EasierWaysTests`: inner-voice notes over 5%, and left-hand-only bars over 5%) and are left out rather than shipped with a wrong tune.
  - Left-out notes stay on the score in grey and are not graded: playing one is neither a mistake nor credit. Some drawn in one chord with a kept note may stay black (Greensleeves step 2: 16, Minuet in G up to 4, Brahms 2); the song page says so. Easier ticks are saved separately and change nothing else. Ordinary grading is unchanged (pinned report hashes from before the feature still match).
  - Setting: Settings → Practice → "Easier ways in", on by default. Off hides the section and nothing is worked out.
  - Cloud build of `6869bb3` passed: 355 core tests, iPad build, scripted runs (including `wait-easier-grey` on Für Elise), screenshots `41-song-easier`, `41b-practice-easier-melody`, `42-easier-grey-played`, and the speed check. The Entertainer, stutters over 50 ms: 39 (before: 35 and 109 on the two previous passing builds of the same practice code); key to screen p95 54.8 ms. Clair de Lune: 12 stutters, 65.2 ms. Simulator only; arrangements and finger numbers remain teacher-unchecked drafts.
  - Known, not fixed (it would change existing grades): in Wait for me, a wrong note exactly between two notes of a chord can be matched to either, so a replayed recording can save a slightly different report; pass or fail does not change.

## Who owns what

- No task is claimed. Start the next independent task from updated `main` and record its branch and file scope here.
