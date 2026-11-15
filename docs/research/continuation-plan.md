# Piano Tutor: the continuation plan

**What this is:** a researched plan for what to do next with the Piano-App project, written November 14, 2026. It combines three evidence bases:

1. **The code itself** - every Swift source file, the content packs, the tests, the CI workflow, and both plan documents in the Piano-App repository, read in full (repository state of November 14, 2026).
2. **The market** - a sourced study of five leading piano-learning apps, from official documentation, engineering blogs, a patent filing, independent reviews, and live App Store listings.
3. **Research on how people learn piano** - nine empirical findings and six university/open-curriculum resources.

**How to read the confidence labels.** Statements about what the code *contains* are facts I verified by reading it. Statements about whether that code *runs correctly* - tests passing, the app building, anything working on a real iPad or piano - are things I could not verify: I did not run the tests or the build, and the repo contains no device-testing evidence. Market claims are tagged by tier (vendor marketing, independent review, community anecdote, inference). Research findings are directional: most music-practice studies use small samples of university music majors, not adult beginners, and correlations are not causal guarantees. Recommendations below are hypotheses to validate, in the plan's own words, not proven prescriptions.

---

## Part 1. Where the project stands

### What the code contains (verified by reading)

**A substantial test suite.** 58 test functions covering note spelling in every key, score parsing and round-tripping, repeats and endings, the wait-mode and rhythm-mode grading rules, determinism (the same playing should always get the same grade), disconnect handling, and content validation (every bundled lesson question has a valid answer by construction). The tests are substantive, not filler. **Caveat: I did not run them, so whether they pass is unknown from this review.** The README says they pass on Linux and macOS; that is the project's claim, not my observation.

**A clean architecture.** All logic lives in a separate PianoCore Swift package (`PianoCore/Sources/`) that can be tested without an iPad; the app shell (`App/PianoTutor/`) is thin on top. The grading engine (`PianoCore/Sources/PracticeEngine/Evaluator.swift`) uses integer-microsecond timestamps and order-preserving matching; timing calibration exists (`ProgressAndSettings.swift`, CalibrationView); the MIDI layer uses Apple's current CoreMIDI APIs and the correct Bluetooth pairing panel (`MIDIManager.swift`, `ConnectionView.swift`).

**Some features written but not connected** (code facts, with locations):

- The pedal-timing analysis (`TechniqueMetrics.pedal` in `PianoCore/Sources/PracticeEngine/TechniqueMetrics.swift`) is never called from anywhere in the app, and the song JSON files carry no harmony-change data it would need.
- The wait-mode session's `resume()` (`WaitModeSession` in `PianoCore/Sources/PracticeEngine/Evaluator.swift`) is never called. When the piano disconnects, the on-screen text in `App/PianoTutor/Practice/PracticeViewModel.swift` says practice "is paused," but the code path (`connectionChanged` -> `finishWait`) ends the attempt.
- The "how did this piece feel" rating is stored (`AppModel.rate` in `App/PianoTutor/Services/AppModel.swift`) but read nowhere else; it influences nothing.

### What is unknown (not verified, not verifiable from the code)

- **Whether the tests pass and whether the app builds.** The README describes a cloud CI workflow that runs tests, builds for the iPad simulator, and photographs screens. The workflow file exists (`.github/workflows/build.yml`), but I have no access to Actions run history, so no build or test execution is verified.
- **Whether any of it has run on a real iPad or the Roland FRP-1.** The repo contains no device-testing evidence, and the simulator cannot do Bluetooth or MIDI. The FRP-1's Bluetooth MIDI support is sourced from retailer listings, not Roland's manual (docs/PLAN.md says this itself). Whether the piano sounds notes the app sends it is unknown.
- **Whether the grading time windows are right.** The defaults (75 ms on-time, 200 ms acceptance, 120 ms chord spread) are marked in `Evaluator.swift` as "starting points to tune on a real piano."

