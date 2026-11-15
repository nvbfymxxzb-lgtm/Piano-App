# Piano Tutor - University Research Library

**Purpose:** a sourced reference base for the Piano Tutor app plan, built from university research on how people learn piano and from open university music theory curricula. Every claim names its source and links to the exact publication. Where the evidence is thin or contested, it says so.

**Prepared:** November 14, 2026 (revised, source-checked edition)
**Status:** research and planning material only; no code changes implied

---

## 1. How to read this library

Two kinds of material are included, and they are not equal:

- **Empirical findings**: controlled studies, meta-analyses, and dissertations from universities. These are the strongest basis for app design decisions, but most music-practice studies use small samples (often 13 to 50 participants) and many were run on advanced pianists, not adult beginners. Treat them as directional, not as guarantees.
- **Pedagogical tradition and open curricula**: university textbooks, courses, and teaching frameworks. These encode decades of teaching judgment. They are useful for content and sequencing, but "a university teaches it this way" is not the same as "research shows it works."

Each item states what the source actually supports and what it does not. Design implications throughout are stated as **hypotheses to test in the app**, not as proven causal conclusions: nearly all of this research was run outside app-based self-teaching, on different populations, with human teachers in the loop.

---

## 2. Empirical findings on practicing piano

### 2.1 Practice quality predicted retention better than practice quantity, in one small study

**Source:** Duke, R. A., Simmons, A. L., & Cash, C. D. (2009). "It's Not How Much; It's How: Characteristics of Practice Behavior and Retention of Performance Skills." Journal of Research in Music Education, 56(4), 310-321. University of Texas at Austin.
https://journals.sagepub.com/doi/10.1177/0022429408328851 (abstract open; full text paywalled)

**What they did:** observed 17 graduate and advanced undergraduate piano majors practicing a difficult three-measure Shostakovich passage, then ranked them by next-day retention performance.

**Finding:** practice time, total number of practice trials, and number of complete play-throughs had no significant relationship with next-day performance. What correlated with retention: percentage of trials played correctly and number of incorrect trials.

**About the reported coefficients:** the study correlated practice variables against each pianist's *rank* in the retention test, where rank 1 is the best performer. That is why the published correlations are negative for correct trials (r = -0.51 for all trials, r = -0.71 for complete trials): a higher percentage of correct trials went with a better (lower-numbered) rank. The correlation with number of incorrect trials is positive (r = 0.48): more errors went with a worse (higher-numbered) rank. Read the signs against the ranking scale, not as "correct practice hurts."

**Hypothesis for the app:**
- Track quality of practice, not minutes practiced. A "clean repetition ratio" (correct trials / total trials) is a candidate headline metric worth testing against learner progress.
- The correlation between error count and worse retention suggests that repeated uncorrected errors may reinforce the wrong motor pattern. The app's wait-for-me mode (stop on error, fix before continuing) is a plausible countermeasure; treat that benefit as a hypothesis to validate with beginners, since the study observed advanced pianists.
- Caveat: 17 advanced pianists, one passage, correlational. Directionally consistent with related literature; the exact numbers should not be generalized.

### 2.2 Deliberate practice shows a large but partial association with achievement

**Source:** Platz, F., Kopiez, R., Lehmann, A. C., & Wolf, A. (2014). "The influence of deliberate practice on musical achievement: a meta-analysis." Frontiers in Psychology, 5:646. Open access.
https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4073287/

**Finding:** across 13 studies (N = 788), task-relevant practice correlated with musical achievement at rc = 0.61 (95% CI [0.54, 0.67]). A large, stable effect. The authors are careful: this is a correlation between approximations of deliberate practice and measured performance, not proof that practice explains a fixed share of anyone's achievement.

**Hypothesis for the app:**
- Practice volume plausibly matters at the long scale while within-session quality matters too (2.1): both can be true at once.
- Do not promise "practice X minutes and you will reach level Y." The evidence supports encouragement and tracking, not a guaranteed conversion rate.

