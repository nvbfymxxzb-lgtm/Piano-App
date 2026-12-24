# Practice plan, Rhythm practice and the Theory page's short exercises: designs to choose from (24 December 2026)

**The owner chose plan A, and the Rhythm practice and Theory designs as drawn, on 24 December 2026, and said yes to saving rhythm results.** What was built from them, and where it differs, is in `docs/UX-PLAN.md`, "Today's lesson, Rhythm practice and the short exercises".

**As built:** `after-plan.jpg`, `after-plan-2.jpg`, `after-rhythm.jpg`, `after-rhythm-2.jpg` and `after-theory.jpg` show the app's own pictures from the cloud build's iPad simulator beside the drawings (13-inch iPad upright; the sideways and narrow ones are laid out at the 11-inch iPad's and a narrow window's size). Not yet seen on the real iPad.

**These are drawings, not the app.** The songs, music, finger numbers, bars, steps, minutes, exercises, counts and chords come from the app's own code. The progress shown (lesson steps passed, rhythm results, "2 of 5 minutes", "best 70 BPM") is made up. The two uneven taps are an example, marked by the app's own rhythm check.

Start with **`0-plan-side-by-side.jpg`**, then **`0-rhythm-side-by-side.jpg`** and **`theory-1-upright.jpg`**.

There is one choice to make: **A, B or C for the Practice plan.** Rhythm practice and the Theory page have one design each.

## Practice plan: what is the same in all three

- The page is called "Today's lesson", as on the button that opens it, and fills the screen.
- The song's title, today's bars and which hand are large, and the real music for those bars is on the page.
- There is one big blue button. 5, 10 or 20 minutes, changing the song, starting at any step and the check without help are all still there.
- When the lesson is finished, the page says how the check went, asks "How did it go?" and lets you play any step again.

## A. Today's piece

One large card says what today is about: the song, the bars, why, the music itself and "Start the lesson". The time you have sits just under it. The steps follow in order, each with its minutes and its own play button.

- **Easier:** what you are doing, how long it takes and where to press are clear in one look, from the bench.
- **Given up:** the music shown is today's piece, not the short review that comes first. The button says so: "First, a 2-minute review".
- **Build:** medium.

## B. One step at a time

The page is only the next step, with its music very large. A strip along the top shows all the steps. When one is done, the page turns to the next.

- **Easier:** there is only one thing to look at, and the music is the largest of the three.
- **Given up:** the page often opens on a review of another song, so today's own song is a small line at the bottom. The whole lesson is harder to see at once. On a warm-up there is no music to show and the page looks bare.
- **Build:** the largest, because the page changes its music at every step.

## C. The timeline

The lesson is drawn as a line of minutes, from 0 to 10. A longer step is a taller block.

- **Easier:** seeing where the time goes, and that most of it is on the hard bars.
- **Given up:** some blocks are mostly empty, and today's piece stands out less. Twenty minutes would mean scrolling. The shortest steps are drawn a little larger than their true share so they can be read.
- **Build:** medium, about the same as A.

## Recommendation: A

A is the only one that answers all three questions (what, how long, where to press) without reading down the page. The practice screen already shows each step's own music large, so B mostly repeats it. If having only one thing in front of you matters most, choose B.

## Rhythm practice

- **The list:** each exercise shows its rhythm as notes, what is new in it, how many taps it has, and how you did at each speed. The one you are on has a blue outline and "Carry on at 80 BPM".
- **The exercise:** the rhythm is large, with a dot for each tap and the count underneath (1 and 2 and). The rest of the page is one big place to tap. Hear the pattern, both speeds, and iPad or piano are all there.
- **The result:** the same picture is marked, a green tick for each tap in time and orange for early, late or missing, above the app's usual result card.
- **Easier:** you see what each exercise is before you open it, you can pick up where you left off, and you see which tap was late instead of reading about it.
- **Given up:** the list is longer than today's four lines; in a narrow window it scrolls.
- **Build:** medium. The rhythm pictures are new drawing code.

**This needs a yes: the app does not save rhythm results today.** To show what is done and offer "Carry on", it must start keeping the best result for each exercise at each speed, on the iPad only. That is a small addition, and progress already saved is not touched. It starts empty: earlier rhythm practice was never recorded. Without it, the list always looks like `rhythm-4-list-first.jpg`, a first day.