The plan document (docs/PLAN.md) describes more than the build contains: about 66 lessons (built: 29), teacher-entered harmony, warm-ups generated from each piece, and a next-day recall check for finished songs. The README's "Known limits" section is candid and consistent with this list.

## Part 2. What the leading apps teach

Five apps were studied in depth - Simply Piano, flowkey, Skoove, Yousician, Piano Marvel - chosen for documented feedback mechanisms, borrowable methodology, and design quality. Full detail, screenshots, and the complete source ledger are in the companion document *Piano Learning Apps: Landscape, Top Five Deep Dives, and Build Lessons*. Nobody tested these apps hands-on for this plan; "how it works" claims come from official docs, engineering writing, and independent reviews, and App Store screenshots are promotional material, not observed interaction.

### The five, briefly

**Simply Piano** (market leader, ~864K App Store ratings as of Nov 2026). Its core, as described in 2018 engineering posts (the current implementation is unverified), was MusicSense, an on-device acoustic note-recognition engine. Those posts explain why it needed deep learning: piano audio is harmonic (overtones cause octave errors), polyphonic, recorded in noisy rooms, and mixed with the app's own backing track (https://medium.com/hellosimply/a-look-under-the-hood-of-simply-piano-part-2-3ba3cafa1bbf). A 2021 post describes rebalancing the classifier because learners usually play the prompted note (https://medium.com/hellosimply/musical-note-recognition-algorithms-need-tuning-too-7693402edd4e). Teaching runs on two tracks (Soloist and Chords) with heavy gamification. The same 2018 posts describe the play screen as a 60fps 2D game engine with native-UI menus (https://medium.com/hellosimply/a-look-under-the-hood-of-simply-piano-part-1-7050d297f611).

**flowkey** (adult, song-first, design-led). Signature: Wait Mode plus the practice toolkit - loop, hand isolation, slow tempo - exposed together on one screen, with synchronized video of a pianist's hands. Its microphone documentation is unusually honest about limits (tuning, noise, open lid: https://help.flowkey.com/en/articles/651003-can-i-use-an-acoustic-piano-with-flowkey). Sells the same piece at four difficulty levels.

