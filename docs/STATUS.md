# Status

Replace each section when it changes; keep this file to about 60 lines. Last updated 8 December 2026.
Older detail is in `git log` and `docs/archive/`.

## Where the code is

- **Music sheet, hands and glance cues (December 8, branch `claude/sheet-hands-cues`, in progress):**
  - Music never cut off: each line's real height is measured from what is drawn (notes far above or below the staves, finger numbers), not the staff boxes; a line taller than the screen is drawn smaller (floor 0.75, was 0.9). The notation browser test checks that every notehead of the first line, the followed lines and the read-ahead lines is on screen in five iPad window sizes, for every song.
  - The Entertainer blank at the start (owner's report; exact cause on the iPad not confirmed): two drawings on opening are now one (0.12 s debounce plus a load token, so an old drawing never finishes over a new one); "Drawing the music…" shows instead of a blank page; if iOS stops the page's process, the page reloads and redraws.
  - Drawn hands redrawn from shapes in `HandPicture` (PracticeEngine), after the owner's reference diagrams: separate fingers with webs between them, nails and joint creases, knuckles in an arch; the thumb leaves the palm low on the thumb side, slants out to its key with one joint, and plays nearer the front; drawn under the palm, so a thumb passing under the hand (a scale) shows going under. The palm strip below the keys is 46 pt (36 sideways), was 30/24. Finger numbers on the keys below the nails. `pianotool hand-svg out.svg [key width] [key height]` draws the same shapes for checking without an iPad. `HandPictureTests`.
  - Glance cues: the hint strip draws a small keyboard with the chord's notes (root larger), an icon for the chord's job (Home, Leads home, Away, Partner, Borrowed), the four-bar line's chords as chips with this bar's filled, the next chord with the notes to keep, and fingering as finger discs in the hand's colour ("R ← Move ⑤ to G", "L C⑤ E③ G①"). The "move your hand" line uses the same picture. Sentences stay for VoiceOver. Data in `HintPicture` and `FingeringPicture` (Curriculum), tested.
  - Checked so far: 408 core tests, Python checks, the notation browser test (all songs, five sizes). The iPad build and screenshots are in the cloud build.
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

- `claude/sheet-hands-cues`: notation.js, NotationView, PracticeView (hint strip), PracticeViewModel, KeyboardView, HandPicture, HarmonyHints, FingeringTips, pianotool, tools/notation-test. Next: a lesson module on hand positions, shifting and chord patterns (owner's request), then enhancement 2. Merged branches can be deleted.
- The owner deletes merged branches on GitHub's Branches page (agents get HTTP 403). Keep `main` and `ci-screenshots`.
