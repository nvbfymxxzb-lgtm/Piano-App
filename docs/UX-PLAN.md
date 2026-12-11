# UI and experience plan

**Where this stands (10 December 2026):** phases 0 to 4 of the first plan (1 December) and **Phase 5** (review of 9 December) are built and on `main`, checked in the cloud simulator only (lists under **Built so far** and in Phase 5); dark mode was dropped at the owner's request. **Phase 6**, from a second review of every screen on 10 December: 6.6 (the drawn hands, PR #28), 6.1 (the practice screen, PR #29), 6.2 (Settings, PR #30), 6.3 (lesson headings, PR #32) and 6.4 (the parts as blocks, PR #31) are merged. Every change must keep the **Speed budget** further down.

## Phase 6: the second look (review of 10 December 2026)

**What was reviewed:** every cloud screenshot of build `5955b41` (after 5.6), and of build `da2a130` (5.7) for the screens 5.7 changed, as the owner asked once Phase 5 was done ("Do a review and then proceed with your top recommendation"). The song list, song page, result card and Progress page now look like an app, not a settings list. What still falls short is mostly the screen used most, the practice screen, seen from the bench.

Sizes as before: **S** about a day of agent work, **M** a few days, **L** a week or more.

### 6.1 The practice screen, read from the bench (M) — top recommendation, merged (PR #29)

**Seen in:** `04`, `11`, `13`, `36`, `25`.

**The problem:** the iPad stands on the music desk, an arm's length away. The hint strip splits into three equal columns, so its middle sentence is shrunk until it fits ("Black keys from the key signature: B♭, E♭, A♭, D♭, G♭." in `36`, about nine-tenths of its size, beside a bold heading), and its role tags are caption-sized ("Home", "chord I" in `13`). (This review first said "well under half the size"; the screenshots measured after showed it was not.) Below it, an empty band about 40 points tall (the feedback line keeps two lines and the hand-cue line a third, all empty before a run) separates the music from the keyboard. At the top, "Measures 1–4" sits on the end of the step row, so the last step fades into it ("Joi…", `04`, `13`).

**The change (as built):**
- The strip's chord (small keyboard, name, job) and its fingering picture keep their own width; the middle, the line's chords or the sentence about the key, has all the rest, so a long sentence wraps onto a second line instead of shrinking. The role tags ("Home", "chord I") are one size larger.
- The feedback line and the hand-cue line become one band of fixed height, with what there is centred in it. Before a run, when there is no cue, the message is no longer left above an empty line.
- "Measures 1–4" moves under the song's title in the top bar, so the step row runs the full width.

**Risk: low.** Every height stays fixed while the setting is on, so the music never resizes during a run. The strip is still redrawn once a measure at most (`ChordHintBox` is equatable).

### 6.2 Settings, shorter (S) — merged, PR #30

**Seen in:** `12`, `39`. Every switch has its explanation as a separate grey row below it, and two settings have two each. **Change:** the explanation goes under the switch's name in the same row, at most one sentence; the rest moves behind an ⓘ. **Risk: none** (not on screen during a run).

**As built** (the owner saw a before/after mockup first, "i don't want to lose options", and chose three groups): every setting is one row, its name with at most one sentence under it and an ⓘ that opens a bubble with the full text; for a picker the bubble explains every choice and ticks the one in use. "Practice" became Playing, Music and hints, and Hands. No setting and no sentence was removed. At the largest text sizes, and for a picker or text field in a narrow row (Split View), the control goes under the words. Screenshots `12`, `12b` to `12d`, `26d`, `39`.

### 6.3 Lesson pages with a heading block (M) — merged (PR #32)

**Seen in:** `06`, `07`, `08`, `22`, `23`, `27`. The text column starts well in from the title, and the pages read like a document. **Change:** a heading block like the song page's (an icon for the track, the title, "Lesson 3 of 8 in Reading"), and the text column aligned with it. **Risk: none.**