**Skoove** (literacy-first: real notation from lesson one). Recognition core co-developed with Fraunhofer IDMT - polyphonic real-time pitch validation robust to noise and out-of-tune pianos (https://www.idmt.fraunhofer.de/en/Press_and_Media/press_releases/2016/skoove.html). Explicit pedagogy: "Listen, Learn, Play."

**Yousician** (gamification powerhouse, serious signal-processing lineage). A 2021 patent application describes audio score-following that estimates activity, tonality, and tempo, auto-scrolls the score, and stops auto-scrolling when tracking confidence drops rather than guessing (https://patents.justia.com/patent/20220310047). Two cautions: a patent describes a disclosed invention, not verified shipping behavior, and it is a legal document - borrow the principle (degrade honestly when unsure), not the mechanism. They reported 600+ A/B tests and 500+ feature flags in a 2023 case study (https://www.getunleash.io/how-yousician-uses-unleash-to-find-consistency-in-its-a-b-test-targeting).

**Piano Marvel** (serious students and teachers; MIDI-first assessment). Two notable ideas: *slicing* - each piece auto-split into sections drilled hands-separately and together with star-per-section progress - and *SASR*, an adaptive sight-reading exam that selects excerpts to keep the learner at the edge of their ability and charts the score over time (https://pianomarvel.com/en/feature/sasr). Reviewers call its interface its weakness and its assessment its moat (https://www.pianodreamers.com/piano-marvel-review/).

### What the market agrees on

The convergent lesson skeleton across the best apps is: **hear it, watch it, find the notes at your own pace (per hand), small looped sections, tempo ramp, full run, graded performance.** Your guided steps (`LearningPath.generate` in `PianoCore/Sources/PracticeEngine/LessonEngine.swift`) already implement this skeleton - the same structure serves as documented design precedent in five commercial products, which shows it is conventional, not that it is confirmed effective.

Widely expected practice tools: loop, hand isolation, tempo control, and wait mode, visible together on the practice screen (flowkey's layout). Real notation with explicit marking is what credibility looks like (Skoove, Piano Marvel); falling-note visualizers are widely criticized for teaching position-matching instead of reading (community + independent reviews).

### Where the opportunity may be (with honest caveats)

MIDI input gives clean onset, offset, pitch, and velocity - so your engine *can* grade note duration and dynamics, dimensions microphone-based grading handles poorly. Whether competitors already do this is only partially evidenced:

- Playground Sessions (a runner-up, not one of the five) ignores both duration and dynamics, verified by an independent MusicRadar review (https://www.musicradar.com/reviews/playground-sessions-review).
- A secondary write-up says Yousician's grading largely ignores dynamics (pianomode.com, 2026; not independently tested: https://pianomode.com/explore/piano-accessories-setup/piano-apps-tools/ai-powered-practice-assistants-what-works-and-whats-still-missing/).
- Community reports say the smaller app Musiah does measure duration (single pianodreamers.com comment-thread anecdotes, unverified: https://www.pianodreamers.com/piano-marvel-review/).
- For the rest of the top five, none advertise duration/dynamics grading in their observed listing text - but absence of marketing is not proof of absence.

So: a **plausible, unverified differentiator**, worth building well regardless, but not a verified market-wide gap and not a claim for positioning copy until tested hands-on. The other half of the gap - adaptive drill selection - has a documented example in Piano Marvel's SASR, for sight-reading tests; Skoove makes a vague vendor claim of adaptive pacing, and absence elsewhere is not established.

Two community-sourced cautionary tales, both unverified but with a survivable lesson: one parent comment reports Simply Piano could be fooled by mashing many keys (single source, date unknown, unverified - your engine's "extra notes never pass" rule in `Evaluator.swift` already closes that hole), and a separate comment describes Musiah's harsh presentation (an audience that boos) upsetting a child. The lesson: strictness in grading may be a feature; harshness in presentation is a product-killer.

### Design lessons

The market splits visually into *game* (Simply Piano, Piano by Yousician - bright colors, falling note bars) and *instrument* (flowkey, Skoove, Piano Marvel - calmer, sheet-music-forward). If the differentiator is credible grading, the design language that matches is sheet music with honest marks - the instrument side. Show the lesson structure in the UI (Skoove's Listen/Learn/Play bar) so the method teaches the learner how to practice. Keep the play surface smooth; Simply's 2018 engineering post describes a 60fps loop for animated notation. Streaks and family profiles are documented retention devices - a streak flame and family profiles on Simply Piano's listing, a days-in-a-row counter on Piano Marvel per an independent review; whether they cause retention is unproven, and they are never the core value. Several observed apps state limits plainly (flowkey on tuning; Piano Marvel's book mode); your limits - MIDI keyboard required, MusicXML not photos, result-not-posture feedback - belong in the onboarding copy, not the fine print.

## Part 3. What the learning research says

Full citations and per-study caveats are in the companion document *Piano Tutor - University Research Library*. Findings that could shape the build, each with its limits:

1. **Correct-trial ratio predicted retention in one well-known study.** Duke, Simmons & Cash (2009, UT Austin; 17 advanced pianists, one passage) found next-day retention correlated with the percentage of correct trials, not with practice time or play-through count (https://journals.sagepub.com/doi/10.1177/0022429408328851). Your wait-for-me mode stops on errors, which is consistent with this direction - but the study used advanced players and no app, so it suggests rather than validates. A hypothesis worth testing: make clean-run ratio the headline progress metric instead of minutes practiced, and see whether it changes how practice feels. Whether that metric helps a real beginner is untested.

2. **Feedback may need to fade as skill grows.** Motor-learning research (Wulf & Mornell 2008, open-access review of motor-learning findings applied to music; https://musicperformanceresearch.org/wp-content/uploads/2020/11/Wulf-and-Mornell-Vol.-2-1-25.pdf) found reduced-frequency feedback can retain better than correction on every trial; constant feedback may create dependency. A small dissertation study (3 new learners; https://digitalcommons.usf.edu/cgi/viewcontent.cgi?article=7343&context=etd) found immediate feedback helped beginners acquire basics. One hypothesis reconciles them: immediate feedback for acquisition, faded feedback for retention - but the two literatures used different tasks and populations, and no study tested that taper inside a piano app (limited to the library's sources), so treat any taper as a hypothesis. Your two modes happen to bracket it: wait mode is immediate-feedback; rhythm mode with summary grading is faded. What is missing is making the taper explicit and configurable (hint frequency, when grades appear).

3. **Interleaving may retain better than blocked repetition** (Stambaugh 2011: 41 beginning clarinet students, blocked vs interleaved practice, delayed retention test; https://journals.sagepub.com/doi/10.1177/0022429410385945). A plausible design: blocked repetition for first contact with a passage, interleaved phrases once the notes are known - with the app explaining why it feels harder, because learners may otherwise think it is not working.

4. **Spacing and sleep may matter more than same-session gains.** In Simmons (2012; 29 non-pianist musicians; https://journals.sagepub.com/doi/10.1177/0022429411424798), accuracy improved significantly only in the 24-hour-spaced group, and a companion study found improvement continuing across nights of sleep after practice (Duke & Davis 2006: https://doi.org/10.1177/002242940605400203). Implications to consider: extend your Leitner review (skills only, `Models.swift` SkillProgress) to songs, and set expectations - "come back tomorrow and it may feel easier" reflects this finding better than session-end scores do.

5. **Learner control may itself aid learning.** Self-controlled practice (choosing when to receive feedback or demonstrations) outperformed fixed schedules in the Wulf & Mornell review (item 2). On-demand hints could be a learning feature, not just a convenience.

6. **Coach the musical effect, not the body.** External-focus instructions ("let the melody float") outperformed body-focused ones ("relax your wrist") for motor outcomes in the same review. This is consistent with your honest-scope stance - the app hears the result, not your hands - and suggests coaching language should match it.

7. **Sight-reading correlated most with ear training, technique, and theory knowledge** in Mishra's 92-study meta-analysis (https://doi.org/10.1177/0022429413508585) - supporting integrated tracks and surfacing theory at the moment it appears in a piece, alongside the separate theory track.

8. **Structured self-reflection may improve practice** (McPherson, Osborne, Evans & Miksza: a structured prompting protocol built on self-regulated learning phases - protocol development with two first-year music students, not an outcome trial; https://doi.org/10.1177/0305735617731614). A light ritual - set a session goal, reflect after, next goal suggested from the grading engine's worst-measures output - is a candidate feature.

9. **Mental practice has research support, mostly among expert pianists** (Edinburgh doctoral research: three studies including fMRI of 14 expert pianists; https://www.research.ed.ac.uk/en/publications/mental-imagery-rehearsal-strategies-for-expert-pianists/). A "run it in your head" mode on top of the score renderer is a possible later differentiator; for beginners, treat it as supplementary.

The university curricula (Open University's beginner theory course; Open Music Theory v2, CC BY-SA: https://viva.pressbooks.pub/openmusictheory/; its CUNY remix; University of Idaho's Integrated Musicianship; Puget Sound's 21st-Century Classroom; Yale's MUSI 112) are a long-range map and quality bar for the theory track. License posture (verified per item, November 14, 2026): Open Music Theory v2 and its CUNY remix are CC BY-SA 4.0 - adaptable with attribution and share-alike; University of Idaho's Integrated Musicianship is described as open-source but its exact license is unconfirmed - treat as link-only; Puget Sound's 21st-Century Classroom is published under GNU FDL 1.3 - review its conditions before adapting, or link only; OpenLearn and Yale are link-only; journal articles are cite-and-link. The Yale course page blocked automated access; verify the link in a browser before relying on it.

## Part 4. The plan

One observation drives the ordering: **the biggest open questions are the ones that require a piano, a learner, or a printed edition.** The phases below answer them in that order before any expansion. Each phase has a concrete exit test; how long each takes depends on your practice schedule, and I make no estimate.

### Phase 0: test the piano connection before anything else

Sessions with the iPad, the Mac, and the FRP-1. No new features. The goal is a page of measurements.

**Setup.** Run `./setup.sh` on the Mac, pick a unique bundle identifier (the repo ships the placeholder `com.yourname.pianotutor` in project.yml), sign with your Apple ID, deploy to the iPad. Free vs paid Apple developer account terms change; check Apple's current terms before signing.

**Acceptance tests, in order:**

1. **Pairing.** Close Roland's Piano Partner app (the plan notes only one app can hold the connection). Pair from inside Piano Tutor. Ten connect attempts in a row should succeed ten times, including after piano power-off and after leaving and re-entering Bluetooth range. Record reconnection time.
2. **Key and pedal coverage.** In Settings > Piano > Connection, press all 88 keys and the pedal. Every key lights; pedal shows up and down.
3. **Latency.** Run the built-in "Measure it" calibration five times. If the five medians cluster tightly, a fixed correction can work; wide scatter means Bluetooth jitter, which no fixed correction rescues - then USB becomes the primary path and Bluetooth convenience-only. Document whatever you find as honestly as flowkey documents its mic limits.
4. **Grading sanity.** With calibration applied, play a level-1 piece in rhythm mode at 60% tempo, aiming to be exactly with the clicks. If you feel on time and the app says late, the correction sign or magnitude is suspect; resolve that before trusting any grading.
5. **Chords.** In wait mode, play chords slightly rolled, then genuinely broken. Adjust the 120 ms chord-spread tolerance until slow rolls pass and lazy chords fail. Expect this number to be personal.
6. **Demonstration through the piano.** Check whether the FRP-1 sounds notes the app sends. If not, the fallback sampler works, but record the answer - the plan currently assumes the piano may play demonstrations.
7. **Disconnect behavior.** Break the connection mid-attempt. The attempt should end as inconclusive with nothing marked wrong (the engine's intended behavior - confirm it in practice).

**A tuning habit worth building.** The app saves the last performance of each song as a replayable trace (`AppModel.recordAttempt`), and `pianotool` can re-grade a recording. Two small extensions would make tolerance tuning much easier: keep the last several traces per song instead of only the latest, and document the replay-tune-compare loop.

**Exit test:** a note in the README with the measured latency figures, the chosen tolerances, and the verdicts on pairing reliability and MIDI-in.

### Phase 1: finish what is started, or cut it honestly

1. **Disconnect means pause, or it does not.** Either wire `WaitModeSession.resume()` so a reconnect truly continues a wait-mode attempt, or change the message to say the attempt ended. Saying "paused" while ending is the worst option. (The market's version of this principle: degrade visibly and honestly rather than pretend - the Yousician patent's confidence threshold, as a principle only.)
2. **Pedal feedback: wire it or drop it.** `TechniqueMetrics.pedal` is never called, and no song file carries the harmony-change data it needs. Options: hand-enter chord-change points for two or three pieces and see whether "pedal held through the change" teaches anything - or remove the code path and the promises that depend on it.
3. **Make the difficulty rating visible.** Ratings are stored but read nowhere. Surface them so you can later check whether pieces rated "too hard" match the computed difficulty - the plan requires this calibration data (docs/PLAN.md §17.2).
4. **Test a new headline progress metric.** The Progress screen leads with time practicing. The research hypothesis (Part 3, item 1) favors clean-run ratio and errors-per-attempt trend. The engine records every attempt's result, so this is a display change; whether the new framing actually helps is yours to judge after using it.
5. **Next-day recall for songs.** Skills have the 1/3/7/14/30-day review; songs do not, though the plan schedules a recall check and the spacing research points that way. A "play it again tomorrow" entry in the Continue section would do; the machinery exists.
6. **Protect the progress data.** Everything the app remembers lives in one JSON file on the iPad, and reinstalls can wipe it. Export/import of the progress file turns a data-loss accident into a non-event.
7. **Housekeeping.** Check what CI costs in Actions minutes on a private repo under GitHub's current terms. Rename the bundle identifier before signing.

**Exit test:** every promise in the UI and README is either kept by the code or removed from the text.

### Phase 2: verify the content against real editions

Several arrangements were written out from memory - the app says so on each song's page. Honest, but a wrong note in Für Elise teaches a wrong note.

1. Proofread each bundled song against a reputable public-domain edition (IMSLP), note by note, both hands, ties and rhythms. Fix in `tools/build_songs.py`, regenerate, re-run tests. Rights note: the compositions are public domain, but specific published arrangements can carry their own copyright; verify the edition (the plan's §21.2 anticipates this).
2. Promote each verified song's `reviewState` from `draft` to `crossChecked` and record the edition in the `rights` field (the data model already supports both).
3. Proofread lesson prose against a standard reference; soften technique claims beyond widely agreed basics, per the plan's own standard.
4. Consider a session with a piano teacher to review the arrangements, the level ordering, and the lesson text - and to watch you use the app. The level ordering drives every recommendation the app makes. (Skoove's "crafted by expert teachers" marketing shows the trust value once that statement is true.)

**Exit test:** no bundled song still labeled "written from memory"; each carries its source edition.

### Phase 3: validate the teaching, with you as the student

The app targets an advanced beginner, and you are the closest available one. This phase tests the learning experience, which no test suite can.

**Protocol.** Pick one level-1 or level-2 piece you cannot already play. Learn it through the full path: listen, each hand, together, 60%, 80%, joins, hard spots, whole piece, perform. After each session, log: where you got stuck, where a step felt too big or small, where a hint helped or annoyed, anywhere grading felt unfair, and whether the coach's suggestion matched your instinct.

**What to watch for:**

- **Step sizing.** Four-measure phrases and the 60/80/100% ladder are plausible defaults, not validated ones. Repeated failure at one jump means the ladder needs a rung.
- **The coach.** Its rules are simple (`Coach.record` in LessonEngine.swift). Note every disagreement between its suggestion and your instinct; a pattern of disagreements is a finding.
- **Grading fairness.** Every "that was right and it failed me" is a bug report with a trace already saved; re-grade it offline.
- **Technique feedback.** Do the evenness/legato/balance numbers change your next run? If not, they are decoration, and Phase 1's honesty rule applies.
- **Feedback intensity.** This is where the fading hypothesis gets its first test (Part 3, item 2): do the after-three-mistakes hints help at first and later annoy? Should hint frequency taper as runs improve? Your experience is the first data point.

Then, if possible, watch one other beginner use it for half an hour without helping. Every hesitation is a finding.

**Exit test:** one piece genuinely learned end to end, a written friction log, and the top friction points addressed and re-tested.

### Phase 4: the ambitions, gated by evidence

Two of these were in your original idea, so they are open questions, not abandoned scope - each gets an inexpensive test before any commitment.

**Adaptive drill selection (the strongest new idea from the market study).** Piano Marvel's SASR selects what to drill next from performance data. Your engine already ranks trouble measures after every attempt; the missing step is using that history to choose the next drill. Piano Marvel's slicing (section-level stars for hands-separate and hands-together) is one rigorous model, and numbered mastery tiers (their 80/90/96% trophies) give "am I improving?" a visible answer. Two companions from the learning research belong in the same work item: interleaving phrases once the notes are known (with copy explaining why it feels harder), and the self-regulation ritual (goal before, reflection after, next goal from the worst-measures data). All three need only data the engine already produces; whether they improve real learning is exactly what Phase 3-style use would test.

**Microphone listening (from your original request).** The market evidence sharpens the caution: Simply Piano's engineering blog lists four hard problems (harmonics, polyphony, room noise, backing-track bleed: https://medium.com/hellosimply/a-look-under-the-hood-of-simply-piano-part-2-3ba3cafa1bbf), and their classifier needed rebalancing against real learner behavior (https://medium.com/hellosimply/musical-note-recognition-algorithms-need-tuning-too-7693402edd4e). If you pursue it: record your piano (single notes, intervals, chords, a real passage), run an existing published transcription model against the recordings, and decide with numbers. Adopting a published model is more realistic than inventing one - Skoove needed Fraunhofer for theirs. The mic's main advantage is acoustic pianos, which you do not own.

**Photo/PDF sheet music.** Building recognition is a large project; your code implements MusicXML import, but whether it handles real-world files is unvalidated until you run representative imports. The realistic chain: scan with an existing optical-recognition app, export MusicXML, import. Test that chain on a real page; if it works, the feature you need is smoother import (share-sheet into the app).

**The free-tempo follower.** The plan defers it, which seems right: it is hard to make feel good, and the Yousician patent nearby is one more reason for care (borrow the honesty principle, never the mechanism). Revisit after Phase 3 shows how much fixed-beat practice actually bothers a real learner - wait mode plus rhythm mode may cover the need.

**More content.** Levels 5-6 are thin, and the difficulty boundaries were fitted to the same eleven pieces they rank (the README reports 0.89 rank correlation - respectable but in-sample). Adding repertoire before Phase 2's verification workflow exists would scale the unverified. MusicXML and MIDI-file import would widen the library without engraving anything.

**Engagement machinery.** Streaks, short daily workouts, family profiles: documented on Simply Piano's listing (streak flame, 5-Minute Workouts, family profiles) and a days-in-a-row counter on Piano Marvel per an independent review; efficacy unproven, never the core value. Yousician's tier-gating complaints are the warning about where monetization pressure leads.

### What not to build yet

Accounts, cloud sync, social features, an iPhone or Android version, more theory units beyond the plan. The architecture - logic in the testable package, screens thin on top - is well suited to this stage; keep it that way by not letting features couple the core to the UI.

### Suggested sequence

- **First:** the Phase 0 hardware sessions; record measurements in the README. (You, the iPad, and the piano; the only code change is trace retention.)
- **Next:** Phase 1 items 1-7, one at a time, in order.
- **Then:** Phase 2 proofreading; a teacher review in parallel if you want it.
- **Then:** Phase 3 dogfooding across real practice.
- **Then:** adaptive drill selection (Phase 4's first item), and the mic/OMR spikes one at a time.

For each coding session, hand your build tool the acceptance test, not the feature: "a disconnected-then-reconnected wait attempt resumes where it stopped, and a new test proves it," not "improve reconnect handling." The repo's test culture supports this style; every item above is phrased so it can be.

---

## Evidence limits, kept attached

- The 58 tests exist and are substantive by reading; I did not run them or the build, so their passing is the project's claim, not my observation. No device-testing evidence exists in the repo. Roland FRP-1 capabilities are unverified against Roland's manual.
- Market claims carry tiers in the companion document. Nobody tested the five apps hands-on for this plan; App Store screenshots are marketing material. The duration/dynamics gap is plausible but unverified.
- The learning research mostly uses small samples of university music majors; correlations are not causal guarantees; every recommendation here is a hypothesis to validate in your own use.
- Prices and catalog sizes in the research are vendor/marketing figures, region- and promo-sensitive.

## Companion documents

- *Piano Learning Apps: Landscape, Top Five Deep Dives, and Build Lessons* (source ledger and App Store screenshots)
- *Piano Tutor - University Research Library* (nine empirical findings, six open curricula, license notes)
