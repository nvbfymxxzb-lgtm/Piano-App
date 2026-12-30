# One path through lessons, touch lessons, warm-ups and songs

**State, 30 December 2026: the table, its tests and the words are ready. The screens are not built.** The owner said yes to change 2 of `TEACHING-CHECK.md`. Every line waits for the owner's reading: `ONE-PATH-LINES.txt`. The order is a draft; no teacher has checked it.

## What it does

- **At the end of each lesson at the piano,** one quiet line: "Next on this path: the lesson “A minor”". It names the first thing that belongs to the lesson and has not been tried yet, in this order: touch lesson, warm-up, song. When all have been tried, it names the next lesson.
- **On each touch lesson and under each warm-up,** one line: "This comes from the lesson “Legato: joining the notes”".
- **Each opens its place with one tap.** After the last lesson the line opens nothing: "This path ends here. Keep playing the songs you like."

No new page and no locks. No lesson is moved or renamed. Nothing new is saved: "tried" is worked out from what is saved anyway (a touch lesson finished once; a warm-up that has come, been skipped, or was too easy from the start; a song practised once). Music theory lessons are not on the path and get no line.

## Where it is

- `PianoCore/Sources/Curriculum/Path/OnePath.swift`: the table (`OnePath.stages`), the lines, and `AppProgress.hasTried`.
- `OnePathTests`: everything named exists; every lesson at the piano has one place; every touch lesson and warm-up comes from one lesson; no dead ends and no circles; what a lesson builds on comes before it; songs fit the level of their stage and use what the lesson teaches; nothing is saved.
- `swift run pianotool path` prints every line; `-coming` adds what is still being made.

## Lessons and warm-ups still being made

p8.1 to p8.3, p9.1 to p9.5 and warm-ups 13 to 18 already have their places. The path passes over them until they are in the app. **When they are merged, take them out of `OnePath.coming`;** a test fails until that is done. Until p9.1 to p9.3 are there, warm-ups 5, 9, 11 and 12 have no line. If warm-up 13 to 18 get other numbers than in `SCALE-LESSONS.md`, part 7, change the numbers here.

## What differs from the table in the report, and why

- **"Legato: joining the notes" comes after "C major and the thumb crossing".** Its first exercise asks for the C major scale. A test found this.
- **"Moving to a new position" comes before the thumb.** Ode to Joy, level 1, needs the move and not the thumb.
- **Broken chords stay with the pedal, as in the table the owner approved.** Three exam boards ask for them earlier (`TEACHING-CHECK.md`, change 5). The owner decides that separately; it is one line to move.
- **The first reading lessons and chord symbols (P0, P5) have places,** so that no lesson at the piano is left out.
- **"The scale with every key" comes from "Choosing fingers",** whose third rule is long fingers on black keys. That is what the warm-up plays.
- **Musette, Arabesque and Für Elise are not used,** because their levels change on another branch.
- **Only the first warm-up of a lesson is on the path.** The others name their lesson but are not asked for, so that no lesson has a long chain behind it.

One song was chosen by its notes, since neither the lesson nor the skill list links them: *Habanera* (the left hand leaps in 26 of its 60 bars). No song is marked for two-note slurs, short notes or an arpeggio over two octaves with one hand, so p7.2, p7.5 and p7.6 have none.

The order is one sensible order, not the only one: exam boards differ. No line says otherwise.

## The screens, still to build

1. The line at the end of a lesson: `App/PianoTutor/Theory/TheoryView.swift`. Text button, not the page's filled one.
2. The line on a touch lesson: `App/PianoTutor/Touch/`.
3. The line under a row in "All twelve warm-ups": the `WholeLesson` screens.
4. A line reads what is saved once, when the page opens. Nothing is worked out during a run.
