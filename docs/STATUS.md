# Status

Replace each section when it changes; keep this file to about 60 lines. Last updated 10 December 2026.
Older detail is in `git log` and `docs/archive/`.

## Where the code is

Everything below is on `main`, checked by the automated tests and the cloud simulator only: none of it has been tried on the iPad and piano yet. What the owner asked for each change, how it was checked and its speed numbers are in its pull request and, up to 10 December, in `docs/archive/STATUS-2026-12-10.md`.

- **Cloud build, once per push (10 December, merged, PR #38):** every push to any branch builds once; a pull request starts no second build, its checks are the push build's. On Linux: core tests, crash probes, the Python checks and, new, the music display test (`tools/notation-test`: every song drawn in a browser in five iPad window sizes). On a Mac: the iPad simulator build, scripted runs, speed check and screenshots (published to `ci-screenshots`), and on builds of `main` the core tests and crash probes again. Why: on 10 December only 30 of the last 60 builds had passed, most of the rest because GitHub had no Mac free ("The job was not acquired by Runner"); a push to a branch with a pull request needed four Mac jobs, now one. Also from the same audit: the 2 December notes moved to `docs/archive/`, out-of-date lines fixed in `docs/TEACHER-AUDIT.md` and `docs/UX-PLAN.md`, this file shortened. Checked: 496 core tests on Linux, the Python checks (also under Python 3.10, the container's), crash probes, the music display test on all 52 songs (3 minutes in the cloud), and PR #38's own build: one build for the push and none for the pull request; iPad simulator build, all 14 scripted runs as expected, no crash reports, and the speed check against `main` on the first four runs (key to screen: Clair de Lune 48 ms against 52, The Entertainer 61 against 63). The core tests on the Mac first run in the build of `main` after this merge.
- **UI review, Phase 6 (10 December):** 6.1 the practice screen read from the bench (PR #29; the hint strip's "Home" tag fix, PR #34), 6.2 shorter Settings (PR #30), 6.3 lesson pages with a heading block (PR #32), 6.4 "How this piece is built" as blocks (PR #31), 6.6 the drawn hands rebuilt from measured hands (PR #28; `docs/FINGERING.md`, "The drawn hands"). 6.5, the music larger sideways on the owner's iPad (the regular 11-inch): part two, more room on a short screen, merged (PR #40, 11 December; the music area about 333 points high on the owner's iPad instead of 284; in a browser at that size 28 of 83 drawings at full size, none before, the middle one at 93% of full size instead of 77%); part one, the fit, merged (PR #41, 11 December: a redraw to fit starts from a fresh layout, so finger numbers and chord names no longer pile up and shrink the music more than needed; in a browser at the owner's size one drawing larger, the Arabesque with chord names, 67% → 81% of full size, the other 82 the same; the fit remembered per window size; the test's songs exported as the practice screen draws them; the speed check passed on the first look). Known limit: on an iPad mini held sideways, Clair de Lune and The Entertainer with chord names do not fit even at the smallest size and scroll; the same on main, where the old export hid it. Checked in the cloud simulator and a browser only. Plans and as-built notes in `docs/UX-PLAN.md`.
- **UI review, Phase 5 (9 and 10 December, PRs #21 to #27):** a result card after a run, song covers and a song page header, a calmer Songs page, lighter ticks and clearer bar numbers, a practice screen tidy-up, a Progress page with number tiles, finishing touches. The owner prefers simulator screenshots to checking on screen: send before and after pictures.
- **New on 9 December:** Hear my run and the style filter (PR #18); How this piece is built and Warm up in this key on the song page (PR #19); a daily sight-reading card and playable left-hand pattern lessons P5.4 and P5.5 (PR #20); timing advice with "Tap the rhythm of bar N", chord fingers and names on the music, the screen staying on with a piano connected (PR #16); grader eval-2, a slip or two passes but shows in the grade (PR #15, `docs/GRADING.md`).
- **Songs:** 52, public domain or original (`docs/SONGS.md`). The latest ten (PR #17): three Joplin rags converted from Mutopia and seven ragtime, jazz and funk originals (`tools/original_jazz.py`).
- **8 December:** leaving the app stops an In time run and saves nothing, and late clicks are skipped instead of played in a burst (PR #14); Practise bar N (PR #11); music never cut off, human-looking hands and glance cues (PR #12); hand-position lessons, unit P6 (PR #13); audit leftovers and the app icon (PR #10).
- **Earlier:** UX audit fixes (7 December), the fingering model and the Hand size setting (6 December, `docs/FINGERING.md`), UX plan phases 0 to 4, easier versions of five songs, Continue practice.
- **Speed check:** this change's app against `main`'s, built and timed on the same cloud machine, taking turns, four runs each and four more when a measure is over its limit (`docs/UX-PLAN.md`, "Speed budget"); up to 5 extra stutters are always allowed. Single runs vary widely, so a chance failure still happens now and then. Agents cannot re-run a build (HTTP 403); the owner presses "Re-run failed jobs" on the build's page.

## Next action

1. On the iPad, install from `main` (download the ZIP, run `./setup.sh`, set the Team under Signing & Capabilities with **All** selected, ⌘R). Xcode 16 or newer is needed for the PianoCore package.
2. With the piano off, the big button should say "Connect piano"; with it on, "Start".
3. Sideways at "Music stand": play Gymnopédie and Clair de Lune from bar 5, then the Arabesque with "Show chord names above the music" on. Both staves in view? Music still readable? The Arabesque should be drawn larger than before.
4. "Hands" button → "Drawn hands", Ode to Joy: do the hands look like hands now, and are the finger numbers readable from the bench? Is the hint strip's picture readable at a glance?
5. The Entertainer: does the music show from the start?
6. Play a wrong key in Wait for me: is the × on the right note, is the result line clear, and does "Practise bar N" start that bar?
7. The Entertainer, In time: does it feel as smooth as before?
8. Start an In time run, press the Home button for a few seconds, come back: the run should be stopped with "Nothing was saved", and no burst of clicks.
9. Lessons: open the new hand-position lessons (P6, near the start of the list). Are the shifts and chord patterns clear, and do the song phrases start?
10. After any run, press "Hear my run". Does it sound like what you played, pedal included? Does Stop bring the result back?
11. Song list: tap "Ragtime & jazz". Only those songs should show; tap it again for all.
12. A song page, e.g. Ode to Joy: open "How this piece is built" and "Part by part". Do the letters and "same as" lines match what you hear? Then press "Warm up in C major" and play it through.
13. Settings: is every setting you use still there? Tap an ⓘ: is the full explanation in the bubble, and does a tap outside close it?
14. Theory: open a lesson. Does the heading (picture, title, "Lesson 1 of 3 in …") look right, and does the text start at the same edge as the heading?

## Overnight list

A scheduled task starts a fresh cloud session every night at 12am New York time (set up 10 December 2026). It works only on the items below, top first, one pull request at a time, and merges each once the cloud build passes. It stops without changes when this list is empty, when any pull request is open, or when "Who owns what" names work in progress. Only the owner adds items; a session takes an item off when it is merged.

(Empty. The drawn hands, its first item, are in the pull request that took them off.)

## Next enhancements

Done from the Grok handoff: Practise bar N, Hear my run, Warm up on the song page, How this piece is built, the style filter with more ragtime and jazz, the daily sight-reading card, the left-hand pattern lessons. Open, in order: the warm-up in the session plan and a "New in this piece" drill; a pedal cue ("Lift" / "Press", Wait for me first; a tiny separate view; check speed).

## Open checks

- Nothing here is checked on the real iPad and Roland yet (`docs/PIANO-SESSION.md` for grading, pedals, reconnecting).
- Fingerings and arrangements are teacher-unchecked drafts; open questions at the end of `docs/TEACHER-AUDIT.md`. About half the songs have no section of their own in that review yet, among them all ten from PR #17 and most of the rock originals.
- Known, not fixed (would change existing grades): in Wait for me a wrong note exactly between two chord notes can match either.
- Dark mode is dropped (owner's choice). The owner's iPad is the regular 11-inch iPad (1180 × 820 points sideways; owner, 11 December). Add no converted song until the owner checks it against the source.
- **Owner check still owed:** the three Joplin rags of PR #17 were added before that check. Compare Maple Leaf Rag, The Easy Winners and Solace with Mutopia pieces 23, 352 and 482 (links in `tools/sources/mutopia/SOURCES.md`); say if any should come out.

## Who owns what

- Coordinator (owner's request, 11 December): the "Main piano chat" session (find it with list_sessions). Before starting work, check "Who owns what" and send it one line; it sets the merge order when two chats touch the same files.
- `claude/hand-stretch-7-2`: UX plan 7.2, the drawn hand at a stretch (fingers that play nothing spread evenly): `HandShape.make` in `PracticeEngine/HandGuide.swift`, `PracticeEngine/HandPicture.swift`, `HandPictureCache.swift`, `pianotool` (`hand-svg-song`), `HandRestingFingerTests`, `HandPictureCacheTests`, `HandPictureTests`, `docs/FINGERING.md`, a line in `AGENTS.md`. No app files.
- `claude/intelligent-wozniak-czz52g`: UX plan Phase 7, a third review of every screen (docs only: `docs/UX-PLAN.md`, this line). Eight proposed changes, 7.1 to 7.8; nothing is built until the owner picks.
- Last merged work: 6.5 part one, the fit (PR #41: `Resources/notation/notation.js` (a fresh layout for each redraw, the fit remembered), `NotationController` in `Practice/NotationView.swift`, `export-xml` in `pianotool/main.swift`, `tools/notation-test/test.js` (the owner's window 1180 × 333 and the mini's 1133 × 256, the fill check, the two pieces known too tall on the mini), the sideways screenshots `47b`, `47c` in `build.yml`); before it 6.5 part two, more room sideways (PR #40: `compact` sizes in `Practice/PracticeView.swift` (`ControlsBar`, `LargeChoice`, `LargeSpeedControl`, keyboard, message band, step strip), the sideways screenshots `47`, `48`, `49b` in `build.yml`); before it the cloud build and doc tidy-up (PR #38: `.github/workflows/build.yml`, `AGENTS.md`, `docs/STATUS.md`, `docs/TEACHER-AUDIT.md`, `docs/UX-PLAN.md`, `docs/archive/`, a comment in `tools/build_songs.py`); before it 6.3, lesson headings (PR #32: `Theory/LessonHeading.swift`, `LessonView` in `Theory/TheoryView.swift`, `Curriculum/LessonPlace.swift`, `LessonPlaceTests`, `LessonPlacePublicTests`) and 6.4, the parts as blocks (PR #31: `Songs/PartBlocks.swift`, `outlineSection` in `Songs/SongsView.swift`, `song:<id>@outline` and `@parts` in `PianoTutorApp.swift`, screenshots `34b`, `34c`, `28b`); before them 6.2, shorter Settings (PR #30: `SettingsView` and its row helpers in `Services/ProgressAndSettings.swift`, `settings:` launch options in `PianoTutorApp.swift`, `shortExplanation` in `Models.swift` and `FingeringRules.swift`, `SettingsTextTests`, the Settings screenshots in `build.yml`). Next, if the owner picks them: the warm-up in the session plan, a "New in this piece" drill, the pedal cue.
- The owner deletes merged branches on GitHub's Branches page (agents get HTTP 403). Keep `main` and `ci-screenshots`.
