# Piano Learning Apps: Landscape, Top Five Deep Dives, and Build Lessons

**Project knowledge library for Piano-App**
Compiled November 14, 2026. App-research component of the continuation plan; the university pedagogy research and the code-grounded continuation plan are separate documents.

## How to read the evidence labels

Every claim below is tagged by where it comes from:

- **[observed]** - inspected directly (live App Store listing text and screenshots, official help-center and feature pages, primary engineering writing, patent text).
- **[vendor]** - the company's own marketing claim. Directionally useful, not independently verified.
- **[independent]** - hands-on review or test by a third party (MusicRadar, hackernoon hardware test, pianodreamers).
- **[community]** - user reports (Reddit, App Store reviews, personal blogs). Anecdotal by nature.
- **[inference]** - my reasoned conclusion from the sources. Labeled so it is never mistaken for fact.

Nothing here required a signup, a trial, a purchase, or any contact with vendors. Proprietary internals that are not published are marked as unknown rather than guessed.

---

## 1. The landscape (broad survey)

The interactive piano-learning market splits into four families:

1. **Mic/MIDI interactive course apps** (listen to you play, grade you, adapt): Simply Piano, Flowkey, Skoove, Yousician (piano path), Playground Sessions, Piano Marvel, Musiah, Piano Academy (JoyTunes' older Piano Maestro/Piano Dust Buster lineage), OnlinePianist, AnyScore.
2. **Song-first / falling-note visualizers**: Synthesia, Tomplay (interactive scores with real backing tracks), Lumi/Roli Learn (light-up keyboard hardware).
3. **Human-teacher video platforms** (no real-time feedback): Pianote/Musora, Hoffman Academy, Artistworks, Udemy-style courses.
4. **Practice utilities**: Melodics (MIDI pad/keyboard chops training), Metronaut, Tonara (practice tracking for teachers' students), Modacity (practice journaling).

Selection criteria for the deep dive, tuned to the owner's build (native iPad app, MIDI-first input, beginner teaching, grading engine, guided step practice, theory lessons):

- Real-time note feedback mechanism that is documented or observable.
- Teaching methodology worth borrowing (not just a song catalog).
- Feedback/grading systems comparable to his grading engine.
- Design quality worth studying.
- Active product with meaningful adoption.

**Top five selected: Simply Piano, Flowkey, Skoove, Yousician, Piano Marvel.**
Playground Sessions, Musiah, Hoffman Academy, and Pianote are covered as runners-up because each still teaches a distinct lesson.

---

## 2. Simply Piano (Simply / JoyTunes, Tel Aviv)

Positioning: the mass-market leader. App Store shows ~864K ratings at 4.7, Editors' Choice, #33 in Education [observed, Nov 2026]. "Learn piano with songs you love." Two free courses, then subscription [observed].

### Mechanism (how the feedback works)
Dated primary disclosures: the bullets below come from JoyTunes' own engineering posts (2018, 2021). They describe the system as built then; the current implementation may have changed and is unverified.
- Its core (as of 2018) was **MusicSense**, an acoustic note-recognition engine running **on-device**, outputting per audio frame which of the 88 keys are active; the game engine compares that vector to the expected notes and advances the lesson [observed - JoyTunes engineering blog, Medium part 2, 2018].
- Why they needed deep learning instead of plain DSP: the piano is harmonic (overlapping overtones make octave errors easy), polyphonic (their courses require up to 5-note chords), recorded in noisy real rooms, and the mic also hears the app's own backing track [observed - same source].
- Their stated 2018 rationale for on-device inference: low latency, offline use, privacy (audio need not leave the phone), and no per-user cloud cost; the stated downside was tiny models on weak old devices. This is their dated design rationale, not a verified statement about current data handling [observed - same source].
- Their later engineering post describes a subtler problem: labeled training data was scarce and badly imbalanced (~5% positive per note), while in-app the learner plays the prompted note most of the time. A classifier trained on the raw distribution was too strict, so they **rebalanced via a weighted cost function** tuned to real-world play priors [observed - Medium, Jan 2021].
- MIDI input is also supported, but the mic path is the product's identity: it removes the cable as a signup blocker and covers acoustic pianos [observed - help center + engineering blog].
- **Reported exploit (single community source, unverified)**: one parent reports their child could pass some steps by mashing many keys at once, implying the engine checked that the right notes sound without penalizing extra ones [community - single comment on pianodreamers, date unknown; not confirmed for current versions].

### Teaching methodology
- Two parallel course paths: **Soloist** (melody, note range, technique; blue) and **Chords** (accompaniment, chord vocabulary, styles; pink), converging on **Lead Sheet** courses that require both [observed - official help center].
- A user-maintained syllabus summary (3 years of use) shows the ordering: 4-note C position -> 5-finger positions -> C scale -> accidentals -> position shifts -> syncopation/ties -> pop chords -> chord styling patterns -> lead sheets -> blues/jazz chords, slash chords, arpeggios -> pre-advanced (16ths, triplets, position-free playing) [community - leticiagolubov.co.uk, 2024]. That author estimates full completion at roughly Grade 2 equivalent and mentions a Trinity College completion certificate [community, single source - treat as approximate].
- Sessions are chunked into tiny units with instant wins; songs are introduced with a slowed, guided listen first [observed - App Store listing: "Slow down library songs", "Personalized 5-Min Workouts"].

### Engagement system
Streaks (daily-practice flame), points on accuracy+timing, achievements, progress bars, challenges, unlockable content, 5-Minute Workouts, family profiles (up to 5) [observed - App Store screenshots/listing; trophy.so case study 2025 as secondary]. Outside observers credit this engagement layer for the app's retention, but no causal measurement is public [independent - hackernoon contributor piece, Feb 2026].

### Design (from live App Store screenshots, Nov 2026 - promotional design, not hands-on UX)
Heavy single-hue brand (purple) used consistently across every screen; landscape orientation; the play view shows **real notation scrolling above an on-screen keyboard with green checks**; course library is a card grid with album-style art; streak flame and family avatars are front and center. Separately, a dated engineering disclosure describes the historical architecture: as of 2018 the menus were native UI while the play screen ("in-game") ran a **2D game engine on a 60fps loop** with texture atlases for notation and keyboard rendering - a deliberate split because vanilla UI could not animate notation + background music + on-device ML at 60fps [observed - engineering blog part 1, May 2018; historical architecture as built then, current implementation unverified].

### Business
~$119-150/yr [independent - hackernoon pricing table, Feb 2026]. Scale figures (50M+ installs, >$1B valuation) are as reported by the same contributor piece citing store and funding coverage; not independently re-verified here.

### Lessons for Piano-App
1. **Instant, forgiving first 10 minutes** is the top of their funnel: play a note, get a green check, feel musical immediately.
2. **Dual-track curriculum** (melody vs. accompaniment) is a clean way to serve two learner goals without one compromised path.
3. **On-device, private, low-latency** feedback is table stakes; the owner's MIDI input gets this for free - mic input later will face exactly the four problems MusicSense lists (harmonics, polyphony, noise, backing-track bleed).
4. **Anti-cheating rules matter**: the reported mash exploit, if real, is a cautionary tale; the owner's "extra keys never pass" rule guards against exactly this class of weakness.
5. 60fps game-loop rendering for the play screen is an architecture validated in production at Simply for animated notation + live feedback.

---

## 3. Flowkey (Berlin)

Positioning: the adult, song-first, design-led option. ~66K ratings at 4.7 [observed]. "Play the music you love." Yamaha hardware bundle (3 free months with qualifying instruments) [vendor + independent].

### Mechanism
- Dual input: **microphone note recognition or USB/Bluetooth MIDI** [observed - App Store listing, help center].
- Their mic guidance is honest about the limits: tuned-to-440Hz instruments only, reduce background noise, open the piano lid, reposition the device [observed - flowkey help center, Oct 2023].
- **Wait Mode** is their signature: the score follows you and refuses to advance until you play the right notes [observed - listing + help].
- Practice tools: **Loop** (repeat a chosen section), **Select a Hand** (right/left/both), slow tempo (50%/75%), and synchronized video of a real pianist's hands [observed - App Store listing].

### Teaching methodology
- Learn through songs you already love, at four difficulty levels of the same piece (start with simplified Hans Zimmer, grow into the full arrangement) [vendor + independent].
- Their own practice guidance is textbook-deliberate-practice: small sections, hands separately first, slow it down, loop the hard bars, link sections, expect plateaus, use a metronome or Wait Mode for steady rhythm [observed - flowkey.com/teach-yourself-piano].
- Courses cover reading, keyboard navigation, scales/chords/improvisation for more advanced users [observed - listing].

### Design (from live screenshots, Nov 2026 - promotional design, not hands-on UX)
Warm orange brand; the signature UI is a **split screen: overhead video of a pianist's hands on top, synchronized scrolling notation below, notes highlighted on a virtual keyboard, green check per correct note**. Song library is a dense cover-art grid with per-song difficulty badges and a Right/Left/Both-hand selector showing difficulty dots per hand. Adult, calm, no game chrome - the anti-Simply.

### Business
~$119.88/yr [independent]. Also runs in a web browser, not only mobile [observed].

### Lessons for Piano-App
1. **Wait Mode + hand isolation + section looping + slow tempo is the canonical practice toolkit** - the owner's guided steps already encode this philosophy; the UX lesson is to expose all four controls on the practice screen at once, visibly.
2. **Multiple difficulty arrangements of the same piece** is a content strategy that solves "my song is too hard" without dumbing down the catalog.
3. **Honest input documentation** (tuning, noise, lid) builds trust; the owner should write the MIDI/Bluetooth equivalent for his Roland FRP-1 setup.
4. Video of real hands is expensive; the owner can skip it, but the *idea* - show the learner what correct looks like before asking them to do it - is Skoove's Listen step too (below).

---

## 4. Skoove (Learnfield GmbH, Berlin)

Positioning: the literacy-first method app - "real sheet music from lesson one," no falling notes. ~22K ratings at 4.6 [observed]. Acquired the violin app Trala (Apr 2025) [independent].

### Mechanism
- The recognition core was co-developed with **Fraunhofer IDMT**: "web-based polyphonic real-time pitch validation" - a **multipitch validation** algorithm that checks whether the student played the reference notes correctly and in the right order, in real time, robust to room noise, volume differences, and out-of-tune pianos [observed - Fraunhofer IDMT press release, Mar 2016].
- Inputs: USB MIDI, Bluetooth MIDI, or mic [observed - App Store listing].
- Practice tools: tempo control, looping [observed - listing]. Vendor claims adaptive pacing that adjusts to performance [vendor].

### Teaching methodology
- **"Listen, Learn, Play"** is their explicit pedagogy (visible in the app's bottom bar: Restart / Listen / Learn / Play) [observed - screenshots]. Founder-described flow: first *hear* the song broken into digestible parts (aural memory); then a wait-for-you phase to build the key-note connection at your own pace; then play along with the full arrangement [observed - guest post by co-founder Florian Plenge, Nov 2015].
- Courses written by a named pedagogue (Dominik Schirmer, ex-Liverpool Institute for Performing Arts) [community/vendor - 2015 post]; theory, sight-reading and technique woven into song lessons rather than taught separately [vendor].
- Curriculum covers right hand, left hand, then hand synchronization [hackernoon contributor - directional].

### Design (from live screenshots, Nov 2026 - promotional design, not hands-on UX)
Deep green brand, mature and calm. The lesson view is **real staff notation with a moving note highlight** and the on-screen keyboard beneath; lesson catalog mixes song cards with skill cards ("Playing Technique 2", "Reading Bass Clef", "Chords & Chord Progressions"); marketing leans on press quotes (Forbes, Guardian) and "1000+ step-by-step lessons" (screenshot) while the listing text says "500+ lessons" [observed - treat catalog size as a soft vendor number].

### Business
$149.99/yr, 25 free lessons [independent]. Hardware bundles with Roland, Kawai, Alesis [independent].

### Lessons for Piano-App
1. **Listen -> Learn (wait-for-me) -> Play (full run) is the cleanest three-stage lesson skeleton among the observed apps**, and the owner's per-song guided steps (listen, per-hand phrases, hands together, in time) already mirror it - the names differ, the structure matches. Skoove is a design precedent for this skeleton; that is evidence of adoption by an established product, not measured teaching efficacy.
2. **Weave theory into songs** instead of quarantining it - the owner's separate theory track is fine, but Skoove's model suggests surfacing the theory concept *at the moment it appears in the piece*.
3. A research-institute partnership (Fraunhofer) is how a small team got credible polyphonic recognition; if the owner ever adds mic input, a published algorithm (Onsets & Frames lineage) beats a home-grown FFT.
4. Teacher-branded curriculum ("crafted by expert teachers") is trust marketing the owner can borrow once a real teacher reviews his arrangements.

---

## 5. Yousician (Helsinki)

Positioning: the gamification and multi-instrument company (guitar-first brand). The piano product is a **separate app, "Piano by Yousician"** (23K ratings, 4.7 [observed, Nov 2026]): mic-based listening ("requires no additional equipment"), 1,500+ missions/exercises, step-by-step video tutorials, weekly challenge, feedback on "accuracy and timing" [observed - Piano by Yousician App Store listing]. The bigger ~139K-rating Editors' Choice listing [observed] is the guitar-titled flagship and does not describe the piano product.

### Mechanism
- Polyphonic audio analysis via mic, grading **pitch and timing in real time** [observed - listing]. A single-contributor hands-on write-up reported good single-note accuracy on an acoustic piano and weaker chord recognition in noisy rooms, but its method is not reproducible, so no accuracy figures are cited here [hackernoon, Feb 2026 - directional]. Whether the same recognition engine powers the piano path as the guitar path is not separately documented.
- Their 2021 patent application (US 20220310047, Yousician Oy) describes **score-following for imperfect human playing**: estimate activity (is the user actually producing sounding notes), tonality (probability over chord models from the document), and tempo from the live audio; auto-scroll the score from the estimated position; handle pauses, backward/forward jumps; **disable auto-scroll when tracking confidence drops below a threshold**; jump targets can be limited to visible regions or section boundaries, with priors learned from the user's own playing history; optional voice or marker-sound commands ("go back two measures") [observed - patent text; a patent filing shows intended design, and is NOT verified as current shipping behavior].
- Secondary write-ups describe Yousician's live grading as pitch and timing accuracy that "largely ignores dynamics" [secondary - pianomode.com, 2026; not independently tested].
- MIR research talent on staff at least historically: Anssi Klapuri, a published music-transcription researcher, posted a Yousician transcription-algorithm role [observed - auditory.org job posting, 2017].
- Experimentation culture: 600+ full-stack A/B tests, 516 feature flags, experiments measured on lifetime value in their own data warehouse, consistent targeting across platforms [observed - Unleash/AWS case study quoting Yousician's lead architect, 2023].

### Teaching methodology
- Guided paths / skill tree with claimed adaptive difficulty [vendor listing; hackernoon contributor - directional]; hybrid notation toggling between color-coded bars and standard sheet music [observed - Piano by Yousician screenshots].
- Weekly Challenge competition [observed - piano listing]; artist song packs (Billie Eilish, Metallica) behind the pricier Premium+ tier on the flagship product [independent - hackernoon, directional].

### Design (from live Piano by Yousician App Store screenshots, Nov 2026 - promotional design, not hands-on UX)
Bright purple/green marketing around a dark-blue play view: falling colored note bars over an on-screen keyboard, with per-note timing judgments ("Perfect!", "Early", "A bit late") and a running score. Content cards toggle "CHORDS" and "SHEET MUSIC" views, and a "CHOOSE YOUR TEMPO" slider sits beside the keyboard - the hybrid-notation and tempo-control claims are thus observed, not just reported. The guitar flagship listing (139K ratings) shares the brand's dark arcade aesthetic but is not piano evidence.

### Business
$119.99-179.99/yr [independent]; popular songs gated to the higher tier (a common complaint) [independent + community].

### Lessons for Piano-App
1. **The confidence threshold is a brilliant, borrowable idea**: when your tracker is unsure, *stop pretending* - pause the score and ask, instead of scrolling wrongly. The owner's deterministic grading can adopt the same honesty rule for calibration state and disconnects (his engine already treats disconnects as non-mistakes).
2. **Hybrid notation** (falling bars <-> real staff, observed in Piano by Yousician) is a pragmatic on-ramp the owner could offer per-song before forcing literacy.
3. Streaks + weekly challenges + leaderboards are widely used retention devices; Yousician also shows the reputational cost users ascribe to gating beloved content behind a pricier tier [community/independent - directional].
4. Instrument their funnel: even a hobby project benefits from event logging so "does this lesson design work?" is a data question, not a vibe.

---

## 6. Piano Marvel (Piano Marvel LLC, Colorado)

Positioning: the serious student's and teacher's tool - sheet-music-first, assessment-driven, adopted by studios and universities [vendor + independent]. ~5.6K ratings at 4.7, "Designed for iPad" [observed].

### Mechanism
- **MIDI-first assessment**; a newer microphone assessment exists for acoustic pianos [observed - App Store listing, Nov 2026]. Vendor claims 99% two-note polyphony accuracy via MIDI [vendor; a hackernoon contributor found it plausible in use - directional].
- Modes per piece: **Prepare** (wait-for-me, note accuracy at your pace), **Assess** (notes + rhythm graded, correct notes turn green, wrong red), **Practice Mode** (auto-splits the piece into short sections; the app follows you at your tempo, "VPP" = Video, Practice, Play sequence) [observed - pianomarvel.com feature pages + pianodreamers review].
- **Slicing**: Whole (hands separately), Chopped (short segments, hands together), Minced (short segments, hands separately); earn a star per section; all stars = performance-ready [observed - pianodreamers review].
- **SASR (Standard Assessment of Sight Reading)**: an adaptive sight-reading exam - thousands of excerpts in 90 sub-levels across 18 levels, score 100-1900; predictive models pick the next excerpt to keep you in the "not too easy, not too hard" zone; score history charted over time; test ends after three sub-80% attempts; excerpt difficulty was calibrated by having elite sight-readers play the hardest literature and scoring them (2020 Sight-Reading Project) [observed - pianomarvel.com SASR pages].
- Teacher tooling: student dashboards, practice-minute tracking, assignments [vendor]; acoustic-only "book mode" with manual progress when no MIDI is connected [observed - pianodreamers].

### Teaching methodology
- Method + Technique tracks, six levels x 30 sections x 20 lessons, video + printable book per section [observed - pianodreamers].
- Trophies: bronze 80-90%, silver 90-95%, gold 96%+ [observed - pianodreamers].
- Flashcard drills (notes, intervals, chords against a timer), ear training, harmonization, scales/arpeggios bootcamps [observed - listing + review].

### Design (from live screenshots, Nov 2026 - promotional design, not hands-on UX)
Utilitarian blue; the screens lead with **real engraved notation** annotated with green/red grading marks, and an **SASR score-over-time line chart** with a big "Start Test" button; bottom nav is plain (Home / Songs / Learn). It looks like software for musicians, not a game - and reviewers agree the interface is its weak point while the assessment is its moat [independent].

### Business
~$110-130/yr; free tier includes level-1 content; used institutionally [independent + vendor].

### Lessons for Piano-App
1. **Adaptive difficulty is the big idea the owner hasn't built yet**: SASR's "always test at the edge of ability" loop is the most transferable concept in the observed feature set - his "hardest bars" step is a manual version of it.
2. **A visible long-term score** (SASR chart) turns practice into measurable progress - plausibly a stronger retention mechanic than badges for serious learners [inference].
3. **Slicing** (whole/chopped/minced) is a rigorous, naming-friendly version of his phrase-step breakdown.
4. **Trophy thresholds** (80/90/96%) give concrete meaning to "mastered"; his grading engine could surface per-step mastery tiers the same way.
5. **Book mode** (degraded but honest experience without the instrument connected) is a good pattern for "no keyboard nearby" moments.

---

## 7. Runners-up and what each still teaches

- **Playground Sessions** (Quincy Jones co-created): MIDI-first, video Bootcamp (Rookie/Intermediate/Advanced), ~2,000 songs, lifetime license option (~$349) [independent - MusicRadar]. Key negative evidence: it **ignores note duration and dynamics** - hit the right note at the right time and it turns green no matter how long you hold [independent - MusicRadar]. This is a verified blind spot for Playground Sessions specifically; whether the market leaders share it is unverified (see section 8, item 1).
- **Musiah**: rigid scripted AI-teacher curriculum; community reports it **does measure note duration** and is stricter about real playing quality than rivals - but its gamified "audience boos and throws vegetables" at low scores literally made a child cry [community - pianodreamers comments]. Lesson: strictness in grading is a feature; harshness in presentation is a product-killer. Feedback tone matters as much as accuracy.
- **Hoffman Academy**: free, video-first, theory-rich, kid-focused; no feedback engine. Lesson: his theory content quality and warmth is the bar, and "free theory videos" is a user-acquisition gift [independent].
- **Pianote (Musora)**: human video teachers, community, live Q&A; ~$200/yr, zero real-time feedback [independent]. Defines the ceiling apps can't reach: posture, voicing, expression. The owner's app should say so honestly and point learners to a teacher for those - the apps that pretend otherwise lose trust.
- **Synthesia / falling-note clones**: great for one-song gratification, widely criticized for teaching position-matching instead of reading [community + independent]. Skoove and Piano Marvel market explicitly against this ("no bouncy dots or scrolly bars" [vendor - Piano Marvel]).

---

## 8. Cross-cutting lessons for the Piano-App build

### Mechanism
1. **MIDI-first is an advantage, not a limitation.** Every mic-based competitor fights harmonics, polyphony, noise, backing-track bleed, tuning drift, and device fragmentation. The owner's BLE/USB MIDI gives him clean onset, offset, pitch, and velocity - which means he *can* grade **note duration and dynamics**. Whether competitors already do this is only partially evidenced: MusicRadar verified Playground Sessions ignores both (right note, right time = green regardless of hold length or velocity); a secondary write-up says Yousician grades pitch/timing and largely ignores dynamics; community reports say Musiah measures duration. For Simply Piano, flowkey, Skoove, and Piano Marvel, none advertise duration/dynamics grading in their observed listing and feature text, but absence of marketing is not proof of absence - per-app capability here is **unverified** and needs hands-on testing before it can be claimed as a unique differentiator.
2. **Latency calibration is a known industry problem** (Bluetooth MIDI especially); his calibration feature is correct and should ship with a guided setup test.
3. **Honesty beats confidence**: flowkey's published tuning caveats (observed product copy) and Yousician's 2021 patent proposal for a confidence-threshold auto-pause (a disclosed design, NOT verified shipping behavior and not evidence of customer trust) both point the same way: stating uncertainty beats silent wrongness. His engine should visibly degrade (calibration stale? pedal noisy? say so).
4. If mic input is ever added: on-device model, weighted toward "the learner probably played the prompted note" (Simply's cost-function lesson), and expect years of tuning - or adopt a published transcription model instead of inventing one.

### Methodology
5. The convergent lesson skeleton across the best apps: **hear it -> watch it -> wait-for-me per hand -> small sections -> tempo ramp -> full run -> graded performance**. The owner's guided steps already implement this; the gap is **adaptive selection** (SASR-style) of which section/bar to drill next, driven by his per-measure error ranking.
6. **Theory at the moment of use** (Skoove) plus a structured theory track (his current design) is a both/and, not an either/or.
7. Practice tools are non-negotiable table stakes: loop, hand isolation, tempo control, wait mode - visible together on one screen (flowkey).
8. **Mastery tiers with numbers** (80/90/96 trophies, SASR score) give "am I improving?" an answer a beginner can see.

### Design
9. The market splits visually into **game** (Simply purple, Yousician neon-dark) vs. **instrument** (flowkey orange, Skoove green, Piano Marvel blue-utility). The owner's app should pick the instrument side: his differentiator is credible grading, and credible grading looks like sheet music with honest red/green marks, not particle effects.
10. The play screen is a performance surface: 60fps, texture-atlas rendering, native menus around it (Simply's architecture lesson).
11. Show the lesson structure in the UI (Skoove's Listen/Learn/Play bar) so the method itself teaches the user how to practice.
12. Family profiles (Simply [observed]) and streaks (Simply [observed]; Piano Marvel days-in-a-row [independent - pianodreamers]) are common, low-effort retention devices - worth having, never worth leading with. Streak presence in flowkey and Skoove is unsourced here.

### Positioning
13. No top-five app *advertises* honest grading of duration, dynamics and hand balance with adaptive drill selection; direct evidence of absence exists only for Playground Sessions (runner-up) and partially for Yousician (dynamics, secondary source). Treat "duration/dynamics grading" as a **plausible but unverified differentiator** until each app is tested hands-on. On adaptive drill selection: among the products observed, Piano Marvel's SASR is the only documented instance, and only for sight-reading tests - but Skoove also makes a vague vendor claim of adaptive pacing, so absence elsewhere is not established.
14. Several observed apps state limits plainly (flowkey on tuning, Piano Marvel's book mode). His app's limits (MIDI required, MusicXML not photos, result-not-posture feedback) should be features of the onboarding copy, not fine print.

---

## 9. Caveats and open questions

- I could not test the apps hands-on (no signups/trials by design). All "how it feels" claims are from independent reviewers and user reports, labeled as such.
- Vendor catalog sizes ("500+", "1000+", "30,000 songs") are marketing numbers and conflict between pages of the same company; treat as order-of-magnitude only.
- Simply Piano's exact curriculum equivalence (Grade 2 / Trinity certificate) rests on one user's blog - approximate at best.
- Proprietary internals beyond published engineering posts/patents (exact model architectures, tolerance windows, scoring formulas) are unknown and labeled inference where I reason about them. The Yousician patent describes intended design, not verified current behavior.
- JoyTunes/MusicSense and Fraunhofer/Skoove mechanism descriptions are dated primary disclosures (2016-2021); current implementations may differ and are unverified.
- The hackernoon comparison piece is a single-contributor write-up with self-described, non-reproducible methodology; its numbers and verdicts are used directionally only.
- Duration/dynamics grading per app is only partially evidenced (see section 8, item 1); screenshots are marketing-presented UI, not hands-on UX; both need real trials to settle.
- The earlier draft of this document used the guitar-titled Yousician flagship listing as piano design evidence; corrected Nov 14, 2026 after locating the separate Piano by Yousician listing. Yousician design observations now come from the piano listing; the guitar listing is cited only as brand context.
- Pricing is region- and promo-sensitive; all figures are US annual-plan snapshots from Feb-Nov 2026 sources.

---

## 10. Source ledger

All URLs are the exact pages read during this research (Nov 14, 2026).

Primary / official:
1. JoyTunes engineering, "A look under-the-hood of Simply Piano (Part 1)" - UI framework, game engine (May 2018) - https://medium.com/hellosimply/a-look-under-the-hood-of-simply-piano-part-1-7050d297f611
2. JoyTunes engineering, "Part 2: Meet MusicSense" (Aug 2018) - https://medium.com/hellosimply/a-look-under-the-hood-of-simply-piano-part-2-3ba3cafa1bbf
3. JoyTunes engineering, "Musical Note Recognition Algorithms Need Tuning Too" - cost-function rebalancing (Jan 2021) - https://medium.com/hellosimply/musical-note-recognition-algorithms-need-tuning-too-7693402edd4e
4. Simply Piano help center, "Soloist and Chords - Choosing a Course Path" (updated Jun 2026) - https://piano-help.hellosimply.com/en/articles/2791299-soloist-and-chords-choosing-a-course-path
5. Simply Piano App Store listing + screenshots (observed live Nov 14, 2026) - https://apps.apple.com/us/app/simply-piano-learn-piano-fast/id1019442026
6. flowkey help center, "Can I use an acoustic piano with flowkey?" (Oct 2023) - https://help.flowkey.com/en/articles/651003-can-i-use-an-acoustic-piano-with-flowkey
7. flowkey App Store listing + screenshots (observed live Nov 14, 2026) - https://apps.apple.com/us/app/flowkey-learn-to-play-piano/id1020357408
8. flowkey, "How to teach yourself piano in 2026" - https://www.flowkey.com/en/teach-yourself-piano
9. flowkey Method page - https://www.flowkey.com/en/discover
10. Fraunhofer IDMT press release, "Web-based recognition of polyphonic tone sequences" (Skoove; Mar 2016) - https://www.idmt.fraunhofer.de/en/Press_and_Media/press_releases/2016/skoove.html
11. Skoove co-founder guest post, "Skoove: Listen Learn Play" (Nov 2015) - https://www.teacherandmusician.com/2015/11/skoove-listen-learn-play.html
12. Skoove App Store listing + screenshots (observed live Nov 14, 2026) - https://apps.apple.com/us/app/skoove-learn-to-play-piano/id1160668178
13. Yousician Oy, US patent application 20220310047, "User interface for displaying written music during performance" (published Sep 2022; filed 2021) - https://patents.justia.com/patent/20220310047
14. Unleash case study, "How Yousician uses Unleash to find consistency in its A/B test targeting" (Mar 2023) - https://www.getunleash.io/how-yousician-uses-unleash-to-find-consistency-in-its-a-b-test-targeting
15. Yousician flagship App Store listing + screenshots (guitar-titled; observed live Nov 14, 2026) - https://apps.apple.com/us/app/yousician-learn-play-guitar/id959883039
16. Piano by Yousician App Store listing + screenshots (observed live Nov 14, 2026) - https://apps.apple.com/us/app/piano-by-yousician/id1469033443
17. Piano Marvel SASR feature page - https://pianomarvel.com/en/feature/sasr
18. Piano Marvel Practice Mode feature page - https://pianomarvel.com/en/feature/practice-mode
19. Piano Marvel App Store listing + screenshots (observed live Nov 14, 2026) - https://apps.apple.com/us/app/piano-marvel-lessons-music/id1016751878
20. Yousician transcription-algorithm job posting on auditory.org (Anssi Klapuri, 2017) - https://www.auditory.org/postings/2017/382.html

Independent (third-party):
21. hackernoon, "Best Piano Learning Apps in 2026: An In-Depth Comparison of Music Education Technology" (Feb 2026; single contributor, self-described methodology - used directionally only) - https://hackernoon.com/best-piano-learning-apps-in-2026-an-in-depth-comparison-of-music-education-technology
22. MusicRadar, "Playground Sessions review" - https://www.musicradar.com/reviews/playground-sessions-review
23. pianodreamers, "Piano Marvel review" - https://www.pianodreamers.com/piano-marvel-review/

Community:
24. leticiagolubov.co.uk, "SimplyPiano Syllabus Summary" (Dec 2024) - https://leticiagolubov.co.uk/2024/simply-piano-syllabus/
25. pianodreamers Piano Marvel review comment threads - Musiah duration-grading and booing reports, Simply Piano mash report, Piano Marvel family use (single anecdotes, unverified) - https://www.pianodreamers.com/piano-marvel-review/

Secondary:
26. trophy.so, "Simply Piano Case Study: The Impact of Gamification on Retention and Engagement" (Mar 2025; gamification vendor) - https://trophy.so/blog/simply-piano-gamification-case-study
27. pianomode.com, "AI-Powered Piano Practice" guide (2026; secondary blog citing an MDPI review; used only for the labeled secondary claim about Yousician dynamics) - https://pianomode.com/explore/piano-accessories-setup/piano-apps-tools/ai-powered-practice-assistants-what-works-and-whats-still-missing/

Design evidence (screenshots captured live Nov 14, 2026, stored with this document):
simply-piano-appstore.png, flowkey-appstore.png, skoove-appstore.png, yousician-piano-appstore.png, piano-marvel-appstore.png (plus yousician-appstore.png, the guitar flagship, kept as brand context only)
