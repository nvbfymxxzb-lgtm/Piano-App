# Review brief: completion report

This report covers the thirteen tickets in the Claude implementation brief that came with the deep review (T1–T13), built on branch `claude/piano-tutor` on November 15, 2026. Each ticket was reproduced against the code before it was changed. It then got its own tests, and lives in its own commit.

**Evidence levels used below:**
- **Tested**: an automated test ran and passed.
- **Statically reviewed**: the code was read; no test runs it.
- **Screenshot-inspected**: a simulator screenshot was looked at; that shows layout, not behaviour.
- **Not tested**: nothing has exercised it.

A screenshot or a test name is never counted as evidence of behaviour on its own.

## How it was tested

| What | Command | Result |
|---|---|---|
| Core tests, Linux | `swift test` in `PianoCore` (Docker `swift:6.0-noble`) | **183 tests, 0 failures** at `155fc08` |
| Core tests, macOS | cloud build job "Core tests (macOS)" | passed on every push from `7230d9a` on |
| iPad app build | cloud build job "iPad app build and screenshots" (`xcodebuild`, iPad simulator) | see the run table |
| Scripted simulator runs | seven `-uiAutoPlay` scripts; the step "Check what each scripted run saved" compares each run's saved result with expected values | 7 of 7 matched from run 43747012252 on |
| App source, Linux | `swiftc -parse` on every app file | parses; this is a syntax check only, and the real compile is the cloud build |

**Cloud build runs:**

| Run | Commit | Result |
|---|---|---|
| 43744643646 | `7230d9a` (Batch 1) | App built. The outcome check failed: two scripts saw 5 and 6 recordings instead of 1. The cause was the test harness, not the app: the recordings folder survived between scripted launches. It is fixed in `240fbf4` by clearing it. |
| 43745511526 | `240fbf4` (T8) | App build failed: `MIDIRouting.Choice` had no public initializer. Fixed in `9529607`, and `PublicAPITests` now covers it. |
| 43746705036 | `d040511` (T9) | App build failed: ambiguous `Int.init` under the iOS SDK in `MIDIManager`. Fixed in `b3e4de9`. |
| 43747012252 | `967a3a0` (T10) | **Green**: core tests, app build, 7 of 7 scripted outcomes. |
| 43747956155 | `c2fef9a` (T11) | **Green.** |
| 43748651133 | `155fc08` (T12, T13, docs) | **Green**: core tests, app build, 7 of 7 scripted outcomes. Screenshot-inspected: placement (`20`), plan (`21`), the reading lesson with staff questions in both clefs (`22`), rhythm tap with the pickup drawn (`24`). |

Screenshots of the latest build are on the `ci-screenshots` branch, with `results.json` holding each scripted run's saved outcome.

## Per ticket

### T1. Finite duration observation — `7230d9a`
- **Reproduced:** a key released with the pedal still down, and the pedal never lifted, crashed the metrics with "arithmetic overflow" (an `Int64.max` sentinel was multiplied).
- **Failing tests first:** `T1FiniteDurationTests.testKeyUpWithPedalStillDownDoesNotCrash`, `testOtherEdgeCasesAreSafe`.
- **Change:**
  - A note's end is either a time, or "still sounding when the recording ended". It is judged only on what was observed.
  - Comparisons no longer multiply large values.
  - Scoring closes at the last attack; a short tail of up to 1.5 s records releases and the pedal.
- **Migration:** none.
- **Tests:** 2, passed. Also covered by the `rhythm-pedal-held` scripted run (passed, one recording saved).
- **Limits:** real-piano pedal values are not tested.

### T2. Interruption policy — `7230d9a`
- **Reproduced:** a disconnect at 95% of an in-time run still passed; one at 50% was "inconclusive".
- **Failing tests first:** `T2InterruptionTests` (4).
- **Change:**
  - New result: `interrupted`. Any disconnect during an in-time run gives it, and so does a wait-mode run still disconnected at the end.
  - Interrupted runs are never graded and never move a review; they are counted separately.
