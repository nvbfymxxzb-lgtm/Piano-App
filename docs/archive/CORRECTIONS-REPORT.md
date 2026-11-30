# Correction brief R1–R12: handoff evidence

**Commits:**
- Reviewed baseline: `155fc08` (the review). Work started from `15574e4`, which differs from `155fc08` only in the completion report.
- Result: `9cce635` on `claude/piano-tutor`.
- Not merged to `main`. No repository settings, accounts or purchases were touched.

**Evidence levels:**
- **Tested**: an automated test ran and passed.
- **Simulator-checked**: a scripted run through the real iPad screens in the simulator, with its saved outcome compared to expected values by the cloud build.
- **Statically reviewed**: the code was read.
- **Not tested**: nothing has exercised it.

Nothing here is a physical-piano or teacher check.

## Test counts

| Run | Result |
|---|---|
| Faithful checkout, before any change (`15574e4`, binary fixtures included) | 183 existing tests + 8 review characterization tests = **191 passed, 0 skipped**. All 8 characterization tests passed, so every finding reproduced. |
| Import crash probe, before | `pianotool check overflow-divisions.musicxml` exited **132** (arithmetic overflow, `ScoreImporter.swift:302`). |
| After (`9cce635`, Linux, Swift 6.0) | **226 passed, 0 failed, 0 skipped.** This includes 42 correction regressions (`CorrectionsTests.swift`) and a public-API test for the new entry points. The characterization file was removed once each finding had a regression asserting the intended behaviour. |
| Import crash probes, after | `tools/crash-probes/run.sh`: 14 hostile files, each in its own process. **11 refused with an explanation (exit 1), 3 imported safely with the bad tempo ignored (exit 0), 0 crashes.** The cloud build runs this on every push. |

**Regression tests per finding** (all passing):

| Finding | Test class | Tests |
|---|---|---|
| R1 | `R1TaskIdentityTests` | 3 |
| R2 | `R2LessonCreditTests` | 4 |
| R3 | `R3RhythmOnlyDisconnectTests` | 2 |
| R4 | `R4MIDIPinningTests` | 4 |
| R5 | `R5ImportNumbersTests` | 6 |
| R6 | `R6TailLifecycleTests` | 4 |
| R7 | `R7PlanCheckOutcomeTests` | 2 |
| R8 | `R8StrictRetentionTests` | 3 |
| R9 | `R9HonestWordingTests` | 2 |
| R10 | `R10FirstPlanSliceTests` | 3 |
| R11 | `R11ReleaseOnlyTests` | 4 |
| R12 | `R12EarliestEndTests` | 5 |

## Simulator evidence through the real screens

These are new scripted runs. They drive the actual practice and rhythm-only screens with the simulated piano, through the same path real MIDI uses, and the cloud build compares what was saved.

| Script | Finding | Expected and observed |
|---|---|---|
| `free-practice-pass` | R1 | Opened on "Whole piece, full speed", switched to right hand + Wait, played perfectly: result pass, `credited: false`, `completedSteps: 0`. |
| `stop-in-tail` | R6 | A passing run with the last key held, Stop pressed during the tail, state read 3 s later: `attempts: 0`, `gradedRuns: 0`, no summary, no recording. |
| `tap-in-time` | R9 | 8 of 8 on time: "Every tap in time." |
| `tap-one-late` | R9 | 7 of 8 on time: "Passed, with some taps early, late or missing." |
| `tap-disconnect-half` | R3 | Piano drops out halfway: result `interrupted`, `graded: false`. |

Run 43754795625 (`24cf034`): the app compiled, and 11 of 12 scripted outcomes matched, including `stop-in-tail` and all three rhythm-only runs. `free-practice-pass` wrote no result because the build stopped waiting before the whole piece finished; its wait was raised from 14 s to 24 s. Run 43767677043 (`9cce635`): app built, core tests and crash probes passed, 11 of 12 scripted outcomes matched again. `free-practice-pass` still saved nothing. The cause was the script, not the app: it started the run in the same moment it changed hand and mode, and the screen's change handlers then (correctly, per R1/R6) cancelled the running attempt. The script now waits a second before starting, as a learner would. The run after this fix is recorded at the end.

## Before and after, per finding

- **R1:**
  - Before: a right-hand Wait pass completed "Whole piece, full speed"; lesson phrases could not check what was played.
  - After: Start freezes an `AttemptSpec`, and credit needs a matching `TaskAssignment`. Controls lock while busy. A "Free practice" label shows when the controls differ from the step. Lesson phrases, the scale exercise and the placement check receive the spec. *Tested, and simulator-checked.*
