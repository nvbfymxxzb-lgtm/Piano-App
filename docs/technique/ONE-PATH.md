# One path through lessons, touch lessons, warm-ups and songs

**State, 30 December 2026: the table, its tests, the words and all three lines are written.** Checked by automated tests only; not tried on an iPad. The owner said yes to change 2 of `TEACHING-CHECK.md`. Every line waits for the owner's reading: `ONE-PATH-LINES.txt`. The order is a draft; no teacher has checked it.

## What it does

- **At the end of each lesson at the piano,** one quiet line: "Next on this path: the lesson “A minor”". It names the first thing that belongs to the lesson and has not been tried yet, in this order: touch lesson, warm-up, song. When all have been tried, it names the next lesson that is not finished: one further on, or else the first one left out before. Nobody is sent back through lessons they have finished.
- **On each touch lesson and under each warm-up,** one line: "This comes from the lesson “Legato: joining the notes”".
- **Each opens its place with one tap.** When every other lesson is finished, the line opens nothing: "This path ends here. Keep playing the songs you like."

No new page and no locks. No lesson is moved or renamed. Nothing new is saved: "tried" is worked out from what is saved anyway (a touch lesson finished once; a warm-up that has come, been skipped, or was too easy from the start; a song practised once; a lesson finished). Music theory lessons are not on the path and get no line.

## Where it is

- `PianoCore/Sources/Curriculum/Path/OnePath.swift`: the table (`OnePath.stages`), the lines, and `AppProgress.hasTried`.
- `OnePathTests`: everything named exists; every lesson at the piano has one place; every touch lesson and warm-up comes from one lesson; no dead ends and no circles; what a lesson builds on comes before it; songs fit the level of their stage and use what the lesson teaches; nothing is saved.
- `swift run pianotool path` prints every line; `-coming` adds what is still being made.

## What is not made yet

Nothing now: every lesson and warm-up in the table is in the app. A place can be given to one before it is there (`OnePath.coming`, with its draft title). The path passes over them until they are in the app. **When they are merged, take them out of `OnePath.coming`;** a test fails until that is done.

## What differs from the table in the report, and why

- **"Legato: joining the notes" comes after "C major and the thumb crossing".** Its first exercise asks for the C major scale. A test found this.
- **"Moving to a new position" comes before the thumb.** Ode to Joy, level 1, needs the move and not the thumb.
- **Broken chords stay with the pedal, as in the table the owner approved.** Three exam boards ask for them earlier (`TEACHING-CHECK.md`, change 5). The owner decided on 30 December: that lesson stays here, and a short form, warm-up 6b, comes early, from the lesson "Inversions" (`RESEARCH-ADDITIONS.md`).
- **The first reading lessons and chord symbols (P0, P5) have places,** so that no lesson at the piano is left out.
- **"The scale with every key" comes from "Choosing fingers",** whose third rule is long fingers on black keys. That is what the warm-up plays.
- **"Stay, open, move or pass?", "Which finger before the thumb?" and "Which would you do here?" (p2.6 to p2.8, 1 January 2027) come after "Choosing fingers".** They ask when to do which, so the move (p6.2), the thumb (p2.1) and F major (p2.2) come first. The song after them is *Letters on the Stairs*, level 2: two of the questions are about its bars.
- **Only the first warm-up of a lesson is on the path.** The others name their lesson but are not asked for, so that no lesson has a long chain behind it.

Two songs were chosen by their notes, since neither the lesson nor the skill list links them: *Habanera* for the leaps (the left hand leaps in 26 of its 60 bars) and *Arabesque*, level 4 since 30 December, for "Getting faster" (short runs of sixteenths in 19 of its 31 bars). *Canon in D* after "Even first, then a little faster" shares its scales, in quick runs of seven and eight notes. *Musette in D*, now level 4 too, is not used: its left hand jumps octaves, which a hand can hold without moving, so it does not practise the leap of p7.3. No song is marked for two-note slurs, short notes or an arpeggio over two octaves with one hand, so p7.2, p7.5 and p7.6 have none.

The order is one sensible order, not the only one: exam boards differ. No line says otherwise.

## The screens

`App/PianoTutor/Theory/PathLines.swift` draws the lines and opens what they name. What a line says is worked out when its page opens or is come back to, never during a run.

1. **The end of a lesson:** under "Finish lesson", in blue, as all that can be tapped. A tap first keeps the answers, as that button does, so that a lesson with everything answered counts as finished. It never replaces saved answers with fewer. The next lesson takes the place of this one, and Back leads to the list as before.
2. **A warm-up** opens today's lesson, which begins with it, as a tap in the list of the warm-ups does. Five minutes have no warm-up, so that one lesson then lasts ten; the length the learner chose stays for the next.
3. **A touch lesson:** under its card, at the beginning and at the end, never while notes are played. It is not shown in today's lesson, which goes on by itself, nor when the touch lesson was opened from the lesson it comes from (Back leads there).
4. **A warm-up:** under its row in the list of the warm-ups. The lesson opens over the whole screen, and "Back to the warm-ups" leads back. Today's lesson waits under the list; if anything was done meanwhile, it is put together again when the list closes. A warm-up tapped in that lesson's own last line is played in the lesson that waits.
