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

## Next action

1. On the iPad, install the app from `main` (Xcode, ⌘R). Look at Songs (the Today card), a song page, Progress, and the welcome if it shows.
2. Play The Entertainer, In time, Hand guide Full, and say whether it is at least as smooth as before. The practice screen changed: the result now sits under the music, and the music area is a little shorter.
3. Answer the UI plan's open decisions (end of `docs/UX-PLAN.md`): the "this week" row, and a brand colour.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources.

- **Step 3.1 and 3.4 (built, pending the cloud build):** a calm blue accent (`AccentColor` in `App/PianoTutor/Assets.xcassets`) and the app icon from the illustration the owner chose (`AppIcon`), plus a "This week" row at the top of Songs, from `ProgressCharts.thisWeek` (the same practised-day rule as Progress).

- **Eight new songs (46 in all):** Mutopia conversions Glückes genug (id 372, L6), Burgmüller Arabesque (203, L5), Musette in D (79, L5, da capo written out) and Minuet in G (complete) (75, L4), all cleared as public domain by the owner; originals Neon Pinwheel Boogie, Cypress Porch Shuffle, Rusted Weathervane Blues (L3) and Tidewater Lantern (L2). The converter gained per-piece `skip`, `grace_ticks` and `da_capo` options. Cloud build of `124ad76` passed. Add no other song until the owner sends a verified list.
- Dark mode (UX plan 3.2) is dropped: the owner does not want it.

## Who owns what

- No task is claimed. Start the next independent task from updated `main` and record its branch and file scope here.
