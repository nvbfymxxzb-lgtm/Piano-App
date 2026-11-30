# Piano Tutor: roadmap from here

Written November 15, 2026. Builds on the uploaded **Piano Continuation Plan**, the **comparative study of five piano apps**, and the **university research library** (all three are in the repository root as PDFs, with Markdown sources in `Piano-Editable-Research-Pack.zip`). This document does not repeat their reasoning; it updates the facts, decides the order, and says who can do each step.

## 1. What has changed since the continuation plan was written

The continuation plan was careful to say it could not run anything. Some of its open questions now have answers:

| Question in the continuation plan | Status now | Evidence |
|---|---|---|
| Do the 58 tests pass? | **Yes**, on Linux and on macOS | Cloud build runs 3–6, `Core tests (macOS)` job |
| Does the iPad app build? | **Yes**, for the iPad simulator | Cloud build runs 1–6, `iPad app build` job |
| Does it launch, and do the screens look right? | **Yes**, 11 screens checked | Screenshots on the `ci-screenshots` branch |
| Does it work with the FRP-1 and a real iPad? | **Still unknown** | The simulator has no Bluetooth or MIDI |
| Are the grading windows right? | **Still unknown** | Needs measurements on the piano |

Its four code findings were checked against the source and **all four are correct**:

1. `WaitModeSession.resume()` is never called. After a disconnect the screen says practice "is paused", but the attempt has ended.
2. `TechniqueMetrics.pedal` is never called, and no song file has the chord-change points it needs.
3. The "how did this piece feel" rating is saved but nothing reads it.
4. The Progress screen leads with minutes practised, not with how cleanly you played.

## 2. Who does what

The continuation plan puts the hardware session first and holds code work until after it. Most of its Phase 1 items don't need the piano, so they can be done in the cloud while you wait for a free evening at the Mac. That way, the build you test on the piano is already the honest, fixed one.

| Who | What | Needs |
|---|---|---|
| **Claude, in the cloud** | Code fixes, new features, tests, the cloud build | Nothing from you, except reviewing the changes |
| **You, at the piano** | Pairing, latency, chords, grading fairness, learning a piece through the app | Mac, iPad, FRP-1, an hour at a time |
| **You or a teacher, with a printed edition** | Checking the song arrangements note by note | A public-domain edition (for example from IMSLP) |

## 3. The plan

Each item has an **acceptance test**: what has to be true for it to count as done. Items marked ☁️ can be done in the cloud now; 🎹 needs you at the piano; 📖 needs an edition or a teacher.

### Stage A: make every promise true (☁️) — **done November 15, 2026**

All eight items are built and tested (69 core tests). A8's bundle identifier still waits for your choice.

These are the continuation plan's Phase 1, plus what the piano session will need.

| # | Item | Acceptance test |
|---|---|---|
| A1 | **Disconnect really pauses.** Wire `resume()` so a reconnect continues a wait-mode attempt where it stopped. | A new test: disconnect mid-attempt, reconnect, finish; the grade covers the whole passage and nothing is marked wrong during the gap. |
| A2 | **Pedal feedback: wire it for three pieces.** Add chord-change points to Gymnopédie, the Lullaby and the Prelude in C (plain data in `tools/build_songs.py`). Show "pedal held through a chord change" after a clean run in those pieces only. Elsewhere, say nothing about the pedal. | Tests on recorded traces: a clean change, a blurred change and an early change are each reported correctly; pieces without chord data show no pedal feedback. |
| A3 | **Clean runs as the headline.** The Progress screen leads with clean-run ratio and an errors-per-attempt trend, per song and overall. Minutes move to second place. | Unit test on the calculation; screenshot of the new Progress screen. |
| A4 | **Next-day check for songs.** Once a song's full-speed step passes, it comes back "tomorrow" in the Continue section, then on the 3/7/14/30-day schedule skills already use. The message is "come back tomorrow; it often feels easier after sleep". | Test that a pass schedules the next review; Continue lists due songs first. |
| A5 | **Use the difficulty ratings.** Show your "felt too hard / too easy" ratings next to the computed level in the song list, and add `pianotool ratings` to compare them. | Ratings appear in the list; the tool prints computed against felt difficulty. |
| A6 | **Back up progress.** Export and import of the progress file, through the iPad's share sheet. | Round-trip test: export, wipe, import, and progress is identical. |
| A7 | **Diagnostics for the piano session.** Keep the last 10 recordings per song (not just 1). Add **Settings → Export diagnostics**: recordings, calibration results and piano details in one file you can send back. | Test that old recordings rotate out; the exported file re-grades identically with `pianotool`. |
| A8 | **Housekeeping.** Move the research files into `docs/research/`, with the Markdown unpacked so changes can be compared. Stop PDF and zip uploads from triggering a Mac build. Rename the bundle identifier once you choose one. | No root-level clutter; uploading a document doesn't start a build. |

### Review brief, batches 1–3 (☁️) — **built November 15, 2026; the piano and teacher gates are still open**

The deep review's thirteen tickets (T1–T13) are built and tested in the cloud. Each one is in its own commit, and `docs/REVIEW-COMPLETION.md` reports per ticket what was reproduced, the tests, the changes, the migrations and the limits. What the cloud cannot do waits for the stop gates:
- **Real piano:** pairing, pedal, two inputs, routes, calibration, echo, replay equality, multi-day use.
- **Teacher or edition:** arrangements, fingering, pedal tasks, phrasing, difficulty.

Stage A3's "clean-run ratio as the headline" is replaced. The Progress screen now leads with later unassisted checks, and no longer shows one ratio across unlike tasks (T12).

