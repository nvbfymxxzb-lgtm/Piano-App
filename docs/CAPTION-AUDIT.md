# Captions above the keys: audit and fix

Plan, 24 December 2026. The owner asked for "a full audit for the instructions, the captions above the keys … because they seem to be erroneous", and sent a clip. This plan says what is wrong, why, what the captions must do instead, and how to prove it. One chat carries it out on the branch `claude/caption-audit`.

"Caption" here means a hand's line under the message, above the keys: "Right hand: move 3 white keys to the right, thumb (1) on C." It is chosen in Settings, "Hand hints": full sentences or short symbols.

## Part 1. What the owner gets

1. **The line always tells you what to do for the notes you are asked to play now.** What comes after is only added behind the word "Then", and only while your hand stays where it is.
2. **A distance is only said when it is true for a finger you are using.** Otherwise the line names the fingers and their keys.
3. **It names the fingers that play**, not a thumb that is only resting somewhere.
4. **"Stay" only when your hand really stays**, and never at the first notes.
5. **"Pass the thumb under" only when the thumb really passes under.**
6. **When you play in time, a caption stays long enough to read.**
7. **When the run ends, the last instruction goes away.**

The clip (Für Elise, complete, bars 60 and 61, right hand, Wait for me), today and after:

| Notes to play | Today | After |
|---|---|---|
| E G A♯ C♯ (1 2 3 5) | stay, thumb (1) on E. | thumb (1) on E, little finger (5) on C♯. |
| F A D (1 2 5) | **Next: move right hand 3 white keys to the right, thumb (1) on B.** | thumb (1) on F, little finger (5) on D. |
| C♯ E (3 5) | move 3 white keys to the right, thumb (1) on B. | finger 3 on C♯, little finger (5) on E. |
| D F (1 3) | move 2 white keys to the right, thumb (1) on D. | move to the right, thumb (1) on D. |

On F A D the hand moves one key, and the line said nothing about it. It gave the move for the chord after, under the word "Good.", for ten seconds, while the learner looked for the right keys. "Good. Next: move right hand 3 white keys to the right" reads as an order for now. On C♯ E no thumb plays, and the little finger goes one key, not three.

## Part 2. What is wrong today, measured

All four captions of the clip come out word for word from the app's own code on `main` (02a59d34), so nothing needs a piano to be reproduced. A draft checker, which knows only the notes, their finger numbers and the drawn hand, went through all 61 songs, whole, both hands and each hand alone: 33,618 moments at which a hand plays.

| Fault | Moments |
|---|---|
| Says only what comes next, nothing about the notes due now | 3,381 (1 in 10). In 883 of them the hand has to change place for the notes due, and nothing says so |
| Gives a distance that no finger that plays now goes | 630 |
| Gives a distance that nothing that plays now can show | 1,188, of which about 340 can stand (a thumb resting in a true five-finger position). Together with the line above more than two in five of the 3,408 distances said |
| "Move …" naming a thumb that does not play now | 2,080 of 4,397 moves |
| "Stay" at a hand's first notes | 227 |
| "Stay", but a finger that plays now goes to another key, or to one outside the hand | about 900 and 550 |
| Names a finger that plays now on another key, or an idle one where the picture does not show it | 90 and 370 |
| "Pass the thumb under" or "cross over" where a whole chord or octave jumps | 105 of 503 (whole songs, both hands) |

No plain mistake at 78% of the moments; every song has some. At the 12,971 moments at which the hand changes place, where the line matters most, 76%. The rules of Part 3 in a rough draft gave 99% and 97%, with as many true distances as today. These are draft figures: the chat's own checker gives the final ones.

In time, at full speed, half of the captions are gone within 0.6 seconds on level 3 pieces, 0.4 on level 4, 0.3 on level 5 and 0.2 on level 6 (level 1: 1.4, level 2: 0.7). Nobody can read those.

### Why

