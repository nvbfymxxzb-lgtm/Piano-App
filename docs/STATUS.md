# Status

Replace each section when it changes. Last updated 1 December 2026.

## Where the code is

- `main` now includes **Continue practice**, the level 2 Schumann theme and the level 3 Grieg theme (commit `e2253b6`). See `docs/SONGS.md` for editions and arrangement changes.
- Cloud build of `e2253b6`: 280 core tests passed on macOS, the damaged-file probes ran, and the iPad simulator build, scripted runs and screenshots passed.
- The `codex/metal-and-classical-songs` branch adds three level 3 pieces: the original *Cold Iron Signal* and short arrangements of Holst's *Mars* and Chopin's *Prelude in E minor*. See `docs/SONGS.md` for the editions and changes.
- The branch passed all 280 core tests on Linux and 14 damaged-file checks. The notation browser test matched every expected note for the three new pieces. The exported scores imported without warnings. GitHub denied the branch push with HTTP 403, so the iPad simulator build is pending.
- The owner reports smooth Bluetooth MIDI playback and scrolling with the iPad and Roland FRP-1 on the version before Continue practice (`780bde0` or earlier; the exact installed commit is unconfirmed).
- Nine old `claude/…` and `cursor/…` branches are fully contained in `main`. Agent sessions can't delete branches (GitHub returns HTTP 403), so the owner deletes them on GitHub's Branches page. Keep `main` and `ci-screenshots`.

## Next action

1. Publish the three-song branch from a session with GitHub write access and run the iPad simulator build before merging.
2. Once merged, install the app from `main` (Xcode, ⌘R). Try the three pieces and **Songs → Continue practice** on the iPad.

## Open checks

- The new version still needs an iPad and Roland check. `docs/PIANO-SESSION.md` covers grading, pedals and reconnecting if those need investigation.
- The fingerings and arrangements are teacher-unchecked drafts. Start with chord fingerings in `docs/TEACHER-AUDIT.md`. The Hand guide has no position outline for passages with only unfingered chords.
- A simulator run once failed to save a result for `rhythm-pedal-held`. The same code passed before and after. Check the script timing if it recurs.
- Future music candidates include more Tchaikovsky, Schumann, Joplin, Grieg and Debussy from public-domain sources.

## Who owns what

- Codex owns `codex/metal-and-classical-songs`. Its scope is `tools/beginner_classics.py`, `tools/original_rock.py`, the three generated scores, library tests and song documentation.
