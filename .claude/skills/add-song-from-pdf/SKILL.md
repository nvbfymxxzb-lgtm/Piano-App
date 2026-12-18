---
name: add-song-from-pdf
description: Add a new song to the piano app from a sheet-music PDF the owner uploads or names (a public-domain or CC0 edition), optionally as a simplified version. Use when the owner says "add this song", "make an easy version of …", uploads a score PDF, or asks for a piece by name. Covers the licence check, filing the source, writing the song in tools/new_classics.py, the check picture, every test, and the hand-off for the source check and merge.
---

# Add a song from a PDF score

Follow `AGENTS.md` throughout: public domain or CC0 only, no false claims, keep the owner's name and email out of everything, and plain-words updates for the owner (not a programmer). The worked examples to copy are the seven songs in `tools/new_classics.py` (Swan Lake, Gnossienne No. 1, Habanera, The Swan, Rhapsody love theme, Moonlight Sonata, Toccata in D minor) and their files in `docs/song-checks/`.

## 1. Check the source before anything else

- Read the licence **from the file itself** (`pdftotext file.pdf - | grep -i -E "licen|copyright|public domain|cc0|creative"`, and look at the page foot). Allowed: public domain (old editions; Mutopia files whose licence says Public Domain), CC0 1.0. **Not allowed:** CC BY-SA or any other licence with conditions (several Mutopia files are BY-SA; say no), and any modern copyrighted arrangement. If the page says CC0 only for the score an arrangement was *made from*, ask the owner (as with the Habanera).
- The composer must be long dead (public domain) — and the *version* matters: e.g. Gershwin's 1924/1927 Rhapsody is public domain, the 1942 orchestration is not.
- Never write notes from memory. Every note comes from the file, and you check every note against it.
- Getting a file: imslp.org and www.mutopiaproject.org are reachable, but **IMSLP PDF downloads need a human captcha** — don't fight it. Ask the coordinator chat (or the owner) for one exact file: its IMSLP # number, edition, page count and wiki page title. Mutopia files (PDF, `.ly`, `.mid`) download directly; the `.ly` source is the best place to read pitches, ornaments and voices.
- If the owner asks for a copyrighted song, don't add it: offer a new original piece in that style (AGENTS.md rule 3).

## 2. File the source

- Put the PDF (and any `.ly`/`.mid`) under `tools/sources/<site>/` (`mutopia/`, `imslp/`, `vivace/`, `pianomi/`, or a new folder named after the site), with a lower-case hyphenated name.
- Add an entry to that folder's `SOURCES.md`: the file, the piece, the edition or typesetter, the licence **as printed**, who downloaded it and the date. Copy an existing entry's style. A PDF and a `.md` start no cloud build.

## 3. Plan the arrangement (and tell the coordinator before writing)

Decide and write down: which bars of the edition (an opening, plus the closing bars, keeps it learnable); the key (transposing to fewer sharps/flats is fine, e.g. C♯ minor → A minor — say why); the level (look at `docs/SONGS.md` for comparable songs); what is simplified and why. Known rules from earlier songs:
- **Ornaments** (trills, mordents, grace notes) are left out — the app can't grade them. Name the exact sign from the source (e.g. `\prall` = short trill, not a mordent) in the notes.
- **Organ pedal parts** go to the left hand; keep what two hands can reach, and use the sustain pedal to hold a bass note under a chord.
- **Octave doublings** thin to one note per hand; say which line is kept.
- **Very short notes** (32nds, 64ths) may be written longer (e.g. ×4) so they can be read; say so.
- **Repeats** are played once; empty measures are left out.

## 4. Write the song in `tools/new_classics.py`

Add the song in **its own block at the end of the file** (other chats may add songs at the same time), like the Toccata block: an id constant appended to `SONG_IDS`, a `register` wrapper calling `song(...)`, then `FINGER_OVERRIDES[ID]`, `INTENT[ID]` and `PROVENANCE[ID] = provenance(...)`.