1. `HandPlaces.lines(due:nextAtUs:)` shows the next change in place of the present one. When the change for the notes due is a small one that the level's rules do not call a move (`announced` false), the code falls through to `next`, and the small change is never said.
2. A place is read from the key under the drawn thumb (`HandPlaces.thumbKey`), and a distance is how far that key goes, also when the thumb plays nothing and its place is only filled in.
3. The words always name the thumb (`HandCueLine.sentenceParts`, `moveFingerWords`).
4. `lines` marks a hand's first place as "staying" from its first note.
5. "Thumb under" looks at the nearest notes of two moments, and not at whether they are single notes that follow each other. The Entertainer, bar 6: a chord, then the octave F–F, is "pass the thumb (1) under to F".
6. After the last note nothing updates the line (`showHandHint`: "the hands stay where the last notes left them").

### Why the earlier checks missed it

`HandHintAgreesTests` compares the caption's thumb with the drawn thumb (0 differences in 32,664 moments). Both come from the same place, so they agree also when both say nothing useful. No test ever asked: does this line fit the notes the learner has to play? Two tests even expect a wrong caption (Part 6).

## Part 3. The rules

**When in doubt, say less: the fingers that play and their keys.** That is always true, so no moment needs a wrong caption.

A **place** is what the app has today: it begins where the key under the drawn thumb changes. A **stay** is new, and most rules rest on it: notes in a row inside one place that the hand plays without travelling. Each finger has one key, the fingers are in hand order, and no two are further apart than a comfortable stretch (`FingeringRules.spans`, `maxComf`). When a finger needs another key, a new stay begins, also inside the same place: the hand has opened or closed.

Rules 4, 7 and 13 and the settled lines were changed again on 1 January 2027, for the reasons in Part 10. Rules 2 to 4 and 8, and the settled lines, were changed on 25 December 2026: the dot and the lit key show the note due now, so a line that names another finger on another key, however true, sends that finger there (found by reading 40 lines by eye).

