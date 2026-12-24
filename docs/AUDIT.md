# Audit of the whole app (15 December 2026)

The owner asked for an audit of the whole app at maximum effort. This is a fresh, independent look at `main` at `cd48f90` (app code identical to the screenshot build `fcaf0f4` on `ci-screenshots`). Nothing here is fixed yet: the owner chooses what gets fixed, and the coordinator sets the order and who owns which files.

**How each finding was checked.** *Checked* means one of: a test I ran (scratch tests in PianoCore, run on Linux and then deleted, never committed), a `pianotool` or browser command, a cloud simulator screenshot, or the exact lines of code named. *Judgement* means my reading of the code or of the screens, not proven by a run. Nothing was tried on the iPad or the piano: every check here is automated, in the cloud simulator's screenshots, or on Linux.

**What ran (all automated, Linux):** the 600 core tests (all pass, 225 s; the hint time test took 0.97 s against its 2.0 s limit), the 14 crash probes (all pass), the music display test (all 538 checks pass, 3 min 27 s), and 10 scratch tests written for this audit. The 18 scripted runs of the screenshot build all match what `build.yml` expects (`ci-screenshots/results.json`, compared field by field).

**The owner's choice (16 December 2026):** fix findings 1, 2, 3, 4, 5, 6, 8 and 10; not 7, 9 or 11 to 19 for now. Built by the audit chat in three pull requests, one at a time: **A** (findings 1, 2, 3, 5), **B** (6, 8, 10), **C** (4). A finding is marked **Fixed** below when its pull request lands, with what changed.

**Sizes**, as in `docs/UX-PLAN.md`: **S** about a day of agent work or less, **M** a few days, **L** a week or more. "Smoothness" is the risk the fix carries for how practice feels (`docs/UX-PLAN.md`, "Speed budget").

## The ranked list

