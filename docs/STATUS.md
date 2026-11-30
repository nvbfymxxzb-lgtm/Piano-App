# Status

Replace each section when it changes. Last updated 30 November 2026.

## Where the code is

- `main` now includes **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme (commit `e2253b6`). See `docs/SONGS.md` for editions and arrangement changes.
- Cloud build of `e2253b6`: 280 core tests passed on macOS, the damaged-file probes ran, and the iPad simulator build, scripted runs and screenshots passed.
- The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the version before Continue practice (`780bde0` or earlier; the exact installed commit is unconfirmed).
- Nine old `claude/…` and `cursor/…` branches are fully contained in `main`. Agent sessions can't delete branches (GitHub returns HTTP 403), so the owner deletes them on GitHub's Branches page. Keep `main` and `ci-screenshots`.

## Next action

1. On the iPad, install the app from `main` (Xcode, ⌘R).
2. Complete a short practice plan, then try **Songs → Continue practice**. Try each new theme, and use the existing Bluetooth practice as a comparison.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources. Seven original rock and metal pieces are already in the library.

## Who owns what

- No task is claimed. Start the next independent task from updated `main` and record its branch and file scope here.