**6.3 as built (merged, PR #32):** every lesson page opens with a heading block as the first item of its text column: a square in the track's colour with its picture (piano keys on teal for At the piano, a book on plum for Music theory; a tick in a white disc once the lesson is finished), the title, where the lesson sits ("Lesson 1 of 3 in Reading and rhythm basics"), then the track, the minutes and "Finished" once done (`Theory/LessonHeading.swift`). The title in the bar is small now, as on the song page, so the heading and the text start at the same edge; a line under the heading separates it from the lesson. At the largest text sizes the square goes above the title, smaller. The count follows the Theory page's order, not the ids (Seventh chords, `m4.4`, is lesson 5 of 5): `ContentPack.place(of:)` in `Curriculum/LessonPlace.swift`, tested. Checked: core tests, iPad simulator build, scripted runs, the speed check against `main`, screenshots `06`, `07`, `08`, `11`, `22`, `23`, `27`. Not checked on the iPad.

### 6.4 "How this piece is built" as blocks, not letters (S–M) — merged, PR #31

**Seen in:** `34`. The Entertainer's 38 parts are two lines of letters (A B C B′ D …). **Change:** a row of small blocks, new parts in the song's colour and repeats in grey, the letter inside; "13 new, 25 repeat" beside it. **Risk: none.**

**6.4 as built (PR #31):** one block per part with its letter inside (`Songs/PartBlocks.swift`): new music filled in the song's cover colour with a white letter, a repeat or near repeat grey with a dark letter (about 6:1), so they differ in lightness as well as colour, and B′ still marks a near repeat. The count beside the row is also its key (a swatch by "13 new", a grey one by "25 repeat"; read as "13 new, 25 repeat"). The first layout that fits is used: the blocks on one line with the count after them (Ode to Joy), the blocks wrapping with the count stacked level with their lines (The Entertainer: two lines of 19), the count under the blocks (one-third width: five lines). Lines share the blocks out evenly, so a piece does not end on a short line. The wrapping is a plain layout, not a lazy grid (5.6). "Part by part" shows the same block on each row; its "The same as bars 5–8" lines and the VoiceOver labels ("Parts in order: A B C …") are unchanged, and `PieceOutline` is unchanged. Screenshots `03`, `34`, `34b` (Part by part open), `34c` (one-third width), `28b` (large text).

### 6.5 Sideways on a small iPad, the music larger (M) — part one merged, PR #41

**Seen in:** `47`, `48`. The music is drawn small sideways on an iPad mini. **Change:** draw one system across at a larger size when the screen is short, scrolling by line as now. **Risk: medium.** A larger drawing takes longer; check the draw time in the speed check.

**The owner's iPad (11 December):** the regular 11-inch iPad ("my ipad is 11 inch the regular ipad. Not 13"; 1180 × 820 points held sideways), so 6.5 is for the owner's own screen. A note of 10 December had dropped it on the owner's earlier answer of a 13-inch.

**6.5 as built, part one: the fit (PR #41).** Sizes are zooms: Music stand asks for 1.5, and a piece whose tallest line (both staves, finger numbers, chord names) is taller than the music area is drawn smaller, down to 0.7 (0.75 before: Clair de Lune's tallest line just filled the owner's music area at 0.75, so a line could be cut off by a fraction). Measured in a desktop browser at the owner's size (1180 points wide; music area 284 points high, from the cloud screenshots of an 11-inch iPad Pro held sideways, 298 on a screen 14 points taller), as the practice screen draws (chord fingers and chord names on). Why the music was smaller than it had to be: to fit, the page draws the piece again smaller, and the drawing library (OSMD 1.9) kept where it had moved finger numbers and chord names in the earlier drawing, so they stacked higher than in a fresh drawing, the line measured taller and the fit shrank it further (the Arabesque drawn at 0.85 where 1.05 fits). Now every redraw is laid out afresh (`drawAt` in `Resources/notation/notation.js`) and the size is searched for (`fitToView`): each guess where the latest drawing would just fit, 2% lower after a guess that was too tall, one try larger for pieces of up to 400 notes, five drawings at most, as before. At the owner's size: 47 of 52 pieces larger, 2 the same, 3 slightly smaller (Lamplight Waltz 1.20 to 1.12, Gravel Road 1.21 to 1.17, Canon in D 1.31 to 1.30: a line's height jumps with where its bars break and how its finger numbers stack, so a search of a few drawings does not always find the largest). For example Dust and Diesel 0.95 to 1.23, the Arabesque 0.85 to 1.05, Brahms' Lullaby 1.18 to 1.31, Für Elise (complete) 0.93 to 0.96. The long pieces hardly change (The Entertainer 0.79, Clair de Lune 0.75 to 0.74 with the lower floor, The Easy Winners 0.77 to 0.80): their stacked chord fingers need more room. Drawing time about the same (all 52 pieces: 37 s before, 39 s after), at most four drawings at that size. While the app runs, `NotationController` (`Practice/NotationView.swift`) remembers the zoom each score was fitted to for each window size, so opening the piece again or turning the iPad back draws once. The music display test now draws the songs as the practice screen does (`pianotool export-xml` writes the practice notation), with the owner's iPad as its first window and the app's floor, and fails a drawing shrunk to fit whose tallest line fills less than 85% of the window. Screenshots `47b`, `47c`: the owner's size before Start. Not tried on the iPad yet.

**Part two, more room for the music on a short screen,** is pull request #40 from another chat (branch `claude/blissful-knuth-ec0ai3`). The two work together: #40 makes the room, part one fits the music into it. Ruled out: finger numbers beside the notes instead of above and below (Clair de Lune to about 1.0, but the numbers crowd and collide), and lines taller than the screen (the bass staff cut off, audit B4).

### 6.6 The drawn hands, rebuilt (M) — merged, PR #28

**Seen in:** `37`, `38`, `43` to `48`. The owner asked for this separately: a thumb that looked like an index finger, and proportions a real hand could not hold. Rebuilt from measured hands; how, and the sources, in `docs/FINGERING.md`, "The drawn hands".

**Suggested order:** 6.1 (merged), then 6.2 (merged), then 6.3 and 6.4 (both merged), then 6.5.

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
- **The score is drawn once** (OpenSheetMusicDisplay, SVG in a web view) on load, when the Music size changes and when the iPad turns while no run is going. Where a line of music is taller than the music area (an iPad held sideways, or notes and finger numbers far above or below the staves), the page draws it again smaller, five drawings at most in all and never below zoom 0.7, before the screen is used; a screen where the music fits draws once. Requests to draw that come within 0.12 s of each other (opening the screen, then its size settling) become one drawing. During a run, each note only recolours a few SVG elements and places a small badge. Never redraw the score during a run. Never add CSS transitions, filters, shadows or blur to the score. Never add more DOM work per note.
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