- **R2:**
  - Before: reopening and finishing a completed lesson on a due day advanced the skill box.
  - After: answers carry a time, and skills are credited only for a complete set of answers newer than the last credit. Older completed lessons load as already credited. *Tested.* The "Answer the questions again" button is statically reviewed.
- **R3:**
  - Before: a rhythm-only disconnect became missed taps and a failed task.
  - After: the screen installs the connection handler and `RhythmOnlySession` reports the run as interrupted. It is shown as not graded and never earns task credit or failure. *Tested, and simulator-checked (halfway).* Disconnects during the count-in and after the last onset are tested in the core.
- **R4:**
  - Before: an auto-selected input silently switched to another device.
  - After: `MIDIRouting.Tracker` pins the automatic choice and reports any endpoint change as a disconnect, then a connect. Adding a second input keeps the first. *Tested*; the MIDIManager wiring is statically reviewed. **Not tested on hardware.**
- **R5:**
  - Before: crash, exit 132.
  - After: range-checked numbers, overflow-safe `Rational` (same exact values), saved-fraction validation, and a timing safety check at import. *Tested, and probed in separate processes.*
- **R6:**
  - Before: Stop could be followed by a delayed save; an old timer could cut a new attempt short.
  - After: a token per attempt, and a tail that completes exactly once. The rule is that Stop, Listen, leaving the screen or changing settings discards an attempt in its tail. *Tested with a fake clock, and simulator-checked.*
- **R7:**
  - Before: a disconnected plan check could show "Check passed" from an older run.
  - After: each item takes its result from its own run: passed, not yet, not graded, or a different task. *Tested*; the plan screen wiring is statically reviewed.
- **R8:**
  - Before: 100% one day and 40% the next counted as retention.
  - After: retention needs the same or a faster speed, no hint and no note names shown. *Tested.*
- **R9:**
  - Before: imperfect passes were called "Two clean runs" and sped up; "Every tap in time" appeared with late taps.
  - After: the speed-up needs two error-free passes; the rhythm-only wording comes from a tested core rule and shows on-time counts. *Tested, and simulator-checked.*
- **R10:**
  - Before: a new song's plan started with the whole piece at 100%.
  - After: it starts with the first playable step not yet done; the whole-piece check is kept for learned pieces. Pickup and one-hand cases are tested. *Tested.*
- **R11:**
  - Before: a release-only lift with an immediate re-press was clean.
  - After: the pedal must stay up until the next mark or the passage end. A re-press inside that span is named, and a short recording is unknown. *Tested.*
- **R12:**
  - Before: a later key-up overrode an earlier all-notes-off.
  - After: the earliest end wins, a held sustain pedal still sustains, a disconnect leaves the length unknown, and resets match by channel. The metric stays informational. *Tested.*

## Still to check on the real piano (not done)

- Pairing and reconnecting repeatedly.
- Two inputs at once, and an automatic choice when a device is replaced.
- USB and Bluetooth routes.
- Disconnects in rhythm-only lessons.
- Stop during the release tail with real key and pedal timing.
- All-notes-off behaviour on the FRP-1 (whether it sends one, on which channel, and how it treats the pedal).
- Release-only pedal moments.
- Calibration trials.
- Multi-day retention with real lessons.

The checklist is `docs/PIANO-SESSION.md`. A teacher or edition check is still needed for arrangements, pedal tasks and difficulty.

## Final cloud build

**Run 43768735335, commit `046d118`: green.**

| Job or step | Result |
|---|---|
| Core tests (macOS) | passed |
| Import crash probes | 14 files, 0 crashes |
| iPad simulator build | succeeded |
| Scripted outcomes | **12 of 12 matched** |

The 12 scripted outcomes are the seven earlier runs plus the five correction scripts:
- **`free-practice-pass` (R1):** pass, 62 of 62 notes, played right hand + Wait, `credited: false`, `completedSteps: 0`.
- **`stop-in-tail` (R6):** nothing saved, no summary.
- **`tap-in-time`, `tap-one-late` (R9):** the right wording for each.
- **`tap-disconnect-half` (R3):** interrupted, not graded.

The screenshots and `results.json` from this build are on the `ci-screenshots` branch. All of this is simulator evidence, not a physical-piano check.