- **Migration:** none; the new field defaults to 0.
- **Tests:** 4, passed. Scripted runs `wait-disconnect`, `wait-reconnect` and `rhythm-late-disconnect` matched.
- **Limits:** real Bluetooth drops are not tested.

### T3. Pass versus error-free — `7230d9a`
- **Reproduced:** a pass with a wrong note was stored as a "clean run".
- **Failing tests first:** `T3PassVersusErrorFreeTests` (6).
- **Change:**
  - Passed and error-free are separate: error-free means passed, no mistakes, no hints.
  - One shared wording for results (`RunLabel`).
  - Trends compare only like-for-like runs.
- **Migration:** the old `cleanRuns` loads as passes, with error-free marked unknown rather than estimated. It is never written again.
- **Tests:** 6, passed. Scripted runs `wait-one-slip` (pass, not error-free) and `wait-no-mistakes` matched.

### T4. Lesson and retention integrity — `7230d9a`
- **Reproduced (statically reviewed):**
  - lesson completion ignored unanswered questions;
  - self-checks counted as mastery;
  - two immediate successes moved a skill to its second review box.
- **Failing tests first:** `T4LessonIntegrityTests` (7).
- **Change:**
  - Lesson scores use every required task.
  - Self-checks never earn mastery; revealed answers count as assisted.
  - Partial lessons save and resume.
  - A skill advances only when its review is due.
- **Migration:** a tolerant decoder for old lesson progress.
- **Tests:** 7, passed. The lesson screens are screenshot-inspected only.

### T5. Spelled intervals — `070045d`
- **Reproduced:** 597 of 1,800 generated written-interval questions had a wrong answer: the name came from semitones alone.
- **Failing tests first:** `T5WrittenIntervalTests` (3), checked against an independent truth table.
- **Change:**
  - Questions keep both written notes; the name comes from letter count and semitones.
  - The tritone is named by spelling.
  - Diminished fourth and augmented unison are left out of beginner questions.
- **Migration:** none.
- **Tests:** 3, passed.

### T6. Dotted metronome units — `070045d`
- **Reproduced:** an imported "dotted quarter = 60" was read as quarter = 60.
- **Failing tests first:** `T6MetronomeTests` (5).
- **Change:**
  - The importer reads `beat-unit-dot`, and `<sound tempo>` wins over the printed mark.
  - The display shows ♩. in compound meters, and the writer writes the dot.
- **Migration:** none.
- **Tests:** 5, passed.

### T7. Replay contract — `b54b5f3`
- **Reproduced (statically reviewed):** recordings stored neither the grading settings nor the score, so a replay could grade differently.
- **Failing tests first:** `T7ReplayContractTests` (6).
- **Change:**
  - Trace header version 2 stores the tolerances, help level, a score snapshot and hash, the original result and report hash, and the input route.
  - `Replay.run` reports whether the replay matches the original.
  - `pianotool diagnostics` prints MATCH or DIFFERS, plus experiment flags.
  - The tolerances are frozen at the start of each attempt.
- **Migration:** old version-1 traces replay with defaults, and the output says so.
- **Tests:** 6, passed.
- **Limits:** live-versus-replay equality on the real piano is a stop-gate item.

### T8. Select the actual piano — `240fbf4`, build fixes `9529607` and `b3e4de9`
- **Reproduced (statically reviewed):** the app listened to every MIDI source and sent to every destination, and the route was guessed.
- **Failing tests first:** `T8MIDIRoutingTests` (6).
- **Change:**
  - One input and one output are chosen.
  - A saved choice is kept even while its device is absent; the piano then counts as disconnected, and another input never takes over.
  - With several candidates, the learner chooses. The route comes from the endpoint's driver.
  - A chooser is added under Connection.
