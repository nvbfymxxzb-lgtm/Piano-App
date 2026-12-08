# UI and experience plan

Proposed 1 December 2026. **Built so far (2 December):** Phase 0 (speed check), Phase 1 (Today card, song list and page, Progress pictures, shorter welcome), Phase 2 (result under the music, step strip, larger controls, measure numbers) and step 3.3 ("well done") are on `main`, checked in the cloud simulator only. Step 3.1 (calm blue accent and the app icon), step 3.4 (the "this week" row) and Phase 4's easier versions ("Easier ways in") are on `main` too. Step 3.2 (dark mode) is dropped at the owner's request; the rest of Phase 4 is not started. It is a plan to make the app clearer and more pleasant to use, based on what other piano apps do well, without making practice any less smooth than it is now.

## The short version

1. **Measure first.** Before changing anything, the cloud build starts recording how fast the app responds: from a key press to the note changing colour, how long a score takes to draw, and whether scrolling stutters. Every later change must keep those numbers where they are. You have already said playback and scrolling feel smooth on your iPad and Roland. That is the standard to keep.
2. **Then the screens around practice**, where the risk is low: one clear "what to do today" card, a cleaner song list, a song page that starts with the steps, a Progress page with pictures instead of only numbers, and a shorter welcome.
3. **Then the practice screen itself, carefully:** see your marks on the music while reading the result, see the song's steps along the top, and get bigger controls you can reach from the bench. Each change is checked for speed in the cloud and on your iPad before the next one.
4. **Then a look of its own:** one calm colour, an app icon, and a short "well done" when you finish a step.
5. **Bigger ideas last**, only if they still seem worth it: drag on the music to choose a loop, a moving marker while you listen, easier and harder versions of the same song.

Three decisions are yours. They are at the end.

## What other apps do well, and what we would take

The detail and sources are in `docs/research/app-comparative-study.md` (five apps in depth, with evidence labels). Two apps it does not cover were added from published reviews and store listings (sources at the end). Nobody tested any of these apps hands-on. "Who does it" means the feature is described in their listing, help pages or an independent review.