1. **Now first.** For a hand that plays now, the line is about the notes due now, from its first word. "Next:" is gone.
2. **Which fingers it may name.** While the hand has notes due: only fingers that play now, on the keys they play. One note, one finger; a chord, its lowest and highest finger. One exception, where the player puts the hand down (before Start, on a passage's first notes while the music waits, and after going back): both ends of the whole hand, and the finger that begins when that is neither: "thumb (1) on C, little finger (5) on G. Start with finger 3 on E." Where that does not fit, "on E" goes first; in the tightest room (a narrow window with large text) only "Start with finger 3 on E." is left. While the hand waits, and in time, where one line holds for a whole place, also a finger that plays that key later or earlier in the same stay, if the picture shows it there, or a resting thumb in a true five-finger position (the fingers that play lie one white key apart, and they and the picture put the thumb on the same key). Never a key that another finger plays now, never a finger that plays another key now.
3. **Distances.** Said when a new place begins. Compare the last stay with the new one: "move 3 white keys to the right" only if a finger with a key in both (a resting thumb under rule 2 counts) goes from a white key to a white key exactly that far, and every other finger with a key in both goes the same, within half a key to or from a black one. The finger named plays now, and the distance is true of it too: from the key it had, or from the one the picture just showed it at rest on; if of none, the number is left out. If all go the same way but not equally far, or no finger is in both and the way is clear: "move to the right, thumb (1) on D". But without a number the way is left out when the notes themselves go the other way (Mars, bar 10, D down to D♭ while the hand goes to the right): "finger 2 on D♭." Otherwise the position. White keys and an octave only, and beyond an octave no number: "move far to the right". "4 keys", which counts the black ones too, is dropped.
4. **"Stay"** only inside a stay, from its second notes on. At a hand's first notes in a passage, after going back, at the start of a new round, or after a rest of a bar or more, the position is said, not "stay". When a new stay begins inside the same place (the hand only opens or closes), the line names the fingers that play: "thumb (1) on A, little finger (5) on C." Since 1 January 2027 a hand that stays is told only "stay.", drawn paler: its finger and key are in the music and on the lit key. After a wrong key on notes that are due they come back for those notes: "stay, finger 2 on A."
5. **Thumb under and crossing over** only from one single note to the next: the note before is played by 2, 3 or 4 (for a crossing over, by the thumb), the new one alone in its hand, up to a major third away, the right way, with no rest between. A melody note over a held chord counts as single if the finger it passes is the outer one.
6. **Small shifts.** The rules by level stay (`HandPlaces.Rules`), but they look at the true distance of rule 3, and a shift that is not called a move is said as a position: "thumb (1) on F, little finger (5) on D." It is never left out and never replaced by what comes next.
7. **"Then".** Added only to a "stay" line, only when the hand's change is on the very next notes of the passage. It says how the hand will go and where to, since 1 January 2027 (a stride keeps its key out, as it changes from side to side): "Right hand: stay. Then 3 white keys to the left, thumb (1) on G." / "Then pass the thumb (1) under to F." / "Then cross finger 2 over the thumb to F♯." The word "move" is left out there, or the line would not fit. "Then" keeps the dashed outline that "Next:" has.
8. **A stride** (level 6: "jump between bass and chord, thumb (1) on C") must be true on both sides: it does not put the thumb on C while the bass is due. In Wait for me it names a finger that plays: "jump between bass and chord, little finger (5) on G.", then "jump between bass and chord, thumb (1) on E." In time one line holds for both sides: "jump between bass and chord (chord: thumb (1) on C)".
9. **In time, and while listening**, a hand's line changes once for each place of the hand, not for each note, naming both ends of the hand or a finger that plays while it is up, and no wording is up for less than about a second at the speed chosen. So "move …" is used only when there is a second to read it, else the position, which stays true for the whole place; "Then …" the same. Where a hand stays less than a second in one place after another, one steady line says so and points to the finger numbers: "Right hand: quick moves here, follow the finger numbers." (They are on the keys only with drawn hands; otherwise on the music.) Wait for me has no clock and changes with every step.
10. **Nothing left to play:** the line is empty, its room stays, and the music does not move.
11. **A hand that does not play now** (the other one does): before its first notes, its position, to get ready; later "stay", with "Then …" under rule 7.
12. **Notes without finger numbers** (an imported file, a chord wider than a hand): keys, not fingers.
13. **One answer everywhere.** Full sentences, short symbols, the marks over the keys, VoiceOver, the hint strip's hand line (`FingeringTips`) and the finger number check read one value. The marks over the keys show where the hand is now, and no longer the next place instead of it. The key behind "Then" has a dashed ring with the finger's number, and the arrow in the music points the way the coming line says.
14. **Fits the line:** 65 characters or fewer, as now, in every song; the finger that begins (rule 2) is a second sentence on top of that.

Settled lines, which the draft already gives and the tests should hold word for word:

- the clip, as in Part 1;
- the owner's own example of December ("keep your left hand with your first finger on C … now shift your left hand 2 spots to the right with your first finger on E"), as a made-up line C D E C (1 2 3 1), E F G (1 2 3): "stay. Then 2 white keys to the right, thumb (1) on E." → "move 2 white keys to the right, thumb (1) on E." → "stay.";
- Auld Lang Syne, bars 1 to 2, right hand, G (3), F (1), G (2): "stay. Then 1 white key to the right, thumb (1) on F." → "move 1 white key to the right, thumb (1) on F." → "stay." But at its start, C (1) and then three times F (2), today's "move 2 white keys to the right, thumb (1) on E" on the third F is wrong: finger 2 stays on F and only the thumb closes in. It reads "finger 2 on F.";
- Ode to Joy, bars 12 and 13, right hand, D (2), G (1), E (3), E (3): "stay. Then 3 white keys to the left, thumb (1) on G." → "move 3 white keys to the left, thumb (1) on G." → "move 3 white keys to the right, finger 3 on E." → "stay."

### The other lines near the keys

Read them with the same question, "is this true, and is it about now?", and fix what is not:

- **The message line** in Wait for me ("Good.", "Not E5. The notes are F4, A4, D5.", "Right note, wrong octave.", "Play all the notes of the chord at once: every key with a dot."): does each fit the dots shown at that moment, also with part of the chord held, after going back, and with one hand? Same spelling as the music, and the same names as on the keys (which show F, not F4). The by-heart chat works in the same function (`handleWait`), so report first, change only what is false.
- **The chord line** (`HarmonyHints.commonToneTip`): "Next: A minor. No notes are shared, so the whole hand moves." is worked out from chord names, not from what the hand plays. Say only what the chords tell: "Next chord: A minor. It shares A and E with this one." / "It shares no notes with this one."

## Part 4. What must not change

- **The drawn hands.** Same picture at every moment. Proof: `PracticeHands.parts` for every moment of every song, before and after, 0 differences.
- **Where the hand's places begin and end** (`HandPlaces.right`, `.left`). A first draft that worked them out afresh from the notes broke what the owner had already approved (Ode to Joy, bar 13: the hand goes back to C after the low G). Keep the places; change what is said about them.
- **Finger numbers, grading, levels, songs, lessons.**
- **The hard parts the app picks.** They count thumb passes through `HandPlaces` (`HardParts`, `passes`). With rule 5 there, the list changes in six songs (Träumerei, Für Elise complete, The Entertainer, Gluckes Genug, Solace, Maple Leaf Rag), and finished steps are saved by part. So the hard parts keep today's count. Check with `pianotool hard-parts -v`: the same text before and after.
- **The speed budget** (`docs/UX-PLAN.md`). What a line says is worked out once, when the passage is prepared; a key press only looks it up. No words are built per note. Measure the time to prepare the longest pieces (Solace, The Entertainer, The Easy Winners) in a release build before and after: no more than a tenth longer. *As built (25 December):* about 3 ms longer, a quarter: Solace 10.7–11.0 ms before, 13.3–14.0 after; The Entertainer 11.0–11.4, 13.6–14.4; The Easy Winners 11.7–12.3, 14.5–15.3 (hand guide and lines, on a cloud machine). It happens once, before Start. The coordinator accepted it: the rest would have meant changing the drawn hands' code.
- No new settings.

## Part 5. The checker

Write it first; it is the audit. It must not use the app's own idea of a place, a move or a thumb, or it will agree with a mistake: it knows the notes, their numbers as shown (`ChordFingers`, `PracticeHands` targets) and the drawn hand.

For each moment it takes what the screen says (hand, what is said, the fingers and keys named, the distance and the way, what comes behind "Then") and tests rules 1 to 8, 10 to 12 and 14; and with the clock, rule 9. It counts each kind of breach and prints song, bar, hand, notes, drawn hand and line.

It goes through:

- all songs whole, both hands and each alone, the three hand sizes, Wait for me and In time (100% and 60%), sentences and short;
- every stretch of 1, 2 and 4 bars, because a passage knows only its own notes (the clip was two bars), and going back into the middle;
- the warm-ups, the hard parts' stages and drills, the easier versions with their kept notes, the lessons that open the practice screen, and songs made from chords in all three ways of playing (use the made-up examples in the tests);
- the moments at the edges: before Start, first notes, a rest of a bar, a repeat, the last notes, after the last note.

Two forms: a command, `pianotool captions [song-id] [first bar] [last bar] [left|right]`, that prints every moment with its line (like `pianotool hand-overlap`), and with no song the counts; and a test that keeps every count at 0. Keep the test under about 20 seconds: whole songs and a fixed sample of short stretches in the test, everything in the command.

**A new song:** the tests check every song in the app whole and a sample of its short stretches, so a faulty line in a new one fails `CaptionTests` by itself; `cd PianoCore && swift run pianotool captions -every -show=5 <song-id>` checks every stretch and way of practising and prints the faulty lines, and `swift run pianotool captions <song-id>` prints all lines to read.

Zero is not enough by itself, since "name the fingers" at every moment would pass. So the test also keeps the captions useful: at least as many true distances as the draft gave (1,750 over the 33,618 moments of Part 2), "stay" wherever the hand does stay, and the lines of the reading list below word for word where they are settled.

**Read by eye**, old and new beside the drawn hand (`pianotool hand-svg-song`), asking "would a teacher beside the learner say this?": Für Elise complete 60–61 (right hand); Ode to Joy 12–16; Auld Lang Syne 1–3; Minuet in G 1–4, 7 and 16; Canon in D 5–13 (left); Morning Prayer 1–4, where every chord moves; The Swan 1–8 (left); Habanera 20–35 (left); Träumerei 1–3; the simplified Moonlight Sonata 30–33; Clair de Lune 45–47 and 58–59; The Entertainer 5–7 and 14; Solace 6–8 and 32–33; one warm-up; one song from chords in each way of playing. When one reads badly, fix the rule, not the song.

## Part 6. Order of work

1. Turn the clip into the first test and see it fail.
2. The checker, and today's counts for the pull request.
3. The rules in the core, until the counts are 0 and the reading list reads well.
4. The app: the sentence with "Then", the short line, the marks over the keys, VoiceOver, the empty line at the end, the settings text (`HandHintStyle.explanation`, both styles), and the launch script `wait-hand-move`, which looks for a `next` line.
5. In time (rule 9).
6. The message line and the chord line.
7. Pictures: the clip's four moments, in sentences with drawn hands, upright; the second one also sideways at the owner's size (1180x820), in short symbols, and in large text; one In time picture of a quick stretch. The 54, 55 and 57 pictures change; look at each.
8. `docs/FINGERING.md`, "The hand-position hints" and "Full sentences": replace what is no longer true.

Tests that expect a wrong caption today, or a word that goes away: `HandPlacesTests` (The Entertainer "bar 6: Left hand: thumb (1) passes under to F", an octave jump; `testLinesShowNextThenNowThenPosition`; `testABeginnerIsToldATwoWhiteKeyMove`, which rests on the third F of Auld Lang Syne: use the made-up line; the "Next" words), `HandCueSentencesTests` (the "Next:" sentences, `testLinesWhilePlaying`, `testBlackKeyMoveCountsEveryKey`). Give each the right words and list old, new and why in the pull request. `HandHintAgreesTests` stays as it is. Loosen nothing.

`DueNow.View.move` and `moveIsNext` are an older answer to the same question, read only by a launch script. Remove them if nothing else needs them, so there is one answer.

A rough draft of the rules, the checker and the counts is on the branch in `docs/caption-draft/`. It shows the idea and the traps; it is not finished code (its own checker still finds a plain mistake at about 470 moments, and it has none of rules 5, 8, 9 and 10). Take what helps, write the real thing properly, and delete the folder in the first commit.

## Part 7. Done when

- the clip's four lines read as in Part 1;
- the checker's counts are 0 over everything in Part 5, and the captions are still useful;
- the drawn hands, the places, the finger numbers and the hard parts are unchanged (the three proofs of Part 4);
- all core tests, the Python tests, the crash probes and the music display test pass, and the cloud build is green, with no crash report and the speed check within its limits;
- the pictures have been looked at, and the coordinator has a table of the counts before and after.

Automated and simulator checks only. Nobody has checked the captions at the piano, and the finger numbers they rest on are still drafts.

## Part 8. Other chats

- **Learn it by heart** owns the larger changes in `PracticeView.swift`, `PracticeViewModel.swift` and `build.yml` at the same time. Keep edits there small and in the caption's own parts (`HandCueRow`, `HandCueSentence`, `HandCueGlyph`, `refreshHandPosition`, `showHandHint`). It hides a hidden bar's captions and keeps their room: the empty line of rule 10 needs the same switch, so there should be one, not two. A "Then" must not give away a hidden bar. Whoever comes second merges `main` first.
- **New songs in modern styles** adds songs: run the checker again after merging them.
- `docs/STATUS.md` is the coordinator's.

## Part 9. For the owner to try (two minutes)

1. Open Für Elise (complete), the part "A# diminished seventh chord", "In the music", Wait for me.
2. Before each chord, read the line above the keys, then look at the keys with a dot. They should say the same.
3. Do the same with any song you know, for a few bars.
4. If a line is wrong, note the bar and what it said, or send a clip like the last one.

## Part 10. Useful, not only true (1 January 2027)

Parts 1 to 9 made every hand line true. This part asks whether the lines help somebody learn, and whether they stand in the right place at the right moment. **All of it is a draft: no teacher has checked it, and nobody has tried it at a piano.** Looked at: every line of all songs of levels 1 to 6 (whole, both hands), and the pictures of the last cloud build.

### What was found, the most useful to mend first

**1. The warning before a move left out the one thing it is for: where to.** "Right hand: stay. Then move to the right." comes at the right moment, one step early, but no warning named the finger or the key, and at levels 1 to 5 about one in three (377 of 1,111) did not say how far either. The learner could only wait and be told. *Rests on:* own judgement, from reading the lines; that pianists look ahead fits what we opened about the eyes (below).

**2. The warning stands where the eyes are not.** The eyes go between the notes and the keys. The hand lines stand between the two, and held sideways the two hands' sentences stand at opposite ends of the screen. Nothing in the music itself showed that a hand will move: only the finger numbers, from which a beginner has to work it out. And one step early is late for somebody who reads ahead. *Rests on:* Cara 2023, opened (22 pianists, one piece by Bartók): more expert players look down less, and moves of the hands make looks at the keys necessary; it does not say how long before a move they look. Qi and Adachi 2022, opened: reports an older study in which good readers' eyes ran up to about 7 notes ahead and poor readers' about 4. Beege 2019, parts opened: studies of words placed near their picture are mixed, with the clearest gain for harder material; reviews that find a gain (Ginns 2006, as told there; Schroeder and Cenkci 2018, a summary only).

**3. Seven lines in ten ask for nothing.** At levels 1 to 5, 11,335 of 16,412 lines were "stay, finger 2 on A." The finger and the key are in the music and on the lit key already, so the line said the same thing a third time, and changed with every note. A line that always flickers teaches the eye to skip it, and then the one that matters is skipped too. *Rests on:* own judgement. Nobody can read two such lines at a time while playing; the one that matters is the one that asks for a change.

**4. It said what to do and never why.** So the next song starts from nothing. *Rests on:* own judgement; the reasons themselves come from `docs/technique/MOVING-ALONG.md`, which says how sure each one is.

**5. Help that never steps back can be leaned on.** *Rests on:* Hsieh 2026, opened (30 people, a piano in virtual reality, tested after ten minutes): with a drawn hand that faded as the playing got right and came back after mistakes, notes were 99% right before and after the help was taken away; with a hand that always showed they fell from 97% to 88%. There was no sure gain in timing. One small study in a headset, not our app. Sigrist 2013 and Winstein 1994, on feedback that is given less often, were read as summaries only.

**6. Said twice.** With the hand hints on Short, the strip of hints repeated the move the hand row was showing. "Good." after each right note took the best line on the screen for nothing. *Rests on:* looking at the pictures.

### What was changed

1. **"Then" says where to:** the finger and the key, and the distance where there is a true one (rule 7). Full size, in the line that was already there.
2. **The coming move is drawn where the eyes are.** In the music a small dashed arrow, → or ←, in the hand's colour stands beside the finger number of the note the hand moves to: one for each hand, for its next move only, there as soon as the move before is done, so usually bars ahead. On the keys, while the line says "Then", the next key has a dashed ring with the finger's number. Dashes mean "not yet" in all three places. The music never moves for it.
3. **"stay." and no more, and paler,** so a line that stands out is a line that asks for something. After a wrong key the finger and the key come back for the notes that are due (rule 4): the help steps back while it goes well and returns after a slip.
4. **The reason, in one short sentence** in the place of "Good.", while the line says "Then", in Wait for me only. It stays for about three seconds, as the next key often comes at once. Each of four kinds is said once while the screen is open, and again after a slip on such a move. Not with the hand guide Off, by heart, or (outside a lesson) with the least help. Where the notes do not show one of the four, nothing is said. **The gap is asked first**, as in `MOVING-ALONG.md`: where there is time, the time is the reason, however far the hand goes.
   - "There is time here: lift the left hand and set it down." Only after **a gap**, at the written speed: a rest of 0.3 seconds or more; or a wait of a second or more that is a half note or longer, or twice as long as the hand's wait before it, and then only for a move of three white keys or more. A key or two along needs no lifting. Not while the hand holds a key on.
   - "Too far for the right hand to reach: look early, go early." Only with no such gap, where the last keys and the next ones are further apart than thumb and little finger go (15 semitones, `FingeringRules.spans`), and every finger goes a fifth or more. An octave is in reach of most adult hands, so it is not "too far".
   - "The run goes on: the thumb gives the right hand new fingers." (more notes that way than fingers left)
   - "The run goes on past the right thumb: a finger steps over."

   At levels 1 to 5, 377 of the 1,111 lines with "Then" have a reason: time 221, too far 67, a finger over 63, the thumb under 26. Played once each, the 65 songs say 84 between them (`pianotool captions -reasons`, which prints ten examples too).
5. **The strip of hints leaves the hands' moves to the hand row** with Short too, as it did with Full sentences.

### Before and after, word for word

| Song, bar, hand | Before | After |
|---|---|---|
| Minuet in G, 2, right | stay. Then move to the right. | stay. Then to the right, finger 4 on E. |
| Minuet in G, 4, right | stay. Then move 3 white keys to the left. | stay. Then 3 white keys to the left, thumb (1) on G. |
| Minuet in G, 6, right | stay. Then cross finger 2 over the thumb. | stay. Then cross finger 2 over the thumb to F♯. *Message:* The run goes on past the right thumb: a finger steps over. |
| Canon in D, 1, left | stay. Then move 2 white keys to the left. | stay. Then 2 white keys to the left, thumb (1) on B. |
| October Steps, 10, left | stay. Then move 4 white keys to the left. | stay. Then 4 white keys to the left, finger 2 on D. *Message:* There is time here: lift the left hand and set it down. |
| Canon in D, 8, right | stay. Then move to the right. | stay. Then to the right, finger 5 on F♯. |
| Canon in D, 11, right | stay. Then pass the thumb (1) under. | stay. Then pass the thumb (1) under to G. |
| Für Elise (theme), 2, right | stay. Then move to the left. | stay. Then to the left, thumb (1) on C. |
| Für Elise (theme), 7, right | stay. Then move 2 white keys to the right. | stay. Then 2 white keys to the right, thumb (1) on E. |
| anywhere, while a hand stays | stay, finger 2 on A. | stay. (after a wrong key: stay, finger 2 on A.) |

### Settled lines changed on purpose, and why

| The line or rule | Before | Now | Why |
|---|---|---|---|
| A hand that stays (rule 4) | stay, finger 2 on A. | stay. | It said a third time what the music and the lit key show, at seven moments in ten. The finger and key come back after a wrong key. At the start, after going back and after a rest of a bar or more the position is said in full, as before. VoiceOver says the finger with each lit key, as it cannot see one. |
| Behind "Then" (rule 7) | Then move to the right. | Then to the right, finger 4 on E. | A warning without a place to go to cannot be acted on. The word "move" went to make room. |
| What the keys show (rule 13) | nothing of the next notes | a dashed ring on the next key, a dashed arrow in the music | The same answer in every place, now the next one too; dashes mean "not yet". |
| After a right note that comes before a move | Good. | the reason, each kind once | The best line on the screen said nothing of use there. |

### How it is checked

`CaptionCheck` reads the finger and key behind "Then" and refuses a warning without them; it checks the lines after a wrong key, the four reasons from their words, and that every arrow belongs to the move the line will tell of and points the same way. Its own test spoils each of these in six songs and wants every one found; each reason said as any of the other three is a fault. `tools/notation-test/move-arrows.js` draws every song at the size of an 11-inch iPad, upright, sideways and at one-third width, and puts up every arrow: none touches a number, chord name, note or tie, or the other hand's arrow, and the note or number nearest to each is one of its own. (The app draws no slurs.) Where there is no such place the arrow is left out: 23 of 15,346 upright and sideways, 279 of 7,673 at one-third width, where a bar can be squeezed until its notes touch. An arrow planted on a tie is found, and so is one beside a neighbour's number, as the first cloud pictures had it in the narrow window.

Also mended after looking at those pictures: in a narrow window with large text the words behind "Then" were cut ("1 whi…"; they were before this part too). There the whole sentence now runs on over two lines, drawn smaller where it must be, with "Then" underlined in dashes. No picture of that yet.

### Left out on purpose

- **Hints that fade by themselves outside a lesson.** The settings keep their meaning, and The app leads already takes the hints away bar by bar as a lesson goes well.
- **A ghost of the whole hand at its next place.** It would lie over the hand that plays now.
- **Arrows for a stride** (bass and chord in turn), where there would be one at every note.
- **An early warning for the small shifts** that the level rules do not call a move.

### What is still a guess

That the dashed arrow explains itself; the Hands menu says what it means in one line. That one step early is the right moment for the words. That "stay." alone is enough for somebody in their first weeks. The limits for "there is time here": the 0.3 seconds, the half note and the three white keys are ours. The size of it all as seen from the bench.