- **Migration:** none (the choice is saved in UserDefaults).
- **Tests:** 6, passed. The app compiles (green from run 43747012252).
- **Limits:** not tested on hardware: two inputs, rename/reconnect, MIDI echo, USB and Bluetooth together. The piano checklist covers them in 7b.

### T9. Conservative musical metrics — `d040511`
- **Reproduced (scratch test):**
  - in 6/8, quarter notes cut to a quarter of their length went unnoticed;
  - repeated pitches gave 0% legato and a "join the notes" cue;
  - a pedal lift with no re-press, or a re-press 2 s late, counted as clean;
  - a pedal held from the start was missed;
  - a left-hand-melody piece got "melody on top".
- **Failing tests first:** `T9ConservativeMetricsTests` (22) and `T9CalibrationTests` (3). They cover the brief's fixtures:
  - left-hand melody, deliberate staccato, slur end, breath mark, crescendo, ties, rests, repeated pitches, last note sustained;
  - 50% and 100% tempo, wait-mode proportional playing, an unsteady wait-mode tempo, 6/8;
  - pedal held at start, lift without re-press, very late re-press, early catch, release-only, hold-through, unknown tasks, missing or partial pedal data.
- **Change:**
  - **Intent:** `MusicalIntent` (melody hand, touch, dynamics), where unknown is never graded. The importer reads staccato, slurs, breaths and fermatas, and dynamics and hairpins.
  - **Legato:** judged only where the music asks for it.
  - **Note length:** "long note" means a written quarter or longer, in any meter. Wait mode uses the learner's steady local tempo, or says nothing.
  - **Melody and loudness:** melody advice needs a stated melody hand; loudness outliers only for pieces meant at one level.
  - **Pedal:** pedal tasks with a bounded re-press; the early-catch copy no longer claims a gap.
  - **Calibration:** a tap-to-click correction showing count, median and spread. A value is offered only after two steady trials agree, and saved only on confirmation.
- **Migration:**
  - The new song and score fields are optional, so old files load.
  - Two older tests were updated to the new definitions: legato now needs a stated legato touch, and melody advice a stated hand.
- **Tests:** 25, passed. The calibration screen is not screenshot-inspected (no piano in the simulator).
- **Limits:**
  - Each bundled song's intent is the author's draft judgement.
  - All thresholds need the real piano.
  - The advice is informational, pending teacher and hardware checks.

### T10. Saved, reversible starting point — `967a3a0`
- **Reproduced (statically reviewed):**
  - the hand-independence question pointed at `p4.4` ("How to practise");
  - the level was the highest box ticked, so a pedal-only answer gave level 4;
  - nothing was saved.
- **Tests:** `T10PlacementTests` (9) cover the brief's five personas:
  - no experience;
  - good reader with weak chords;
  - chord player with weak reading;
  - pedal-only;
  - returning player.

  They also cover the easier/harder override, survival across a restart, and that placement grants no mastery. These were written alongside the implementation; the old behaviour was confirmed by reading the code.
- **Change:**
  - Four areas, two statements each; the weakest area sets the level, never above 3.
  - One next action, with its reason.
  - Saved in progress; Songs "Continue" uses it.
  - An optional two-measure check that leaves progress untouched.
- **Migration:** the new optional `placement` field. A damaged one is dropped without losing the rest.
- **Tests:** 9, passed. The screen is in the screenshot list as `20-placement`.

### T11. Reading and rhythm bridges — `c2fef9a`
- **Reproduced:** no reading or rhythm-only practice existed (statically reviewed).
- **Tests:** `T11BridgeTests` (10) cover:
  - 4/4, a 3/4 pickup, 6/8 beat labels, rests, a delayed start, and a tie across the bar;
  - a missed tap named by measure and beat;
  - pitch ignored, chords counted as one tap;
  - remarks that agree with the saved evaluations;
  - a first success that reads one staff only;
  - staff-note and step/skip answers.
