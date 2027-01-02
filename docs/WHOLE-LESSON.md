# A whole lesson

Part 3 of `docs/TEACHING-PLAN.md` (the owner said yes on 27 December 2026). Today's lesson runs from start to end by itself, shaped like one at a music school, with warm-ups that grow.

**Status: built, with its screens (28 December 2026, merged, PR #153).** All of it is a draft: checked by automated tests, made-up learners and scripted lessons in the simulator only. Nobody has tried it at a piano, and no teacher has read it.

## What you will notice

1. **You press one button and choose 20, 10 or 5 minutes.** You do not choose anything else, unless you want to.
2. **It starts with a warm-up** that is a little harder every week or so: first five keys, in the end two octaves with both hands. Slowly, with the music, then from memory. Twice on different days, and the next one comes.
3. **Then: what stayed from yesterday?** You play yesterday's line before practising anything. That decides what comes next.
4. **Then your song,** and the app leads, as from the song's own button.
5. **In every lesson, a minute of reading:** four new bars, once, and once more after a slip.
6. **In the 20 minutes, one more minute of something else:** a rhythm to tap or a tune to play by ear, by turns.
7. **You end with something you know.** Nothing is marked.
8. **Each part ends by itself and hands over to the next.** You can skip a part, stop, and come back the same day: it goes on where you were.

## What to build

### The minutes

| | 20 | 10 | 5 |
|---|---|---|---|
| Warm up | 2 | 1 | – |
| What stayed? | 2 | 1 | 1 |
| The song | 10 | 6 | 3 |
| Reading: four new bars | 1 | 1 | 1 |
| A minute of rhythm or ear | 1 | every third lesson | – |
| Something you know | 4 | 1, but not in that third lesson | – |

- **A minute of reading in every lesson** (the owner's yes, 30 December 2026; before that it took turns with rhythm and ear). The Royal Conservatory gives ear and reading ten marks each at Levels 3 and 4 (2022 syllabus, pp. 30 and 37), and every exam board we read tests it; that a little of it helps is measured only thinly (`docs/technique/TEACHING-CHECK.md`, change 8 and "A little sight reading"). **Where each minute comes from:** in 20 minutes from the known piece, which had the most to spare, so the song keeps its ten; in 10 from the song, because every other part has only one minute; in 5 from the song too, because the look back decides everything else. The song keeps the largest share everywhere: at least twice any other part.
- **Rhythm and ear keep their minute** and now take turns with each other alone, so each comes more often than before. When all four rhythms are done, that minute is always the ear's.
- **Read on the Songs page that day?** Then the lesson does not ask again, and the song has the minute. The lesson's own reading ticks the day there too.
- **Five minutes keep** the look back, the song and the new bars. The look back decides everything else, and is what the research asks for (come back the next day). A warm-up and an unmarked piece are what a short day can do without.
- The minutes are the plan's; what counts is the time really played. A thing begins only when it is expected to fit. What was begun is never cut off.
- A part with nothing in it gives its minutes to the song, and the list of the parts shows them there, so it adds up to the time chosen. With every song's lessons done they go to the known pieces. (Five minutes have no known piece: with no song left the lesson is the look back and the new bars, and the list says so.)
- The song's **first turn always comes**, however long: a song's last lesson can be one turn of six minutes, and would never come otherwise. The app then says about how long it takes, and later parts make way.

### The parts

- **Warm up:** `WarmUpRung`, below.
- **What stayed?** The song's own look back (`LeadSession`: bars left for today, then the last line, without help). With none, the review the practice plan would give (`SessionPlan`, `PassageReview`). One look back, not two.
- **The song:** `LeadSession` as it is. The lesson only decides when to stop.
- **Reading:** four bars made for the day (`SightReading`, `short`), at the step of reading the learner has come to ("Reading grows by itself"), never above the reading level: one below your level (`docs/GRADING.md`), 1 to 4. Hands shown, no dots, with the beat. Never bars that were read in a lesson before. It comes after the song.
- **A minute:** rhythm (`RhythmProgress.next`) and ear (`EarMelody` at the level and place `EarProgress` keeps) by turns, one a lesson. A kind with nothing left to ask is left out.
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

Eighteen, in the order of the plan. Made by code from scales and five-key patterns, in the song's key where it can be. Numbers 13 to 18 (added on 30 December) are two octaves with two keys to a beat, both hands in G, A minor and D minor, and an arpeggio; where they come from and how sure each is: `docs/technique/SCALE-LESSONS.md`, part 7. Progress is saved by each one's name, so new ones go at the end only, and the screens count them instead of naming a number. Any can be skipped and any can be opened; none is locked. **6b** (one chord, one key at a time, over one octave) came later on 30 December and stands between 6 and 7, so that no number moves: its number is its own (`WarmUpRung.Number`), its place in the saved names is the end. Who is past 6 gets it the next time a new one is due; it does not come by itself after 17, its harder form, or for those who began at 7 (`docs/technique/RESEARCH-ADDITIONS.md`). 2 (short and light) and 8 (louder and softer) are touch lessons (`docs/TOUCH-LESSONS.md`), on their own screens.

### What is saved

One optional entry (`WholeLessonProgress`), read leniently: today's place, the warm-ups' days, a mark for each of the last 400 pieces read, whose turn the minute is, when each known piece came. Nothing in it is a grade. Steps, reviews, rhythm, ear and reading are saved where they always were, by their usual rules.

### How it is checked

1. **Made-up learners** over several weeks, through the real grader and the real saved progress: every lesson ends and keeps to its minutes, the look back comes before practice, nothing comes for ever, nothing known is asked again for its own sake, the minute takes turns, new bars come in every lesson and never twice the same, and the song keeps the largest share.
2. **Every sentence** is read back by a checker written apart from the wording.
3. **Every warm-up's fingers** against the app's own fingering rules.
4. `swift run pianotool whole-lesson [learner]` prints the days as the learner would read them; `rungs` prints the warm-ups.

## As built (first half)

Files: `PianoCore/Sources/Curriculum/WholeLesson/` (`WarmUpRung`, `WholeLessonProgress`, `WholeLessonSession`, `WholeLessonCheck`, `WholeLessonTrial`), `Sources/pianotool/WholeLesson.swift`, `Tests/PianoCoreTests/WholeLessonTests.swift`. The screens are in "As built (second half)".

### Decided on the way

- **Which song:** the one asked for; else the one played last that still has a lesson; else the Today card's suggestion.
- **A song makes way** for two weeks after four lessons running that brought nothing new at all (no tick, no joined stretch, no lesson gone through), or eight without a tick. Choosing it by hand brings it back at once.
- **A warm-up makes way** for the next after five lessons, and comes back when the others have had their turn. Three goes a day at most. Two goes from memory that do not go bring the music back.
- **Where the warm-ups begin:** number 1; number 4 for someone at level 3 (your level, `docs/GRADING.md`), 7 from level 4. It is decided once, before the first lesson: whoever has begun keeps their place. The earlier ones stay in the list.
- **Keys:** the song's own for 1, 3, 6, 7, 9 and 12 where it sits well (five keys: thumb and little finger on white keys; chords: white keys only; two octaves: scales that begin with the thumb in the right hand and the little finger in the left), else C major. 3 goes on to a new key the second day. 7 has three days, one for each scale. 4, 5, 10 and 11 stay in C.
- **The song's part ends after fifteen minutes of its own** when `LeadSession` says so, even where nothing known is there yet to fill the rest: a first lesson of "20 minutes" is about 17.
- **A spot at work may run on** for up to 45 seconds, taken from the piece at the end.
- **The minute:** three goes at a rhythm, two melodies. It is left out when less than 40 seconds are left, and keeps its turn. Rhythm drops out when all four are clean at full speed.
- **In 10 minutes, every third lesson** has the minute of rhythm or ear in place of the known piece (the coordinator's yes).
- **A warm-up is also done when the notes are sure and the beat is not:** right from memory on its days, after four honest tries at the beat. The app says just that ("The notes are sure. The beat can come later.") and never that it was in time; the list says "The notes are sure" beside it, not "Done, in time".
- **After a look back with slips** (a whole song or a passage) its weakest bar or two come back before the song goes on: three goes at most, two minutes at most.
- **A known piece** counts as heard also when it was played for oneself at the end of its own lesson, so it does not come twice in a day.
- **At the end:** four true lines at most, from what was heard. Below them, after more than twenty minutes at the piano without a pause of five, one more: "More than twenty minutes at the piano without a break. Rest your hands for about five before you play more." (`TimeAtPiano`, in memory only; 30 December 2026.) Only here: the song's own lesson inside this one does not say it.

### The count (28 December 2026)

`pianotool whole-lesson`, simulated: 16 kinds of made-up learners for 28 lessons each, and every song asked for once, for six lessons. 85 runs, 862 lessons, 17,748 sentences read back, no broken rule. 20 minutes took 16.3 on average for the ordinary learner, 20.0 at most; 10 took 8.7; 5 took 4.6. In four weeks that learner began nine songs, ticked 164 steps, did all ten warm-ups that are not touch lessons, looked back in 27 of 28 lessons, and had rhythm 4 times, ear 12 and reading 12 (rhythm drops out when it is done). The learner whose beat is uneven finished ten warm-ups; before notes without the beat counted, none.

These are the app's estimates of time, not a clock: turning to a page, thinking and pausing are not in them.

### What no teacher has checked

The order of the warm-ups, their speeds (60 to 80 beats a minute, a key a beat; 13, 14, 15 and 18 have 44 to 66 with two keys to a beat), two days as enough, all their fingers. The fingers pass the project's own rules: a hand reaches from each key to the next and holds every chord, one finger never takes two different keys running, thumb and little finger stay off the black keys, the music, the keys and the hints agree. Questions for a teacher: the scale with every key uses finger 3 on every black key, and 2 where two white keys meet; F major over two octaves in the right hand ends on 4.

## As built (second half)

Files: `App/PianoTutor/WholeLesson/` (`WholeLessonModel` holds the lesson, saves after every step and moves between screens; `WholeLessonView` the frame, the line at the top, the card between two parts, the end; `WholeOpening` the first page and the list of warm-ups; `WholeLaunchScreen` the scripted lessons), `WholeOutline.swift` in the core (what the screens and today's card say). `AppProgress.wholeLesson` keeps the place.

- **No screen decides anything.** Songs, warm-ups, looks back, reading and known pieces are played on The app leads' own screen (`PracticeView` with `whole:`), rhythm, ear and touch lessons on theirs. While one of those screens is a part of the lesson, its own choices (speed, input, "try again") are put away.
- **Before it starts:** the song, one large button, 5, 10 or 20 minutes, Change song, All the warm-ups, and the parts with their minutes. A tap on a part begins there. (Since 1 January 2027 the same list of warm-ups is also a page of its own, from the "Warm-ups" line on Learn.)
- **The title** names what is on the screen: "Lesson 4 · Bars 13–16", and during a look back "From last time · Bars 9–12". In a narrow window it is "Lesson 4", and the bars stand under it.
- **At the top, one quiet line:** the part and about how many minutes are left, with a short bar for each part. A tap opens the parts, to go to any.
- **Skip and Stop:** "Skip this" and "Stop" on the playing screen; "Skip this part" beside the line on the others; "Leave" always. Left at any moment, the lesson goes on there the same day.
- **Between two parts:** what happened and what comes now on separate lines. "Go on", or any key.
- **From memory** the whole page of music is hidden and nothing on the keys or in words gives a note away; "Show the music" brings it back.
- **At the end:** what was true today, the time, and "How did it go?" (Easy, About right, Hard), as before. "Hard" brings the passage back, as before.
- **Without a piano:** look, listen to the next bars, move between the parts; "Go on" opens the steps to connect. No time is counted and no practice is saved.
- **Today's card** (Songs and Progress) names the song the lesson then has, without making any song's lessons. The made-up learners check that they agree every day. Its line names only parts that lesson has: "Warm up, see what stayed, then on with the song." in 20 and 10 minutes, "See what stayed, then on with the song." in 5, which have no warm-up (until 30 December the card said "Warm up" there too). With every song's lessons done it is "A warm-up, a look back, and songs you know.", less what is missing: "A look back and four new bars." in 5 minutes. `WholeLessonCheck` reads the line against the list of parts for each length, every day.
- **The lesson is worked out off the main thread**, with a turning wheel in the button meanwhile. `pianotool whole-lesson speed`, an unoptimised build on a cloud Linux computer (not an iPad): the lesson 15 to 25 thousandths of a second, about a second with the longest rag; today's card, which the page works out as it is drawn, 0.2 to 9.5 thousandths.
- **The old practice plan's page is gone**, with `GuidedLesson` and `PlanWords`, which only it used. `SessionPlan` stays: it gives the passage for songs without lessons, and "Just carry on" opens a lesson begun with the old page where it stood.
- A warm-up and a piece to read save no song run (`docs/GRADING.md`).

## A minute of reading in every lesson (30 December 2026)

A draft: automated tests, made-up learners and scripted lessons in the simulator only. Nobody has tried it at a piano.

- **Four bars, not eight, because of the minute.** Looking the bars over is taken as 20 seconds (a guess), the first keys and the count-in as 6; the music goes at the reading level's own speed, 60, 66, 72 or 80 beats a minute. Four bars take 35 to 42 seconds the first time and 15 to 22 the second: 50 to 64 for both. Eight bars once would fit too (44 to 58 seconds), but not twice (68 to 96), and a second try after a slip is worth having. Four bars is also what the Royal Conservatory's reading tests ask at Levels 1 to 4 (pp. 20, 26, 32 and 39).
- **Once or twice.** Without a slip, once. After a slip the same bars once more, if both fit into 65 seconds by the clock and the lesson has the time. Then it is over either way.
- **In 5 minutes** the song leaves 42 seconds free, enough for once through; the second go comes when there is time.
- **It is left out** only when the bars of the Songs page were read that day, when it is skipped, or when the song's own turn left less than 40 seconds.
- **Never the same bars.** At level 1 chance alone would bring the same four bars again within months, so the lesson keeps a mark of what was read and passes over it.
- **A lesson begun before the update** goes on where it stood. Reading then comes after the song, unless the lesson had already got further.
- **Repaired on the way:** the lesson's own reading was not ticked for the day, so the Songs page still asked for it; and in every third 10-minute lesson today's card said "done" while the last minute was still open.

**The count** (`pianotool whole-lesson`, simulated): 17 kinds of made-up learners for 28 lessons each, and every song asked for once by each of four (`-every`): 309 runs, 2,228 lessons, 51,277 sentences read back, no broken rule. A first count, with one learner to a song, had missed a lesson that forgot its slips when its time was up; `WholeLessonTests` now plays the two runs that showed it. The seventeenth reads on the Songs page every other day. The learners of 20, 10 and 5 minutes had new bars in all 28 lessons. **What the minute costs the song,** in steps ticked over 28 lessons, before and after: 20 minutes 164 and 164; 10 minutes, eight songs together, 867 and 802 (7 of 100 fewer); 5 minutes, the same eight, 538 and 455 (15 of 100 fewer).

Again on 31 December with warm-up 6b, the line about resting and the faster try: 309 runs, 2,228 lessons, 69,109 sentences read back, no broken rule.

**The reading levels, against the Royal Conservatory's reading tests** (2022 syllabus, opened 30 December 2026). The four levels are unchanged.

| Songs of level | Reads at | Our bars | The test at that level |
|---|---|---|---|
| 3 | 2 | both hands, C, G or F major, up to pairs of eighths, right hand in five keys with its fingers, left hand two notes a bar | both hands, C, G, D or F major, A or D minor, up to eighths (p. 32) |
| 4 | 3 | also D major, A and E minor, dotted quarters, chords of three notes in the left hand | the same keys and E minor, 3/4 too, up to eighths (p. 39) |

So the bars suit a level 3 player, a little on the easy side in their keys. At reading level 4 the right hand leaves its five keys, without finger numbers.

**Reading grows by itself** (`ReadingProgress`, `SightReading.steps`; 30 December 2026, the owner's yes to "one small step at a time"). From reading level 2 to 3 chords, dotted notes and three new keys came all at once; now there are two steps between, so that each brings one new thing:

| Step | Reading level | New at this step |
|---|---|---|
| 1 | 1 | C and G major, quarters and halves |
| 2 | 2 | F major, 3/4, pairs of eighths, two notes a bar in the left hand |
| 3 | 2 | D major, A minor, E minor |
| 4 | 2 | dotted quarters, runs of eighths |
| 5 | 3 | chords of three notes; a little faster (72, not 66) |
| 6 | 4 | wider leaps, no finger numbers, B♭ and A major, D minor; 80 beats a minute |

- **Up one step** after three different days with new bars read without a slip and in time, at that step. The days need not follow each other. A few slips (1 to 4) hold nothing back and bring nothing.
- **Down one step** after two readings running with five slips or more; the clean days begin again too.
- **Never above one below your level:** with your level 1 or 2 step 1, level 3 step 2, level 4 step 5, level 5 and up step 6. When your level rises, reading does not jump: it goes on from where it is, and clean days gathered at the top step count.
- **Only the first time through new bars counts,** in the lesson or in the Songs page's eight bars. The second try after a slip, and the same bars opened again, do not. A run that was broken off does not.
- **The day keeps its step,** so the bars on the screen never change after the run that moved it.
- **Who has read nothing since this came** begins at the top step their level allows, which is what they had before.
- The three days, the two readings and the five slips are guesses, not research. Notes that come off the beat are not slips, as everywhere in the app: they keep a reading from being clean, and never make it easier.
- Saved in one optional entry (`AppProgress.reading`); Reset clears it with the sight-reading days.

### Not covered by the build

Real touches, VoiceOver, turning the iPad or resizing the window in the middle of a lesson, a piano that disconnects in the middle, a real person's pace.
