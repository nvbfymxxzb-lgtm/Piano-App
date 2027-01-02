# UI and experience plan

**Where this stands (23 December 2026):** phases 0 to 8 are built and on `main`, checked in the cloud simulator only (summary under "Built so far"; Phase 8's changes are written up below); dark mode was dropped at the owner's request. **Phase 9**, next, is the Progress page. Every change must keep the **Speed budget** further down.

## Easier screens: a walk through the app (1 January 2027)

**What the owner asked for:** "My focus really is on user interface, usability …". **How it was done:** nine real errands, walked as the learner through the pictures of 31 December (all the sizes: upright, sideways, narrow, large text) and the code. No one tried it on the real iPad for this; the owner's own walk may rank things differently.

**The errands, with the taps they took**

| The errand | Taps | What got in the way |
|---|---|---|
| Open the app and begin today's practice | 2 | Nothing much: one large card at the top, then one blue button. |
| Go on with yesterday's song | 1 | The same song was offered twice on one screen when it is not today's song. |
| Find something new at my level | 1 | Nothing: "Good next pieces". |
| Find the lesson I was told about | many | No search. 53 lessons and 7 touch lessons in two lists, about eight screens of scrolling; typing a lesson's name on Songs ended in "No songs match". |
| Find one warm-up again | 3 | The list was only inside Today's lesson, and its rows did not look as if they could be tapped. |
| Change how much the hints say | 2 to 3 | One setting had different names in Settings and on the practice screen, and its value was grey, as if switched off. |
| See whether I am getting better | 1 | The top of Progress is clear. Lower down there are long lines and other names than on the Theory page. |
| Stop in the middle and come back | 2 | Works. The place is kept, and both pages say so. |
| Find out which version is installed | – | It was nowhere. |

**What was found, ranked by how much it hurts.** *Hurts*: 3 = stops or misleads the learner, 2 = slows them each time, 1 = a small thing seen often.

| # | Where | What | Hurts | What to do |
|---|---|---|---|---|
| 1 | Theory | No way to find a lesson by its name or by what it is about | 3 | A search on the page, over lessons, touch lessons and warm-ups. **Built.** |
| 2 | Settings and practice | Two names for one thing: "Hand guide: Light" is "Hands: Numbers" when practising, "Help while finding notes: Some help" is "Hints: Some". "My settings" in the Hints menu never said which settings | 3 | One set of names, the practice screen's. **Built on the Settings side**; the menu is sent to the chat that owns the practice screen. |
| 3 | Today's lesson → All the warm-ups | Three taps away, and only the small link to another page was blue; the warm-up itself looked like plain text | 3 | One tap from Theory; each row with a play sign. **Built.** |
| 4 | Settings | No version, so nobody can say whether the one-click install worked | 3 | One quiet line at the bottom. **Built, on its own.** |
| 5 | Settings | Chosen values in pale grey look switched off; the small print is the hardest to read on the page | 2 | Blue for what can be tapped, darker small print. **Built.** |
| 6 | Songs | One song with two doors side by side: "Just carry on with When the Saints …" in another song's card, and its own play button under it | 2 | One door for each song. **Built.** |
| 7 | Songs, the search | A lesson's name ends in "No songs match" | 2 | Show the lessons that match. **Built.** |
| 8 | A song's page | "About this piece" and "About this arrangement", two folds that both repeat the level and the key from the top | 2 | One fold, without the repeats. **Built.** |
| 9 | A song's page | "More ways to practise" promises other names than the cards inside have: "the map of the song" is "Mastery map", "All the lessons" is "Teach me this song" | 2 | The same names. **Built** for this page. |
| 10 | Progress | "Piano technique & theory" here is "At the piano" on Theory; "Not started (15)" counts skills beside "of 53 lessons" and does not say so | 2 | The same names, and say "skills". **Built.** |
| 11 | Progress | The charts' captions are long and pale | 1 | Fewer words. **Built.** |
| 12 | Today's lesson, narrow with large text | The title is cut: "Today's les…" | 1 | A shorter title where the long one does not fit. **Built.** |
| 13 | Theory (the tab) | The name promises theory, and two thirds of the page is playing. "Lesson" means four things: a page to read, a touch lesson, Today's lesson, and lesson 2 of a song | 2 | A matter of taste: drawn for the owner (`docs/design/easier-screens/`), then **built for a yes or no** ("The Learn page" below). |
| 14 | Songs, sideways | Today's lesson, a review, sight-reading, the music stand and the good next pieces come before any song to browse: five ways in on one screen | 2 | A matter of taste: drawn for the owner, then **built for a yes or no** (8.3, "A calmer Songs page"). |
| 15 | Songs | Filter has the kinds again that the page already has as rows with "See all" | 1 | Left: it does no harm, and the two are used in different moods. |
| 16 | Everywhere | "Go on", "carry on", "continue" for one thing | 1 | Left: each reads well where it is. One word for all would touch every chat's files. |
| 17 | Everywhere | "Bars 0–3" for a song that starts with a pickup | 1 | Left: it is the number printed on the music's first full bar that counts, and the words are checked by many tests. Worth doing alone. |

**Sent to the chats that own the files:** the practice screen's header in a lesson says its bars twice; "My settings" in the Hints menu; "Hand positions" very small sideways; "Teach me this song", "See all the lessons" and a page called "Teach me" for one thing.

**As built, and what was decided** (checked by tests and, for the looks, the cloud simulator only; never on the real iPad):
- **Find a lesson** (Theory, "Find a lesson" in the search field): every word has to be found at the start of a word. A match in the name comes first, then the group and its skills, then the summary, then the lesson's own text. A few lessons answer to a teacher's word as well ("staccato" finds "Short and light"). Each row says what it is and where it lives. `LessonFinder` in the core does the finding, `FoundLessons` draws the rows; the index is made at the first search, not when the page opens.
- **Warm-ups** is the fourth short exercise on Theory. The list in Today's lesson is the same list, and is still there. Each row has a play sign; the small link under it says which lesson it comes from.
- **Theory** shows the next lesson of the chosen half as a link, in place of a sentence that said what the half is about.
- **Songs:** the button "Just carry on" is left out only when the music stand beside it opens the same song; with the song not on the stand, or today's own song, it stays.
- **Settings:** the names are the practice screen's: Hints, Hands, The line above the keys, Metronome, Hear the other hand, and so on. "Your hands" and "Starting point and easier versions" are one page, "Your hands and your level". No setting was removed and no saved setting changed.
- **The version** is the day of the newest change in the copy GitHub packed for the installer, not the day it was installed. It is said from that copy alone; without that day, or with an impossible one, the line is left out.
- **The song page** has one fold, "About this piece", with where it comes from and what is still to check.
- **Progress** says "At the piano" and "Music theory", as Theory does; the longer explanations moved behind the ⓘ.
- **Songs, the search:** lessons stand under the songs with their own heading, from the third letter on, six at most.
- **Contrast, worked out from the colours:** the chosen values were the system's grey, about 3.4 : 1 on white (under the 4.5 : 1 that small text needs); the app's blue is 7.3 : 1. The small print was the same grey on the page's paper, 3.3 : 1; it is now the app's darker grey, 6.8 : 1. The headings over the groups measured 3.9 : 1 in the pictures; they have the same darker grey now.
- **Found in the first build's pictures, and mended:** with large text in a narrow window the chosen values in Settings were cut ("Nu…ers"), and "Another" left the sight-reading line on Songs a few letters wide; the lesson links under the warm-ups did not line up with the titles. The next build's pictures 87m, 87o and 87p show whether the mending worked.
- **Speed:** nothing here is on screen during a run, and nothing new happens per key.

## The Learn page (2 January 2027, built for the owner's yes or no)

"Theory" became **"Learn"**: most of the page is playing, not theory. Drawn first as idea 1 in `docs/design/easier-screens/`. Nothing saved changed: no lesson, id, answer or tick.

**As built.** `LearnView` draws it, `LearnPage` in the core decides what it says.
- **One blue card on top, "Next for you":** the next lesson to read, the next touch lesson to feel, the next warm-up. Each opens with one tap. With every lesson at the piano finished, the one to read comes from Music theory. A touch lesson that is the next warm-up anyway is said once. With nothing left of a kind its box goes, and with nothing left at all the card.
- **Under it one line for each group of lessons,** with the next one named: "5 of 8 finished · next: Stay, open, move or pass?". A group opens as a page with the card it had before. The touch lessons have a page too.
- **Upright two columns, sideways three,** one in a narrow window and with large text. VoiceOver reads one part to its end before the next.
- **The name:** every sentence that sent the learner to "Theory" says "Learn", and a test reads every text of the app for it (`LearnPageTests`). "Music theory" stays the name of its twelve lessons. The page's small print says once that Learn was called Theory until January 2027.

**Taps, counted from the Songs page**

| To get to | Theory | Learn |
|---|---|---|
| The next lesson at the piano | 2 | 2 |
| The next lesson of Music theory | 3 | 3 |
| Another lesson at the piano | 2, after up to eight screens of scrolling | 3 |
| Another lesson of Music theory | 3 | 3 |
| The next touch lesson | 2, at the very bottom | 2, at the top |
| Another touch lesson | 2, at the very bottom | 3 |
| The next warm-up | 3 | 2 |
| Another warm-up | 3 | 3 |
| Rhythm practice, Play by ear, Chord changes | 2 | 2, further down in a narrow window |
| A lesson by its name (the search) | 2 and the word | 2 and the word |

**Given up:** the four small pictures of the short exercises, the switch between the two halves, and the one tap to a lesson that is not next. The links that led straight to a lesson, a warm-up or a song ("next on this path", a touch lesson's own lesson, the search on Songs) still do.

**Not tried:** on the real iPad. Pictures of the cloud simulator: 05 to 05d, 27b, 87d to 87f, 88a to 88f.

## Just play (23 December 2026, the owner's request)

**What the owner said:** "I just want to play, I don't want to be taught … make the option to just play the song more accessible", and: "let's say I want to play the first 4 bars, I'll play the first bar, and then it'll kind of stop guiding me, and then it'll score me … I just want to be able to play … with some guidance, but without … having feedback interrupt." They asked for the concern to be met broadly, not to the letter.

**What was in the way.** (1) The only way to play without a step was a plain "Free practice" row under everything else on a song's page. (2) A tap on the music, and "Practise bar N", cut the passage down to that one bar without saying so; Start then played one bar and stopped. Longer passages took a second tap or steppers that move one bar at a time. (3) Every run ended in a result card over the keyboard. The nearest help choice, "Let me play", took the guidance away and still ended in the card. Hands-free practice does go on without a card, but it is In time only and trains speed towards a goal.

**What was built.** One idea instead of another setting: playing without a step *is* Just play.
- **Just play** is a big button on the song's page beside Start or Continue, and a small one beside the steps on the practice screen (there it keeps the bars, hand, mode and speed). The guidance stays as set in Hints and Hands.
- **The bars strip** takes the steps' place along the top: the bars' name with an arrow each side for the bars before and after, then 1, 2, 4, 8 bars or Whole piece. A tap on the music starts there and **keeps the number of bars**; a tap on a later bar ends them there; on the same bar, only that bar. In a narrow window the numbers sit in a menu on the bars' name. The Loop panel has the same choices, on every screen.
- **The bars go round until Stop, with no card.** One neutral line says it is going round. The whole piece stops at its end. While playing, a tap on any bar plays on from there.
- **"How it went"**, in the strip once nothing is playing, opens the last time through as the usual result card, with its marks and its help.
- **The way back** is always in the strip: "Back to the step", or "Back to bars 1–8" after "Practise bar N" took one bar out of them.
- "Let me play" in Hints is now "Score only", which is what it does.

**Kept as it was:** the steps, their credit and their result card; plans, Continue practice, guided focus, lesson exercises and checks without help (their runs belong to them); hands-free practice, also from Just play; what is graded and saved (`docs/GRADING.md`, "Just play").

**Speed:** the strip is compared by its values and is not on screen during a run (the plain line that replaces the steps names the bars). Between rounds the controls and the header stay as during a run, so the music never changes size. Nothing new happens per key.

## Today's lesson, Rhythm practice and the short exercises (24 December 2026, the owner's choice)

Two pages looked unfinished beside the rest: the practice plan and Rhythm practice (Phase 9's runners-up). Three designs were drawn for the plan and one each for the others (`docs/design/practice-pages/`); the owner chose plan A, "Today's piece", took the others as drawn, and said yes to saving rhythm results.

(Since 28 December 2026 this page is replaced by the whole lesson, `docs/WHOLE-LESSON.md`, on its branch.) **Today's lesson** (the plan) fills the screen. One card says the piece, its bars and hand, why, and shows the real music; under it one blue button that names the first step, and 5, 10 or 20 minutes. The steps are tiles, or rows sideways, in a narrow window and with large text. What a plan contains and how a step is credited did not change.
- **The music** is the passage's opening bars, as many as fit on one line at a size to read from the bench. When the passage is longer, a line under it says so ("The first 3 bars of 16"). The size is worked out from the notes before drawing (`PlanMusic`), so the panel's height is known at once and nothing moves when the music arrives.
- **A run that was not graded**, or was of other bars, says "Not graded" or "Not counted" on its step, and why in a full sentence under the steps. A skipped step says "Skipped"; one tried and left says "Moved on · try again later".

**Rhythm practice.** The list shows each rhythm drawn, what is new in it and the best result at 60 and 80 BPM; the one to carry on with is outlined and has the page's one blue button. In an exercise the rhythm stays at the top, with a dot and a count for each tap, over a tap area that fills the page; Stop takes Start's place. After a run the same picture is marked: a green tick on time, orange for early, late or no tap. The other places that tap a rhythm (lessons, the practice screen, the hard parts) look and work as before.
- **What is saved:** `AppProgress.rhythm`, the best graded run of each exercise at each speed, on the iPad only. A run that is no better, or was not graded, saves nothing. Grading did not change. Older files and backups open with none; a damaged record is dropped without touching the rest.

**The Theory page** has the three ways in as cards of one kind under "Short exercises", each with a small picture and where the learner is, then "Lessons".

**Speed:** the plan's page shows first and its web view is made about a third of a second later. The rhythms are painted by SwiftUI, with no web view, so the list opens at once; a tap redraws the count of taps, not the rhythm. Automated, in the cloud's iPad simulator: the page showed after 77 to 121 ms and its music after 1.5 to 2.0 seconds, in one drawing (two builds). Screens during a run of a piece did not change.

## Phase 9: a Progress page that shows the week and the next step (23 December 2026)

**The owner's request:** "determine the next best enhancement from a UI perspective and implement it". All 142 cloud screenshots of build `74be1c2` were looked at. The Songs page, the practice screen and the song page were left out, because other work was going on there.

**Why the Progress page** (09, 09b, 09f, 26c, 63b). It is where a learner looks to see whether practice is paying off, and it had become the least finished page:
- its first card held the week, one success and today's lesson in seven text styles, with no picture of the week and no song cover;
- things were said twice: the week's minutes (card and tile), the checks passed (tile and headline), the bars of today's lesson ("Bars 9–10 · both hands · Measures 9–10"), and every started song, listed once for its runs and again for its steps;
- three paragraphs of small print stood around one chart;
- it was still a system list, while Songs and Theory are cards; and the lesson button's play picture did not show (probably blue on the blue button, as a list tints it).

**As built:** the page is cards on the paper, like Songs and Theory.
1. **Your week at the piano:** the days and time practised, a bar for each of the last seven days with its minutes over it, and one success. Beside it, **Today's lesson**: the song's cover and title, what to play and why, and the page's one filled button. One under the other in a narrow window or with large text. Before the first practice the card says how the bars work; after a week without practice it says so and points to today's lesson.
2. **Four numbers,** each said only here: days this month, time in all, songs started, lessons finished. In ink, not blue: blue is for what can be tapped.
3. **Your songs:** each started song once, with its cover, steps, runs, which way its mistakes are going, and the passage to practise.
4. **Practice calendar**, **How cleanly you play**, reviews due, the two lesson tracks and evenness, as before. The explanations moved behind each card's ⓘ.

Saved checks has the song's name first in each row, and a green tick or an orange arrow for the result, which is also said in words. The today card on Songs shows the same shorter line for the bars. Both also say the hand once ("Bars 1–4 · left hand · Phrase 1"). The calendar and the checks chart name the app's blue directly, because the accent colour came out as the system's bright blue in two screenshots. Nothing was removed except the repeats. Files: `Services/ProgressCoachView.swift`, `ProgressScreen` in `Services/ProgressAndSettings.swift`, `ProgressChartsCache` in `Services/ProgressCharts.swift`, `ProgressCharts.weekBars`, `TodayLesson.make`. Speed: never on screen during a run; worked out in the cached summary, as before. Screenshots: the existing `09` to `09f`, `26c`, `26e` and `63b`, and new `09g-progress-lower`, `09h-progress-first-day-narrow` and `09i-progress-quiet-week`.

**Runners-up, for a later night:**
- **The practice plan** (**built 24 December 2026**, see above) (21, 21b): today's song is named twice, the lesson's length comes before what the lesson is, and the steps' pictures and words do not line up.
- **Rhythm practice** (**built 24 December 2026**, see above) (05, 62b): its way in on Theory is a grey bar unlike the cards around it, and its own page is four lines on an empty screen with no sign of what is finished.
- **Settings** (12, 12b; the names and the rows under "More settings" changed on 1 January 2027, see the top of this file): 20 or so rows in one long list, with everyday choices beside ones needed once. **Built, 23 December 2026 (the owner's choice):** one page holds what changes from day to day: the piano's connection, "While you practise" (help, hand guide, chords together, metronome, the other hand) and "On the screen" (music size, chord names, hint box, note names). Under "More settings" five rows, each saying what is inside, open the rest: piano sound and timing, your hands, starting point and easier versions, backup and reset, about and diagnostics. Every setting, sentence and ⓘ is still there. `SettingsView`, `SettingsMore` and `SettingsPage` in `Services/ProgressAndSettings.swift`. Not on screen during a run.

## Phase 8: one designed product (review of 14 December 2026)

**What was reviewed:** all 112 cloud screenshots of build `77bdd6c` on the `ci-screenshots` branch (the same app code as `main` at `4a9c980`), the brochure (`docs/brochure/`), the SwiftUI under `App/PianoTutor/` and the music page's styles (`Resources/notation/`), Apple's Human Interface Guidelines for iPad, WCAG 2.2 contrast, and what reviewers praise in well-regarded music and learning apps (principles only: no name, colour, layout, picture or wording taken from another app). The owner's note still stands: "it doesn't look as good as the paid apps".

**In short.** Phases 5 to 7 improved each screen, and much now works. But the app does not yet look like one product: it looks like a careful iPad Settings app with a music page inside, while its own brochure already looks like a finished product. Five reasons, all visible in the screenshots:

1. **No identity beyond a blue.** The icon is a note over three keys, the commonest picture for a piano app; covers in one style all look alike (a bolt for rock, a list symbol for ragtime and jazz); the serif appears only in song titles; "Piano Tutor" is also the name of another iPad app.
2. **Colours that mean two things.** About 30 colour values in the code (18 written as numbers, 6 system colours, 9 in the music page). Orange means both "not connected" and "left hand", purple both "right hand" and "measure to work on", and three different blues all mean "this one". "Connect piano", the biggest button whenever the piano is off, is white on orange at 2.2 : 1, under the 3 : 1 that large text needs (WCAG AA).
3. **Small type in ten sizes.** 15 point is the most used size (115 places), 11 to 13 point another 58. On the practice screen the step names are 12 and 15 point and the hint strip 13 to 17; from the bench only the music, the message and the key dots read.
4. **Boxes in boxes, many button looks.** 17 padding sizes, 14 corner sizes and four button styles tinted case by case. The Songs page's Today card holds a blue box, a row and two grey tiles with several button looks; the practice screen has seven bands of alternating grey and white.
5. **Said twice, and said cautiously.** The practice screen shows where the hands go up to four times (the hint strip's finger symbols, the sentences, the coloured bars over the keys, the drawn hands); sideways the strip's "L Move ← 1 key ① C ③ A" sits beside "Left hand: thumb (1) on D…", which read as two different instructions (55d). Cautions repeat across the song page's cards ("Spots picked by the app, not a teacher", "Worked out by the app, not a teacher") and under the keys in every run with drawn hands. A clean run's card says "Play it once more to make sure it was not luck" (18).

**What already works and stays:** the music page (large, black on white, nothing over it during a run); the result card's layout; the song header and the style colours; the lesson headings; the parts as blocks; the Progress tiles; the hand sentences; the readable grey of 7.3 (7.5 : 1).

**Across sizes and access.** Sideways on the owner's 11-inch iPad (47b, 47c, 49b, 55c, 55d) the practice screen gives the music about 366 of 820 points; the two rows of controls take 133. In Split View (02b, 05b, 09b, 12d, 20c, 34c, 40b, 52b, 55f) and with large text (26 to 28b, 50e, 52c, 55g) every screen adapts and nothing is cut, except the step boxes at the practice screen's edge (28, 55g). Contrast below AA: "Connect piano" 2.2 : 1; the connection pill's icons 1.7 : 1 and the result icons 2.2 : 1 (the words carry the meaning, so these are weak rather than failing); the left hand's label 3.8 : 1 when it is 17 point (sideways, where 4.5 : 1 applies). VoiceOver: the practice controls, the connection pill, covers and rings have labels in the code; not tried with VoiceOver on (the cloud simulator cannot show it).

**Also found (not about looks):** screenshot `04` (the practice screen opened at launch) is blank in this build (26 KB; the build log flags anything under 30 KB), and `44` shows "Drawing the music…" during a run. Check first whether this is screenshot timing, as `12d` was, or a blank start. *Since:* `04` draws (audit, 15 December); `44` was a run started over a blank page, fixed by the audit's finding 4 (16 December): Start waits until the music is drawn, and a score held sideways is drawn once, at the zoom remembered on the iPad or shipped in `fit-hints.json` (`docs/AUDIT.md`).

### Design direction

**A calm music room: warm paper, ink-black type, one blue for what you can tap, and the music always the brightest thing on the screen.** Taken from the app's own brochure. Mockup: `docs/ux-audit/phase8/8.2-one-look.png`.

- **Colour, each with one job:** Ink `#1B2233` for text; Ink 2 `#545459` for second lines; Paper `#F6F4EF` behind cards and the practice console; white for cards and the music; Blue `#28588F` only for what can be tapped or is chosen; Now `#1F64B5` only for the note and keys to play; Right `#2E7D32`; Wrong `#C62828`; Timing `#B35A00` (early, late, not yet); Left hand plum `#692854` (10.3 : 1) and Right hand teal `#005F5B` (7.5 : 1), for words, keys and finger numbers alike (the owner's request, 23 December; orange and purple before); Gold `#F2C14E` for celebration only. The four style colours stay on covers and the two track colours on lessons (olive `#615E1F` At the piano, walnut `#704733` Music theory, so that plum and teal mean only a hand), never on buttons. A state is said in words or a shape as well as a colour. The music page uses the same names.
- **Type:** the iPad's serif (New York) for screen titles, song and lesson titles and result headlines (34 and 24 point); the system font for the rest: headings 17 semibold, body 17, second lines 15, small 13 as the floor (one-word chart labels may stay at 12). On the practice screen nothing under 15, the message at 24, the hand sentences at 20. All of it follows the iPad's text-size setting.
- **Spacing and shape:** steps of 4, 8, 12, 16, 24 and 32 points; corners of 8 (chips), 14 (buttons) and 20 (cards and sheets); a hairline instead of shadows; never a shadow, blur or animation over the music.
- **One style each:** a filled blue button, one per screen; a quieter blue-on-pale button for the rest; a text button; a segmented choice; a chip; a card; a status pill (neutral, with a coloured dot); one result card for practice and rhythm alike; an empty state (a picture, one line, one button). Sheets and popovers as the system draws them.
- **Icons:** the iPad's own symbols in one weight, in ink or blue; no warning triangle for an ordinary state; each lesson unit and step its own symbol.
- **Words:** short, warm and plain, a verb on every button, no blame; a caution said once where it matters (a "Draft" tag with ⓘ), not on every card; ♯ and ♭, and octave numbers only where they matter.
- **Motion:** only after a run or between screens, under a second, off with Reduce Motion; nothing moves during a run.

### The changes, ranked by how much they help

Sizes as before: **S** about a day of agent work, **M** a few days, **L** a week or more. Mockups are in `docs/ux-audit/phase8/`, each labelled "mockup, not the app".

| # | Change | Screenshots | Size | Risk to smooth practice |
|---|---|---|---|---|
| 8.1 | The practice screen, calmer and readable from the bench | 25, 13, 35, 36, 37, 55, 28, 55g; sideways 47b, 47c, 49b, 55d | M–L (three pull requests) | Low to medium: the views that change per note are moved, not added to |
| 8.2 | One look in one place: named colours, type, spacing and one button family, with the contrast fixes | 25, 13, 14, 17, 02, 03, 05, 09, 10, 20, 22 | M | Low: constants; the music page's mark colours change |
| 8.3 | Songs: a front door that invites | 02, 02b, 26 | M–L | None |
| 8.4 | Celebrate real progress, in kind words | 14, 14b, 16, 18, 29, 42, 50d, 51 | S–M | None: after the run only |
| 8.5 | A warm first run: welcome, first sound, first song | 01, 01b, 01c, 01d, 26b | M | None |
| 8.6 | Covers drawn from each song's first notes, and an icon of its own | 02, 03, 20, 21, 34; the app icon | M | None |
| 8.7 | Words: say it once, short and warm | 01, 03, 34, 34d, 37, 41, 50 | S | None |
| 8.8 | Theory, Progress and lessons in the same look | 05, 06, 07, 08, 09, 09c, 22, 23, 24, 31 to 33 | M | None |

### 8.1 The practice screen, calmer and readable from the bench (M–L)

**Now** (25, 13, 55 upright; 47b, 47c, 49b, 55d sideways): seven bands; eight step boxes in 12 and 15 point type; a hint strip of tags, chips and circled numbers in 13 to 17 point; the message band; the keyboard; two rows of eight controls with an orange "Connect piano" and an orange warning pill.

**Change** (mockups `8.1-practice-upright.png`, `8.1-practice-sideways-11in.png`), in three pull requests:
- **(a) One row of controls.** Loop, Hints and Hands move to the top bar beside a neutral pill ("Piano off" with a grey dot, "Piano on" with a green one). The bottom is one row: Listen, the one blue button (Connect piano, then Start), hand, mode and speed. During a run, Stop and the summary as now.
- **(b) One band under the music.** The chord line, the message at 24 point, the hand sentences at 20 (sideways side by side, the left hand's on the left). The key goes into the title's second line. The strip's finger symbols stay only with Short hints, since Full sentences say the same. The drawn hands' line becomes a small "Suggested" tag with ⓘ.
- **(c) The steps on one line:** the phrase's steps with ticks, the current one in blue, "All 29 steps ›" kept.

The music gains about 100 points upright and about 75 sideways (366 → 439 of 820 on the 11-inch).

**Risk: low to medium.** Nothing new is drawn per note: the message and the hand cue stay small views that read only what they show, now in one band; heights stay fixed at Start, so the music never resizes during a run; the top bar changes only at Start and Stop. The larger music area changes how the page fits lines before a run, which the music display test and the speed check's draw time cover. Each part with the speed check, screenshots upright, sideways 11-inch, one-third width and large text, then the owner's five-minute check at the piano.

**As built, part (a) (December 2026):** Hints, Hands and Loop (`PracticeTools` in `Practice/PracticeView.swift`) move into the top bar, beside the connection pill, only where the window is at least 1,100 points wide: the 11-inch iPad held sideways (1,180) and larger. There they are short ("Hints", "Hands", "Loop", each with its picture) in the toolbar's plain style, and gone during a run; the toolbar keeps its height, so the music does not move. The controls under the keyboard then fit one row: Listen, the one blue button, hand, mode and speed. Upright (820 wide) and in Split View there is no room beside the title, so the tools stay at the end of the controls, as before, and those keep their two rows. The pill keeps 8.2's words, "Not connected" and "Piano connected", not "Piano off" and "Piano on". Speed: `PracticeTools` is Equatable on the few values it shows (help level, hand guide, chord names, the passage, running or not), so a key press never redraws it; the top bar is rebuilt only when those or the passage change. Screenshots: `56-tools-top-sideways-11in-running` and `56b-tools-top-loop-sideways-11in`.

**As built, part (b) (December 2026):** one surface under the white music: the hint strip, the message, the keyboard and the controls all sit on the paper. The message under the music is larger, title 2 semibold (22 points at the default text size; it was title 3, 20 points), to be read from the bench. Sideways, with Full sentences and both hands in the passage, the two sentences sit side by side on one line in the upright type, the left hand's on the left; in a narrow window or with large text, where a sentence may need two lines, they stay one under the other. With Full sentences the hint strip leaves out its finger symbols for a hand's place or move, which the sentences already say; a chord's fingers stay. The key the passage starts in is in the title's second line ("Measures 5–7 · G major"); the strip still names the key in songs without chord names, where the key and what its signature means are the strip's whole hint. Not in this part: the drawn hands' line becomes a "Draft" tag with ⓘ in 8.7 (say it once). Speed: nothing new per note; the band keeps one height for the whole passage, so the music never moves during a run; the strip and the sentences are still Equatable views, redrawn only when what they show changes; the title's line changes only with the passage. Screenshot: `57-one-band-sideways-11in-drawn-hands`.

**As built, part (c) (December 2026):** where the window is wide enough for the row of steps, the phrase you are working on is one line: its name once in front ("Phrase 2"), then each of its steps with an empty ring, a tick once done, or a play mark on the step you are on, joined by short lines; the step you are on is a blue pill with white words. A step on its own keeps its whole name ("Listen", "Join phrases 1 and 2"); every other phrase stays one quiet pill on the darker paper ("Phrase 1 · 0 of 5 done"), and a tap opens its first step not yet done. "All 23 steps ›" stays at the end. In a narrow window the strip keeps its short form. Each step is still at least 44 points high, and VoiceOver still says "Step 3 of 23, Hands together, the step you are on". Speed: the strip is the same Equatable view, redrawn only when the step you are on, the steps done or whether steps can be changed change; nothing new during a run. Screenshots: `58-steps-line-portrait` and `58b-steps-line-narrow`.

### 8.2 One look in one place (M)

**Now:** see points 2 to 4 above.

**Change** (mockup `8.2-one-look.png`): one Swift file of named colours, text roles, spacing, corners and component styles, and the music page's marks set from the same colours once when the page loads; then each screen uses them, file by file. The visible part: "Connect piano" in the app's blue (7.3 : 1); the neutral pill; the "measure to work on" box in blue instead of the right hand's violet; one Now blue for the note and keys to play (today three); the left hand's words in a deeper shade (5.2 : 1); result icons in the Right and Timing colours (5.1 and 4.8 : 1); serif titles on every screen.

**Risk: low.** Constants only; nothing new runs per note. The music page's mark colours change once per drawing: the music display test and the speed check confirm. The hands, their colours and the music's black stay.

**As built (14 December, owner's choice "Proceed as recommended"):** `Services/Theme.swift` holds the named colours (`ink`, `paper`, `paperDeep`, `brand`, `now`, `correct`, `wrong`, `timing`, `gold`, `leftHand`, `rightHand`, `leftHandText`; Ink 2 is the existing `readableSecondary`), the `Space` and `Corner` steps, `Font.serifTitle`, and `primaryButton()`, `secondaryButton()`, `appLook()` (the app's blue as the tint at the root, so bordered buttons get the pale blue fill and switches turn blue; buttons with 14-point corners) and `paperPage()`. Used now: "Connect piano" in the app's blue; the connection pill neutral (a grey or green dot and the words on a darker paper, no warning triangle; the words are unchanged, "Not connected" and "Piano connected"); the other "connect first" notes with a grey cable symbol instead of an orange triangle; result icons in Correct and Timing; the keys to play and the demonstration's keys in Now (the demonstration's were orange, like the left hand); right and wrong keys in Correct and Wrong; on the music, the note to play in Now, early and late in Timing, the measure to work on in the app's blue instead of purple; the left hand's words, its "L" tag and finger discs in the hint strip in the deeper shade (the bars and discs over the keys and the drawn hands unchanged); large screen titles, lesson titles, result headlines and the welcome's headings in the serif; every list and card page on the warm paper, and the practice screen's bands around the music in it (the music stays white). Not yet: the type roles and spacing steps, which each screen takes up as it is reworked (8.1, 8.3, 8.8).

### 8.3 Songs: a front door that invites (M–L)

**Now** (02, 02b, 26): the Today card holds a filled blue box, a Continue row and two grey tiles with several button looks; the style chips have a box of their own; songs are list rows with small tags.

**Change** (mockup `8.3-songs.png`): one "today" card at the top in the brochure's blue (the due song's cover, its title in the serif, why it is due, one button, the week's days beside it); Continue, Practice plan and Sight-reading as three small cards in one row (stacked when narrow); the style chips plain; the songs as cards with cover, title, composer and progress, four to a row upright and more sideways, under serif level headings. Tags move to the song page. Same order, search and filter.

**Replaced (23 December, owner's choice): shelves instead of song cards.** The owner picked design A from three (`docs/design/songs-page/`, with its README). The page now goes: today's card, with "Just carry on" beside "Open lesson"; slim lines for a review, the "Start here" lesson and sight-reading; "On your music stand" (the two songs under way practised last, with links to the rest and to the finished ones), beside today's card where the page is at least 1,100 points wide; "Good next pieces"; one shelf for each kind of music, then one for imported songs. "See all" opens a kind as rows under level headings, sorted by level, title or composer; "All songs, level by level" at the end of the page is the old order. A search or a filter replaces the page with a plain list. At the accessibility text sizes a shelf is four plain rows.

The rules, tested in `PianoCore` (`SongShelves`):
- **Your level:** the saved starting point, else the highest level with a song played (listening alone does not count), else 1. When every bundled song at that level is finished, the next level with something left.
- **Good next pieces:** the easiest piece not yet started of each kind at that level; a kind with none there gives one from the nearest level, the easier of two as near. On a first day at level 1, the level 1 songs. Never an imported song, nor today's.
- **A shelf** runs from easiest to hardest and opens at the learner's level.
- **A review is said once:** no line for one that today's lesson already includes.

**Speed:** covers are drawn once into a picture and kept, so scrolling draws none again; shelves make only the tiles in sight; a tile is drawn again only when what it shows has changed. The page is never on screen during a run. The speed check measures the practice screen, not this page's scrolling.

**Risk: none.** Not on screen during a run; worked out once in the model, not in `body`; plain rows of fixed-size cards, no lazy grid inside a list row (see "Lessons kept").

**As built (December 2026):** the Songs page is a scroll view of cards on the paper, no longer a list. At the top, one "today" card on the brand's blue (shading to a deeper blue): the song's cover with a light edge (a book for a lesson to start with), a small line saying what kind of practice it is, the title in the serif, what to play and why, one white button, and the last seven days in gold (filled for a day with practice, an outline for a day without; VoiceOver reads the count). Any other review due follows as a slim link on the card. Under it, the smaller ways in as small cards side by side where they fit (three upright on the 11-inch iPad): the piece to continue (or one at your level), the lesson "Where to start" suggests, the practice plan (5, 10 or 20 minutes) and today's sight-reading; nothing the old Review, Continue and Start here sections offered is out of reach. The style chips are plain (white with a faint edge, blue when chosen). The library keeps its order, search and filters: each level's name as a heading in the serif, then its songs as cards (cover, title, composer, steps done), four to a row on the 11-inch iPad upright and more sideways; at the accessibility text sizes, one to a row with the cover beside the words. The difficulty tags, your rating and import notes are on the song's page; an imported song is deleted from its card's menu (touch and hold) or with the VoiceOver action, as the list's swipe did. Speed: the page is never on screen during a run; the cards are fixed-size, in a lazy grid in a scroll view, never in a list row. Screenshots: `02c-songs-sideways-11in` and `02d-songs-first-day` (a first day, with no progress yet); the existing `02`, `02b` and `26` show it upright, narrow and with large text.

#### A calmer Songs page (2 January 2027, built for the owner's yes or no)

Drawn first as idea 2a in `docs/design/easier-screens/`: five things stood between today's lesson and the first song to browse.

**As built.** Under today's card one white line, "Also today", names what else there is: "Review First Spark", "Sight-read 8 bars", "Another". Where they do not fit side by side they go on to a second line. The two songs on the music stand stand straight under it, without a heading; VoiceOver still says "On your music stand". "2 more under way" and "3 finished" are small links under the cards. With no song under way, only the link to the finished songs is left.

**Different from the drawing, on purpose.** The drawing folded the review and the sight-reading behind "A review and 8 bars to sight-read", one tap further. A review that is due would have been easier to miss: no title, and a tap more. So nothing is folded: the line gives the names, and each opens with one tap. Every due review is named, or counted from the fourth on, as before. The line never goes, because there is always another sight-reading to ask for; once it is done, it has a tick.

| To get to | Taps before | Taps now |
|---|---|---|
| A review that is due | 1 | 1 |
| The third and later reviews, with more than three due | 2 | 2 |
| Today's sight-reading, and another one | 1 | 1 |
| The lesson "Where to start" suggests | 1 | 1 |
| A song on the music stand, its page or its lesson | 1 | 1 |
| All songs under way, all finished songs | 1 | 1 |

**No longer written on the page:** "Due today. Once through, full speed." and the key and time of the eight bars. VoiceOver still says both. **Not tried** on the real iPad. Pictures of the cloud simulator: 02, 02b to 02d, 02i, 26, 87p, 88g to 88i.

### 8.4 Celebrate real progress, in kind words (S–M)

**Now** (14b, 16, 18, 29, 42, 51): "No mistakes" looks like "Passed, with 1 slip"; the line under it can say "Play it once more to make sure it was not luck"; a reached hands-free goal is a plain line; a finished step flashes for under a second.

**Change** (mockup `8.4-celebrate.png`): after the run only, a short moment: the tick draws itself and three small gold marks fade (about half a second, then still; off with Reduce Motion); the song's step ring with the new step in gold; a specific, kind line ("Every note right. Step 4 of 29 done."); a button that says what it does ("Once more", "Next: In time, slowly"). A finished song or a reached goal gets a larger card with the song's cover. Headlines unchanged: the scripted runs and tests check them.

**Risk: none.** Shown after the run has ended, over the controls, never over the music (5.1's rule).

**As built (December 2026):** all of it in the result card, after the run. When the run had no mistakes, reached a hands-free goal, or finished a step or the song, the tick bounces once and three small gold marks fade (under a second in all; nothing with Reduce Motion). On a step of the song, the song's steps ring sits beside the headline, ringed in gold when this run finished a step; a finished song shows its cover, ringed in gold, in place of the tick. Kinder words after a clean run: "No mistakes. Every note right: on to the next step." and "No mistakes. Play it once more to make it stick." (it was "... to make sure it was not luck"). The buttons say what they do: "Once more" after a pass (it was "Try again", which read as if the run had failed), and "Next: In time, slowly" when the next step is in the same phrase. Headlines unchanged. Not built: a larger card for a finished song or a reached goal; the gold ring and the cover stand for it. Speed: the card exists only after the run, laid over the controls, never over the music; nothing of it runs during a run. Screenshot: `60-celebrate-sideways-11in`; the existing 14b, 29 and 51 show the card upright.

### 8.5 A warm first run (M)

**Now** (01, 01b, 01c, 26b): a system "Welcome" bar; page 1 a feature list ending with what the app cannot do; page 2 the connection steps in small type around "Press any key"; page 3 one button on an empty page.

**Change** (mockup `8.5-welcome.png`): page 1 in the brochure's look (its headline "Sit down at your piano. The music waits for you.", three short promises, one button); page 2 the first success first: one key lit and named ("You played E. The app can hear your piano."), the Bluetooth and cable steps folded until needed; page 3 two choices, "I'm new to the piano" (start with First Spark) and "I can play a little" (find my starting point), and "Skip: show me all the songs". "The app cannot see your hands" moves to where the drawn hands are turned on. Same steps and choices as today.

**Risk: none.**

**As built (December 2026):** no system bar on the welcome. Page 1: the headline "Sit down at your piano. The music waits for you." and one line in white on the app's blue (running to the top edge), the welcome picture, then three promises on the paper ("The music waits for you", "Small steps", "Fair, kind results") and "Get started". Page 2: "Press any key on your piano", the key lit and named ("You played E4. The app can hear your piano."), the Bluetooth and cable steps folded under "How to connect, by Bluetooth or by cable" (the same steps as the Piano connection screen), and "Connect later" ("Skip to the songs" once connected). Page 3: two cards side by side where they fit, "I'm new to the piano" (the easiest song, First Spark, with its cover; it opens as soon as the welcome closes) and "I can play a little" (the starting-point check, as before), and "Skip: show me all the songs". "The app cannot see your hands" is no longer on the welcome: the Hand guide's ⓘ in Settings and the line under the drawn hands say it where the hands are shown. Files: `Services/WelcomeView.swift`; the Songs page opens the welcome's song once (`WelcomeStart.songKey`). Speed: the welcome is never on screen during a run. Screenshots: the existing `01` to `01d` and `26b`, and new `01e-welcome-connect-steps` (the steps unfolded) and `01f-welcome-start-narrow` (the two ways in at one-third width).

### 8.6 Covers and an icon of its own (M)

**Now** (02, 03, 34, the icon): covers in one style look alike; the icon is the commonest piano-app picture.

**Change** (mockup `8.6-covers-and-icon.png`): each cover drawn by the app from the song's own opening notes (their rise and fall as notes over faint staff lines, in the style's colour, the level kept), so no two songs look alike; a new icon on the same idea (gold notes rising over the keys, in the app's blue). Original drawings, nothing licensed.

**The name:** another iPad app on the App Store is already called "Piano Tutor App", and others use "piano tutor" in their names. Nothing needs to change while the app is unreleased; before any release the owner picks a name of its own, and an agent checks it against the App Store and the web first.

**Risk: none.** Plain shapes, worked out once per song; never on the practice screen during a run.

**As built (December 2026):** each song's cover is drawn by the app from its own opening notes: the right hand's top note at each of its first attacks (tied-over and grace notes left out, a chord by its top note; the left hand when there is no right hand), drawn as tilted note heads with stems on five faint staff lines and joined by the tune's line, higher notes higher (over at least a fifth, so a tune of three notes is not stretched), on the style's colour with the level in a white disc; a small cover shows fewer notes (`Songs/SongCover.swift`, `MusicModel/OpeningMelody.swift`, `OpeningMelodyTests`). The notes are worked out the first time a cover is drawn and kept while the app runs (`CoverMelodies`); a song with no notes (an empty import) keeps its style's music shape. The new icon, drawn by `tools/icon/draw_icon.py`: a tune's notes rising in gold over the keys, on the app's blue. Original drawings, nothing licensed. The name is unchanged (see "The name"). Speed: plain shapes in one Canvas per cover, worked out once per song; no cover is on the practice screen during a run (the result card's cover appears after it). Screenshots: the existing `02`, `02c`, `03`, `21` and `34` show the covers; the icon shows on the iPad's Home Screen, not in the screenshots.

### 8.7 Words: say it once, short and warm (S)

**Now:** "not a teacher" on several cards of the song page (03, 34, 34d), the drawn hands' line under the keys in every run (37), "C#4" in Help me fix this (50), a welcome that opens with what the app cannot do (01).

**Change:** one wording pass with the rules above: one "Draft" tag with ⓘ per screen where drafts appear (the honesty of rule 5 unchanged, only not repeated); ♯ and ♭; octave numbers only where two octaves are in view; verbs on buttons; kind result lines (examples in `8.4-celebrate.png`). Text a test checks changes only with its test, on purpose.

**Risk: none.**

**As built (December 2026):** one "Draft" tag with ⓘ where drafts appear (`DraftInfoTag`, `Services/CardStyle.swift`; the hard-parts screens keep their own `DraftTag` beside an ⓘ). On the song page it sits beside the level and key at the top, for an arrangement not yet checked: its ⓘ says it is a draft, what a musician has still to check, and that how the piece is built, its hard parts, its chords and the hand moves are worked out by the app from the notes, not by a teacher. The cards' lines then say what they hold ("Its parts, from the notes"; "About this arrangement": "Where it comes from, and what is still to check"), and each card's ⓘ still says who made it. The Songs page's footnote is one sentence. On the practice screen with drawn hands, the sentence under the keys in every run becomes a small "Draft" tag at the right, its ⓘ saying the hands are suggested from the music's finger numbers, not checked by a teacher, and that the app can't see your hands; it does not open during a run, and the Hands menu and Settings say the same. The "Learn the hard parts first" card keeps its own line (the hard-parts chat's card, left as it is). ♯ and ♭ were already in place (`MIDINote.name`); Help me fix this names octaves because its keyboard shows two. The welcome is 8.5's; 8.7 only left-aligns the second line of its folded "How to connect, by Bluetooth or by cable" row where it wraps (one-third width, large text; `01d`, `26b`). Speed: on the practice screen, one small button in place of one line of text, hidden while no hand shows as the line was; nothing new is observed. Screenshots: the existing `03`, `34`, `37`, `38` and `57` show the changes.

### 8.8 Theory, Progress and lessons in the same look (M)

**Now** (05, 06, 07, 08, 09, 09c, 22, 23, 24, 31 to 33): every "At the piano" unit shows the same keyboard symbol; lesson exercises are grey boxes with three button looks; Progress mixes small-caps headers and cards; the rhythm-tap page leaves most of the screen empty and shows its result in a grey box.

**Change:** 8.2's components on these screens: a symbol per unit, exercises as cards with the one button family, Progress sections with card headings, the rhythm-tap page centred with the practice result card.

**Risk: none.**

**As built (December 2026):** each lesson unit has its own picture, in its track's colour, on the Theory page's cards and in a lesson's heading (`LessonTrackLook.symbol(unitTitle:track:)`, by the unit's title; the track's picture for a unit not listed). A lesson is a paper page with each question, checklist and passage link a white card with a hairline (green once solved, blue while it listens). The Progress page's sections open with card headings (a picture and the title, as on the song page) instead of the list's small capitals, each lesson track's in its colour. The rhythm-tap page sits on the paper, centred when it is shorter than the screen, and its result has the practice result card's shape, white on the paper. Files: `Theory/LessonHeading.swift`, `Theory/TheoryCards.swift`, `Theory/TheoryView.swift`, `Theory/BridgeViews.swift`, and `ProgressScreen` in `Services/ProgressAndSettings.swift`. Speed: none of these screens is on screen during a run of a song. Screenshots: the existing `05` to `09f`, `22` to `24` and `31` to `33`.

### Suggested order

8.2 first, as one pull request (every later change then uses the same colours, type and buttons, and it fixes the contrast); then 8.1 in its three parts (the screen used most); 8.4 (small, seen after every run); 8.3; 8.6; 8.5; 8.7 alongside; 8.8 last. Each is its own pull request with before and after screenshots, merged once the cloud build passes with every speed median within its limit; 8.1 also needs the owner's five-minute check at the piano.

**Drawn hands, revised by owner request.** The [approved design](design/hands-study/jointed/) uses fixed hand proportions, plum for left and teal for right. This supersedes the earlier request to keep the drawings and colours. See [the current rendering rules](FINGERING.md#the-drawn-hands).

**Not proposed:** dark mode (dropped by the owner); falling-note bars, points or streak pressure; a mascot; celebration sounds; any animation during a run.

## Learn the hard parts first (proposed 14 December, built 15 December 2026)

**The owner's request:** "an interface that breaks down complex pieces for me to learn … It breaks down the difficult pieces or hard chords that one needs to learn before diving into the song if the user wants to." The principle, not another app's look: before a hard song, a short, optional set of exercises that each take one thing that makes **this** piece hard, are quick to master, and are then joined back into the music. Mockups: `docs/ux-audit/hard-parts/` (`hp1-song-page.png`, `hp2-offer-and-part.png`), each labelled "mockup, not the app". **Status: built and on `main`** (15 December): the analysis (PR #83: `Curriculum/HardParts.swift`, `HardPartsTests`, `pianotool hard-parts`), the owner's answers (PR #84, below) and the screens on 8.2's look (PR #86: `Songs/HardPartsCard.swift`, `Songs/HardPartView.swift`, `Songs/HardPartsOffer.swift`, with hooks in the song page; screenshots `59` to `59g` in the cloud build). Checked in the cloud simulator and by automated tests only; not yet tried at the piano.

**What the player sees.**
1. On the song page, a card **"Learn the hard parts first"** (with a "Draft" tag), listing the piece's parts in practice order, each with one plain sentence on why it is hard, how long it takes, and a tick when done (`hp1`). Start still starts the song as today.
2. Pressing Start on a song **above your level** (`docs/GRADING.md`, "Your level") whose steps are not started: a sheet "A step up" with **Learn the hard parts first** and **Skip: play the song** (`hp2`, left), **once per song**: after either answer it is not asked again for that song. Skipping starts the song exactly as today.
3. A part opens on its own page: the keys and fingers (for a chord), the sentence, and its steps (`hp2`, right). Each step opens **the existing practice screen** on those notes with its hand, mode and speed set, as "Practise bar N" does; a tap step opens the existing rhythm tap. There is no second player.

**What the app picks** (from the notes, once per song, off the main thread; automated drafts, not a teacher's picks). At most 2 parts for levels 1–2, 4 for levels 3–4, 5 from level 5, plus the joining:
- **Hard chords** (up to 2): shapes one hand holds that are wide, use black keys, are inversions or sevenths, or come back often; plain triads are left out, and chords learned in another song's hard parts count as familiar. Steps: *Find it and hold it* (the chord 4 times, Wait for me), *Change chords* (to and from its neighbour in the piece, Wait for me), *In the music* (its bars, that hand, in time at full speed). About 1 minute each.
- **The hardest bars** (1 or 2 chunks of 1–2 bars): the "Hardest spot" score plus thumb passes and crossings, never a repeat of the same music or two from one phrase. Steps: right hand, left hand, together (Wait for me), then in time at 60% and at full speed. About 5 minutes.
- **A tricky rhythm** (one bar): syncopation, triplets against ordinary notes, dotted rhythms. Steps: *Tap it* (the rhythm tap, 70%), *Play it* (in time, full speed). About 2 minutes.
- **A big hand jump**: more than an octave that one hand cannot stretch, in little time (a stride left hand). Steps: *Land it* (the two places in turn, Wait for me), then its bars in time at 60% and at full speed. About 3 minutes.
- **Put it back together** (always last): each phrase that holds a part, in time at full speed. About 2 minutes a phrase.
- **Every part ends at full speed, with the option to go slower:** any in-time step can be played slower, down to 50%; a pass there ticks the step as "done at 80%" (the speed played), and the part shows the slowest of its steps. A later pass at full speed replaces it with a full tick.
- Every song gets at least its hardest bars. Over the 53 songs: 2 to 6 parts, 5 to 25 minutes in all, done a part or two at a time.

**On the owner's examples** (`pianotool hard-parts <song> -v`): *The Entertainer* (6 parts, about 24 min): the D♯ diminished seventh chord in the left hand (F♯ A C D♯, fingers 5 3 2 1, "it comes 6 times in the piece"); the left hand's jump between bass and chord ("again and again, all through the piece"); the rhythm of bar 5 ("notes start between the beats and carry over them (syncopation); the whole piece is full of it"); bars 88–89 and 98–99; then phrases 1, 22 and 25. *Für Elise (complete)* (5 parts, about 22 min): the A♯ diminished seventh chord in the right hand (E G A♯ C♯, fingers 1 2 3 5, bars 60–61); the left hand's leap from low A to the chord A C E (bar 77); bars 30–31 (up to 10 notes a second); bars 79–80 (the arpeggio: fast notes, the thumb passing under and fingers crossing over); then their phrases.

**Done** means what a learning step's task means (`docs/GRADING.md`, "Learn the hard parts first"): a pass of exactly that step's bars, hand and mode, in time at its speed or faster, or slower down to 50%, said as "done at N%". A part is ticked when all its steps are. Ticks are saved apart from the song (`AppProgress.hardPartsDone`, like the easier versions' ticks): they never change the song's steps, grades, reviews, skills, practice log or the Today card.

**"New in this piece" (PR #44): absorbed (the owner, 15 December).** Its skill spots and the hard parts would be two lists of "practise this spot first" on one page; Phase 8 asks to say things once. The card replaces it: its practice spots for chords, rhythm and broken chords are covered by the parts, and its skills stay as one line of lessons under the card ("New skills here: Note values and meter ›"). 

**Speed:** the analysis takes under 0.1 s per song in a release build (The Entertainer, Linux), worked out once when the song page opens, off the main thread, cached; nothing runs per note or in `handle`. The new pages are not on the practice screen during a run.

**Build order, each its own pull request:** (1) the PianoCore analysis and tests (PR #83, merged); (1b) the owner's answers in PianoCore; (2) once 8.2's shared look is on `main`: the card, the offer sheet and the part page as new files on 8.2's style, opening the existing practice screen and rhythm tap, with small hooks in the song page and the practice screen's exercise callback; (3) scripted runs and screenshots in `build.yml` (a chord step passed, the card with a tick, the offer, the part page, upright and sideways), with the speed check unchanged.

**The owner's answers (15 December):** (a) absorb "New in this piece": yes. (b) the offer before a step-up song: "Not sure. Defer to you"; chosen: offer it once per song, never again after Learn or Skip, and keep the card on the song page always. (c) "Full speed but with an option to go slower": every part ends at full speed; slower passes tick the step at their speed, down to 50%. Built into PianoCore in PR 2 (`HardParts.credit`, `HardPartCredit`, `AppProgress.hardPartsOffered`).

## Built so far

Each item's as-built detail is in its pull request, `git log` and this file's history (the full write-ups up to 14 December). Code comments cite these numbers.

- **Phases 0 to 4 (first plan, 1 December):** 0 the speed check (`tools/perf/`); 1 the Today card, song rows and search, "New in this piece", Progress pictures, a shorter welcome with "Press any key"; 2 the result under the music, the step strip, larger hand, mode and speed controls (2.3), bar numbers only at the start of a line; 3 the calm blue and the app icon, a short "well done" (3.3), the "this week" row (dark mode, 3.2, dropped by the owner); 4 easier versions of five songs, Listen colouring the notes.
- **Phase 5 (review of 9 December):** 5.1 a result card after a run, over the controls and never the music (PR #21); 5.2 song covers and the song page header, 5.3 a calmer Songs page (#22); 5.4 lighter ticks and smaller grey bar numbers (#23); 5.5 the practice screen tidied: Stop where Start was, hand, mode and speed behind one button when narrow (#24); 5.6 Progress number tiles (#25); 5.7 finishing touches: lesson examples centred, rhythm tapping, "Builds on", the welcome picture (#27).
- **Phase 6 (review of 10 December):** 6.1 the practice screen read from the bench (#29, #34); 6.2 shorter Settings with ⓘ bubbles (#30); 6.3 lesson heading blocks (#32); 6.4 "How this piece is built" as blocks (#31); 6.5 the music larger sideways on the 11-inch (#40, #41); 6.6 the drawn hands rebuilt from measured hands (#28).
- **Phase 7 (review of 11 December):** 7.1 the step row ending on an "All steps" button and sheet (#65); 7.2 the drawn hand at a stretch (#47); 7.3 one readable grey for secondary text (#62); 7.4 the rhythm result as a card (#55); 7.5 the Theory page like the Songs page (#46); 7.6 the song page as cards (#59); 7.7 a soft bottom edge on the music upright (#56); 7.8 rough edges (#54).

**Lessons kept from those phases:**
- Keep lazy grids out of list rows: the Progress calendar's `LazyVGrid` caused a layout-loop crash (5.6).
- In a list row, a bordered button asked for its size with no width offered draws as a tall empty pill, and `ViewThatFits` can take a squeezed row as fitting at one-third width (7.6).
- A Menu holding every step (closed PR #45) went with more stutters in the speed check; a sheet built only while open replaced it (7.1).
- Known limits: on an iPad mini held sideways, Clair de Lune and The Entertainer with chord names scroll (6.5); five rags on an iPad mini upright have a line partly under the bottom fade (7.7). The fade upright stays unless the owner's look on the iPad says otherwise.
- A scroll view is as wide as what is in it: a page that waits for its own width before drawing anything stays empty for good (8.3, first build). The build now checks that the Songs page drew its card, shelves and rows (`SongsPageProbe`).
- The owner prefers simulator screenshots to checking on screen: send before and after pictures.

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
| A short, specific celebration right after a success | Duolingo (Apple's "Behind the Design" feature) | Phase 8.4: after the run only, under a second, off with Reduce Motion |
| A clean, adult look without game styling | flowkey, Skoove (independent reviews: "clean, distraction-free", "clean, mature interface") | Phase 8's direction: paper, ink, one blue, serif headings |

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
6. Contrast: text at least 4.5 : 1, large text and icons at least 3 : 1 (WCAG AA), using the named colours of 8.2.

## Sources added for this plan

- Duolingo music course: [TechRadar, four months alongside real lessons](https://www.techradar.com/computing/websites-apps/ive-been-using-duolingo-music-for-4-months-alongside-actual-piano-lessons-heres-what-i-found), [TechCrunch, 2023 announcement](https://techcrunch.com/2023/09/06/duolingo-confirms-its-app-will-soon-include-both-math-and-music-lessons/), [MusicRadar, Loog keyboard](https://www.musicradar.com/music-tech/keyboards-pianos/duolingo-partners-with-loog-on-a-portable-piano-for-use-with-its-music-course).
- Tomplay: [App Store listing](https://apps.apple.com/us/app/tomplay-sheet-music/id1054809074), [How it works](https://tomplay.com/how-it-works), [Pianist magazine test drive](https://pianistmagazine.com/blogs/4-reasons-why-the-tomplay-app-is-a-great-learning-resource-for-all-types-of-pianists).
- Phase 8, Apple's guidelines: [Designing for iPadOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ipados), [Typography](https://developer.apple.com/design/human-interface-guidelines/typography), [Color](https://developer.apple.com/design/human-interface-guidelines/color), [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [Writing](https://developer.apple.com/design/human-interface-guidelines/writing), [Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons). The points used: default text 17 point and minimum 11; few typefaces; colour sparingly and never one colour for two meanings; one or two prominent buttons per view; tap targets of 44 points; plain words and verbs on buttons; onboarding that teaches by doing; brief, purposeful motion, not on frequent actions; people about 3 feet from an iPad.
- Phase 8, contrast: [WCAG 2.2, Contrast (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) and [Non-text Contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast). Ratios worked out from the colour values in the code and the screenshots.
- Phase 8, other apps (principles only): [Behind the Design: Duolingo](https://developer.apple.com/news/?id=jhkvppla), [Duolingo on its shape language](https://blog.duolingo.com/shape-language-duolingos-art-style/), [MusicRadar, flowkey review](https://www.musicradar.com/reviews/flowkey-review), [American Songwriter, Skoove review](https://americansongwriter.com/skoove-review/). The name: [Piano Tutor App on the App Store](https://apps.apple.com/gb/app/piano-tutor-app/id364898961).
- Everything else: the source ledger in `docs/research/app-comparative-study.md`.
