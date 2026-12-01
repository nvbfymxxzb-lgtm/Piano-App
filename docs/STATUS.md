# Status

Replace each section when it changes. Last updated 1 December 2026.

## Where the code is

- `main` now includes **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme (commit `e2253b6`). See `docs/SONGS.md` for editions and arrangement changes.
- Cloud build of `e2253b6`: 280 core tests passed on macOS, the damaged-file probes ran, and the iPad simulator build, scripted runs and screenshots passed.
- `main` also has three level 3 pieces: the original *Cold Iron Signal* and short arrangements of Holst's *Mars* and Chopin's *Prelude in E minor* (commit `42f3de1`). See `docs/SONGS.md` for the editions and changes.
- Cloud build of `42f3de1`: 280 core tests passed on macOS, and the iPad simulator build, scripted runs and screenshots passed. Earlier, on Linux, the notation browser test matched every expected note for the three new pieces.
- The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the version before Continue practice (`780bde0` or earlier; the exact installed commit is unconfirmed).
- **Speed check (UX plan Phase 0, steps 0.1, 0.2 and 0.4)** is on branch `worktree-agent-ad4647215547e35af`, not yet built in the cloud. Timing points (`OSSignposter`, subsystem "PianoTutor", category "Performance") for score drawn, key press to the score update (the JavaScript call finishing), and Start to first note. With `-perfRun` the app plays the opening 40 seconds of *The Entertainer* and *Clair de Lune* (In time, Hand guide Full) with the simulated piano and saves draw time, key-to-screen times and stutters over 50 ms. The cloud build runs each three times and checks the medians with `tools/perf/check.py`. There is no `tools/perf/baseline.json` yet, so the check only prints the numbers (record mode). Step 0.3: commit the numbers from the first cloud run as the baseline and record them here.
- Nine old `claude/…` and `cursor/…` branches are fully contained in `main`. Agent sessions can't delete branches (GitHub returns HTTP 403), so the owner deletes them on GitHub's Branches page. Keep `main` and `ci-screenshots`.

## Next action

1. On the iPad, install the app from `main` (Xcode, ⌘R).
2. Try the three new pieces and **Songs → Continue practice**, and compare Bluetooth practice with the earlier version.
3. Read `docs/UX-PLAN.md` (proposed UI plan, nothing built yet) and answer the three decisions at its end.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources.

## Who owns what

- Claude is implementing `docs/UX-PLAN.md` on `claude/hopeful-fermat-3ppez5` (integration branch, merged into `main` only after the cloud build passes). Phase 0 (speed measurement: `Services/PerfProbe.swift`, `tools/perf/`, the workflow), Phase 1 (`Songs/SongsView.swift`, `ProgressScreen`, a new `Services/WelcomeView.swift`, new Curriculum helpers and tests), then Phase 2 (`Practice/PracticeView.swift`, `notation.js`). Other agents: avoid these files until this is merged.
