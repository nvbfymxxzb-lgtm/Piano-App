# Status

Replace each section when it changes; keep this file to about 60 lines. Last updated 8 December 2026.
Older detail is in `git log` and `docs/archive/`.

## Where the code is

- **Timing advice, chord fingers and names, screen stays on (December 9, branch `claude/timing-chords-1796800000`, in progress):** (1) After a failed In time run whose trouble was timing, the advice says what went wrong and how to fix it (`TimingAdvice`): fell behind or sped up through the run, only the first note of a bar late (hand arriving late after a move: move during the last note of the bar before), most notes late (finding keys after the click: slow down 10%, which the main button does), most notes early, or uneven. The result offers "Tap the rhythm of bar N" (rhythm-only tapping of that bar, or across the bar line for a late arrival; free practice, nothing saved) in place of "Practise bar N". (2) Chords now show finger numbers on the music, both hands, the same ones the drawn hands use (owner: "missing finger numbers for the left hand when it's a chord"); converted pieces get them added to their own file. (3) A "Chord names above the music" switch in the practice screen's Hints menu (it was only in Settings); chord names now also show on converted pieces (The Entertainer, Arabesque, Wooden Soldiers, Old French Song). 25 of 42 songs can show names; the rest have too few plain chords (the 75% rule) and the menu says so. (4) The iPad no longer dims and locks while a piano is connected. (5) Draft fingers that clashed on notes struck together across voices (75 chords in 7 converted pieces) are left off the files; the chord rule now fills those on the music. Checked: 436 core tests (Linux), `swiftc -parse` on the app files. Not checked: iPad build (cloud build pending), anything on the real piano.
- **Slip rule and per-key work (December 9, merged, PR #15):** owner's choice: "allow a slip or two but impact the grade". Grader eval-2 (`Evaluator.slipAllowance`): In time now passes with a slip or two (one under 20 notes, else two, or one per 100 notes); Wait for me allows two stray keys from 20 notes (was one). Slips show in the grade: "Passed, with N slips", never "No mistakes", and a review passed with slips keeps its gap. eval-1 recordings replay with their old rule. `docs/GRADING.md` updated. Scripted runs: `rhythm-mistake` now plays 3 wrong notes (still "Not yet"); new `rhythm-one-slip` (screenshot 17b) passes with 1 slip. S3, less work per key press: In time colours keys from a per-run pitch index (`LiveMatch`, tested against the old scan on The Entertainer), Wait for me grades in place (no copy of the growing results per chord), and held keys are published on their own (`HeldKeys`), so a key press no longer redraws the song list and the whole practice screen. Checked: 419 core tests (Linux), `swiftc -parse` on the app files; iPad build, scripted runs and speed check passed in the cloud build.
- **Pre-audit fixes (December 8, merged, PR #14):** from the owner's pre-audit (report in the session, not in the repo). (1) Leaving the app during an In time run or Listen now stops it like Stop: nothing saved, "Stopped when you left the app". Before, iOS paused the app, and on return the paused stretch played as a burst of clicks and notes and was graded as missed notes and saved. Wait for me still simply waits. (2) Clicks and accompaniment note-ons more than 100 ms late (main thread held up) are skipped, not played in a burst; note-offs always run. (3) First Spark's left hand: G keeps the thumb, F finger 2 (`docs/FINGERING.md`). (4) The Rondo's provenance no longer claims measures with grace notes are ungraded (the converted file has none; every measure is graded). Checked: 408 core tests (Linux and cloud Mac), fingering unit tests, iPad simulator build, 13 scripted runs, speed check (push build: Clair de Lune 78.5 ms, The Entertainer 86.8 ms key to screen; the pull-request build's Clair read 115 ms, runs 76–170 ms, cloud machine variance). Not checked on the iPad: leaving the app mid-run.
- **Music sheet, hands and glance cues (December 8, merged, PR #12):** music never cut off (each line measured from what is drawn; drawn smaller down to 0.75); The Entertainer start (one drawing on opening, "Drawing the music…", reload if iOS stops the page; cause on the iPad not confirmed); human-looking hands from `HandPicture` (thumb drawn under the palm, `pianotool hand-svg`); glance cues in the hint strip (small keyboard, chord-job icon, chord chips, next chord, finger discs). 408 core tests, notation browser test, cloud build and speed check passed.
- **Hand-position lessons (December 8, merged, PR #13):** unit P6 (positions, shifting, chord patterns, with phrases from the song list), `pianotool positions`. 412 core tests on main after merging; cloud build passed. Not tried on the iPad.
- **Practise bar N (December 8, merged, PR #11):** the result panel offers "Practise bar 3" for the bar it names to work on: one tap loops that bar in Wait for me and starts at once (free practice, the step is left, as with a loop tapped on the music). Not shown when the run already was that bar in Wait for me, or when the main button already loops it. `PractiseBar` in PracticeEngine; 399 core tests, cloud build and speed check pass; screenshots `14` and `17` show the button. The tap itself is not in a scripted run yet.
- **Audit leftovers and new app icon (December 8, merged, `4a47f8a`, PR #10):** the open items of `docs/archive/UX-AUDIT-2026-12-07.md`, plus a flat original app icon (`tools/icon/draw_icon.py`).
  - B11: after a Wait for me run, each wrong key is a red × on the note that was due (`SlipMarks` in PracticeEngine, read from the report; grading unchanged), and the result names the first: "You played F where E was due, bar 1".
  - C8: in the last bar of a line the page turns early when the next line fits on screen with it; never when only one line fits (short sideways screens).
  - C6: the step strip shows the current phrase's steps and folds every other phrase into one chip ("Phrase 2 · 3 of 6 done"; a tap opens its first unfinished step). `StepGroup` in StepStrip.swift.
  - B10: a four-bar line is read in a key one sharp or flat away when at least half of its chords (three or more) fall outside the written key and all fit that key; the hint says "The music has moved to D major."
  - C9: scrolling to the first line keeps the tempo mark above it in view when it fits.
  - C12: "Step 4 of 29 · Phrase 1, hands together"; "Melody first (easier versions)"; "Easier version: Melody only"; "Reviews on a later day: 3 of 4 held up"; skills "still being learned".
  - Not done: C14 (keyboard redraw work; speed is within budget), the next enhancements below.
  - Checked: 395 core tests (Linux and cloud Mac), the Python checks, the notation browser test (also reading ahead in an upright 13-inch window), iPad simulator build and scripted runs; screenshots `14` (× on the due note) and `36` (folded phrase chip, tempo mark in view). Speed: The Entertainer 42 ms key to screen, Clair de Lune 38 ms.
- **UX audit fixes (December 7, merged, `8947372`):** whole line of music fits sideways on 11-inch and mini (drawn smaller, never below zoom 0.9; notation test at zoom 1.5 in those sizes; screenshots `47`–`49`); hint strip agrees with the move cue, respects Hand guide Off, real bar numbers, one line sideways; Connect piano instead of Start without a piano; Hands button; larger finger numbers; score spelling for note names; chord description fixes; Try again starts at once. Speed: The Entertainer 67 ms key to screen, Clair de Lune 77 ms (budget 85/78 +20%).
- **Fingering (December 6):** Parncutt-based generator (`tools/draft_fingerings.py`, `docs/FINGERING.md`), chord fingers from the same span table, hard-rule and lock tests, lessons p2.5 and P4.5, arpeggio fingerings in P3.4, Hand size setting. All automated and teacher-unchecked.
- **Earlier (on `main`):** UX plan phases 0–2 and 3.1/3.3/3.4 (speed check, Today card, Progress, practice screen layout, result under the music); Easier versions on five songs; 42 songs (public domain or original; editions in `docs/SONGS.md`); drawn hands and hint strip; Continue practice.
- Speed baseline: `tools/perf/baseline.json` (replaced 7 December). If the speed check fails with no practice-screen change, re-run once: cloud machines vary.
- Cloud builds: GitHub sometimes has no Mac free ("job was not acquired by Runner"); a job cancelled that way ran nothing. Pull-request builds do not publish screenshots; push builds of `claude/**` and `main` do.

## Next action

1. On the iPad, install from `main` (download the ZIP, run `./setup.sh`, set the Team under Signing & Capabilities with **All** selected, ⌘R). Xcode 16 or newer is needed for the PianoCore package.
2. With the piano off, the big button should say "Connect piano"; with it on, "Start".
3. Sideways at "Music stand": play Gymnopédie and Clair de Lune from bar 5. Both staves in view? Music still readable?
4. "Hands" button → "Drawn hands", Ode to Joy: do the hands look like hands now, and are the finger numbers readable from the bench? Is the hint strip's picture readable at a glance?
5. The Entertainer: does the music show from the start?
6. Play a wrong key in Wait for me: is the × on the right note, is the result line clear, and does "Practise bar N" start that bar?
7. The Entertainer, In time: does it feel as smooth as before?
8. Start an In time run, press the Home button for a few seconds, come back: the run should be stopped with "Nothing was saved", and no burst of clicks.
9. Lessons: open the new hand-position lessons (P6, near the start of the list). Are the shifts and chord patterns clear, and do the song phrases start?

## Next enhancements (from the Grok handoff, in order)

1. One-tap "Practise bar N" from the result: done (see above).
2. "Hear me" / "Hear the model" after a run, replaying the recorded keys (never a microphone).
3. Session plan warm-up in the song's key and one "New in this piece" drill.
4. Pedal cue ("Lift" / "Press"), Wait for me first; a tiny separate view; check speed.
5. "How this piece is built" on the song page (automated, labelled so).
6. Style filter and more public-domain ragtime/jazz and original pieces (provenance for each).
7. Daily 8-bar sight-reading card. 8. Left-hand pattern lessons.

## Open checks

- Nothing here is checked on the real iPad and Roland yet (`docs/PIANO-SESSION.md` for grading, pedals, reconnecting).
- Fingerings and arrangements are teacher-unchecked drafts; open questions at the end of `docs/TEACHER-AUDIT.md`.
- Known, not fixed (would change existing grades): in Wait for me a wrong note exactly between two chord notes can match either.
- Dark mode is dropped (owner's choice). Add no converted song until the owner checks it against the source.

## Who owns what

- `claude/timing-chords-1796800000`: TimingAdvice, ChordFingers, MusicXMLMarks, ScoreImporter (note element order), SongEntry.notation, LessonEngine (Coach timing branch), PracticeViewModel/PracticeView (notation, Hints menu, tap-rhythm sheet), AppModel (idle timer), draft_fingerings.py, converted scores, fingering lock. Next (owner's order): more ragtime (public-domain rags), jazz-style originals and other original pieces. Later, if the owner picks them: "Hear my run", coming back after a break, best speed on Progress.
- The owner deletes merged branches on GitHub's Branches page (agents get HTTP 403). Keep `main` and `ci-screenshots`.