## Theory page: Rhythm practice, Play by ear and Chord changes

The three grey bars become three matching cards with small pictures, under the heading "Short exercises". Each says where you are. The lessons follow under "Lessons".

- **Easier:** the three look as if they belong with the lessons, and you can tell them apart by their pictures.
- **Given up:** the choice between "At the piano" and "Music theory" moves down below them, and the first lessons start slightly lower on the page.
- **Build:** small. Play by ear and Chord changes already save what their cards show; Rhythm practice's line needs the saving above.

## The pictures

| Picture | A | B | C |
|---|---|---|---|
| Upright | `plan-A1-upright.jpg` | `plan-B1-upright.jpg` | `plan-C1-upright.jpg` |
| Sideways | `plan-A2-sideways.jpg` | `plan-B2-sideways.jpg` | `plan-C2-sideways.jpg` |
| Narrow window, whole page | `plan-A3-narrow.jpg` | `plan-B3-narrow.jpg` | `plan-C3-narrow.jpg` |
| Half finished, finished and a first day | `plan-A4-later.jpg` | `plan-B4-later.jpg` | `plan-C4-later.jpg` |
| Large text, whole page | `plan-A5-large-text.jpg` | `plan-B5-large-text.jpg` | `plan-C5-large-text.jpg` |

| Picture | Rhythm practice | Theory page |
|---|---|---|
| Upright | `rhythm-1-list-upright.jpg`, `rhythm-5-exercise.jpg`, `rhythm-5-playing.jpg`, `rhythm-5-result.jpg` | `theory-1-upright.jpg` |
| Sideways | `rhythm-2-list-sideways.jpg`, `rhythm-6-exercise-sideways.jpg`, `rhythm-6-result-sideways.jpg` | `theory-2-sideways.jpg` |
| Narrow window | `rhythm-3-list-narrow.jpg`, `rhythm-7-exercise-narrow.jpg`, `rhythm-7-result-narrow.jpg` | `theory-3-narrow.jpg` |
| Large text | `rhythm-8-large-text.jpg`, `rhythm-8-exercise-large.jpg` | `theory-4-large-text.jpg` |
| A first day | `rhythm-4-list-first.jpg` | `theory-5-first.jpg` |
| Tapping on the piano | `rhythm-9-piano.jpg` | |

## For whoever builds it

- **Full screen:** the plan opens as a sheet from `SongsPage.swift` and `ProgressCoachView.swift`. The drawings assume `fullScreenCover`, one line in each; swiping down to close goes, Leave stays.
- **Music on the plan:** one `NotationSnippet` web view. A focus passage can be longer than the panel; show its first line. Check the time to open against the speed budget.
- **The reason line** ("The spot that has caught you most lately.") comes from `TodayLesson.reason` or the focus step's detail. After changing the song or length only the step's detail is there.
- **Not drawn:** the 5 and 20 minute plans, a step not passed yet, skipped or moved on, a run that was not graded, every step skipped ("Start over"), a chosen "How did it go?" answer. They keep today's words. Skip, Move on and Repeat step stay on the practice screen's lesson bar.
- **Length** can be changed only until the first attempt, as today; hence "About 7 minutes left" in its place. Plans, crediting and the saved lesson record do not change.
- **Rhythm saving:** a new optional value in `AppProgress`, beside `ear` and `chordChanges`, read safely from older files (`SafeProgressTests`). Grading does not change.
- **Next exercise:** today it is offered only after a run with every tap in time. The drawing also shows a quiet card for the next one after a less even run; the list already allows going there.
- **Files:** the exercise and result live in `Theory/BridgeViews.swift` (`RhythmTapView`, `RhythmResultCard`), also used by lessons, the practice screen and the hard parts. Those uses should look as they do now unless asked.
- **VoiceOver:** each rhythm picture needs one spoken line (its notes and count), and each step reads as one button.
- **New words:** "Quarter notes", "Adds eighth notes", "Adds rests", "Adds tied notes", "Short exercises", "Time you have", "Carry on at 80 BPM".
- The Theory drawings leave out the lessons' "Builds on" lines; they stay in the app.
- **Redraw:** `node docs/design/practice-pages/make.js [part of a name] [folder]` (Playwright). `content.json` was written by PianoCore and the app's own notation page. The serif font and its licence are in `../songs-page/`.
