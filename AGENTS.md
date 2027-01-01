# Guide for coding agents (Claude, Cursor, Grok and others)

Read this file and `docs/STATUS.md` first. Together they are enough to start; open other files only when the task needs them.

## Rules from the owner

1. **Pushing is allowed without asking** (the repository is public, so cloud builds cost nothing). `main` is the one complete version. Do larger work on a branch, run the core tests, and merge into `main` once the cloud build passes. Don't leave pull requests lying around after they are merged. Agents cannot delete branches on GitHub (cloud agents get refused), so tell the owner which merged branches to delete on GitHub's Branches page.
2. **Update `docs/STATUS.md` in place** when the state changes (replace the text, don't append a log). It is the one shared hand-off between agents.
3. **Public domain or original music only.** Never write out a copyrighted song from memory. Record where each song comes from in its provenance. When the owner asks for a copyrighted song (Take Five, Autumn Leaves, Uptown Funk), write a new piece in that style, using none of its tune, riffs or title, and say so.
4. **Add no converted song until the owner checks it against the source.** A piece converted from a public-domain edition (`tools/midi_to_musicxml.py`) waits for the owner to compare it with that edition.
5. **No false claims.** Record exactly what the owner tried on the real piano. Say "automated", "draft" or "simulator" for those checks. The arrangements and fingerings are still teacher-unchecked drafts.
6. **Privacy and secrets.** Keep the owner's name and email out of commits, docs and web requests. Never write a password, key or other secret anywhere; if the owner shares one by accident (in a photo, say), don't repeat it, use it or record it.
7. **Never commit the owner's own app ID.** `project.yml` keeps the placeholder `bundleIdPrefix: com.yourname`; the owner sets their own on their Mac only (the one-click installer keeps it in `~/Library/PianoTutorInstaller`).
8. **Don't rewrite history or change GitHub settings** without the owner asking.
9. **Out of scope on purpose:** microphone listening, photo/PDF recognition, free-tempo following, cloud sync, payments, dark mode (dropped by the owner).
10. The owner is not a programmer. Instructions for them are short numbered steps in plain words.

## When several agents are working

1. Start from current `main` and use one branch and checkout per task. Record the branch and the files it owns under **Who owns what** in `docs/STATUS.md`. Coordinate with the current owner before editing the same files.
2. Reuse the existing commands below. Keep generated song files with their source changes, and count only the tests that actually ran.
3. Every push to any branch starts one cloud build (Linux and one Mac); a pull request starts no second one, and shows the push build's checks. Open one pull request for the task. After its build passes, merge it, and list the merged branch for the owner to delete (rule 1). Before suggesting an old branch for deletion, verify it is contained in `main`. Keep `main` and `ci-screenshots`.

## Map

| Path | What it is |
|---|---|
| `PianoCore/` | Swift package with all logic, testable on Linux. Modules: `MusicModel` (notes, timing, MusicXML writer), `ScoreImport` (MusicXML/MXL import with safety limits), `PracticeEngine` (grading, hand guide, seek, lesson steps), `Difficulty`, `TheoryKit`, `Curriculum` (songs, lessons, progress), `pianotool` (CLI). |
| `PianoCore/Sources/Curriculum/TeachMe/`, `App/PianoTutor/TeachMe/` | "Teach me this song": finds a song's patterns, words them, makes the lessons; `TeachCheck.swift` checks every sentence and shares no code with the finder. |
| `PianoCore/Sources/Curriculum/Content/` | Generated JSON songs and lessons, and `scores/*.musicxml` (converted pieces). **Generated: edit the Python in `tools/`, not these files.** |
| `PianoCore/Sources/Curriculum/Lead/`, `App/PianoTutor/Practice/PracticeLead.swift`, `LeadViews.swift` | "The app leads": a lesson on the practice screen. `LeadPlan` is the route, `LeadSession` decides what comes after each run, `StepNeeds` which steps are not needed any more; `LeadCheck` reads its sentences back; `LeadTrial` plays every song as made-up learners. |
| `PianoCore/Sources/Curriculum/WholeLesson/`, `App/PianoTutor/WholeLesson/` | Today's lesson as one whole lesson. `WholeLessonSession` decides what comes, `WarmUpRung` has the warm-ups that grow (saved by name: add at the end only), `WholeOutline` what the card and the pages say; `WholeLessonCheck` reads the sentences back, `WholeTrial` plays weeks of lessons as made-up learners. |
| `PianoCore/Sources/PracticeEngine/Touch/`, `PianoCore/Sources/Curriculum/Touch/`, `App/PianoTutor/Touch/` | The touch lessons. `TouchLimits` has every limit on one line (drafts), `TouchJudge` judges a try, `TouchRun` listens to the piano and decides what comes next, `TouchCheck` reads the sentences back; the app folder draws it. |
| `PianoCore/Sources/Curriculum/Path/` | The one path: a table that links each lesson at the piano with its touch lesson, warm-up and song, and the lines the learner reads (`docs/technique/ONE-PATH.md`). A new lesson at the piano needs a place in it. |
| `PianoCore/Sources/Curriculum/LessonFinder.swift` | Finds a lesson, touch lesson or warm-up by a word (the searches on Theory and Songs). `otherNames` has the teacher's words for plainer names. |
| `App/PianoTutor/` | SwiftUI iPad app. `Practice/PracticeViewModel.swift` runs a practice screen; `Services/` has MIDI, shared state, settings; `Resources/notation/` draws music (OpenSheetMusicDisplay in a web view). |
| `tools/build_songs.py`, `beginner_classics.py`, `new_classics.py`, `original_rock.py`, `original_jazz.py`, `original_jazz_chords.py`, `original_modern.py` | Song sources (`new_classics.py`: pieces copied from easy editions kept in `tools/sources/`). Run `python3 -B tools/build_songs.py` after editing. |
| `tools/build_lessons.py` | Lesson sources. |
| `tools/build_touch_lessons.py` | The words and exercises of the touch lessons; writes `Content/touch/touch-lessons.json`. |
| `.claude/skills/add-song-from-pdf/` | Skill: how to add a song from a public-domain or CC0 PDF score (licence check, source filing, `tools/new_classics.py`, check picture, every test, source check and merge). |
| `tools/midi_to_musicxml.py` | Converts Mutopia public-domain MIDI to MusicXML, checking every note. Sources listed in `tools/sources/mutopia/SOURCES.md`. |
| `tools/hand-pictures/` | Makes drawn-hand pictures for new hand shapes out of the ones there are (`bend.py`, list in `pictures.txt`). `PracticeHandsTests` says when a new song needs one; look at it (`--sheet`) before keeping it (`docs/FINGERING.md`, "The drawn hands"). |
| `tools/draft_fingerings.py` | Drafts finger numbers for single notes (Parncutt et al.'s model with a level policy; `docs/FINGERING.md`). Chord fingers come from `PracticeEngine/FingeringRules.swift`, the same span table. |
| `.github/workflows/build.yml` | Cloud build, once per push to any branch. Linux: core tests, crash probes, Python checks (not the installer's), music display test. macOS: iPad simulator build, scripted runs, speed check, screenshots (to branch `ci-screenshots`), and on builds of `main` the core tests again. |
| `Install Piano Tutor.command`, `tools/install/` | The owner's one-click installer and weekly refresh for the Mac. The command file downloads the newest `main` and runs `tools/install/install.sh` from it, so a merge to `main` reaches the owner on the next double-click. `apple_info.py` reads Apple's JSON and property lists. bash 3.2 and BSD tools only. |
| `.github/workflows/installer.yml` | Runs the installer's tests on a Mac, and prints what Apple's tools really say, only when the installer's files change. |
| `.github/workflows/retry-no-mac.yml`, `tools/ci/retry_no_mac.py` | Restarts a build that GitHub dropped because it had no Mac free (owner's request): only the dropped jobs, up to five times, never a real failure. It stops waiting for a restart GitHub has lost (45 minutes with no Mac and no drop) or that is no longer needed. Don't push again for a dropped build; wait for it. Tests: `python3 -B -m unittest tools/ci/test_retry_no_mac.py`. |
| `.github/workflows/clean-up-branches.yml`, `tools/ci/clean_up_branches.py` | The owner's button that deletes finished branches ("Run workflow"; it only lists unless told to delete). Only the owner presses delete. A branch goes only when it is in `tools/ci/finished_branches.txt`, unchanged since, in `main` by git and by GitHub, and in no open pull request; add to that list only after checking the same. Tests: `python3 -B -m unittest tools/ci/test_clean_up_branches.py`. |
| `tools/ci/mac_core_tests.sh` | The core tests and crash probes on the cloud Mac, on builds of `main`, first in the Mac job. Tries again (three tries in all) only when Apple's test runner never started; a run with no tests is never a pass. A failure shows in the job's last step. Tests: `python3 -B -m unittest tools/ci/test_mac_core_tests.py`. |
| `App/PianoTutor/Resources/version.txt` | Which version the app is, for the last line of Settings and for the notes: GitHub fills it in when the installer downloads the code. Tests: `python3 -B -m unittest tools/ci/test_version_file.py` (checks the last commit). |
| `tools/ci/crash_summary.py` | Prints the app's crash reports from the cloud Mac in the build log ("Crash reports from the app"); a crash fails the build in its last step. |
| `tools/perf/` | Speed check: `check.py` compares the app's `-perfRun` timings with main's, measured on the same cloud machine (falls back to `baseline.json`) (`App/PianoTutor/Services/PerfProbe.swift` measures). |

## Commands

- Core tests: `cd PianoCore && swift test` (works on Linux with Swift 6.0).
- Crash probes: `cd PianoCore && swift build --product pianotool && ../tools/crash-probes/run.sh .build/debug/pianotool`. Each odd or hostile file goes through the import and every analysis the app runs on an imported song (`pianotool analyse <file>`), in its own process with a 60 s limit. A new `odd-*` file must import.
- Music display test (every song drawn in a browser in five iPad window sizes; needs Playwright with Chromium, as in cloud sessions): after the crash probes' build, `.build/debug/pianotool export-xml /tmp/xml && node ../tools/notation-test/test.js /tmp/xml`. The cloud build runs it. It also checks every song is drawn once held sideways, using the shipped hints (`App/PianoTutor/Resources/notation/fit-hints.json`): after changing a song or the drawing, add `--write-hints=<song-id>,…` (or `--write-hints` for all, about fifteen minutes) and commit the file.
- Songs from their chords, drawn in a browser (every note found, every line whole, every chord name as typed): `.build/debug/pianotool from-chords ../tools/chord-songs/every-kind.txt /tmp/own` for each file there, then `node ../tools/notation-test/own-songs.js /tmp/own`.
- Learn it by heart's hidden bars (every song drawn in a browser: nothing left of a hidden bar, nothing lost beside it): `node ../tools/notation-test/by-heart.js /tmp/xml`.
- Faded bars outside the passage (every song drawn in a browser: everything of a faded bar is pale, nothing of the others): `node ../tools/notation-test/faded-bars.js /tmp/xml`.
- The arrows for the hands' next moves (every song drawn in a browser, every pair of arrows put up in turn: beside its note, on nothing else, the music unmoved): `node ../tools/notation-test/move-arrows.js /tmp/xml`.
- Hear the difference's pages (every song, each hand, drawn in a browser): `.build/debug/pianotool export-comparisons /tmp/cmp && node ../tools/notation-test/comparison.js /tmp/cmp`.
- The bars a lesson asks about, drawn in a browser (no finger number before the answer, one for every note after it, notes not pushed together): `.build/debug/pianotool export-questions /tmp/q && node ../tools/notation-test/questions.js /tmp/q`.
- Check a score: `swift run pianotool check file.musicxml`
- A lesson's own exercises: `pianotool export-xml <folder> p7.5` writes them as the practice screen draws them; `p7.5#1` is the first one, for `captions` and `hand-svg-song`. `export-xml <folder> rungs` does the same for the warm-ups that grow, in every key they come in (`rung13#1`).
- A song from its chords: `swift run pianotool from-chords ../tools/chord-songs/slow-ballad.txt [folder] [--beats 6/8]` prints each way's level and writes its MusicXML (`docs/PLAY-FROM-CHORDS.md`).
- `swift run pianotool finger-numbers [song-id] [-v]` compares the finger numbers the music, the keys and the hints show, lists the notes with none, and counts the keys one hand holds together with numbers it cannot have there.
- `swift run pianotool captions <song-id> [first bar] [last bar] [left|right] [-in-time=60]` prints the hand line above the keys at every moment, with the notes and the drawn hand; without a song it checks every line of every song and counts the faults (`-every`: short stretches, going back, warm-ups and the rest too). `-reasons`: how often each reason for a move is said, with ten examples. `CaptionTests` keeps the counts at 0 (`docs/FINGERING.md`, "The hand-position hints").
- `swift run pianotool noted <file>` reads the text the owner sends from Settings → "Things you noted" (`docs/SOMETHING-OFF.md`): for each note the place, what the screen showed at its last 12 moments, and whether today's app shows the same there or something else, with the caption checker's verdict. It reads a saved backup too.
- Before writing a lesson from a song's bars: `swift run pianotool positions <song-id>` prints each bar's hand positions, hand moves and chord fingers, as the app works them out.
- Teach me this song: `swift run pianotool teach <song-id>` prints a song's lessons and checks every sentence against the notes; without a song it checks every song and counts the faults (it also takes a file of chords). A sentence in new words needs `TeachCheck` taught to read it (`docs/TEACH-ME.md`, "As built"). `teach <song-id> -places` prints each hand's places and moves as the lines above the keys have them, `teach <song-id> -way <file.svg>` draws the pictures of the hands' ways (`docs/TEACH-ME.md`, "How the hands move").
- The touch lessons: `swift run pianotool touch lessons` prints every sentence, `touch limits` the limits and where each comes from, `touch bars [-v]` the songs with two bars for each, `touch pictures <folder>` the pictures, `touch test-piece <file>` the owner's ten minutes as a piece, `touch read <diagnostics.json>` what was played (`docs/TOUCH-LESSONS.md`).
- The app leads: `swift run pianotool lead <song-id> [learner] [-days=n]` prints a song's lessons turn by turn as a made-up learner plays them, through the real grader; without a song it plays every song with every learner and counts the goes and the broken rules (`docs/THE-APP-LEADS.md`). A sentence in new words needs `LeadCheck` taught to read it.
- Today's lesson: `swift run pianotool whole-lesson [learner] [song-id] [-days=n]` prints the lessons as a made-up learner reads them; without a learner it plays every learner and every song and counts the broken rules (`-every`: every song with four learners; `-part=1/4` for a quarter, to run side by side; `whole-lesson <learner> <song-id> -counted` prints one of them just as the count played it); `rungs` prints the warm-ups, `reading [folder]` the new bars of a week at each reading level, `speed` how long today's card and the lesson take to work out (`docs/WHOLE-LESSON.md`). A sentence in new words needs `WholeLessonCheck` taught to read it.
- See the drawn hands without an iPad: `swift run pianotool hand-svg out.svg [white key width] [key height]` (an SVG of the same shapes the app draws); `hand-svg-song out.svg <song-id> <first bar> [last bar]` draws the hands a song's bars show, as the app places them).
- Fingering: `python3 -B -m unittest tools/test_draft_fingerings.py` checks the search against trying every fingering. `FingeringLockTests` fails when a song's finger numbers change; after a deliberate change run `UPDATE_FINGERING_LOCK=1 swift test --filter FingeringLockTests` and say why in `docs/FINGERING.md`.
- Installer: `python3 -B -m unittest tools/install/test_install.py` (stand-ins for Apple's tools in `fake_tools.py`), and `shellcheck` on both scripts.
- Saved progress: `SafeProgressTests` opens a full progress file from December 2026 (never remake it to suit new code) and fails when a song's step comes to mean other bars; after a deliberate change run it with `UPDATE_STEPS_LOCK=1`. The app's word is "bar", never "measure", in anything the learner reads.
- Speed check unit tests: `python3 -B -m unittest tools/perf/test_check.py`. The cloud build's speed check compares the app's `-perfRun` measurements (score draw time, key press to the score update (the JavaScript call finishing), stutters over 50 ms) with main's app, built and run in the same job on the same machine, taking turns, four runs per song each; when a measure is over its limit, four more of each and the check decides on all eight (the second look). If main's app cannot be built or measured, it compares with `tools/perf/baseline.json` instead and says so. Rules in `tools/perf/check.py` and `docs/UX-PLAN.md`, "Speed budget".
- The one path: `swift run pianotool path` prints every line of it; `-coming` adds what is still being made.
- App files cannot be compiled on Linux; at least run `swiftc -parse` on edited app files. The cloud build compiles the iPad app.

## Docs, and what not to read

| File | Use |
|---|---|
| `docs/STATUS.md` | Current state, next action, open questions, wishlist. **Always read.** |
| `docs/SONGS.md` | The song list with levels and where each comes from. |
| `docs/GRADING.md` | Exact meanings of pass, error-free, later check, task credit, went back. |
| `docs/FINGERING.md` | How finger numbers and chord fingers are chosen, the sources, the tests, and the guide's open hypotheses. |
| `docs/technique/TEACHING-CHECK.md` | What research and exam boards say about each idea the app teaches, with how each source was read. **Read before writing advice for the learner.** |
| `docs/technique/RESEARCH-ADDITIONS.md` | Four additions from that research, in the words the owner approved: warm-up 6b, the line about resting, "How to practise" first, the one faster try. Built; "As built" says what is different. |
| `docs/TEACHER-AUDIT.md` | Automated fingering review, song by song, and the open fingering questions. |
| `docs/PIANO-SESSION.md` | The owner's checklist for the real piano. |
| `docs/PLAY-FROM-CHORDS.md` | Songs made from their chords: what the app does, how it works, the rules, the decisions. |
| `docs/BY-HEART.md` | Learn it by heart: the rules, and what was built differently from the plan. |
| `docs/TEACH-ME.md` | Teach me this song: the plan (patterns named in plain words, lessons part by part), the rules and the research behind it. |
| `docs/TEACHING-PLAN.md` | The plan for better teaching in three parts, with the research behind it and how sure each point is. The owner said yes on 27 December; the parts are built one at a time (`docs/STATUS.md` says which). |
| `docs/THE-APP-LEADS.md` | Part 1 of it, the app leads: what to build, the rules, how it is checked, and what was built differently. |
| `docs/WHOLE-LESSON.md` | Part 3, Today's lesson as one whole lesson with warm-ups that grow: the minutes, the special cases, what was decided, how it is checked. |
| `docs/TOUCH-LESSONS.md` | Seven short lessons in touch (even, joined, short …): what to build now, and what waits for the screens. |
| `docs/UX-PLAN.md` | Proposed UI and experience plan, with the speed budget any UI change must keep. **Read before changing screens.** |
| `docs/archive/` | Old plans, reviews and reports. History only: **skip unless asked.** |
| `docs/research/` | The owner's research uploads (large PDFs). **Skip unless asked.** |

Also skip unless needed: `Content/scores/*.musicxml` (thousands of lines each), `tools/sources/`, `.build/`.