### 2.3 Interleaved practice may beat blocked repetition for retention

**Source:** Stambaugh, L. A. (2011). "When Repetition Isn't the Best Practice Strategy: Effects of Blocked and Random Practice Schedules." Journal of Research in Music Education, 58(4). Georgia Southern University.
https://journals.sagepub.com/doi/10.1177/0022429410385945 (abstract open; full text paywalled)

**What they did:** 41 beginning clarinet students practiced three seven-pitch exercises across three sessions on either a blocked schedule (finish one exercise before the next) or a random/interleaved schedule, then took a delayed retention test.

**Finding:** at the end of practice, the two groups did not differ significantly in accuracy, speed, or evenness. At delayed retention, the interleaved group performed significantly faster than the blocked group (a large effect, eta-squared = 0.92), and the blocked group got significantly *slower* than it had been at the end of practice. No group differences on transfer tasks or attitude. This is the "contextual interference effect" from motor learning research, demonstrated here with actual beginning music students.

**Hypothesis for the app:**
- Rotating material within a session (alternating two or three phrases or skills instead of grinding one to completion) is a plausible retention booster worth building and testing.
- Blocked practice felt no worse to learners and produced equal immediate performance, so a "blocked for first contact, interleaved once the notes are known" pattern is a reasonable design hypothesis, but it is not what this study tested directly. The app should explain to learners why interleaving feels harder, or they may conclude it is not working.
- Caveat: single study, wind instrument, short exercises. Relevant because the participants were genuine beginners, but not definitive for piano.

### 2.4 Motor learning principles that may apply to feedback design

**Source:** Wulf, G., & Mornell, A. (2008). "Insights about practice from the perspective of motor learning: a review." Music Performance Research, 2, 1-25. Royal Northern College of Music / University of Nevada, Las Vegas. Open access.
https://musicperformanceresearch.org/wp-content/uploads/2020/11/Wulf-and-Mornell-Vol.-2-1-25.pdf

**Findings reviewed (mostly from general motor-learning experiments, applied by the authors to music):**
- **Feedback frequency:** learners who received feedback on 50% of trials retained skills better than learners who received feedback after every trial (Winstein & Schmidt, 1990, and related work). The proposed mechanism: constant feedback creates dependency and suppresses self-evaluation.
- **Self-controlled practice:** learners who chose when to receive feedback or demonstrations learned more effectively than learners on fixed schedules.
- **External focus of attention:** instructions aimed at the effect of a movement tended to outperform instructions aimed at the body, in the studies reviewed.
- **Observational practice:** watching others, especially combined with physical practice, contributed to learning.

**Hypotheses for the app (the review itself flags that music-specific evidence is thin):**
- Feedback that fades over time (full guidance early, then on-request or significant-errors-only, then end-of-attempt summary) is a design hypothesis drawn from the feedback-frequency findings. Whether a taper helps app learners is untested.
- A learner-controlled "show me / don't tell me" option is supported by the self-controlled-practice findings as a learning mechanism, not just a UX preference.
- Coaching language aimed at musical effect ("let the melody float over the accompaniment") rather than body mechanics is an external-focus hypothesis; posture and fingering guidance still belong somewhere for injury prevention, clearly separated.
- A watch/listen-first demonstration step is consistent with observational-practice findings.

### 2.5 Immediate feedback helped true beginners acquire basic skills in one small study

**Source:** University of South Florida dissertation. "Utilizing Immediate Feedback in Piano Pedagogy." Open access.
https://digitalcommons.usf.edu/cgi/viewcontent.cgi?article=7343&context=etd

**Finding:** three new learners taught scales, hand/finger position, rhythm, and tempo with an immediate tactile feedback procedure all acquired the skills and learned a simplified arrangement of a preferred song.

**Hypothesis for the app:**
- Read together with 2.4, one plausible reconciliation is that immediate feedback serves acquisition in brand-new learners while faded feedback protects retention as skill grows. **This reconciliation is a design hypothesis, not a settled finding** - the two literatures used different tasks and populations, and no study has tested a feedback taper inside a piano app. The app should implement a taper as a configurable, testable choice.
- Caveat: three participants, dissertation-scale. Directional only.

