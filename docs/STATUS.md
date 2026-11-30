# Status

Replace each section when it changes. Last updated 30 November 2026.

## Where the code is

- Pre-enhancement `main` is `780bde0`. The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the existing version. The exact installed commit is unconfirmed. The most recent simulator build of that code (`4b51d97`) passed. The macOS core job was cancelled.
- `codex/practice-continuation-and-repertoire` adds **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme. It uses the existing playback and score navigation. See `docs/SONGS.md` for editions and arrangement changes.
- This branch passed 280 automated core tests on Linux and 14 damaged-file checks without crashes. The edited iPad files passed a Swift syntax check. The iPad simulator build is pending.
- Nine old `claude/…` and `cursor/…` branch tips are ancestors of `main`. GitHub returned HTTP 403 when asked to delete them. Keep `main` and `ci-screenshots`.

## Next action

1. Get the enhancement branch through the iPad simulator build before merging.
2. On the iPad, complete a short practice plan, then try **Songs → Continue practice**. Try each new theme, and use the existing Bluetooth practice as a comparison.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources. Seven original rock and metal pieces are already in the library.

## Who owns what

- Codex leads the enhancement branch. It covers the Songs practice-plan screens, the per-check Hand guide option, the two new scores and this handover. Start the next independent task from updated `main` and record its branch and file scope here.