- **Change:**
  - New unit P0, three skippable lessons tied to real two-measure phrases.
  - `RhythmOnly` grading.
  - Play-the-shown-note questions drawn as real notation.
  - Phrase blocks count as lesson tasks.
  - Placement points new readers and new counters to these lessons.
- **Migration:** the new optional block fields.
- **Tests:** 10, passed. The build is green (run 43747956155). Screens `22`–`24` are for screenshot inspection.
- **Limits:**
  - The rhythm-tap screen has not been driven by a simulated piano.
  - MIDI cannot certify fingering.
  - The lesson text is a draft.

### T12. Session plan and retention — `eab530b`
- **Reproduced (statically reviewed):**
  - no plan existed;
  - the Progress screen led with one error-free percentage across every passage, hand and mode;
  - acquisition and retention were not told apart.
- **Tests:** `T12SessionPlanTests` (6) cover:
  - a plan with no setup;
  - one due review even when two are due, plus the chosen goal;
  - changing the goal;
  - the focus loop using a repeated trouble spot;
  - acquisition versus retention: same day, next day, assisted, and a different passage;
  - one next action at the end;
  - feedback tied to the exact recording, which survives pruning and appears only in a diagnostics export.
- **Change:**
  - A 5, 10 or 20 minute plan from Songs.
  - Each run is tagged with its phase, and retention is counted per song.
  - The Progress screen leads with later checks.
  - "This grade seems wrong" on the result.
- **Migration:**
  - New optional fields: `phase`, `retentionChecks`, `sessions`, `gradeFeedback`.
  - Diagnostics gain an optional `feedback`.
  - Old files load.
- **Tests:** 6, passed. The plan screen is `21-plan` (screenshot inspection).
- **Limits:**
  - The plan's done-marking relies on the attempt count rising while an item is open (statically reviewed).
  - Multi-day use is a stop-gate item.

### T13. Three checked pieces and iPad polish — `94cc48e`
- **Reproduced:**
  - no song recorded a source edition or checks;
  - lesson demonstrations kept sounding after leaving the screen, because queued notes were not cancelled (statically reviewed).
- **Tests:** `T13CheckedPiecesTests` (4):
  - three level-1 pieces carry a record and none claims to be checked;
  - the badge needs a sign-off, an edition and every check;
  - a review state above draft without a sign-off is a content error;
  - queued demos are dropped after leaving.
- **Change:**
  - Provenance records for Ode to Joy, When the Saints and Amazing Grace, with every check pending and no invented edition or sign-off.
  - The song page shows the record.
  - Cancellable demonstrations.
  - Screenshots of the new screens, a portrait practice screen, and three screens at an accessibility text size.
- **Statically reviewed:** keyboard feedback already uses shapes as well as colour (a dot for next, a check for right, a cross for wrong).
- **Not tested:**
  - portrait and landscape on a real iPad;
  - the full-screen score and zoom;
  - accessible control order with VoiceOver.
- **Gate:** the "checked" badge waits for a musician's sign-off against a chosen edition. That is not done, and is not marked as done.

## Stop gates (not done, by design)

- **Real piano:**
  - repeated pairing and reconnect; all keys and the pedal;
  - removing one of two inputs; USB, Bluetooth and audio routes;
  - five calibration trials per route; MIDI echo;
  - block and rolled chords; a sustained ending;
  - live-versus-replay equality; backup and restore; multi-day learning.

  The checklist is `docs/PIANO-SESSION.md`. No hardware results have been produced or assumed.
- **Teacher or edition:**
  - arrangement accuracy, fingering and physical comfort;
  - pedal tasks, phrasing and articulation goals;
  - difficulty calibration.

## Permissions

The work was committed and pushed to `claude/piano-tutor` only. Nothing was merged to `main`, and no repository settings were changed. Earlier in the project, `main` was fast-forwarded after a green build at the owner's request; that is left for the owner to decide for this batch.