### Stage B: the piano session (🎹, when you're at the Mac)

**Ready for you:** the printable checklist is `docs/PIANO-SESSION.md`. `setup.sh` now asks for the bundle identifier itself.

This is the continuation plan's Phase 0, run on the Stage A build. Follow its seven tests in order (pairing ×10, all 88 keys and the pedal, five latency calibrations, grading at 60% tempo, rolled against broken chords, demonstration through the piano, disconnect mid-attempt). At the end, use **Export diagnostics** (A7) and send me the file.

From that file, I tune the timing windows offline by re-grading your recordings, and send back a build with your piano's numbers. The README then gets the measured figures.

**Done when:** the README records latency, chosen tolerances, pairing reliability, and whether the FRP-1 plays demonstration notes.

### Stage C: check the songs (📖, can run alongside Stage B)

The continuation plan's Phase 2. To make it quick:

1. ☁️ **Done:** `docs/song-proof-sheets.pdf` (regenerate with `tools/proof-sheets/make.js`). A **proof sheet** per song: the app's version, printed as sheet music, measure numbers on, so you can lay it beside an IMSLP edition.
2. 📖 You (or a teacher in one session) mark differences on the sheet.
3. ☁️ I apply the corrections, record the edition used, and change the song's status from `draft` to `crossChecked`.

**Done when:** no bundled song is still marked "written from memory", and each records its source edition.

### Stage D: learn a piece with the app (🎹, after B)

The continuation plan's Phase 3, unchanged: learn one level 1–2 piece you can't yet play, using the guided steps, and keep a short friction log after each session. The log tells us whether the step sizes, the coach's suggestions, the hints and the technique numbers actually help. Each "that was right and it failed me" is a bug report with the recording already saved.

**Done when:** one piece learned end to end, the friction log written, and the top issues fixed and re-tested.

### Stage E: features the research points to (☁️, gated by D)

**Built early, November 15, 2026** (you asked to take the project as far as possible): E1 (help level you choose), E3 (one musical cue per clean run, worded as the sound to aim for) and a first version of E5 (today's focus: the two measures that caught you most often in recent runs). They are first tries to judge in Stage D, not proven improvements. Also a first part of E6: how fully long notes are held, which counts the pedal, reported as information only. Then E4 (a "Mix the phrases" step that rotates learned phrases, each twice, never the same twice in a row) and E7 (chord names worked out from the notes, shown above the music and linked to lessons, only for pieces where at least 75% of measures can be named). Still to come: E2 (session goal and reflection) and the dynamics half of E6. Both are better designed after Stage D shows how practice actually goes.

Ranked by how cheap they are and how directly the research supports them. Each one is a hypothesis to try in your own practice, not a proven improvement.

| Order | Feature | Basis | Size |
|---|---|---|---|
| E1 | **Hint frequency you control.** A setting for "help after each mistake / after three / only at the end", defaulting to more help early and less as clean runs build up. | Feedback that fades (research 2.4, 2.5); learner control (2.4) | Small |
| E2 | **Session goal and reflection.** One tap to pick a goal before, one tap to say how it went after; the next goal comes from the worst measures. | Self-regulation (2.9) | Small |
| E3 | **Musical coaching language.** Rewrite coach and technique messages toward the sound ("let the melody float") rather than the body; keep posture advice in its own place. | External focus (2.4) | Small, content only |
| E4 | **Interleaved review.** Once a phrase's notes are known, alternate it with other phrases instead of repeating it in a block, with a note explaining why it feels harder. | Interleaving (2.3) | Medium |
| E5 | **Adaptive drill choice and mastery levels.** Use the per-measure error history to pick the next drill; show bronze/silver/gold-style levels per section. | Piano Marvel's slicing and SASR (app study §6) | Medium–large |
| E6 | **Duration and loudness grading.** Grade held-note length and dynamics, which MIDI makes possible and many microphone apps can't. | App study §8 item 1, a plausible but unverified differentiator | Medium |
| E7 | **Theory at the moment it appears.** Tag where a song uses an idea (a cadence, an inversion) and link the lesson right there. | Skoove's approach; sight-reading meta-analysis (2.8) | Medium |

### Later, only with evidence

- **Microphone listening:** record your own piano first and test a published transcription model before committing. Your FRP-1 is digital, so MIDI already covers you; the microphone mainly matters for acoustic pianos.
- **Photo or PDF sheet music:** test the chain "scan with an existing recognition app → export MusicXML → import". If it works, the job is just making import smoother.
- **Free-tempo following, more repertoire, streaks:** after Stage D shows whether they're needed. Add repertoire only once Stage C's checking routine exists, so new pieces are checked as they arrive.
- **Not now:** accounts, sync, iPhone, Android, social features.

## 4. How the work runs

- **One change at a time.** Each ☁️ item goes on its own branch with a test, passes the cloud build, and is merged. You can review each change, or let me merge when the build is green; tell me which.
- **Cloud build cost.** About 4 Mac minutes per build. That counts as about 40 minutes against a private repository's monthly Actions allowance, so Stage A costs roughly a dozen builds.
- **The honesty rule** from the continuation plan stays: every claim in the app and README is either true in the code or removed.

## 5. Decisions for you

1. **Start Stage A now?** It needs nothing from you.
2. **Reviews:** do you want to approve each change, or should I merge when the cloud build passes?
3. **A teacher session for Stage C:** one paid session to check arrangements and level ordering, or proofread yourself?
4. **Bundle identifier:** the app needs a unique name before you sign it, for example `com.<yourname>.pianotutor`.
