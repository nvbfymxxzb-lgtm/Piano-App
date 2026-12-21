# Follow-up: what Claude fixed, and what to do next

Checked 7 December 2026. Still read-only.

**Code:** `main` at `8947372` ("STATUS: audit fixes merged, screenshots checked"). No open pull requests. The work landed in `2dce7fa`, `435daeb`, `f1ef99e` and `1c4b5ac` on branch `claude/hopeful-fermat-3ppez5`, then merged (pull request #9).
**Screenshots:** `ci-screenshots` from build `1c4b5ac`, including new `47`–`49` (11-inch and mini, laid out sideways). Simulator only; still not a check on a real iPad.

---

## 1. Status of the 27 findings

20 fixed, 4 partly fixed, 3 still open.

### Fixed (20)

Confirmed in the code, and in the new screenshots where it helps.

| ID | What changed |
|---|---|
| B1, C3 | One sentence in both places: "Left hand: move so finger 5 is on G." A move that is not a move in this passage, or a tip for the other hand, is left out. |
| B2 | No fingering tip when the hand guide is Off; no strip on checks without help. |
| B3 | Start becomes "Connect piano" and opens the connection steps; nothing is saved. Seen in `04`. |
| B4 | A line taller than the music area is drawn smaller (not below zoom 0.9) so both staves fit. The notation test now uses zoom 1.5 and 11-inch / mini sideways windows, and fails if a line does not fit. `47` (Clair de Lune, 11-inch) and `48` (Gymnopédie, mini) show a whole line, both staves, while playing. Still needs a look on the real 11-inch iPad. |
| B5 | The strip's height follows the text size and stacks at large sizes. Step chips use a plain stack, so names are no longer cut. Seen in `28`. |
| B6 | Shorter caption that may wrap; "The app can't see your hands" is kept. Strip stacks in Split View. Finger numbers shrink on narrow keys. |
| B7 | Note names follow the score's spelling (B♭ in a flat key) on keys, messages and the cue. |
| B8 | Shorter disconnect and easier-version messages. |
| B9 | "Bars 5–8:" instead of "This line:". Seen in `14`. |
| B12 | Changing Hand size reaches an open practice screen. |
| C1 | A Hands button on the practice screen: Off / Numbers / Drawn hands. Seen in `04`, `47`. |
| C2 | Larger finger numbers sit on the key itself, below the black keys. Readable in `47`. |
| C4 | One line when sideways; "chord I" labelled; tip text darker. Settings says the hints are automated, not teacher-checked. |
| C5 | "Hints: Some" instead of "Some help". |
| C7 | Try again, faster, slower and loop start the run at once. |
| C10 | A music-load error with a plain sentence, Try again, Back to songs and Details. |
| C11 | After a run the strip describes the outlined bar. Seen in `14` (bar 1). |
| C13 | Solid count-in background, no blur over the music. |
| C15 | The Today card's icon shows. |

### Partly fixed (4)

| ID | What landed | What is still open |
|---|---|---|
| B10 | A role only when the chord type fits the key; "maj7" written out; no numeral for borrowed chords; IV is "built on the 4th note of the scale". | A passage that changes key without a new key signature is still read in the old key. |
| B11 | "Passed, with 1 slip" no longer says "secure". Seen in `14`. | The slip is still not drawn on the music: every note in the outlined bar is green, so you cannot see what went wrong. |
| C9 | More padding above the first line. | The tempo mark can still be cut when the page scrolls to that line (`docs/STATUS.md`, after `1c4b5ac`). |
| C12 | "First pieces", "Smaller" music, "Your rating", "Even running notes". | "Easier ways in", "later check", "not yet secure", and "Step 9 of 106: Phrase 2: hands together" (two colons) are unchanged. |

### Still open (3)

| ID | Why it still matters |
|---|---|
| C6 | Clair de Lune is still "Step 9 of 106". The strip shows about eight chips. Finding a phrase means a long scroll. |
| C8 | The page still turns only when the current line is no longer fully visible, so sideways you cannot see the next line before the turn (`notation.js`, `keepLineInView`). |
| C14 | The practice screen still rebuilds on every key. The keyboard itself is not `Equatable`. The new builds stayed inside the speed budget (The Entertainer key-to-screen p95 67.4 ms, under the 85 ms limit), but the first fix in the UX plan (held notes in a small object that only the keyboard watches) is not done. |

The most useful leftovers, if any of this work continues: draw the slip (B11), group the steps (C6), and turn the page one bar early (C8). C14 only if a later change makes a run feel less smooth.

---

## 2. Next high-value enhancements

Judged for an advanced-beginner adult learning alone, on an iPad with a Bluetooth MIDI piano, who wants step-by-step learning with sound technique and theory, and who likes rock, metal, classic rock, jazz and well-known classical.

Rules kept: no microphone listening; public-domain or original music only; no claim that anything was teacher- or real-piano-checked.

The 5 / 10 / 20 minute plan already runs review, a focus loop, a check without help, and a short reflection. It does not include a warm-up or a theory drill. Pedal is graded in the result details, but there is no cue while you play. Listen can be heard through the piano, but a run cannot be played back. Jazz in the library is thin (The Entertainer, one boogie, one blues); classic rock and metal are originals, which is the only honest way if the tunes are still in copyright.

### 1. Hear your last run next to the demonstration — M

- **Problem:** Alone at the piano, it is hard to know how the playing actually sounded against the model. The app already records each run (for diagnostics) and can play a demonstration through the piano.
- **What it looks like:** On the result panel, "Hear me" and "Hear the model". Both play the same passage, with the existing marks still on the music. A short note: this is your keys played back, not a recording from a microphone.
- **Touches:** `PracticeView` (result panel), `PracticeViewModel`, `SoundPlayer`, `MIDIManager` (demonstration-through-piano is already there).
- **Speed risk:** None during a run, if playback starts only after Stop or after the result. Do not put this on the key-press path.

### 2. Practise the trouble bar in one tap, and mark the slip — S

- **Problem:** The result already names and outlines the bar to work on, but every note can still be green (B11), and getting into a loop of that bar takes several taps.
- **What it looks like:** A large "Practise bar 1" button starts Wait for me on that bar (or one bar either side). A small mark on the music shows the wrong press, with a short line in the panel ("You played F where E was due").
- **Touches:** `ResultPanel` and `PracticeViewModel`; the existing loop; a single extra badge in `notation.js` (the same kind already used for ticks).
- **Speed risk:** Low if the slip badge is added once when the result opens, not on every key, and never causes a redraw of the score.

### 3. A practice session that warms up, then the song, then a short lesson — M

- **Problem:** Technique and theory live in another tab, so a session is easy to spend entirely on song steps. A self-taught adult then skips the work that would actually improve the next phrase.
- **What it looks like:** The 10- or 20-minute plan gains two items: a 2–3 minute scale or arpeggio in the song's key (from lessons that already exist), and one "New in this piece" drill. The song's next step stays the main item. Each line says why it is there ("This arpeggio is the left hand in bars 5–8").
- **Touches:** `PianoCore/Sources/Curriculum/SessionPlan.swift`, `SessionPlanView.swift`, the existing lesson screens.
- **Speed risk:** None. These are separate screens; the practice screen is reused as it is.

### 4. A pedal cue while you play — M

- **Problem:** Pedal is one of the hardest things to learn alone. The app already checks pedal changes after a run, but during the run there is no "lift now" or "press now" from the bench.
- **What it looks like:** On pieces that have pedal tasks, a small "Pedal" lamp under the music, in Wait for me first: "Lift" as the new bass sounds, then "Press". A caption: the app hears the pedal; it cannot see your foot. Off in In time until it has been tried in Wait for me.
- **Touches:** `PracticeView` (a small view beside the hint strip), `PracticeViewModel`, existing `PedalTask` data.
- **Speed risk:** Medium if it is not careful. It must be a tiny separate view that changes only at a chord change, with no score redraw, no blur and no work on every key. Check it against the speed budget on The Entertainer.

### 5. "How this piece is built", before you play — M

- **Problem:** It is easy to learn a piece bar by bar and never hear its shape: a 12-bar blues, a tune that comes home, a stretch that gets louder.
- **What it looks like:** Near the top of the song page, a short "How this piece is built" (a few lines: the form, the key, the pattern in the left hand). Listen can pause at the start of a section with one sentence. Worked out from the score and labelled automated, not teacher-checked.
- **Touches:** `SongsView.swift`, a small form/harmony helper next to `HarmonyHints.swift`, the Listen path in `PracticeViewModel`.
- **Speed risk:** None if the pauses happen only during Listen, never during a graded run, and nothing is added to the score's per-note work.

### 6. More jazz and ragtime, more original rock, and a style filter — M–L

- **Problem:** The library matches classical and original rock or metal well. Jazz is thin. Well-known classic rock and metal songs cannot be added if they are still in copyright; originals are the honest path.
- **What it looks like:** A style filter on Songs (Classical, Rock and metal, Jazz and blues). A handful of new pieces, only public-domain or original, each with a provenance record, for example: another Joplin rag, one or two original swing or walking-bass pieces, one or two original classic-rock piano pieces, and any further public-domain classical the owner wants (STATUS already lists Tchaikovsky, Schumann, Joplin, Grieg and Debussy as candidates). Add no converted edition until it has been checked against the printed source, as now.
- **Touches:** `tools/` song builders and the Mutopia converter, `docs/SONGS.md`, `SongsView` (the filter), `PianoCore/Sources/Curriculum/Content/`.
- **Speed risk:** None until a piece is opened. A long new score must stay inside the draw-time budget (The Entertainer 3.37 s, Clair de Lune 2.06 s). Prefer openings or shorter arrangements at first.

### 7. A short daily sight-reading card — M

- **Problem:** Practising known songs can turn into playing from memory. Reading is the skill this app is built around (real notation, not falling-note bars).
- **What it looks like:** On the Today card, "Read this short phrase": eight bars at the current level, newly written or taken from a public-domain source not already in the library. One try in Wait for me, then a short result, then it is done for the day. No claim that the phrase was teacher-checked.
- **Touches:** a small generator in `tools/`, a Today-card path in `SongsView.swift`, the existing practice screen.
- **Speed risk:** Low. The scores are short. Keep generation off the practice screen's key-press path (build the phrase once, ahead of time).

### 8. A left-hand pattern gym for rock and jazz — M

- **Problem:** The original rock, boogie and blues pieces use left-hand patterns (shuffle, boogie, 12-bar bass, power-chord roots) that a self-taught player often fakes. Those patterns are only met inside a song.
- **What it looks like:** A short lesson series, "Left-hand patterns", with one pattern at a time on the keyboard and in notation. Each lesson names the song that uses it ("This is the left hand in Neon Pinwheel Boogie"). The song page can link back. The patterns are drafts, like the other lessons.
- **Touches:** `tools/build_lessons.py`, `TheoryView.swift`, a link from `SongsView`.
- **Speed risk:** None. Lesson screens, not the graded-run path.

**A suggested order:** 2 (small, finishes a leftover), then 1, then 3. After that, 6 if the library is the gap you feel most, or 4 and 8 if technique is. 5 and 7 can follow. Grouping the steps (C6) is still worth doing whenever the song page or the strip is next touched.
