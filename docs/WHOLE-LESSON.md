# A whole lesson

Part 3 of `docs/TEACHING-PLAN.md` (the owner said yes on 27 December 2026). Today's lesson runs from start to end by itself, shaped like one at a music school, with warm-ups that grow.

**Status: the first half, everything except the screens, is at work (28 December 2026, branch `claude/whole-lesson`).** All of it is a draft: checked by automated tests and made-up learners only. Nobody has tried it at a piano, and no teacher has read it.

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
| A minute of rhythm, ear or reading | 1 | – | – |
| Something you know | 5 | 1 | – |

- **Five minutes keep** the look back and the song. The look back decides everything else, and is what the research asks for (come back the next day). A warm-up and an unmarked piece are what a short day can do without.
- The minutes are the plan's; what counts is the time really played. A thing begins only when it is expected to fit. What was begun is never cut off.
- A part with nothing in it gives its minutes to the song.
- The song's **first turn always comes**, however long: a song's last lesson can be one turn of six minutes, and would never come otherwise. The app then says about how long it takes, and later parts make way.

### The parts

- **Warm up:** `WarmUpRung`, below.
- **What stayed?** The song's own look back (`LeadSession`: bars left for today, then the last line, without help). With none, the review the practice plan would give (`SessionPlan`, `PassageReview`). One look back, not two.
- **The song:** `LeadSession` as it is. The lesson only decides when to stop.
- **A minute:** rhythm (`RhythmProgress.next`), ear (`EarMelody` at the level and place `EarProgress` keeps), reading (`SightReading`, today's piece), in that order, one a lesson. A kind with nothing left to ask is left out.
- **Something you know:** a song or lines that went well, for yourself; the one not heard here for longest comes first, one that is due for review before others.

### The special cases

Each has a test. What was decided is in "As built".

### Warm-ups that grow

Twelve, in the order of the plan. Made by code from scales and five-key patterns, in the song's key where it can be. Any can be skipped and any can be opened; none is locked. 2 (short and light) and 8 (louder and softer) are touch lessons (`docs/TOUCH-LESSONS.md`): named here, wired in the second half.

### What is saved

One optional entry (`WholeLessonProgress`), read leniently: today's place, the warm-ups' days, whose turn the minute is, when each known piece came. Nothing in it is a grade. Steps, reviews, rhythm, ear and reading are saved where they always were, by their usual rules.

### How it is checked

1. **Made-up learners** over several weeks, through the real grader and the real saved progress: every lesson ends and keeps to its minutes, the look back comes before practice, nothing comes for ever, nothing known is asked again for its own sake, the minute takes turns.
2. **Every sentence** is read back by a checker written apart from the wording.
3. **Every warm-up's fingers** against the app's own fingering rules.
4. `swift run pianotool whole-lesson [learner]` prints the days as the learner would read them; `rungs` prints the warm-ups.
