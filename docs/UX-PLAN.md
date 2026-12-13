# UI and experience plan

**Where this stands (11 December 2026):** phases 0 to 4 of the first plan (1 December), **Phase 5** (review of 9 December) and **Phase 6** (review of 10 December) are built and on `main`, checked in the cloud simulator only; dark mode was dropped at the owner's request. **Phase 7**, below, is a third review of every screen: read-only until the owner picks. Every change must keep the **Speed budget** further down.

## Phase 7: the third look (review of 11 December 2026)

**What was reviewed:** all 71 cloud screenshots of build `bc4ef7a` on the `ci-screenshots` branch (the same app code as `main` after PR #41), every screen, after all of Phase 6 merged. The owner's note from the first review still stands: "it doesn't look as good as the paid apps".

**What already works and stays:** the song covers and song header, the result card after a practice run, the lesson headings, the parts as blocks, the Progress tiles, and the music: large, black on white, and now as large as fits sideways too.

**What still falls short, in short:** on the practice screen, the screen used most, a few rough edges: a step name cut off at the right, a drawn hand that looks splayed at a stretch, half a line of music cut by the hint strip. Elsewhere, many short lines of small light-grey text (115 places use the secondary or tertiary grey, 46 the caption or footnote sizes), and the Theory page and the lower half of the song page still read like Settings lists.

Sizes as before: **S** about a day of agent work, **M** a few days, **L** a week or more.

| # | Change | Screenshots | Size | Risk to smooth practice |
|---|---|---|---|---|
| 7.1 | The step row ends on a button, not a cut-off step | 04, 13, 28, 35, 36, 47b, 47c, 49b | S | None (hidden during a run) |
| 7.2 | The drawn hand at a stretch: the free fingers spread evenly | 47c; also 46, 48, 49b | S–M | Low (speed check) |
| 7.3 | Text you can read: fewer, larger, darker small lines | 01b, 03, 10, 34, 41, 09 | M | None |
| 7.4 | One look for every result: the rhythm-tap result as a card | 31, 32, 33 | S | None (after the run) |
| 7.5 | The Theory page like the Songs page | 05, 20, 21 | M | None |
| 7.6 | The song page below its header: shorter, in cards (after the drill merges) | 03, 34, 34c, 41 | M | None |
| 7.7 | A soft bottom edge where the hint strip cuts a line of music | 25, 35, 36, 37, 47 | S | Low (over the music: speed check) |
| 7.8 | Rough edges: a blank screenshot, a lone "…", buttons on the wrong side | 12d, 30, 19, 01c | S | None |

Mock-ups of 7.1 and 7.4 were sent to the owner with this review (made in a browser from the screenshots; not the app).

### 7.1 The step row ends on a button (S)

**Now:** the row of steps at the top of the practice screen fades out over only its last 28 points, so the last step shown reads as cut off: "Join phrases 1 and" (04, 13, 35, 36), "Phrase 3 · 0 of" (47b, 47c, at the owner's size), "Nearly full" with large text (28).

**Change:** a fixed button at the right end, "All 216 steps ›", opening the song's step list; the row fades out over a wider stretch before it, so no step name is ever left half shown. Scrolling the row is unchanged.

**Risk: none.** The row is not on screen during a run.

**As built (overnight run, 13 December):** a first try in PR #45 used a Menu holding every step; The Entertainer stuttered more than main in three cloud builds, so it was taken out (a later analysis found the check then favoured main on its first launches, so the cause is unproven). Now: a fixed "All 216 steps ›" button at the row's right end (`StepStrip.row`), the row fading out over 56 points before it instead of 28; the button opens `StepListSheet`, every step with its number, title, line, a tick once done and the current one marked; a tap chooses it and closes the sheet. A sheet's rows are built only while it is open, and the row (with its button) is not on screen during a run. The narrow window keeps its one-line menu. The sheet is not in the cloud screenshots (the build file was another chat's to change at the time); the button shows in `04`, `13`, `35`, `36`, `47b`, `47c`. Checked in the cloud simulator only.

### 7.2 The drawn hand at a stretch (S–M)

**Seen in:** `47c` (The Entertainer's first right-hand octave, D① D⑤ in the hint strip); something like it in `46`, `48`, `49b` (Gymnopédie's right hand).

**Now:** the thumb and fifth finger are on the right keys (D5 and D6, an octave, as the strip says; the stretch is the music's), but the fingers in between, which play nothing, are uneven: 3 and 4 touch while 2 leans away towards the thumb, so the hand looks splayed rather than stretched.

**Change:** fingers that play nothing rest evenly between the playing fingers on either side, within the limits in `docs/FINGERING.md` ("The drawn hands"). Check with `pianotool hand-svg` on these positions, before and after.

**Risk: low.** Hand pictures are worked out off the main thread before a run (`HandPictureCache`); the speed check confirms nothing changes during one.

### 7.3 Text you can read (M)

**Now:** the browsing screens end many sections with small light-grey notes of two or three lines: on the song page "Skills this piece uses that your Progress page shows as still being learned." and "Worked out from the notes by the app, not by a teacher…" (03, 34); on an easier version's page three lines about left-out notes per version (41); the connection steps are in caption type (01b, 10); the calendar's legend (09). Paid apps use a few clear text sizes and keep explanations off the main screens.

**Change:** one small set of text styles shared by every screen (title, heading, body, one caption no smaller than the footnote size), and a secondary grey dark enough to read (4.5:1 contrast at least). Notes that explain how the app works move behind an ⓘ, as Settings did in 6.2: nothing is removed. Where a note says something is a draft or a suggestion (finger numbers, hand moves), a short label stays on screen ("Draft fingering, not checked by a teacher ⓘ").

**Risk: none.**

**As built (overnight run, 12 December):** one grey for all secondary text, `Color.readableSecondary` in `Services/CardStyle.swift` (about 7:1 on white and 6.4:1 on the grouped grey page, against about 3.5:1 for the system's secondary grey), used in all 119 places that used the system grey; and every note of a sentence or more that was in caption type is now footnote size (Progress charts' notes, a theory exercise's count and "Answered before", the Progress page's older-runs line, a piano's connection name, a song row's "3 of 29 steps"). Single-word labels inside chips, chart columns, weekday letters and the practice screen's step strip keep their small size, where a larger one would not fit. Explanations behind ⓘ: done on the song page (7.6) and Settings (6.2); no other note moved in this change. Icons keep the system greys. Checked in the cloud simulator only.

### 7.4 One look for every result (S)

**Now:** after a practice run the result is a card with a large headline (14, 17). After tapping a rhythm (31, 32) it is a small grey box: a bold line in body size and details in caption size; a disconnect (33) the same.

**Change:** the same card as after a practice run: the icon, the headline in large type ("Every tap in time", "Passed, with one tap late"), one line, a big Try again, and the beat-by-beat details under Details.

**Risk: none.** Shown after the run has ended.

**As built (PR #55, overnight run, 12 December):** `RhythmResultCard` in `Theory/BridgeViews.swift`: the practice card's icon and colour (`SummaryView.icon`, `color`), the headline as a title without its full stop, one line ("7 of 8 taps on time."; after a disconnect, that the run does not count), a single remark on the card itself ("Measure 1, beat 4: 152 ms late."), more than one under "Details, tap by tap", and a big Try again in the card, greyed out without the piano. The headlines are unchanged ("Passed, with some taps early, late or missing", not the plan's "one tap late"), as the scripted runs and tests check them; the card's wording is `RhythmOnly.cardTitle` and `cardLine`, tested. Before a run and during one the page is as before (Start, then Stop). Checked in the cloud simulator only (screenshots 31, 32, 33).

### 7.5 The Theory page like the Songs page (M)

**Now** (05): a plain grouped list: an empty circle, the title, a grey line and the minutes per lesson, small-caps group names, a small two-way switch at the top. Since 6.3 every lesson page opens with its track's coloured square and picture, but the list shows neither. "Where to start" (20) and the Practice plan (21) are lists of switches and rows with most of the page empty.

**Change:** each unit a card: the track's coloured square, the unit's name, "3 lessons · 1 finished" and a thin progress bar; inside, the lessons as rows with a tick once done and their minutes, the next one marked "Next" as on the song page; the two tracks as a larger switch. "Where to start" and the plan get the same card style.

**Risk: none.**

**As built (PR #46, merged 11 December):** as above, two columns of cards where they fit (one at one-third width and with the largest text sizes), at most 1000 points wide. "Next" is the first unfinished lesson of the chosen track, in the page's order (`ContentPack.nextLesson`). "Where to start": a card per area with "You can do 1 of 2", then the suggestion and the short check. The plan: the goal with its song cover, then the plan with "1 of 2 done" and a thin bar. The shared look is in `Services/CardStyle.swift`, for 7.6 to reuse. Checked in the cloud simulator only.

### 7.6 The song page below its header (M) — after the drill merges

**Now** (03, 34, 34c, 41): below the good header the page goes back to a Settings-style list: "Today's focus", "New in this piece" (each row "Not started · Lesson: …"), "How this piece is built" with "Key: C major" (already in the header), "Hand moves", "Part by part", a grey note, then the steps (29 to 216).

**Change:** the sections as cards in the header's style; "Key" dropped (it is in the header); the notes behind ⓘ (7.3).

**The drill is on `main` (PR #44, 12 December):** "New in this piece" rows now have a practice button and the lesson beside it, laid out by `SideBySideOrUnder` (side by side, or the lesson under the button when they do not fit). Keep that layout when the section becomes a card: in a list row, a bordered button asked for its size with no width offered (`.fixedSize()`, or a `Layout` measuring with `.unspecified`) draws as a tall empty pill, and `ViewThatFits` took a squeezed row as fitting at one-third width (screenshots `34d`, `34e`).

**Risk: none.**

**As built (overnight run, 12 December):** the page stays one list (so the drill rows keep `SideBySideOrUnder` unchanged); each section opens with a `SongCardHeading` in the header's style: the song's coloured square with a picture, the title in bold, at most one short line ("12 of 216 steps done", "Worked out by the app, not a teacher", "Spots picked by the app, not a teacher"), and an ⓘ (`InfoButton`, shared with Settings) holding the explanation that sat under the section in small grey type. The small-caps headers and grey footers are gone; none of their text is: it is all behind the ⓘ. "Key: C major" is dropped (the header says it); what the key signature means is behind the ⓘ of "How this piece is built". Sections with the heading: Today's focus, New in this piece, How this piece is built, Melody first, Learn it step by step, Chords in this piece, Lessons that help, How did this piece feel. "About this piece", "Import notes" and the arrangement's note are unchanged. Checked in the cloud simulator only.

### 7.7 A soft bottom edge on the music (S)

**Now:** in portrait (25, 35, 36, 37) and for Clair de Lune sideways (47), the music area ends partway through the next line, so a staff ends in mid-air at the hint strip. The current line is always whole (6.5); this is the line after it.

**Change:** a short fixed fade to white (about 24 points) at the bottom of the music area, drawn by SwiftUI over the web view, not inside the page.

**Risk: low, but it lies over the music.** The speed budget forbids material and blur over the music during a run; a plain gradient is neither and never changes, but the speed check and the owner's look on the iPad decide. If either objects, drop it.

**As built (PR #56, overnight run, 12 December):** `MusicBottomFade` in `Practice/PracticeView.swift`: a fixed 24-point gradient from clear to the page's white over the bottom of the music, upright only (sideways the music is fitted to whole lines, 6.5, so a fade there could only cover music being read). It has no inputs, no material, blur or animation, and ignores touches. So the line being played is never under the fade, the page treats those 24 points as off-screen when deciding whether to turn (`clearHeight` in `notation.js`, from `window.notationBottomFade`, which the app sets only when the layout changes, never during a run; 0 everywhere else). A line that fits the window but not above the fade keeps the whole window, as before: in the browser test that is five pieces on an iPad mini held upright (Maple Leaf Rag, Solace, The Easy Winners with and without chord names, The Entertainer: 17 to 23 points spare instead of 24), whose lowest few points may sit under the faint top of the fade; on the owner's 11-inch every line has at least 33 points spare. Checked in the cloud simulator only.

### 7.8 Rough edges (S)

- `12d` (Settings at one-third width) is entirely white in this build. Either the screenshot was taken too early or the narrow Settings layout (6.2) fails; check first, then fix if real.
- `30`: after a run stopped near its end, the message band shows a lone "…".
- `19`: on the "piano disconnected" card, OK sits on the left; on every other result card the main button is on the right.
- `01c`: on the welcome's last page the big blue button is "Continue without the piano for now" and "Find my starting point" is a grey bar, so the step the page is about looks secondary.

**Risk: none.**

**As built (PR #54, re-applied on 12 December from closed PR #45 without its 7.1 menu):**
- `12d`: Settings decides from the page width (under 600 points) whether its rows stack, instead of each row measuring itself (`settingsAreNarrow` in `Services/ProgressAndSettings.swift`); the blank shot was most likely a layout loop from the self-measuring rows (likely, not confirmed). The screenshot waits 14 s, and the build log names any screenshot under 30 KB as possibly blank.
- `30`: Stop during the listening tail says "Stopped. Nothing was saved. Press Start to play again." (`PracticeViewModel.stop`).
- `19`: the result card's text column takes the spare width, so OK sits on the right like every other card.
- `01c`: "Find my starting point" is the blue button; "Continue without the piano for now" is grey.
- `47c` waits 14 s too, as The Entertainer was sometimes still being drawn at 9 s.

Checked in the cloud simulator only.

### Suggested order

7.1 and 7.8 first (small, and 7.1 is on the screen used most), then 7.2 (the owner asked for the hands before), then 7.3 (the biggest change in look across screens), 7.4, 7.5, 7.7 (needs the speed check and the owner's look), and 7.6 once the drill has merged. Each is its own pull request with before and after screenshots, merged once the cloud build passes.

**Not proposed:** a calmer "Not connected" sign. Every screenshot shows the orange "Not connected" pill because the cloud has no piano; with the piano on, the owner sees the green "Piano connected" instead.

## Phase 6: the second look (review of 10 December 2026) — all merged

From a review of every screen on 10 December; checked in the cloud simulator and a browser, not on the iPad. The as-built detail is in each pull request.

- **6.1 The practice screen, read from the bench (PR #29, fix PR #34):** the hint strip's middle sentence wraps instead of shrinking, larger role tags, one fixed-height band for feedback and the hand cue, "Measures 1–4" under the title.
- **6.2 Settings, shorter (PR #30):** every setting one row with at most one sentence and an ⓘ bubble for the rest; three groups (Playing, Music and hints, Hands); nothing removed.
- **6.3 Lesson pages with a heading block (PR #32):** the track's coloured square, the title, "Lesson 1 of 3 in …", the text aligned with it (`Theory/LessonHeading.swift`, `Curriculum/LessonPlace.swift`).
- **6.4 "How this piece is built" as blocks (PR #31):** one block per part, new music in the song's colour, repeats grey (`Songs/PartBlocks.swift`).
- **6.5 The music larger sideways on the owner's 11-inch iPad (PRs #40, #41):** a shorter keyboard, controls and strips on a short screen (music area about 333 points instead of 284), and a redraw to fit from a fresh layout, remembered per window size. **Known limit:** on an iPad mini held sideways, Clair de Lune and The Entertainer with chord names do not fit even at the smallest size (zoom 0.75) and scroll; the same before, and the display test lists them.
- **6.6 The drawn hands, rebuilt from measured hands (PR #28):** `docs/FINGERING.md`, "The drawn hands".

## Phase 5: look and ease of use (review of 9 December 2026)

**What was reviewed:** all 60 cloud screenshots of build `87ab62e` on the `ci-screenshots` branch, every screen, after the sight-reading card, "How this piece is built", the warm-up, the style chips and Hear my run were added. The owner's note: "it doesn't look as good as the paid apps".

**The gap, in short.** In their store screenshots (`docs/research/app-store-screenshots/`), flowkey, Simply Piano and Skoove show their songs and lessons as picture cards, give each screen one obvious button, and keep the playing screen to the music, the keyboard and a few controls. This app shows everything at once: most screens are grey lists that look like Settings, the song list has four boxes before the first song, and after a run there are 19 things to tap. **What already works and stays:** the music itself (large, black on white), the calm blue, the kind plain wording, and marks that do not rely on colour alone.

Sizes as before: **S** about a day of agent work, **M** a few days, **L** a week or more. Screenshot numbers are the file names on `ci-screenshots` (14 is `14-play-wait-one-slip.jpg`).

| # | Change | Screenshots | Size | Risk to smooth practice |
|---|---|---|---|---|
| 5.1 | A result card after a run, in place of the keyboard and the controls | 14, 14b, 17, 17b, 19, 29, 42 | M | Low |
| 5.2 | Song covers, and a song page that opens with a header | 02, 03, 34, 41 | M–L | None |
| 5.3 | A calmer Songs page: one Today card, the songs on the first screen | 02, 02b, 26 | M | None |
| 5.4 | Lighter ticks on the music; bar numbers that do not look like finger numbers | 04, 14, 17, 29, 35, 36, 42 | S | Low (the music page: speed check) |
| 5.5 | Practice screen tidy-up: step strip, buttons during a run, narrow windows | 04, 15, 25, 28, 40, 40b, 44–48 | S–M | Low |
| 5.6 | Progress: number tiles first, fewer words, one total | 09, 09b, 26c | S–M | None |
| 5.7 | Finishing touches: lesson music, rhythm tapping, connection, welcome | 01, 05, 06, 07, 10, 22, 24, 31–33 | S | None |

### 5.1 A result card after a run (M)

**Now** (14, 17, 29, 42): the result panel covers the keyboard, but both rows of controls stay under it, so there are 19 things to tap: Next step, Try again, Hear my run, Practise bar 1, Details, Close and "This grade seems wrong", then Listen, Start, Hints, Hands, Loop, Left, Both, Right, Wait for me, In time, minus and plus. Start does what Try again does; after a disconnect, OK and Close both close (19). The headline is said twice ("Passed, with 1 slip" over "Passed, with 1 slip. Move on, or…"), and an empty band sits under the buttons.

**Change:** after a run, one card covers the keyboard and the controls, never the music. It holds the result in large type, one short line and the bar to work on; one big button for what to do next, with Try again beside it; Hear my run and Practise bar N as smaller buttons; Details and "This grade seems wrong" under More; and × to bring the keyboard and controls back. The line under the headline no longer repeats it. The cost: changing hand, mode or speed straight after a run takes one tap more (× first).

**Risk: low.** The card appears only after a run has ended and is laid over space that is already there, so the music is never resized or redrawn, and nothing changes while you play. Cloud speed check and scripted runs, then the owner's check on the iPad.

### 5.2 Song covers and a song page header (M–L)

**Now** (02, 03, 34, 41): songs have no picture, and the "L1" square looks like a form box. The song page starts with a plain list row ("Continue: Phrase 1: in time, slowly"); its top does not say who wrote the piece, its key, or how far you are. The Entertainer's 216 steps are one long list, and "How this piece is built" comes after all of them.

**Change:**
- A cover for every song, drawn by the app (no pictures to license): a colour for its style (Classical, Folk & hymns, Ragtime & jazz, Rock & blues), a simple shape from music, and the level. Used in the song list, on the Today card and on the song page.
- The song page opens with a header: cover, title, composer, level, key and time signature, a ring for the steps done ("4 of 29"), a large Continue button that names the step, and Listen and Warm up as two smaller buttons.
- The steps folded by phrase, as the step strip already does (`StepGroup`): the current phrase open, every other phrase one row ("Phrase 2 · 0 of 5 done"). "How this piece is built" moves up the page.
- One shared card style for these new parts (corners, spacing, type sizes, the blue and the four style colours, song titles in the iPad's built-in serif type, like a printed score): the start of a look of its own instead of Settings lists.

**Risk: none.** The covers are plain shapes and colours drawn by SwiftUI, with no images. Neither screen is on screen while you play, and neither is redrawn by key presses.

### 5.3 A calmer Songs page (M)

**Now** (02, 02b, 26): four boxes come before the first song: This week, Today (the big button, the practice plan, a Continue row and a footnote), Sight-reading (a four-line paragraph, Another one and a footnote) and Style. Four ways to start compete: the review, the plan, Continue and sight-reading. With large text no song shows on the first screen (26); in a narrow window the first song is at the very bottom (02b).

**Change:** one Today card with the week's seven dots in its top corner, the big button and one line on why; the Continue line stays in it as one slim line. Beside it (under it when narrow) two small tiles: Practice plan (5, 10 or 20 minutes) and Sight-reading (key and time, a tick when done, Another one as a small button). The long explanations move onto the plan and sight-reading screens. The style chips become a slim row just above the list. The first songs show on the first screen.

**Risk: none.** Not on screen while you play, and not redrawn by key presses (held keys are published separately); nothing new is worked out in `body`.

### 5.4 Lighter ticks, clearer bar numbers (S)

**Now** (14, 17, 29, 42; 04, 35, 36): every correct note gets a ✓ in a white disc with a black ring above it. In busy bars the discs cover finger numbers (42, Für Elise). Bar numbers at the start of each line are in the same type as finger numbers, so the "5" at the start of the second line (04, 14) reads like finger 5.

**Change:** the ✓ for a correct note becomes small and light, with no white disc, so a finger number under it stays readable; the × for a mistake keeps its disc. It is still a shape as well as a colour. Bar numbers are drawn smaller and grey (italic too, if the music library allows), so they read as bar numbers.

**Risk: low, but this is the music page, so the cloud speed check matters most here.** The tick is a different style on the same single mark per note: no extra work per note. Bar numbers are styled once when the music is drawn, never during a run. Notation browser test (`tools/notation-test`), speed check, then the owner's look on the iPad.

### 5.5 Practice screen tidy-up (S–M)

**Now:** the step strip's last chip is cut off under "Measures 1–4" (04, 25, 35, 36), worse with large text (28). During a run, greyed-out Listen, Hints, Hands and Loop buttons stay on screen (15, 40, 44–48). In a narrow window or with large text, the controls stack into six rows and leave room for one bar of music (40b) or one line (28).

**Change:** the strip fades out before "Measures 1–4", which keeps its own space; during a run only Stop and the one-line summary show, at the same height, so nothing moves; in narrow windows and with large text, hand, mode and speed sit behind one button showing the current choice ("Both hands · Wait for me · 100%"), which opens the same three large choices (one tap more, in those layouts only).

**Risk: low.** During a run the screen then lays out fewer buttons, not more, at the same height, so the music does not move at Start. The rest applies only while no run is going. Speed check.

**5.5 as built (merged, PR #24):** the step row fades out over its last 28 points (and its first 16 when scrolled) instead of cutting a step's name, and "Measures 1–4" keeps its own space (`StepStrip.row`, a mask; the row is not on screen during a run). During a run the controls show only Stop and the summary line; Listen keeps its place unseen, so Stop is exactly where Start was, and Hints, Hands and Loop are gone (`ControlsBar.runningRow`). In the narrowest layout (Split View, large text) hand, mode and speed sit behind one button reading "Both hands · Wait for me · Speed 100%", which opens the same three large controls in a popover (`choicesButton`); three rows instead of six. The controls' background now spans the full width in every layout. New screenshot `40c` opens the panel (`-uiOpenChoices`).

### 5.6 Progress: number tiles first, fewer words (S–M)

**Now** (09, 09b): the first box says the same thing twice ("You came back to 7 passages. 5 of them held up." and "Reviews on a later day: 5 of 7 held up"). Two practice totals disagree at a glance: 2 h 56 min since November 19, and Time practising 3 h 25 min. The calendar uses only the left third of the width, and its darkest squares are a brighter blue than the rest of the app. Song rows read like a lab report: "Mistakes per run, measures 0–3, right hand, In time: 1.7 at first, 0.3 lately (improving)".

**Change:** three or four number tiles at the top (days practised this month, minutes this week, passages that held up, songs started); one practice total with its "since" date; a wider calendar in the app's own blue; song rows in plain words with an up or down arrow ("When the Saints, bars 1–4, right hand: fewer mistakes lately").

**Check first:** the large-text Progress screenshot (26c) showed the iPad home screen. The crash-report step added in PR #24 showed why: UIKit stopped the app for a layout loop in the Progress list (`UICollectionView _updateVisibleCellsNow`, again and again). The calendar's `LazyVGrid` inside a list row became plain rows of seven in PR #24, and the next two builds had no crash and showed the page. Keep lazy grids out of list rows.

**5.6 as built (merged, PR #25):** number tiles open the page (`NumberTileRows`: all in one row when they fit, else two to a row, else one; plain stacks, not a lazy grid): days practised this month, time practised in the last 7 days, passages that held up when you came back (or graded runs, before any later check), and songs started of all. A tile says "at least" when older days may be missing runs; a tile with nothing honest to say is left out. The first box no longer repeats the later-check count. One practice total, "Time practising, in all"; the calendar's minutes-since sentence is now only in its VoiceOver value. The calendar is wider (up to 460 points) with its legend beside it when there is room, and its darkest square is the app's blue. Song lines read "2 of 3 passed, 1 with no mistakes", then the practised passage in plain words with an arrow ("Measures 1–4, right hand, in time: fewer mistakes lately"; `ProgressCharts.trendLine` and `tiles`, tested). Since this change a crash during the cloud build's screenshots or scripted runs fails the build (`crash_summary.py --fail`, in the last step).

**Risk: none.**

### 5.7 Finishing touches (S)

- Lesson music examples are small and sit at the left of wide empty boxes (06, 07, 22). The rhythm-tapping screen has tiny music, a small Start button and an empty page below (24, 31–33). Centre and enlarge them; one large Start or Try again button.
- The Theory list says "Builds on: Sitting and hand shape" under most lessons (05). Show it only where it tells you something.
- A drill's own count ("Question 1 of 6") sits near the lesson's count ("Questions answered: 0 of 4") and reads as a contradiction (06). Name the drill's count after what it counts ("Chord 1 of 6").
- The connection page's "Pair Bluetooth MIDI" button has a blank space where its icon should be (10): the icon takes the button's own blue, the fault already fixed on the Today card.
- The first welcome page is three lines of text on an empty screen (01). Give it a picture (a keyboard and notes in the app's colours) and larger type.

**Risk: none.**

**5.7 as built (merged, PR #27):** lesson music examples are drawn larger (1.3 times the old zoom) and in the middle of their box, across and down: the drawing is trimmed to the music and centred (`centerMusic` in `notation.js`, only when `load` gets an `exampleFloor`; the practice screen passes none and is unchanged, and the notation browser test passed on all 52 songs in five window sizes). An example shrinks back, never below its old size, when the larger size would wrap it onto another line (three halvings between the two zooms, drawn once when it fits). The rhythm-tapping screen draws its passage larger still, with one large Start / Try again button and a slot of fixed height for the count-in and tap count, so neither the music nor the Stop button moves during a run. "Builds on" in the Theory list names only a skill taught somewhere the list does not already show above the lesson, with its tab ("Builds on: Intervals, in Music theory"; `ContentPack.prerequisitesWorthNaming`, tested); six lessons keep the line. A drill counts what it asks about ("Chord 1 of 6", "Note 2 of 4"; `GeneratorSpec.Kind.itemName`, tested). The Pair Bluetooth MIDI icon is drawn white. The first welcome page has a picture drawn by the app (a staff with C, E, G, C over a keyboard with the same four keys lit, in the app's blue; `WelcomePicture`) and larger type.

### Also found while reviewing (not about looks)

- **The cloud build of `main` failed after PR #20 merged.** The scripted run `stop-in-tail` wrote no result within its fixed 14-second wait (screenshot 30 still shows the run going); every other check passed. It is the slow-launch problem PR #18 fixed for the tap check. Fixed in PR #21 with the same fix (wait up to 20 seconds more for the run's own result).
- The large-text Progress screenshot (26c, under 5.6): a crash, fixed in PR #24.

### Suggested order

5.1 first (the screen you see after every run), then 5.2 and 5.3 (the biggest change in look; 5.3 uses 5.2's covers), then 5.4, 5.5, 5.6 and 5.7. Each is its own pull request with before and after screenshots, merged once the cloud build passes. 5.1, 5.4 and 5.5 change the practice screen, so each also needs the owner's five-minute check on the iPad.

**Not proposed:** a fancier on-screen keyboard (shading or shadows on the keys). It redraws on every key press, so it would add work during a run.

**Owner's choice (9 December):** 5.1 first, then 5.2 and 5.3, then 5.4, then 5.5, then 5.6, then 5.7 (all merged). After 5.7 (10 December): a fresh review of every screen, then the top recommendation from it.

**5.1 as built (merged, PR #21):** the card covers the feedback line, the keyboard and both rows of controls. Title row: the result's icon, the headline in large type, × (left out after a disconnect, where OK closes it). Then the advice without the headline said again (`ResultCardText`), the first wrong key, and the measure to work on; the next-step button and Try again; Hear my run, Tap the rhythm or Practise bar; More (Details, This grade seems wrong).

**5.2 and 5.3 as built (merged, PR #22):** a cover per song (`Songs/SongCover.swift`: the style's colour, five faint staff lines, the style's music shape, the level in a white disc) on the song list and the song page. The song page opens with cover, title in serif type, composer, level, key and time, a steps ring, one big Start or Continue button naming the step, and Listen and Warm up buttons; "How this piece is built" comes before the steps, and the steps fold by phrase (`StepGroup`), the phrase with the next step open. The Songs page has one Today card (the week's dots in its corner, the big button, anything else due as slim lines) and two tiles, Practice plan and Sight-reading; the plan's explanation moved onto the plan screen; the style chips lost their heading.

**5.4 as built:** a correct note's ✓ is small and green with no disc (`.pt-mark.pt-ok`), placed a little further right; every other mark keeps its disc. Bar numbers are drawn at three quarters of their size (`MeasureNumberLabelHeight`) and coloured grey and italic once per drawing (`styleBarNumbers`). Notation browser test passed on all 52 songs in five window sizes. Merged (PR #23) after the same-machine speed check passed twice.

## Built so far (first plan, phases 0 to 4)

| Phase | On `main` |
|---|---|
| 0 | Speed check in the cloud build (`tools/perf/`, budgets below) |
| 1 | Today card, song list rows and search, song page order, "New in this piece", Progress pictures, shorter welcome with "Press any key" |
| 2 | Result under the music instead of over it, step strip, larger hand, mode and speed controls, bar numbers only at the start of a line |
| 3 | The calm blue and the app icon, a short "well done", the "this week" row. Dark mode (3.2) dropped by the owner |
| 4 | Easier versions of five songs; Listen colours the notes as they play. Not built: dragging across bars to set a loop (tapping a bar, then a later one, does it) |

The owner's decisions on the first plan: phases 0 and 1 first, then phase 2 one step at a time; the "this week" row, yes; the colour, a calm blue.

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
| Drag brackets over the bars you want to loop | Tomplay | Not built: tapping a bar, then a later one, sets the loop |
| The score scrolls at your tempo while you listen | Tomplay | Built: Listen colours the notes as they play |
| The same song at several difficulty levels | flowkey | Built: easier versions of five songs |
| Theory shown at the moment it comes up in a piece | Skoove | A "New in this piece" row near the top of the song page that links to the lesson |
| A kind tone after a mistake | (Counter-example: Musiah's booing audience made a child cry) | Keep "Not yet" and plain coaching. Never punish |
| One calm brand colour, sheet music first, no game look | flowkey (orange), Skoove (green), Piano Marvel (blue) | One colour of our own, an app icon, and keep the music the centre |
| Songs and lessons as picture cards, one obvious button per screen | flowkey, Simply Piano, Skoove (store screenshots in `docs/research/app-store-screenshots/`) | Phase 5: drawn song covers, a song page header, a calmer Songs page |

**What we would not take, and why:**

- **Falling-note bars** (Synthesia, Yousician). Reviewers criticise them for teaching key positions instead of reading. The earlier research already chose the "instrument" style over the "game" style for this app, because honest grading looks best on real sheet music.
- **Points, leaderboards, weekly challenges.** These need accounts or comparisons with other people. Accounts and cloud sync are out of scope.
- **Video of a pianist's hands** (flowkey). Expensive to make for every piece. The Listen step already covers "hear it first".
- **Backing tracks** (Tomplay). They need recorded audio and rights checks for every piece. Not now.
- **Family profiles** (Simply Piano). They would need a profile switcher and separate progress files. Not now.

## Speed budget (rules for agents)

What is fast today, and must stay fast:

- **Grades do not depend on screen speed.** Key presses are timed on the MIDI thread from Core MIDI host time (`MIDIManager.receive`). Never move that time stamp to the main thread, and never grade from a screen timer. The scripted runs in the cloud build must save the same grades as before.
- **Every key press updates the held keys** on the main thread. They are published by `HeldKeys` (`AppModel.held`), a small object of their own, so a key press redraws only the views that show held keys (the welcome check, the connection test, theory exercises), not every screen that observes `AppModel`. Keep it that way: never publish anything from `AppModel` on each key. New screens must not do heavy work in `body` (no sorting the song list or building charts there). Compute it once in the model.
- **The score is drawn once** (OpenSheetMusicDisplay, SVG in a web view) on load, when the Music size changes and when the iPad turns while no run is going. Where a line of music is taller than the music area (an iPad held sideways, or notes and finger numbers far above or below the staves), the page draws it again smaller, at most four more times and never below zoom 0.75, before the screen is used; a screen where the music fits draws once. Requests to draw that come within 0.12 s of each other (opening the screen, then its size settling) become one drawing. During a run, each note only recolours a few SVG elements and places a small badge. Never redraw the score during a run. Never add CSS transitions, filters, shadows or blur to the score. Never add more DOM work per note.
- **The practice screen's model** publishes some values on every note (key marks, feedback, progress, hand hint). New practice-screen UI that changes during a run must be a small separate view that reads only what it needs, so the whole screen is not rebuilt on every key.
- **No animation runs during a run**, apart from the existing scroll. Celebrations and transitions happen after Stop or after the result.
- **No material or blur over the music** during a run. They are costly to draw and lower contrast at bench distance.

**Budgets, compared with main on the same machine** (since 9 December 2026). The cloud build also builds `main` (a pull request's base; for a push to `main`, `main` before the push) as a second app and runs both, four times per song each, taking turns. When a measure is over its limit after those four, it runs both four more times and decides on all eight (the second look, since 10 December 2026): single runs of the same code vary more than the limits, so a median of four can cross one by chance, while a real slowdown stays over it in all eight. Both apps are freshly installed first, so neither carries saved progress or settings from the screenshot runs. Each change is judged against `main`'s medians from that same job, so a slow cloud machine no longer fails a change: the same code had read 52 ms on one machine and 74 to 109 ms on others. When `main`'s app cannot be built or measured, the check uses the fixed baseline below instead and says so; otherwise the fixed baseline is printed for information only.

**Fixed baseline** (the fallback, in `tools/perf/baseline.json`, replaced 7 December 2026: for each measure, the slowest of three cloud builds of the same practice-screen code, `a695157`, `bea545c` on the task branch and `bea545c` on `main`, and never looser than the 2 December baseline; each build takes the median of up to five runs per song and needs at least three usable). The slowest, not the median, because cloud machines differ: The Entertainer's key-to-screen time read 60.7, 71.1 and 85.2 ms in those three builds, and 41.0 ms in a build of nearly the same code. The 2 December baseline was 242 ms (The Entertainer) and 130 ms (Clair de Lune), from before the practice screen got faster.

| Song | Score drawn | Key press to score update, 95th percentile | Stutters over 50 ms |
|---|---|---|---|
| The Entertainer | 3.37 s | 85 ms | 108 |
| Clair de Lune | 2.06 s | 78 ms | 22 |

The limits below apply to whichever is used, `main` from the same job or the fixed baseline ("the baseline" below).

1. Key press to the score update (the JavaScript call finishing), 95th percentile: no more than 20% slower than the baseline.
2. Longest score drawn: no more than 50% slower. On the shared cloud simulator the same code drew Clair de Lune in 1.4, 2.1 and 2.8 seconds, so a tighter limit would fail by chance. Redrawing the score during a run would be far slower than that.
3. Stutters over 50 ms during the scripted In time run: no more than 25% above the baseline, and always at least 5 more allowed. Counts swing widely between identical runs: Clair de Lune on `main`, one machine, four runs: 5, 8, 2, 15; The Entertainer, `main` against itself in one job (10 December 2026): 67, 40, 14, 38 against 67, 59, 37, 59. That spread is why a failed first look gets a second. Work added to every note stalls dozens more frames than that.
4. Grades saved by the scripted runs: identical.

**Speed check fairness (11 December 2026).** An analysis of 713 paired runs (this change against `main`, same build, song and run number) from the 71 cloud builds of 10 and 11 December found:
- **The first launches were slower, and they were always this change's.** Run 1 has this change first on each song, and the job's first launches ran slowest: this change slower in 90 of 142 run-1 pairs (key press to screen), and in 204 of 413 later pairs, which is no bias. In run 1, this change's key-to-screen times were about 10% above its own median for that build and its stutter counts about 30% above; main's, launched second, about 4% and 13%.
- **Identical apps differ more than the limits.** In 12 builds whose app code matched `main` exactly, Clair de Lune's key-to-screen median of four runs read 0.88 to 1.33 times main's (the limit is 1.2). Both builds over it passed on the second look.

Since then the check launches each app once on each song before measuring, unmeasured, `main` first. Both apps are installed fresh under speed IDs of their own, so the screenshot runs' launches of the app's usual ID no longer touch it. The log says "app code identical to main" when `App/`, `PianoCore/Sources` and `project.yml` match, so documentation-only builds show the check's own noise. The limits, the second look and the fixed baseline did not change.

**Paired runs (12 December 2026, the owner's choice).** A measure whose median is over its limit now fails only when this change is also over the limit worked out from its partner (`main`'s run of the same number, launched next to it) in more than half of the pairs. One or two noisy runs can pull a median over; a real slowdown shows in most pairs. The limits, the second look and the fallback to the fixed baseline are unchanged (`tools/perf/check.py`, "Paired runs").

The simulator is not the iPad, so the cloud check catches large slowdowns, not small ones. For anything on the practice screen (in Phase 5: 5.1, 5.4 and 5.5), the real check is the owner's: the same Entertainer run they already found smooth.

## How each change is checked

1. Core tests pass (`swift test`).
2. The cloud build passes, including the scripted runs (same grades) and the speed budget.
3. Before and after screenshots of the changed screens, including large text and the narrow practice window.
4. VoiceOver labels on anything new. No colour-only signals (the earlier audit's rules).
5. For practice-screen changes: the owner's five-minute check on the iPad and Roland.

## Sources added for this plan

- Duolingo music course: [TechRadar, four months alongside real lessons](https://www.techradar.com/computing/websites-apps/ive-been-using-duolingo-music-for-4-months-alongside-actual-piano-lessons-heres-what-i-found), [TechCrunch, 2023 announcement](https://techcrunch.com/2023/09/06/duolingo-confirms-its-app-will-soon-include-both-math-and-music-lessons/), [MusicRadar, Loog keyboard](https://www.musicradar.com/music-tech/keyboards-pianos/duolingo-partners-with-loog-on-a-portable-piano-for-use-with-its-music-course).
- Tomplay: [App Store listing](https://apps.apple.com/us/app/tomplay-sheet-music/id1054809074), [How it works](https://tomplay.com/how-it-works), [Pianist magazine test drive](https://pianistmagazine.com/blogs/4-reasons-why-the-tomplay-app-is-a-great-learning-resource-for-all-types-of-pianists).
- Everything else: the source ledger in `docs/research/app-comparative-study.md`.