| # | Finding | Checked? | Size | Smoothness risk |
|---|---|---|---|---|
| 1 | Keys pressed during an In time count-in are graded as mistakes; tapping along with the count-in fails a rhythm tap **Fixed (A)** | Checked | S | None |
| 2 | After a free-practice run the card says "Move on to the next step" and offers "Next step", though the step was not ticked **Fixed (A)** | Checked | S | None |
| 3 | "Count in…" stays as the message for the whole of every In time run **Fixed (A)** | Checked | S | None |
| 4 | Sideways, most songs are drawn 2 or 3 times before the music shows, and Start works while it still says "Drawing the music…" **Fixed (C)** | Checked | M | Improves it |
| 5 | Wrong-note advice names sharps in flat keys ("A♯4" where the music shows B♭4) **Fixed (A)** | Checked | S | None |
| 6 | Minuet in G (first half), written from memory, differs at bar 8 from the edition the app already has; 8 songs have empty provenance **Fixed (B)** | Checked | S | None |
| 7 | The "later check" rule: a slower warm-up the same day stops the full-speed run counting as a later check, unlike `GRADING.md` **Fixed** | Checked | S | None |
| 8 | An imported song loses its name when the app restarts ("Imported song") **Fixed (B)** | Checked | S | None |
| 9 | Imported files are read on the main thread, at import and again at every launch, with no size the practice screen can cope with | Checked (Linux), device judgement | M | None during a run |
| 10 | "Reset all progress" also resets every setting, the timing correction included, and does not say so **Fixed (B)** | Checked (code) | S | None |
| 11 | Each saved recording carries the whole score: about 1 MB per run of The Entertainer, written on the main thread as the result appears **Fixed** | Checked | S–M | Improves the moment the result appears |
| 12 | A change of hand, mode or loop on a long piece works out the hand guide three times on the main thread; the keyboard's range is recomputed on every key press **Fixed (PR #108)** | Checked (code, Linux timing) | S | Low; improves taps before a run |
| 13 | Guards for progress surviving updates are thin: no real old progress file in the tests, one damaged song entry sets all progress aside, step ticks are tied to phrase numbers **Fixed** | Judgement | S | None |
| 14 | Tests: a wall-clock limit in a debug build; findings 1–3 live in app code no test reaches; imported files meet analyses tested only on the bundled songs **(a) and (c) fixed, (b) open** | Checked | S–M | None |
| 15 | Docs that no longer match the app (a next-action check for a card that is gone, README's 46 songs, and more) **Fixed** | Checked | S | None |
| 16 | A failed extra whole-piece run moves the review earlier even when no review is due; `GRADING.md` says only a failed review does **Documented, code unchanged** | Checked | S | None |
| 17 | Wait for me: a wrong key exactly between two chord keys is pinned on either one, at random per launch (already known) **Fixed** | Checked (code) | S | None |
| 18 | "Bar" and "measure" both used for the same thing on one card **Fixed** | Checked (screenshots) | S | None |
| 19 | `PieceDrills.swift` is no longer used by the app **Removed** | Checked | S | None |

## The findings

### 1. Keys pressed during the count-in are graded as mistakes

**Fixed** (16 December 2026, pull request A, branch `claude/audit-fixes-practice`): grader **eval-3** leaves out keys pressed during an In time count-in, more than 0.2 s before the first notes, as it already did after a tap back (`Evaluator.ignoresCountIn`, `RhythmEvaluator.evaluate`); the rhythm tap the same, and its tap count leaves out the count-in; a key during the count-in no longer turns red on the keyboard. Recordings of eval-1 and eval-2 replay with their own rule and keep their grade. `CountInTests` (8 tests).

**What is wrong.** In an In time run, every key pressed during the count-in is recorded and graded. A note more than 0.2 s before the first beat matches nothing, so it becomes an "extra" note: a mistake. A learner who finds the first chord during the count-in, lets go and then plays every note perfectly gets "Not yet". After tapping back to an earlier bar the same keys are ignored, so the rule differs between the start and a restart. On the rhythm-tap screen ("Tap the rhythm of bar N", the hard parts' "Tap it"), tapping along with the count-in clicks fails the run, and each early tap is described as "a tap where the music has none (a rest, or a held or tied note)", which is not what happened. Hands-free practice needs clean runs, so a learner who does this never speeds up.

**Evidence (checked).** Scratch tests on Ode to Joy, bars 1–4, both hands, 80%: a perfect run is "No mistakes"; the same run plus the first chord (4 keys) pressed 1.5 s before the first beat is "Not yet" (4 extra notes); one key instead is "Passed, with 1 slip". Rhythm tap of the same bars with 4 taps on the count-in clicks, then every tap on time: "Not yet: try it again." and four remarks "Measure 1: a tap where the music has none…". Code: `PracticeViewModel.swift:1187` records note-ons in `.countIn`; `Evaluator.swift:480–492` drops early notes only after a seek (line 489); `BridgeViews.swift:219–223` and `RhythmOnly.taps` keep count-in taps. `docs/GRADING.md` does not say count-in keys count.

**Fix (S).** At the start of a run, treat notes earlier than the first note's acceptance window as the restart already does, in `RhythmEvaluator` and `RhythmOnly`; perhaps a gentle "Wait for the count-in" line. A new grader version (eval-3) keeps old recordings' grades on replay, as eval-2 did. Grades change only for runs with count-in keys. **Smoothness:** none; grading happens after the run.

### 2. After free practice the card says "Move on to the next step"

**Fixed** (16 December 2026, pull request A): the coach knows what the run earned (`RunCredit`). A free-practice pass on a step's screen says "This was free practice, so the step is not ticked yet." and its button is "Back to the step" (the step's bars, hand, mode and speed again; "Once more" stays beside it); with no step on the screen it offers "Once more". Only a run that earned its step hears "on to the next step". `CoachAdviceTests`; the scripted run `free-practice-pass` now also expects `"suggestion": "backToStep"` and the button's words.

**What is wrong.** When the controls no longer match the step (another hand, mode or slower speed), runs are free practice and tick nothing: that is right, and the controls say so before the run. But after a passing free-practice run the result card says "No mistakes. Move on to the next step." with a big blue "Next step", which skips to the following step while the step the screen was opened on stays unticked. The learner is told they are done when they are not. An easier version ("Melody only") shows "Move on to the next step." over a "Done" button.

**Evidence (checked).** Screenshot `29-free-practice-pass` (opened on "Full speed", played right hand in Wait for me: the card says "Move on to the next step." and "Next step"; the strip shows "Full speed" not ticked); its scripted result: `credited: false`, `completedSteps: 0`. Screenshot `42-easier-grey-played`. Code: `LessonEngine.swift:159–162` (the coach suggests the next step on any Wait for me pass, credited or not); `PracticeViewModel.swift:1401–1404` (credit is not passed to the coach), `:1688` (button title).

**Fix (S).** When the run was not credited, say so on the card ("Free practice: this step is not ticked yet") and offer "Back to the step" (`restoreStepSettings`) or Try again instead of Next step. **Overlap:** UX plan 8.4 (the look chat's next item) owns the result card's words and the buttons' names in `PracticeViewModel.swift` and `LessonEngine.swift`; best done inside 8.4 or straight after it. **Smoothness:** none.

### 3. "Count in…" stays on screen for the whole In time run

**Fixed** (16 December 2026, pull request A): at the first beat the message becomes "Play in time with the beat.", once (also after a tap back); a hands-free set keeps its own line. The scripted run behind screenshot `53c` now saves what the screen says and the cloud build expects that line.

**What is wrong.** Start in In time sets the message under the music to "Count in…". Nothing replaces it when the music starts, so it reads "Count in…" until the result, every In time run (hands-free runs show their own line instead). After tapping back it reads "Back to measure N." for the rest of the run.

**Evidence (checked).** Screenshot `53c-sync-in-time-after-note`: the first chord is played on the beat (green) and the second note is blue, while the message says "Count in…". Code: in an In time run the message is set only at `PracticeViewModel.swift:1083` (and `:739` after a tap back); the downbeat item at `:1101` clears the big number but not the message; `handleRhythmLive` sets none. No scripted run checks the message during In time.

**Fix (S).** At the downbeat, set the message once to a short line or empty. **Overlap:** `PracticeViewModel.swift` (8.4 is due to edit it). **Smoothness:** one published change at the first beat; nothing per note.

### 4. Sideways, the music is drawn 2–3 times before it shows, and Start works meanwhile

**Fixed** (16 December 2026, pull request C, branch `claude/audit-fixes-drawing`): held sideways, a score is drawn once. Every drawing the page makes while fitting a score reports its zoom and its tallest line, and the iPad keeps them, with the zoom each window size fitted at (`NotationFits` in `NotationView.swift`; kept across launches, a few kilobytes). The same window then draws at the zoom it fitted before; another window of the same width draws at the largest zoom measured whose tallest line fits (a line's height depends on the window's width and the zoom, not on its height). Songs that come with the app ship their tallest line at every 0.025 of zoom from 0.75 to 1.5 in the 11-inch iPad's width (`App/PianoTutor/Resources/notation/fit-hints.json`, measured in the browser test with `--write-hints`), so the first opening on the owner's iPad draws once too. The page still checks each drawing fits, and draws again if it does not (another iPad's width the first time, a changed song, a smaller hand's chord fingers). Start is greyed, and refused with "The music is still being drawn. Press Start as soon as it shows.", until the drawing is done; Stop is never held back; Listen still works. Checked (automated): the browser test now opens every song file sideways in the 11-inch width with the shipped hints, at two heights of the music area (333 and 400 points), and fails unless it is drawn once and fits: 180 of 180 pass (90 song files, the four songs of PR #95 included), where without hints 57 of the 90 files take two or three drawings at 333. The first drawing's size against the old fit's at 333, for the 84 files before PR #95: the same for 31 files, larger for 46 (by up to 0.16 of zoom), smaller for 7 (six by 3 % or less; Count of Five with chord names by 10 %, its line heights jump with its line breaks). The cloud build's new scripted run `sideways-draw` (screenshot `61`) opens The Entertainer sideways at the owner's size with nothing remembered, presses Start while the music is drawn, and expects Start refused and one drawing. Not checked: the time saved on the real iPad (judgement: one drawing instead of two or three); the mini and the 13-inch still draw two or three times the first time each song is opened there, then once. **Follow-up** (16 December 2026, branch `claude/audit-fix-draw-stuck`): main's build of e260dda once stayed on "Drawing the music…" for 30 s and more with Start grey (scripted run `wait-disconnect`), as Start now waits for the music. The page now answers every request at once, after every drawing and with the result; with no word for a while the request is sent once more (the page loaded again if needed), and with none again Start works as before and the music area offers Try again. Failed page loads, a page process stopped before the page had loaded and a script error on the request now count as no answer. Scripted runs `draw-lost-answer` and `draw-lost-requests` check both outcomes.

**What is wrong.** Held sideways ("Music stand"), a line of music is usually taller than the music area, so the page draws the whole score, measures it, and draws it again smaller, up to four more times. On the owner's 11-inch iPad size this happens the first time each song is opened after the app starts (the fitted size is remembered only while the app runs). One drawing of The Entertainer takes about 3.3 s in the cloud simulator, so it can be several seconds of "Drawing the music…". Start is not held back meanwhile, so a run can begin over a blank page.

**Evidence (checked).** The music display test (browser, the 11-inch sideways window, 84 song files with and without chord names): 29 need one drawing, 43 need two, 12 need three (The Entertainer, Clair de Lune, Für Elise complete, Morning Prayer, Glückes genug among them). Screenshot `44-follow-landscape`: 9 s after opening The Entertainer sideways, a run is under way (Stop, "Play the keys with a dot.", drawn hands) and the music still says "Drawing the music…"; `docs/UX-PLAN.md` flagged `44` on 14 December. The speed check measures drawing upright only (`build.yml:508`, no sideways option), so it never sees the extra drawings. Code: `canStart` (`PracticeViewModel.swift:1009`) does not look at `notation.isDrawing`; `NotationController.fitted` is a static in memory (`NotationView.swift:39`). How long it takes on the real iPad is judgement.

**Fix (M).** Keep Start as "Drawing the music…" (disabled) until the page reports it drawn; save the fitted zoom per song and window size across launches, so the second visit draws once; consider a sideways perf run in the speed check. **Smoothness:** better, not worse; no work moves into a run.

### 5. Wrong-note advice spells sharps in flat keys

**Fixed** (16 December 2026, pull request A), for the coach's advice: the written note is named as the music writes it and a played key as the piece writes that key, else from its key signature (`Score.spelledName`): "you played A4 where B♭4 is written". `CoachAdviceTests`. The hand-position words name a thumb resting on a black key it does not play from the piece's key too (`HandPlaces(preferFlats:)`, after PR #90, which edited that file).

**What is wrong.** After a failed run, the coach's line names notes with sharps whatever the key: in a flat key the music shows B♭ but the advice says A♯. On a Wait for me card the line above it (the slip line) uses the music's own spelling, so one card can name the same key two ways.

**Evidence (checked).** Scratch test: Hatikvah (D minor), a note written B♭4 played as A4 gives "In measure 2 you played A4 where A♯4 is written." 12 songs use flats (Hatikvah, Auld Lang Syne, Träumerei, Maple Leaf Rag, Clair de Lune and others). Code: `LessonEngine.swift:190–191` uses `MIDINote.name`; the slip line uses the score's spelling (`PracticeViewModel.swift:1356–1361`). A thumb resting on a black key it does not play is also named with a sharp (`HandPlaces.swift:266`).

**Fix (S).** Give the coach the score's spelling (the view model already has `noteName`). **Overlap:** 8.4 edits the coach's words in `LessonEngine.swift`; 8.7 covers "C#4" in Help me fix this. **Smoothness:** none.

### 6. A piece written from memory differs from the edition the app already has

**Fixed** (16 December 2026, pull request B, branch `claude/audit-fixes-songs`): bar 8 of Minuet in G (first half) is one A, a dotted half note, as in the Bach-Gesellschaft edition in the app, and its rights note says how that was found; the eight empty provenance records say only what is known, "no printed source is recorded" where none is (`tools/build_songs.py`, `PROVENANCE`). `FromMemoryPiecesTests` keeps Für Elise (theme) and the Minuet's first half the same as the converted editions, note for note, and checks every song has a provenance record. `docs/SONGS.md`, "Starter arrangements and where their notes come from", lists what the owner could still compare with a printed edition.

**What is wrong.** Three starter pieces say in their rights note that they were written out from memory and should be checked against a printed edition, and eight songs have an empty provenance record (no source edition, no checks), although `docs/SONGS.md` says every song's JSON carries its full provenance. Two of them can be compared with the converted, checked Mutopia editions already in the app. Für Elise (theme) matches. Minuet in G (first half) matches in the left hand, but in the right hand bar 8 is B4 then A4 (a quarter and a half note), where the Bach-Gesellschaft edition in the app has one A4 lasting the whole bar. This is the kind of mismatch that led to the removal of the eight Jewish songs earlier in December (`docs/SONGS.md`, "Removed").

**Evidence (checked).** Scratch test comparing every note's key, start and length: Minuet in G (first half) left hand 37 of 37 the same; right hand the same up to bar 8, which differs as above (the notes after it are the same, shifted by the extra note); Für Elise (theme) the same apart from its last note's length. Empty `provenance` in `auld-lang-syne`, `brahms-lullaby`, `canon-in-d`, `fur-elise`, `greensleeves`, `gymnopedie-1`, `minuet-in-g`, `prelude-in-c` (`PianoCore/Sources/Curriculum/Content/songs/*.json`); "from memory" in the rights notes of `fur-elise`, `gymnopedie-1` and `minuet-in-g`.

**Fix (S).** The owner decides (rule 3 and the spirit of rule 4): an agent can fill the eight provenance records, set bar 8 to the edition (or record why not), and find a public-domain printed source for Gymnopédie No. 1 and Prelude in C to compare. All are generated files: edit `tools/build_songs.py`. **Smoothness:** none.

### 7. The "later check" rule counts the last run of the day, not the last day

**Fixed** (17 December 2026, branch `claude/audit-fix-7-later-check`; the coordinator chose `docs/GRADING.md`'s meaning): a later check is the first unhelped run of a passage on a later day, compared with the latest run of the same passage, hand and mode from an earlier day at that speed or slower. Runs earlier the same day only stop it when they make it a repeat (that passage at that speed or faster, or already the day's check), so a slower warm-up no longer stops the full-speed run counting (`PracticePhase.classify`). The Progress page now says "A check is your first run of a passage without help on a new day, at least as fast as on an earlier day. A slower warm-up first does not stop it counting." Saved runs keep their recorded phase. `LaterCheckTests` (13 tests; the audit's scenario among them).

**What is wrong.** A later check (retention) is meant to be the first unhelped run of a passage on a later day, at that speed or faster (`docs/GRADING.md`). The code compares with the latest comparable run of any speed. So a learner who warms up slowly and then plays at full speed on the next day gets no later check: the warm-up, from minutes before, is the run it is compared with. This feeds the Progress page ("5 of 7 later checks passed", "No mistakes on a later day") and the practice plan's check. The Progress page's own wording ("on a later day than the last time you played that passage the same way") matches the code, so the two texts disagree.

**Evidence (checked).** Scratch test of `PracticePhase.classify` (`LessonEngine.swift:261–267`): day 2 at 100% straight away is a later check; day 2 at 60%, then at 100% five minutes later, is not.

**Fix (S).** Decide which is meant. If `GRADING.md`'s: compare with the latest comparable run from an earlier day at that speed or slower. Saved runs keep their recorded phase either way. **Smoothness:** none.

### 8. Imported songs lose their name after a restart

**Fixed** (16 December 2026, pull request B): the file's name (never its path) is kept in a small record beside each imported score, so the song keeps its name and its "Imported from …" line after a restart; imports saved before keep the old generic name; Delete removes both files (`ImportedSongStore`, `ImportedSongNameTests`).

**What is wrong.** A MusicXML file without a title inside takes its name from the file ("My Own Piece"). The app keeps only the score, so after the app restarts it is called "Imported song", and its note "Imported from My Own Piece.musicxml." becomes "Imported score.". Several such imports all end up with the same name.

**Evidence (checked).** Scratch test with `ImportedSongStore`: the title is "My Own Piece" when added and "Imported song" after `loadAll()`. Code: `ContentPack.swift:249–263`.

**Fix (S).** Keep the file's name beside the saved score (or write it into the saved MusicXML as its title). **Smoothness:** none.

### 9. Imported files are read on the main thread, and big ones are not limited

**What is wrong.** Reading an imported file happens on the main thread: twice when importing (the preview, then saving) and again for every imported song each time the app starts, before the first screen. The importer accepts files up to 20 MB and 200,000 notes, far more than the practice screen can draw (The Entertainer, 2,621 notes, takes about 3.3 s per drawing in the cloud simulator). If the music page's process is stopped (iOS does this under memory pressure), the app reloads the same score with no limit, so a score too big to draw could reload again and again.

**Evidence.** Checked on Linux (debug build): a valid 3.2 MB file of 2,000 bars and 24,000 notes takes 0.95 s to read, 0.14 s for the whole-piece hand guide and 0.30 s for the hints. Code: `AppModel.init` → `reloadSongs` → `ImportedSongStore.loadAll` (`AppModel.swift:63, 118`; `ContentPack.swift:257–263`); `SongsView.swift:170, 185`; `NotationView.swift:75–81`. Judgement: the launch delay and the drawing of such a file on the iPad were not tried.

**Fix (M).** Read imports off the main thread and keep them read; warn or refuse to practise above a size the page can draw; retry a stopped page once, then show the error with Retry. **Smoothness:** none during a run.

### 10. "Reset all progress" also resets every setting

**Fixed** (16 December 2026, pull request B): Reset keeps the settings, the timing correction among them (`AppProgress.resetKeepingSettings`), and the dialog says exactly what is cleared and what stays (`ProgressResetText`). `ProgressResetTests` fails if a new kind of progress is added without being named in the dialog.

**What is wrong.** Settings live inside the saved progress, so Reset replaces them too: the measured timing correction, hand size, help level, hand guide, hand hints, music size and the rest go back to their defaults. The dialog says only "Song steps, lesson results and technique history will be cleared. Imported songs stay." The placement, practice log, hard-parts ticks and easier-version ticks are cleared as well; the recordings stay.

**Evidence (checked, code).** `AppModel.swift:394` (`progress = AppProgress()`), `Models.swift:601` (`settings` inside `AppProgress`), the dialog at `ProgressAndSettings.swift:391–393`.

**Fix (S).** Keep the settings on reset (or say clearly that they reset too). **Smoothness:** none.

### 11. Each recording carries the whole score

**Fixed** (17 December 2026, branch `claude/audit-fix-11-recording-size`). **Chosen: one shared copy per song version**, not the passage's notes alone: the grade is worked out from the whole score (tempo changes, bar positions, repeats before the passage), so a trimmed score could replay differently, and a whole-piece run, the largest case, would save nothing. Each recording (version 3) now names its notes by `scoreHash`; the notes are kept once in `recordings/scores/<name>__<hash>.json`, written before the recording, each file whole or not at all, and a copy is checked against its hash when read. A copy goes once no recording saved under that name uses it (flagged recordings keep theirs). Old recordings, with their notes inside, load and replay unchanged. The diagnostics file (format 2) carries each copy once; `pianotool diagnostics` puts them back. The recording is now made (hashing, encoding) and written on a background queue; the app waits for it when it leaves the screen, asks iOS for time to finish it, and the result card knows the file's name at once. Sizes (Linux test `RecordingSizeTests`, whole piece, both hands): The Entertainer 1,021 KB per recording before, 474 KB after plus 547 KB once per song version (ten recordings: about 10.2 MB before, 5.3 MB after); Ode to Joy 52 KB before, 24 KB plus 28 KB once. The main thread no longer encodes or writes anything at the end of a run (185 ms in a Linux debug build for The Entertainer before). Checked (automated): two Ode to Joy recordings saved by main's code before the change (simulated runs, kept as `Fixtures/old-recording-*.jsonl`) replay to their original grade; new recordings of Ode to Joy and The Entertainer, both modes, replay exactly; clean-up and diagnostics tests. Not checked: the time saved on the iPad. **Found on the way (not fixed here):** in Wait for me, a wrong key equally far from two keys of the chord due names its "nearest" key from an unordered set (`Evaluator.swift`, `nearest`), so such a recording replays to a different hash about half the time; reported to the coordinator.

**What is wrong.** Every run saves a recording with a full copy of the song, so that it can be graded again exactly. For The Entertainer that copy is 534 KB, whatever the length of the passage played, and a whole-piece recording is about 1 MB. Ten are kept per song. The file is written on the main thread at the moment the result card appears, after the run's other end-of-run work.

**Evidence (checked).** Scratch test: a whole-piece Entertainer recording is 997 KB (the header with the score 534 KB), encoded in 69 ms in a Linux debug build; Ode to Joy's is 50 KB. Code: `PracticeViewModel.swift:1406–1411`, `AppModel.swift:249–251`, `TraceHeader.scoreSnapshot` (`Events.swift:114`).

**Fix (S–M).** Keep one copy of each song version (by its `scoreHash`) and let recordings point to it, or keep only the passage's notes; replays (`Replay.run`, `pianotool diagnostics`) must still match. **Smoothness:** improves the moment the result appears; nothing changes during a run.

### 12. Main-thread work before a run on long pieces

**What is wrong.** Changing hand, mode or loop clears the stored passage, and the screen then works out the hand guide for the whole passage three times and the hand-position hints twice, because the cache is kept only while a run's timeline exists. Separately, the keyboard's range is worked out from every note of the score twice on every update of the screen, which includes every key press during a run.

**Evidence.** Checked (code): `passageChanged` sets `timeline = nil` (`PracticeViewModel.swift:638`), then `refreshHandPosition` → `guidePrepared` and `placesPrepared` (which calls `guidePrepared` again), then `showHarmonyHint` → `fingeringTip` → `placesPrepared` (`:776–824`, `:646–664`); `keyboardRange` (`:751–756`) is read twice in `PracticeView.body` (`PracticeView.swift:142`). Checked (Linux, debug build): for The Entertainer's whole piece one hand guide takes 51 ms and one set of hints 23 ms, so about 0.2 s per change. Judgement: on the iPad, in a release build, a short pause on each tap before a run; the per-key range is small but needless.

**Fix (S).** Cache the prepared guide and hints by passage, hand and hand size, not by `timeline`; work out the keyboard range once per passage. **Overlap:** PR #90 makes the hand guide itself faster (`HandGuide.swift`); this is in `PracticeViewModel.swift`, so the two do not clash. **Smoothness:** low risk, slightly better.

### 13. Progress surviving updates: thin guards

**What is wrong (judgement).** Three gaps, none seen to fail yet. (a) The tests load only small hand-written progress files with no songs; no real progress file saved by an earlier version is kept as a fixture, so a change that breaks loading old progress would pass every test. (b) Loading is all or nothing for songs, lessons and skills: one entry that cannot be read sets the whole file aside and the app starts from empty progress (the copy is kept, but there is no way to restore it from the app). (c) A song's step ticks are saved by phrase number ("p3.both.60"); if a content update moves a song's phrase boundaries, the ticks silently land on different bars. The fingering and hard parts have lock files; the steps have none.

**Evidence.** Code: `AppProgress.init(from:)` (`Models.swift:629–637`, `try` for songs, lessons and skills); `ProgressStore.load` (`:779–792`); step ids from `LearningPath.generate` (`LessonEngine.swift:67–86`); fixtures in `PianoCore/Tests/PianoCoreTests/Fixtures/` (fingering and hard-parts locks only).

**Fix (S).** A fixture of a full progress file from today's build, loaded by a test; read songs one by one, setting aside only a damaged one; a steps lock (each song's step ids with their bars), updated on purpose like the fingering lock. **Smoothness:** none.

**Fixed (23 December 2026, the owner's choice).** Every part of the file, and every song, lesson and skill, is read on its own (`AppProgress.init(from:)`): a damaged one is left out, the rest stays, a copy of the whole file is kept, and the app says at launch what was lost. When none of the file can be read, the app goes back to `progress.json.last-good`, a copy written at each launch that read everything. A backup with a damaged part can be restored, and the dialog says what will be missing. `SafeProgressTests`: a made-up but complete progress file as the app writes it today (`Fixtures/progress-2026-12-23.json`, never remade), each kind of damage, and the steps lock (`Fixtures/steps-lock.txt`). Automated only.

### 14. Tests

**What is wrong.** (a) `HarmonyHintsTests.testEverySongHasAHintForEveryMeasureQuickly` asserts under 2.0 s of wall-clock time in a debug build on shared machines; it failed on main's cloud Mac at 2.075 s (14 December) and took 0.97 s on Linux today. PR #90 makes the work faster but keeps the wall-clock limit, so a slow machine can still fail it by chance. (b) The practice screen's rules (credit, free practice, the message during a run, the count-in, hands-free gating) live in `PracticeViewModel.swift` (1,732 lines), which cannot be compiled on Linux and is reached only by the 18 scripted runs on the Mac; findings 1 to 3 slipped through that way. (c) The crash probes import hostile files only; an imported score then goes through the hard parts, hand guide, hints and piece outline, which are tested on the 53 bundled songs and small made-up scores.

**Evidence (checked).** `HarmonyHintsTests.swift:121–128`; the test log of this audit; `tools/crash-probes/run.sh` (runs `pianotool check`, which only imports and describes, `main.swift:182–192`); `build.yml:383–420` (no expectation on the In time message or on the card after free practice).

**Fix (S–M).** Make the time test relative (old way against new, as `HandGuideCacheTests` does) or far looser, and leave speed to the speed check; move the credit and suggestion rules into PianoCore where they can be unit tested; run the analyses over the probe and fixture files. **Overlap:** (a) is the test PR #90 touches; coordinate with it. **Smoothness:** none.

**(a) and (c) fixed, (b) open (24 December 2026, branch `claude/clean-up`).** (a) The hint time test counts processor time in "yardsticks" (a fixed piece of work timed on the same machine, `Helpers.swift`), so a slow or busy machine has the same limit as a fast one. Normal work measured 9 to 15 yardsticks on Linux, with the processors idle or overloaded; the limit is 40, and five times the work measured 53 and failed. The check that every bar of every song has a hint is unchanged. The other time limits have at least six times the time they need and were left alone. (c) `pianotool analyse` runs the import and everything the app works out for an imported song; the crash probes run it on every probe and fixture file (33, 16 of them new), one process each, with a 60 s limit. No crash and no hang, also in 1,500 random odd files tried once. (b) The practice screen's rules are still in `PracticeViewModel.swift`; which ones to move first is a proposal to the coordinator.

### 15. Docs that no longer match the app

**Checked, each one:**
- `docs/STATUS.md`, Next action 15 asks the owner to try "New in this piece → Play bars 2–3", a card the app no longer has (replaced by "Learn the hard parts first", PR #86); the "New in this piece" drill entry still reads as current.
- `README.md`: "46 pieces" (there are 53); the Hand guide line describes the old "Move your hand" note, not the hand hints.
- `docs/SONGS.md`: "Each song's JSON carries its full provenance and rights note": eight have no provenance record (finding 6).
- `docs/GRADING.md`: "Later check" (finding 7); the review schedule (finding 16).
- `docs/UX-PLAN.md`, "Also found": `04` is no longer blank; `44` still shows "Drawing the music…" during a run (finding 4).
- Screenshots `34d` and `34e` are still named `song-new-in-this-piece` and now show the hard parts card.
- `AGENTS.md`'s map lists the song sources but not `tools/original_jazz.py`.

**Fix (S).** One docs pass. **Smoothness:** none.

**Fixed (24 December 2026, branch `claude/clean-up`)**, except the `docs/STATUS.md` lines, which go with that file's shortening: README (61 pieces, the Hand guide line, "Carry on"), `docs/GRADING.md` (the review schedule), `docs/PIANO-SESSION.md` (names of screens), `AGENTS.md` (the map, the crash probes), and the screenshots, now `34d-hard-parts-card-arabesque` and `34e-hard-parts-card-fur-elise-narrow`. Every song has had a provenance record since finding 6.

### 16. A failed extra whole-piece run moves the review earlier

**What is wrong.** A passing whole-piece run before its review is due changes nothing, but a failing one steps the review back: the next check comes sooner. `docs/GRADING.md` says "a failed review steps it back", not any failed run. Defensible teaching, but undocumented and lopsided.

**Evidence (checked).** Scratch test of `SongProgress.recordFullRun` (`LessonEngine.swift:441–453`): review step 3, next check on 26 January; an extra pass before then changes nothing; an extra fail moves it to step 2 and 23 January.

**Fix (S).** Decide; then change the code or the doc. **Smoothness:** none.

**Documented, code unchanged (24 December 2026).** `docs/GRADING.md`, "Review schedule", now says what the app does. Found while checking: after a failed review the card always says the piece "will come back for review tomorrow" (`AppModel.recordAttempt`), but from a gap of 7, 14 or 30 days it comes back in 3, 7 or 14 days. Left as it is, for the owner to decide with this finding.

### 17. Wait for me: a wrong key between two chord keys

**What is wrong (already known, `docs/STATUS.md`, Open checks).** A wrong key exactly between two keys of the chord due is pinned on whichever the set of keys lists first, and that order changes each time the app starts. So the × on the music, the slip line and Help me fix this can name either note, and a recording replayed later can come out different from the original in that detail (the grade itself, pass or not, does not change).

**Evidence (checked, code).** `Evaluator.swift:393` (`group.pitches.min`, a `Set`).

**Fix (S).** Break the tie by a fixed rule (the lower key). The pass rule is untouched. **Smoothness:** none.

### 18. "Bar" and "measure" for the same thing

**What is wrong.** One result card says "You played C♯ where G was due, bar 1" above "Measure to work on: 1" (`14`); the song page has "Today's focus: Measures 10–11" above "Bars 11–12" (`03`); Progress has "Bars 1–4" over "Measures 1–4" (`09`). **Overlap:** an input for 8.7 (words), the look chat's. **Size S. Smoothness:** none.

**Fixed (23 December 2026, the owner's choice).** The app, its songs' texts and its lessons say "bar" everywhere. The time-signature lesson says once "(also called a measure)". Code names and the MusicXML format keep "measure".

### 19. Unused code

`Curriculum/PieceDrills.swift` (283 lines, with its tests and `pianotool drills`) is no longer used by the app since the hard parts card replaced "New in this piece". Keep or remove on purpose. **Size S. Smoothness:** none.

**Removed (24 December 2026, branch `claude/clean-up`)**: `PieceDrills.swift`, its eight tests and `pianotool drills`. No app code used them. The hard parts have their own drills and tests (`HardPartsTests`).

## Checked and found sound

- Disconnects: Wait for me pauses and carries on; In time stops ungraded; a disconnect in the release tail ends the run cleanly (code, and the scripted runs `wait-disconnect`, `wait-reconnect`, `rhythm-late-disconnect`).
- Leaving the app during an In time run or hands-free set stops it without saving; Wait for me waits (`PracticeViewModel.appLeft`, `PracticeView.swift:191–193`).
- Grading times come from Core MIDI's time stamps, not the screen (`MIDIManager.swift:139–157`).
- Stale callbacks after Stop, a change of passage or leaving are dropped by the attempt token (`AttemptLifecycle`), including the release tail (`stop-in-tail`).
- Imports: entities refused, numbers range-checked, zip bombs bounded; the 14 crash probes pass.
- Saved progress is written at once when the app leaves the screen, and an unreadable file is kept as a copy rather than overwritten.
- The hand hint band keeps one line per hand for the whole passage, so the music does not move during a run (`HandPlaces.lines`).
- Music drawing: every expected note is found in every song's drawing, and every line stays whole on screen while followed, in five iPad window sizes (browser test).

## Overlap with work in progress

- **PR #90** (`claude/hints-faster-mac`): touches `HandGuide.swift`, `HarmonyHints.swift`, `Score.swift`, `HandPlaces.swift`, `FingeringTips.swift` and the hint time test. Finding 14(a) is about that test; finding 12 is in `PracticeViewModel.swift` and does not clash.
- **Look chat, UX plan 8.4 next, then 8.3, 8.6, 8.5, 8.7, 8.8:** 8.4 owns the result card (`PracticeView.swift`), the buttons' names (`PracticeViewModel.swift`) and the coach's words (`LessonEngine.swift`), so findings 2, 3 and 5 touch its files: fold them into 8.4 or schedule them right after it. Finding 18 is input for 8.7.
- Everything else here touches files no chat has claimed in `docs/STATUS.md`.
