# A whole lesson

Part 3 of `docs/TEACHING-PLAN.md` (the owner said yes on 27 December 2026). Today's lesson runs from start to end by itself, shaped like one at a music school, with warm-ups that grow.

**Status: built, with its screens (28 December 2026, merged, PR #153).** All of it is a draft: checked by automated tests, made-up learners and scripted lessons in the simulator only. Nobody has tried it at a piano, and no teacher has read it.

## What you will notice

1. **You press one button and choose 20, 10 or 5 minutes.** You do not choose anything else, unless you want to.
2. **It starts with a warm-up** that is a little harder every week or so: first five keys, in the end two octaves with both hands. Slowly, with the music, then from memory. Twice on different days, and the next one comes.
3. **Then: what stayed from yesterday?** You play yesterday's line before practising anything. That decides what comes next.
4. **Then your song,** and the app leads, as from the song's own button.
5. **In the 20 minutes, one minute of something else:** a rhythm to tap, a tune to play by ear, or eight new bars to read. By turns.
6. **You end with something you know.** Nothing is marked.
7. **Each part ends by itself and hands over to the next.** You can skip a part, stop, and come back the same day: it goes on where you were.

## What to build

### The minutes

| | 20 | 10 | 5 |
|---|---|---|---|
| Warm up | 2 | 1 | – |
| What stayed? | 2 | 1 | 1 |
| The song | 10 | 7 | 4 |
| A minute of rhythm, ear or reading | 1 | every third lesson | – |
| Something you know | 5 | 1, but not in that third lesson | – |

- **Five minutes keep** the look back and the song. The look back decides everything else, and is what the research asks for (come back the next day). A warm-up and an unmarked piece are what a short day can do without.
- The minutes are the plan's; what counts is the time really played. A thing begins only when it is expected to fit. What was begun is never cut off.
- A part with nothing in it gives its minutes to the song, and the list of the parts shows them there, so it adds up to the time chosen. With every song's lessons done they go to the known pieces. (Five minutes have no known piece: with no song left the lesson is only the look back, and the list says so.)
- The song's **first turn always comes**, however long: a song's last lesson can be one turn of six minutes, and would never come otherwise. The app then says about how long it takes, and later parts make way.

### The parts

- **Warm up:** `WarmUpRung`, below.
- **What stayed?** The song's own look back (`LeadSession`: bars left for today, then the last line, without help). With none, the review the practice plan would give (`SessionPlan`, `PassageReview`). One look back, not two.
- **The song:** `LeadSession` as it is. The lesson only decides when to stop.
- **A minute:** rhythm (`RhythmProgress.next`), ear (`EarMelody` at the level and place `EarProgress` keeps), reading (`SightReading`, today's piece), in that order, one a lesson. A kind with nothing left to ask is left out.
- **Something you know:** a song or lines that went well, for yourself; the one not heard here for longest comes first, one that is due for review before others.

### The special cases

Each has a test (`WholeLessonTests`).

| Case | What happens |
|---|---|
| No song begun | The song the Today card would suggest (`TodayChoice`). No look back, nothing known: those parts do not come, and nobody is told they are missing. |
| No piano connected | The lesson waits where it is and counts no time. It offers to play the next lesson's bars meanwhile. Connected again, it goes on. |
| Nothing to look back on | The part is left out; its minutes go to the song. |
| A song made from chords | Led like any other once it is begun or asked for. The lesson never suggests one itself, as the Today card does not. |
| Every song's lessons done | A warm-up, a review that is due (the whole song, if it fits; else a short passage), the minute, then known songs one after another until the time is up. |
| A song the app has no lessons for | The practice plan's own passage and its check (`SessionPlan`), three goes at most. |
| The same day again | It goes on where it stood. After the end it is over; "one more lesson" begins without a second warm-up. |

### Warm-ups that grow

Twelve, in the order of the plan. Made by code from scales and five-key patterns, in the song's key where it can be. Any can be skipped and any can be opened; none is locked. 2 (short and light) and 8 (louder and softer) are touch lessons (`docs/TOUCH-LESSONS.md`), on their own screens.

### What is saved

One optional entry (`WholeLessonProgress`), read leniently: today's place, the warm-ups' days, whose turn the minute is, when each known piece came. Nothing in it is a grade. Steps, reviews, rhythm, ear and reading are saved where they always were, by their usual rules.

### How it is checked

1. **Made-up learners** over several weeks, through the real grader and the real saved progress: every lesson ends and keeps to its minutes, the look back comes before practice, nothing comes for ever, nothing known is asked again for its own sake, the minute takes turns.
2. **Every sentence** is read back by a checker written apart from the wording.
3. **Every warm-up's fingers** against the app's own fingering rules.
4. `swift run pianotool whole-lesson [learner]` prints the days as the learner would read them; `rungs` prints the warm-ups.

## As built (first half)

Files: `PianoCore/Sources/Curriculum/WholeLesson/` (`WarmUpRung`, `WholeLessonProgress`, `WholeLessonSession`, `WholeLessonCheck`, `WholeLessonTrial`), `Sources/pianotool/WholeLesson.swift`, `Tests/PianoCoreTests/WholeLessonTests.swift`. The screens are in "As built (second half)".

### Decided on the way

- **Which song:** the one asked for; else the one played last that still has a lesson; else the Today card's suggestion.
- **A song makes way** for two weeks after four lessons running that brought nothing new at all (no tick, no joined stretch, no lesson gone through), or eight without a tick. Choosing it by hand brings it back at once.
- **A warm-up makes way** for the next after five lessons, and comes back when the others have had their turn. Three goes a day at most. Two goes from memory that do not go bring the music back.
- **Where the warm-ups begin:** number 1; number 4 for someone who has ticked a step of a level 3 song, 7 from level 4. The earlier ones stay in the list.
- **Keys:** the song's own for 1, 3, 6, 7, 9 and 12 where it sits well (five keys: thumb and little finger on white keys; chords: white keys only; two octaves: scales that begin with the thumb in the right hand and the little finger in the left), else C major. 3 goes on to a new key the second day. 7 has three days, one for each scale. 4, 5, 10 and 11 stay in C.
- **The song's part ends after fifteen minutes of its own** when `LeadSession` says so, even where nothing known is there yet to fill the rest: a first lesson of "20 minutes" is about 17.
- **A spot at work may run on** for up to 45 seconds, taken from the piece at the end.
- **The minute:** three goes at a rhythm, two melodies, one piece to read. It is left out when less than 40 seconds are left, and keeps its turn. Rhythm drops out when all four are clean at full speed.
- **In 10 minutes, every third lesson** has the minute of rhythm, ear or reading in place of the known piece (the coordinator's yes).
- **A warm-up is also done when the notes are sure and the beat is not:** right from memory on its days, after four honest tries at the beat. The app says just that ("The notes are sure. The beat can come later.") and never that it was in time; the list says "The notes are sure" beside it, not "Done, in time".
- **After a look back with slips** (a whole song or a passage) its weakest bar or two come back before the song goes on: three goes at most, two minutes at most.
- **A known piece** counts as heard also when it was played for oneself at the end of its own lesson, so it does not come twice in a day.
- **At the end:** four true lines at most, from what was heard.

### The count (28 December 2026)

`pianotool whole-lesson`, simulated: 16 kinds of made-up learners for 28 lessons each, and every song asked for once, for six lessons. 85 runs, 862 lessons, 17,748 sentences read back, no broken rule. 20 minutes took 16.3 on average for the ordinary learner, 20.0 at most; 10 took 8.7; 5 took 4.6. In four weeks that learner began nine songs, ticked 164 steps, did all ten warm-ups that are not touch lessons, looked back in 27 of 28 lessons, and had rhythm 4 times, ear 12 and reading 12 (rhythm drops out when it is done). The learner whose beat is uneven finished ten warm-ups; before notes without the beat counted, none.

These are the app's estimates of time, not a clock: turning to a page, thinking and pausing are not in them.

### What no teacher has checked

The order of the warm-ups, their speeds (60 to 80 beats a minute, a key a beat), two days as enough, all their fingers. The fingers pass the project's own rules: a hand reaches from each key to the next and holds every chord, one finger never takes two different keys running, thumb and little finger stay off the black keys, the music, the keys and the hints agree. Questions for a teacher: the scale with every key uses finger 3 on every black key, and 2 where two white keys meet; F major over two octaves in the right hand ends on 4.

## As built (second half)

Files: `App/PianoTutor/WholeLesson/` (`WholeLessonModel` holds the lesson, saves after every step and moves between screens; `WholeLessonView` the frame, the line at the top, the card between two parts, the end; `WholeOpening` the first page and the list of warm-ups; `WholeLaunchScreen` the scripted lessons), `WholeOutline.swift` in the core (what the screens and today's card say). `AppProgress.wholeLesson` keeps the place.

- **No screen decides anything.** Songs, warm-ups, looks back, reading and known pieces are played on The app leads' own screen (`PracticeView` with `whole:`), rhythm, ear and touch lessons on theirs. While one of those screens is a part of the lesson, its own choices (speed, input, "try again") are put away.
- **Before it starts:** the song, one large button, 5, 10 or 20 minutes, Change song, All twelve warm-ups, and the parts with their minutes. A tap on a part begins there.
- **The title** names what is on the screen: "Lesson 4 · Bars 13–16", and during a look back "From last time · Bars 9–12". In a narrow window it is "Lesson 4", and the bars stand under it.
- **At the top, one quiet line:** the part and about how many minutes are left, with a short bar for each part. A tap opens the parts, to go to any.
- **Skip and Stop:** "Skip this" and "Stop" on the playing screen; "Skip this part" beside the line on the others; "Leave" always. Left at any moment, the lesson goes on there the same day.
- **Between two parts:** what happened and what comes now on separate lines. "Go on", or any key.
- **From memory** the whole page of music is hidden and nothing on the keys or in words gives a note away; "Show the music" brings it back.
- **At the end:** what was true today, the time, and "How did it go?" (Easy, About right, Hard), as before. "Hard" brings the passage back, as before.
- **Without a piano:** look, listen to the next bars, move between the parts; "Go on" opens the steps to connect. No time is counted and no practice is saved.
- **Today's card** (Songs and Progress) names the song the lesson then has, without making any song's lessons. The made-up learners check that they agree every day.
- **The lesson is worked out off the main thread**, with a turning wheel in the button meanwhile. `pianotool whole-lesson speed`, an unoptimised build on a cloud Linux computer (not an iPad): the lesson 15 to 25 thousandths of a second, about a second with the longest rag; today's card, which the page works out as it is drawn, 0.2 to 9.5 thousandths.
- **The old practice plan's page is gone**, with `GuidedLesson` and `PlanWords`, which only it used. `SessionPlan` stays: it gives the passage for songs without lessons, and "Just carry on" opens a lesson begun with the old page where it stood.
- A warm-up and a piece to read save no song run (`docs/GRADING.md`).

### Not covered by the build

Real touches, VoiceOver, turning the iPad or resizing the window in the middle of a lesson, a piano that disconnects in the middle, a real person's pace.