- `song(id, level, title, composer_line, description, skill_tags, difficulty_hint, time_signature, tempo, rh, lh, ...)` — copy the argument order from an existing call. Notes are `C4:q`, `F#5:e`, `Bb3:h.`, rests `r:w`, chords `[C4 E4 G4]:h`, ties `~`, bars `|`; `lh2=` gives a second left-hand voice (`-` for an empty bar). `minor=True`, `rights=`, `phrases=[[first_bar, last_bar], …]` (0-based).
- The description is for a learner: what the piece sounds like and what to practise first. Plain words.
- `PROVENANCE`: `provenance(source, edition, measure_map, changes)` — the edition with the file path, a measure map (app bars → edition bars), and every change in the `changes` list. **Leave the source-check line out for now** (step 7 adds it).
- Then run `python3 -B tools/build_songs.py`. Never edit the generated files in `PianoCore/Sources/Curriculum/Content/` by hand.

## 5. Make the check picture and note list

In `docs/song-checks/<song-name>.png` and `.md`, as for the earlier songs:
- `.md`: the source file and pages; a table row per app bar: edition bar, edition notes (every accidental written out; middle C is C4), app right hand, app left hand; then what was left out, and anything in the source that looked doubtful (e.g. a triplet bracket labelled "2").
- `.png`: the source page(s) beside the app's music for the same bars, readable when zoomed.

## 6. Fingering and every check

- Fingering is drafted automatically. Look at the result (`swift run pianotool positions <song-id>`); fix awkward spots with `FINGER_OVERRIDES` (index = position among that hand's single-note attacks), with a comment saying why. Never loosen a test.
- Run all of these before pushing, and fix anything that fails:
  1. `cd PianoCore && swift test`
  2. crash probes: `swift build --product pianotool && ../tools/crash-probes/run.sh .build/debug/pianotool`
  3. fit hints for the new song, then the music display test: `.build/debug/pianotool export-xml /tmp/xml && node ../tools/notation-test/test.js /tmp/xml --write-hints=<song-id>`, then run it again without `--write-hints` (every song must pass)
  4. `python3 -B -m unittest tools/test_draft_fingerings.py tools/test_scale_runs.py tools/perf/test_check.py`
  5. the locks: `UPDATE_FINGERING_LOCK=1 swift test --filter FingeringLockTests` and `UPDATE_HARD_PARTS_LOCK=1 swift test --filter HardPartsTests/testThePicksMatchTheLock`; check that **only the new song's lines** changed, and add a line to `docs/FINGERING.md` saying why.
- Update `docs/SONGS.md` (the list and the provenance paragraph) and the song count wherever a test or README states it.
- If you change shared drawing code (e.g. `MusicXMLWriter.swift`), say so in the PR, list every other song whose drawing changed, and expect the strict speed rule.

## 7. Hand-off: source check, build, merge

- Work on one branch from current `main` (`claude/new-song-<name>`), recorded under **Who owns what** in `docs/STATUS.md`. Push as few times as you can: every push with code starts a ~1.5-hour cloud build, and GitHub's Macs are short.
- **No song merges before its source check** (AGENTS.md rule 4). Send the coordinator (or the owner) the PR number, the check picture's path and the source file. When the check passes, add to the provenance `changes`, first line: `"Compared with the source by <the owner | the coordinator chat (automated, on the owner's request, <date>); the owner has not compared it yet>."` — exactly who checked, never more. If the owner did not check it, add the song to "Owner check still owed" in `docs/STATUS.md`. Put this in the same push as anything else pending.
- Open one pull request; wait for its cloud build. If a macOS job is cancelled because no runner picked it up, say so — only the owner can re-run it.
- Merge only on the coordinator's go (or the owner's), one merge at a time, after main's previous build has finished. If main moved and the only conflict is `docs/STATUS.md`, don't merge main in (that costs a rebuild) — say so and let the coordinator resolve it at merge time. For a real conflict in generated files, merge main in and **re-run the generators, fit hints and locks** rather than hand-editing.
- After the merge: update "Who owns what" to done, and tell the owner in plain words what the song is, what to try, and the branch to delete.