| What they do | Who does it | What we would take |
|---|---|---|
| One obvious next action when the app opens | Simply Piano ("Play your first song today"), flowkey ("Start course") | A **Today** card at the top of Songs with one big button |
| The quickest possible first success | Simply Piano; Duolingo's music course starts from middle C | On the welcome screen, "Press any key". The app shows the key it heard straight away |
| The practice tools together on one screen: wait mode, loop, one hand, slower | flowkey | We already have all four. Make them larger and easier to read from the bench |
| Shows the lesson method as part of the screen (Listen / Learn / Play bar) | Skoove | A **step strip** along the top of practice: Listen, right hand, left hand, together, in time, full speed |
| The result is the graded sheet music, green and red on the notes | Piano Marvel | Keep the music visible and readable while the result shows. Outline the measure to work on |
| A long-term chart of how you are doing | Piano Marvel (sight-reading score over time) | A Progress page with your practice days and how each song is coming along |
| Days in a row | Simply Piano (flame), Piano Marvel (days counter) | Optional: a gentle **this week** row of practice days, with no penalty for a missed day |
| Drag brackets over the bars you want to loop | Tomplay | Phase 4: drag across measures on the music to set the loop |
| The score scrolls at your tempo while you listen | Tomplay | Phase 4: a marker that follows the music during Listen |
| The same song at several difficulty levels | flowkey | Phase 4, as content work: an easier version of some harder songs |
| Theory shown at the moment it comes up in a piece | Skoove | A "New in this piece" row near the top of the song page that links to the lesson |
| A kind tone after a mistake | (Counter-example: Musiah's booing audience made a child cry) | Keep "Not yet" and plain coaching. Never punish |
| One calm brand colour, sheet music first, no game look | flowkey (orange), Skoove (green), Piano Marvel (blue) | One colour of our own, an app icon, and keep the music the centre |

**What we would not take, and why:**

- **Falling-note bars** (Synthesia, Yousician). Reviewers criticise them for teaching key positions instead of reading. The earlier research already chose the "instrument" style over the "game" style for this app, because honest grading looks best on real sheet music.
- **Points, leaderboards, weekly challenges.** These need accounts or comparisons with other people. Accounts and cloud sync are out of scope.
- **Video of a pianist's hands** (flowkey). Expensive to make for every piece. The Listen step already covers "hear it first".
- **Backing tracks** (Tomplay). They need recorded audio and rights checks for every piece. Not now.
- **Family profiles** (Simply Piano). They would need a profile switcher and separate progress files. Not now.

## Where the app is today

Taken from the cloud build of `42f3de1` (1 December 2026), saved on the `ci-screenshots` branch. The earlier usability audit (`docs/archive/UX-AUDIT.md`) already fixed wording, colour-only signals, tap sizes and large text. Those fixes stay.

**Already good, so keep it:** four tabs, plain wording, results in words plus a symbol, marks on the notes that do not rely on colour, the Music size setting, controls that hide during a run, the honest "this grade seems wrong" link, and calm "Not yet" coaching.

**What gets in the way now:**

1. **The result covers the music** (`14-play-wait-one-slip.jpg`, `17-play-rhythm-mistake.jpg`). The result sheet greys out the score, so the red note you need to see is hidden behind it. The sheet opens at half height, so most of its own details are below the fold.
2. **No single "what now" place.** Review, Continue, Continue practice, Start here and the practice plan are separate sections of the Songs list (`02-songs.jpg`). A new player has to choose between them.
3. **The song list is a wall of text** (`02-songs.jpg`). Every row repeats a long "What makes it hard" line, and a row does not show how far you are through that song.
4. **The song page puts reading before playing** (`03-song-detail.jpg`). Seven rows of arrangement notes sit above Today's focus and the steps.
5. **The practice controls are small at bench distance** (`04-practice.jpg`). Left / Both / Right, Wait for me / In time and Speed are small segmented controls in the bottom corner. The step you are on is small grey text at the top.
6. **Finger numbers and measure numbers overlap** on the music (`04-practice.jpg`: "7" against "2", "10" against "5").
7. **Progress is only numbers** (`09-progress.jpg`). There is no picture of your days or of how a song has improved, and it is mostly empty space.
8. **The welcome is a page of text** (`01-welcome.jpg`) before you have touched a key.
9. **No identity.** There is no app icon or accent colour, so the app uses the system blue and grey throughout.

## The plan

Sizes are rough: **S** is about a day of agent work, **M** a few days, **L** a week or more.

### Phase 0: measure first (no visible change)

The goal is to give "don't break performance" a number, so it can be checked on every build instead of by feel.

| Step | What | Size |
|---|---|---|
| 0.1 | Add timing points (`os_signpost`) for: key press to note recoloured, score load to drawn, and Start to first note shown | S |
| 0.2 | Add a scripted performance run to the cloud build: The Entertainer and Clair de Lune (the longest scores), In time, Hand guide Full. It writes the timings, plus a count of screen stutters over 50 ms, into `results.json` | M |
| 0.3 | Take the baseline: three cloud runs of the current `main`, recorded in `docs/STATUS.md` | S |
| 0.4 | Make the build fail if a later change is clearly slower (see **Speed budget** below) | S |

**Done when:** the baseline numbers are in `docs/STATUS.md` and the build fails on a test change that adds a deliberate delay.

### Phase 1: the screens around practice (low risk)

None of these screens is on screen while you play, so they cannot slow a run if they follow the rules below.

| Step | What | Learned from | Size |
|---|---|---|---|
| 1.1 | **Today card** at the top of Songs: one big button that picks, in order, Continue practice, a review that is due, or the next step of your current song. The 5 / 10 / 20 minute plan sits under it. The separate Review, Continue and Start here sections fold into it | Simply Piano, flowkey | M |
| 1.2 | **Song list rows:** title, composer, level, a small "4 of 9 steps" bar, and at most two short difficulty tags. The full "What makes it hard" moves to the song page. Add a search field | flowkey's library | S |
| 1.3 | **Song page order:** Continue button, Today's focus, the steps as a vertical path with ticks, then "About this arrangement" folded closed (the "not checked by a musician" note stays in it) | Skoove, flowkey | S |
| 1.4 | **"New in this piece"** near the top of the song page: only the skills you have not yet secured, each linking to its lesson. The existing "Lessons that help with this piece" list stays at the bottom | Skoove | S |
| 1.5 | **Progress with pictures:** a calendar of practice days and minutes, a bar per song showing steps done, and "passages that held up on a later day" over time. Words stay beside every chart for VoiceOver | Piano Marvel, Simply Piano | M |
| 1.6 | **Shorter welcome:** three short screens (what the app does, connect, where to start). The connect screen says "Press any key" and lights the key it heard, as the first small win. "Continue without the piano" stays | Simply Piano, Duolingo music course | M |

**Done when:** the cloud screenshots show each screen, large text and the narrow window still work, and the speed numbers are unchanged.

### Phase 2: the practice screen (careful, one change at a time)

This is the screen you already use and find smooth. Each step is its own change. Each gets a cloud speed check and then your check on the iPad before the next one starts.

| Step | What | Learned from | Size |
|---|---|---|---|
| 2.1 | **Result that leaves the music visible.** A result panel at the bottom or side instead of a sheet that greys the score. Your green and red marks stay readable. The measure to work on gets an outline. **Try again** and **Next step** are large buttons. The full details open only if you ask | Piano Marvel | M |
| 2.2 | **Step strip** along the top: the song's steps as a row, the current one highlighted, ticks on finished ones. Tapping one goes to that step when no run is going | Skoove | M |
| 2.3 | **Larger controls:** hand, mode and speed become larger buttons that you can read and tap from the bench. They still hide during a run | flowkey | S |
| 2.4 | **Finger and measure numbers stop overlapping:** move measure numbers to the start of each line, or above the staff. This must not change how long a score takes to draw | (our own screenshots) | S |

**Done when:** each step passes the speed budget in the cloud, then on your iPad The Entertainer, In time with Hand guide Full, plays and scrolls as smoothly as before.

### Phase 3: a look of its own

| Step | What | Size |
|---|---|---|
| 3.1 | **One brand colour** for buttons, ticks and the step strip, plus an **app icon**. Calm, "instrument" style. The sheet music stays black on white | S |
| 3.2 | **Dark mode** checked on every screen except the music, which stays white for contrast | S |
| 3.3 | **A short "well done"** when a step or a song is finished: a tick and one line, under a second, shown only after the run has ended. With Reduce Motion on it appears without animation | S |
| 3.4 | Optional (your decision): **this week**, a row of seven days on the Today card with a dot for each day you practised. No streak counter that resets, and no reminder notifications | S |

### Phase 4: bigger ideas, only if still wanted

- **Drag to loop** on the music (Tomplay). It touches the tap code on the score, so it needs its own speed and tap tests.
- **A following marker during Listen** (Tomplay).
- **Easier versions of some harder songs** (flowkey). This is content work in `tools/`, and each version needs its own provenance.

## Speed budget (rules for agents)

What is fast today, and must stay fast:

- **Grades do not depend on screen speed.** Key presses are timed on the MIDI thread from Core MIDI host time (`MIDIManager.receive`). Never move that time stamp to the main thread, and never grade from a screen timer. The scripted runs in the cloud build must save the same grades as before.
- **Every key press updates `AppModel.heldNotes`** and the MIDI status text on the main thread. Every view that observes `AppModel` is re-evaluated on each key. New screens must not do heavy work in a view that observes `AppModel` (no sorting the song list or building charts in `body`). Compute it once in the model. If Phase 0 shows this costs time during a run, the first fix is to move `heldNotes` into its own small object that only the keyboard observes.
- **The score is drawn once** (OpenSheetMusicDisplay, SVG in a web view) on load, when the Music size changes and when the iPad turns while no run is going. Where a line of music is taller than the music area (an iPad held sideways, or notes and finger numbers far above or below the staves), the page draws it again smaller, at most four more times and never below zoom 0.75, before the screen is used; a screen where the music fits draws once. Requests to draw that come within 0.12 s of each other (opening the screen, then its size settling) become one drawing. During a run, each note only recolours a few SVG elements and places a small badge. Never redraw the score during a run. Never add CSS transitions, filters, shadows or blur to the score. Never add more DOM work per note.
- **The practice screen's model** publishes some values on every note (key marks, feedback, progress, hand hint). New practice-screen UI that changes during a run must be a small separate view that reads only what it needs, so the whole screen is not rebuilt on every key.
- **No animation runs during a run**, apart from the existing scroll. Celebrations and transitions happen after Stop or after the result.
- **No material or blur over the music** during a run. They are costly to draw and lower contrast at bench distance.

**Budgets** (baseline in `tools/perf/baseline.json`, replaced 7 December 2026: for each measure, the slowest of three cloud builds of the same practice-screen code, `a695157`, `bea545c` on the task branch and `bea545c` on `main`, and never looser than the 2 December baseline; each build takes the median of up to five runs per song and needs at least three usable). The slowest, not the median, because cloud machines differ: The Entertainer's key-to-screen time read 60.7, 71.1 and 85.2 ms in those three builds, and 41.0 ms in a build of nearly the same code. The 2 December baseline was 242 ms (The Entertainer) and 130 ms (Clair de Lune), from before the practice screen got faster.

| Song | Score drawn | Key press to score update, 95th percentile | Stutters over 50 ms |
|---|---|---|---|
| The Entertainer | 3.37 s | 85 ms | 108 |
| Clair de Lune | 2.06 s | 78 ms | 22 |

1. Key press to the score update (the JavaScript call finishing), 95th percentile: no more than 20% slower than the baseline.
2. Longest score drawn: no more than 50% slower. On the shared cloud simulator the same code drew Clair de Lune in 1.4, 2.1 and 2.8 seconds, so a tighter limit would fail by chance. Redrawing the score during a run would be far slower than that.
3. Stutters over 50 ms during the scripted In time run: no more than 25% above the baseline (counts varied about 15% between identical runs). Work added to every note stalls many more frames than that.
4. Grades saved by the scripted runs: identical.

The simulator is not the iPad, so the cloud check catches large slowdowns, not small ones. For anything in Phase 2, the real check is yours: the same Entertainer run you already found smooth.

## How each change is checked

1. Core tests pass (`swift test`).
2. The cloud build passes, including the scripted runs (same grades) and the speed budget.
3. Before and after screenshots of the changed screens, including large text and the narrow practice window.
4. VoiceOver labels on anything new. No colour-only signals (the earlier audit's rules).
5. For practice-screen changes: your five-minute check on the iPad and Roland.

## Decisions for you

1. **Order.** Recommended: Phase 0 and Phase 1 first, then Phase 2 one step at a time. Alternatively, start with 2.1 (results that leave the music visible), since that is the biggest everyday improvement, once Phase 0 is in place.
2. **The "this week" row** (3.4): yes or no.
3. **Brand colour** (3.1): a calm blue, green, teal or warm orange. An agent can show you two or three versions on the Songs and practice screens before anything is final.

## Sources added for this plan

- Duolingo music course: [TechRadar, four months alongside real lessons](https://www.techradar.com/computing/websites-apps/ive-been-using-duolingo-music-for-4-months-alongside-actual-piano-lessons-heres-what-i-found), [TechCrunch, 2023 announcement](https://techcrunch.com/2023/09/06/duolingo-confirms-its-app-will-soon-include-both-math-and-music-lessons/), [MusicRadar, Loog keyboard](https://www.musicradar.com/music-tech/keyboards-pianos/duolingo-partners-with-loog-on-a-portable-piano-for-use-with-its-music-course).
- Tomplay: [App Store listing](https://apps.apple.com/us/app/tomplay-sheet-music/id1054809074), [How it works](https://tomplay.com/how-it-works), [Pianist magazine test drive](https://pianistmagazine.com/blogs/4-reasons-why-the-tomplay-app-is-a-great-learning-resource-for-all-types-of-pianists).
- Everything else: the source ledger in `docs/research/app-comparative-study.md`.