### 2.6 Distributed practice and sleep may consolidate skills

**Source:** Simmons, A. L. (2012). "Distributed Practice and Procedural Memory Consolidation in Musicians' Skill Learning." Journal of Research in Music Education, 59(4). University of Texas at Austin.
https://journals.sagepub.com/doi/10.1177/0022429411424798 (abstract open; full text paywalled)

**Finding:** 29 non-pianist musicians learned a 9-note piano sequence in sessions separated by 5 minutes, 6 hours, or 24 hours. Accuracy improved significantly only in the 24-hour group; speed improved in the 6-hour and 24-hour groups. The authors interpret this as sleep-based consolidation enhancing accuracy. A companion UT Austin study (Duke & Davis, 2006, "Procedural Memory Consolidation in the Performance of Brief Keyboard Sequences," Journal of Research in Music Education, https://doi.org/10.1177/002242940605400203) found performance continued improving over the nights of sleep after practice ended. Historical work (Rubin-Rabson, 1940) found practice distributed across days beat massed practice, especially for less-able learners.

**Hypothesis for the app:**
- Spaced review is a strong candidate for the practice calendar: re-test yesterday's material at session start and at expanding intervals. An app can enforce this schedule automatically and consistently.
- Set expectations honestly: in these studies, same-day repetition showed limited accuracy gains and gains appeared after sleep. Telling learners "come back tomorrow and it will likely feel easier" matches the findings - as an expectation-setting message, not a guarantee.

### 2.7 Mental practice is a teachable supplement

**Source:** University of Edinburgh doctoral research. "Mental imagery rehearsal strategies for expert pianists" (three studies, including fMRI of 14 expert pianists).
https://www.research.ed.ac.uk/en/publications/mental-imagery-rehearsal-strategies-for-expert-pianists/

**Finding:** mental rehearsal techniques are acquired skills that can be taught and improved. They supported memorization and fluency and reduced physical overuse in expert pianists, but are rarely taught systematically even at conservatoire level.

**Hypothesis for the app:**
- A "mental run-through" mode (score on screen, no playing, learner imagines the performance, then self-checks against a model) is a candidate differentiating feature with some research support - in experts.
- Caveat: evidence is strongest for advanced pianists memorizing repertoire. For a beginner, treat it as a supplementary experiment, not a core feature.

### 2.8 Sight-reading correlates with musicality, not decoding speed alone

**Source:** Mishra, J. (2014). "Factors Related to Sight-Reading Accuracy: A Meta-Analysis." Journal of Research in Music Education, 61(4). University of Missouri-St. Louis. 92 studies, 597 variables.
https://doi.org/10.1177/0022429413508585

**Finding:** the constructs most strongly correlated with sight-reading accuracy were improvisational skills, ear-training ability, technical ability, and music knowledge. Attitude and personality were unrelated. Constructs that improve with practice correlated more strongly than stable traits.

**Hypothesis for the app:**
- Because these are correlations, the claim "sight-reading improves as a byproduct of ear training and theory" is an interpretation, not a demonstrated causal path. Treat integrating theory, ear work, and song practice as a design hypothesis justified by the pattern, and watch whether learners' sight-reading actually improves.

### 2.9 Self-regulation can be structured and coached

**Source:** McPherson, G. E., Osborne, M. S., Evans, P., & Miksza, P. "Applying Self-regulated Learning Microanalysis to Study Musicians' Practice." Psychology of Music (first published online 2017; issue publication 2019). University of Melbourne, UNSW Sydney, Indiana University.
https://doi.org/10.1177/0305735617731614

**Finding:** a structured prompting protocol built on the three phases of self-regulated learning (forethought, performance, self-reflection) was used to map how two first-year university music students planned, monitored, and reflected on practice across a semester. The authors argue such prompting can help musicians break habit-driven practice cycles. This is a protocol-development paper with two case studies, not an outcome trial.

**Hypothesis for the app:**
- A light practice-loop ritual (one-tap session goal before, one-tap reflection after, next-goal suggestions from grading data) implements this structure cheaply. Whether it improves outcomes for app learners is untested; the study shows the protocol is usable, not that it raises achievement.

---

## 3. Open university music theory curricula

All resources below were checked for live accessibility on November 14, 2026. License notes matter: see section 5 before reusing any content inside the app.

### 3.1 An introduction to music theory - The Open University (OpenLearn)

- **URL:** https://www.open.edu/openlearn/history-the-arts/music/an-introduction-music-theory
- **Level:** absolute beginner through ABRSM Grade 3 theory equivalent.
- **Content:** staves, clefs, note values, rhythm, metre, time signatures, rests, with multiple-choice self-tests throughout. Free to use without signup (signup only for progress tracking and a free statement of participation).
- **Why it matters for the app:** this is a ready-made university syllabus covering the exact beginner span Piano Tutor's theory track targets. Its topic sequence and self-test placement are a useful reference example for the app's early units. Note: it is a curriculum precedent from a respected institution, not evidence that this sequence works better than alternatives for self-teaching app users.
- **License:** OpenLearn content is free to read and link to; reuse inside a commercial product requires checking the OU's terms per item. Link, do not copy, unless the specific item carries an open license.

### 3.2 Open Music Theory, Version 2 - VIVA / Virtual Library of Virginia

- **URL:** https://viva.pressbooks.pub/openmusictheory/
- **Level:** university fundamentals through the standard undergraduate theory sequence and post-tonal introductions.
- **Authors:** Mark Gotham, Kyle Gullings, Chelsey Hamm, Bryn Hughes, Brian Jarvis, Megan Lavengood, John Peterson, and contributors.
- **License:** the site footer displays CC BY-SA 4.0 (Attribution-ShareAlike 4.0 International). Reusable with attribution and share-alike; the web version is far richer than the PDF export.
- **Why it matters for the app:** the most extensive open music theory reference available. Use it as the canonical reference behind the app's theory units, and its chapter structure as a checklist for what a complete theory track eventually covers.

### 3.3 Open Music Theory x CUNY - York College / CUNY Graduate Center

- **URL:** https://ycmusictheory.commons.gc.cuny.edu/
- **What it is:** a remix of Open Music Theory adapted for actual university courses, supported by a CUNY OER Fellowship. Its about page states all text and graphics are CC BY-SA 4.0.
- **Why it matters:** this version shows how a working instructor re-sequenced the open textbook for real students, a useful second opinion on lesson ordering.

### 3.4 Integrated Musicianship: Theory and Aural Skills - University of Idaho

- **URL:** https://intmus.github.io/inttheory/ (theory; a parallel aural-skills text is linked from it)
- **Author:** Sean Butterfield, University of Idaho, supported by an open-fellowship program.
- **What it is:** an open, interactive online textbook for college theory courses, built on an inquiry-based model, with interactive notation examples (abcjs) throughout. The companion aural-skills text pairs written theory with ear training.
- **License:** the authors describe the textbooks as open-source, but I could not confirm an exact license on the pages checked. Treat as link-only until the license is verified.
- **Why it matters:** the inquiry-based sequencing (present a phenomenon, ask the student to figure it out, then formalize) maps well onto an app where answers are played on the keyboard instead of written. Its pairing of theory with aural skills matches the correlational pattern in 2.8.

### 3.5 Music Theory for the 21st-Century Classroom - University of Puget Sound

- **URL:** https://musictheory.pugetsound.edu/ (online text, plus PDF, homework, practice exercises with answers, and practice tests as downloads)
- **Author:** Robert Hutchinson.
- **What it is:** an openly licensed four-semester college theory textbook that de-emphasizes four-part voice leading in favor of phrase-level harmony, motivic analysis, and examples from popular music, film, and musical theater.
- **License:** the book's appendix publishes the GNU Free Documentation License 1.3 as its terms (https://musictheory.pugetsound.edu/mt21c/appendix-gfdl.html). GFDL reuse conditions are cumbersome for product content; review them before adapting, or treat as link-only.
- **Why it matters:** for an app aimed at a learner who wants to play songs, this is the most style-compatible university text: it is an example of teaching harmony through real phrases and popular idioms rather than only chorale exercises. That is a curriculum design precedent, not tested evidence that this approach works better. The included practice exercises with answers are a useful reference for the app's generated exercise sets.

### 3.6 MUSI 112: Listening to Music - Yale Open Courses

- **URL:** https://oyc.yale.edu/music/musi-112 (course listing and full 23-session list verified at https://openmedia.yale.edu/projects/iphone/departments/musi/musi112.html)
- **Instructor:** Craig Wright.
- **What it is:** a full novice-level Yale course building aural understanding of Western music: rhythm, melody, harmony, form, and styles from chant to blues, with video, audio, and transcripts for every session.
- **Why it matters:** a model for the listening side of musicianship that a MIDI app cannot assess but can still teach. Sessions 3-8 (rhythm, melody, harmony basics) are a credible ordering for the app's listening-oriented content.
- **Note:** the oyc.yale.edu page blocks automated crawlers (HTTP 403); the course and its session list were verified through Yale's own open media site. Confirm in a normal browser before linking it in the app.

---

## 4. Design hypotheses for Piano Tutor, consolidated

Each of these is a candidate to build and validate, mapped to the app's current architecture (iPad + PianoCore, MIDI grading engine, guided song steps, theory track, MusicXML import). None should be presented to learners as proven.

1. **Clean-repetition metrics instead of practice minutes.** The grading engine already records every attempt; "percentage of clean runs" and "errors per attempt trend" are candidate headline numbers. (2.1)
2. **Interleaved session loops.** Within a practice step, alternate phrases and skills once the notes are known; keep blocked repetition for first contact only. Tell the learner why it feels harder. (2.3)
3. **Feedback that fades.** Beginner mode: immediate correction on every error. Intermediate: feedback on request or on significant errors only. Advanced: summary after the attempt. Make the taper explicit and configurable, and treat its benefit as a testable hypothesis. (2.4, 2.5)
4. **Learner control over feedback timing.** A "when do I get help" setting and on-demand hints as learning features, not conveniences. (2.4)
5. **External-focus coaching language.** Coach the musical effect in the main feedback path; keep posture and fingering notes in a separate, clearly-labeled place. (2.4; consistent with the app's honest scope that MIDI cannot see posture)
6. **Spaced review as the spine of the practice calendar.** Re-test yesterday's material at session start; expanding review intervals; honest messaging that gains tend to show up after sleep. (2.6)
7. **Demonstration-first lesson steps.** Watch/listen before playing, extending the existing "listen" step. (2.4)
8. **Theory, ear, and sight-reading taught as one fabric.** OpenLearn's beginner sequence for the early units; Open Music Theory v2 as the long-range map. Watch learner data to see if the expected sight-reading benefit actually materializes. (2.8, section 3)
9. **A light self-regulation loop.** Session goal before, one-tap reflection after, next-goal suggestions from grading data. (2.9)
10. **A mental-practice mode as a later experiment.** Cheap to build on the score renderer, usable away from the keyboard, evidence mainly in experts. (2.7)
11. **Honest pedagogical framing.** The app's existing statement that it "hears the result, not posture or fingers" matches what the research says MIDI feedback can and cannot do. Preserve it.

---

## 5. Evidence limits, and linking vs. reuse

**Evidence limits to keep attached to any plan:**
- Most practice studies cited here have small samples and used university music majors. Findings are directional for an adult beginner, not proven for that population.
- Meta-analytic correlations (deliberate practice, sight-reading) are not causal guarantees.
- The immediate-vs-faded feedback tension (2.4 vs 2.5) is unresolved for app-based learning: the two literatures used different tasks and populations, and no study tested a feedback taper inside a piano app. The app's feedback taper is a hypothesis to validate with real learners.

**Linking vs. reuse (licenses verified per item on November 14, 2026):**
- Open Music Theory v2 (VIVA): site footer states CC BY-SA 4.0 - adaptable with attribution and share-alike.
- Open Music Theory x CUNY: about page states CC BY-SA 4.0 - adaptable with attribution and share-alike.
- Integrated Musicianship (University of Idaho): described as open-source by its authors, but no exact license confirmed on the pages checked - verify before adapting; linking is safe.
- Music Theory for the 21st-Century Classroom (University of Puget Sound): published under the GNU Free Documentation License 1.3 (its Appendix B) - GFDL has its own reuse conditions; review before adapting, or link only.
- OpenLearn and Yale Open Courses are free to access and link to, but their text, audio, and video are not automatically licensed for repackaging inside a product. Link out; do not copy content in.
- Journal articles: cite and link abstracts; full texts are paywalled and must not be reproduced.
- The app's 11 public-domain pieces are safe as compositions; specific published arrangements can still carry their own copyright, so the app's own engravings (or verified public-domain editions) are the safe path.

---

## Source list

1. Duke, Simmons & Cash (2009), It's Not How Much; It's How, JRME 56(4) - https://journals.sagepub.com/doi/10.1177/0022429408328851
2. Platz, Kopiez, Lehmann & Wolf (2014), deliberate practice meta-analysis, Frontiers in Psychology 5:646 - https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4073287/
3. Stambaugh (2011), When Repetition Isn't the Best Practice Strategy, JRME 58(4) - https://journals.sagepub.com/doi/10.1177/0022429410385945 (also archived at https://digitalcommons.georgiasouthern.edu/music-facpubs/2/)
4. Wulf & Mornell (2008), Insights about practice from the perspective of motor learning, Music Performance Research 2:1-25 - https://musicperformanceresearch.org/wp-content/uploads/2020/11/Wulf-and-Mornell-Vol.-2-1-25.pdf
5. University of South Florida dissertation, Utilizing Immediate Feedback in Piano Pedagogy - https://digitalcommons.usf.edu/cgi/viewcontent.cgi?article=7343&context=etd
6. Simmons (2012), Distributed Practice and Procedural Memory Consolidation, JRME - https://journals.sagepub.com/doi/10.1177/0022429411424798
7. Duke & Davis (2006), Procedural Memory Consolidation in the Performance of Brief Keyboard Sequences, JRME - https://doi.org/10.1177/002242940605400203
8. University of Edinburgh, Mental imagery rehearsal strategies for expert pianists - https://www.research.ed.ac.uk/en/publications/mental-imagery-rehearsal-strategies-for-expert-pianists/
9. Mishra (2014), Factors Related to Sight-Reading Accuracy: A Meta-Analysis, JRME - https://doi.org/10.1177/0022429413508585 (author page: https://profiles.umsl.edu/en/publications/factors-related-to-sight-reading-accuracy-a-meta-analysis/)
10. McPherson, Osborne, Evans & Miksza, Applying Self-regulated Learning Microanalysis to Study Musicians' Practice, Psychology of Music (online 2017) - https://doi.org/10.1177/0305735617731614
11. Open University, An introduction to music theory - https://www.open.edu/openlearn/history-the-arts/music/an-introduction-music-theory
12. Open Music Theory v2 (VIVA) - https://viva.pressbooks.pub/openmusictheory/
13. Open Music Theory x CUNY - https://ycmusictheory.commons.gc.cuny.edu/
14. Integrated Musicianship: Theory (University of Idaho) - https://intmus.github.io/inttheory/
15. Music Theory for the 21st-Century Classroom (University of Puget Sound) - https://musictheory.pugetsound.edu/
16. Yale Open Courses, MUSI 112 Listening to Music - https://oyc.yale.edu/music/musi-112
