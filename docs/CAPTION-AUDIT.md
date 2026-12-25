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

Rules 2 to 4 and 8, and the settled lines, were changed on 25 December 2026: the dot and the lit key show the note due now, so a line that names another finger on another key, however true, sends that finger there (found by reading 40 lines by eye).

1. **Now first.** For a hand that plays now, the line is about the notes due now, from its first word. "Next:" is gone.
2. **Which fingers it may name.** While the hand has notes due: only fingers that play now, on the keys they play. One note, one finger; a chord, its lowest and highest finger. One exception, where the player puts the hand down (before Start, on a passage's first notes while the music waits, and after going back): both ends of the whole hand, and the finger that begins when that is neither: "thumb (1) on C, little finger (5) on G. Start with finger 3 on E." Where that does not fit, "on E" goes first; in the tightest room (a narrow window with large text) only "Start with finger 3 on E." is left. While the hand waits, and in time, where one line holds for a whole place, also a finger that plays that key later or earlier in the same stay, if the picture shows it there, or a resting thumb in a true five-finger position (the fingers that play lie one white key apart, and they and the picture put the thumb on the same key). Never a key that another finger plays now, never a finger that plays another key now.
3. **Distances.** Said when a new place begins. Compare the last stay with the new one: "move 3 white keys to the right" only if a finger with a key in both (a resting thumb under rule 2 counts) goes from a white key to a white key exactly that far, and every other finger with a key in both goes the same, within half a key to or from a black one. The finger named plays now, and the distance is true of it too: from the key it had, or from the one the picture just showed it at rest on; if of none, the number is left out. If all go the same way but not equally far, or no finger is in both and the way is clear: "move to the right, thumb (1) on D". But without a number the way is left out when the notes themselves go the other way (Mars, bar 10, D down to D♭ while the hand goes to the right): "finger 2 on D♭." Otherwise the position. White keys and an octave only, and beyond an octave no number: "move far to the right". "4 keys", which counts the black ones too, is dropped.
4. **"Stay"** only inside a stay, from its second notes on. At a hand's first notes in a passage, after going back, at the start of a new round, or after a rest of a bar or more, the position is said, not "stay". When a new stay begins inside the same place (the hand only opens or closes), the line names the fingers that play: "thumb (1) on A, little finger (5) on C."
5. **Thumb under and crossing over** only from one single note to the next: the note before is played by 2, 3 or 4 (for a crossing over, by the thumb), the new one alone in its hand, up to a major third away, the right way, with no rest between. A melody note over a held chord counts as single if the finger it passes is the outer one.
6. **Small shifts.** The rules by level stay (`HandPlaces.Rules`), but they look at the true distance of rule 3, and a shift that is not called a move is said as a position: "thumb (1) on F, little finger (5) on D." It is never left out and never replaced by what comes next.
7. **"Then".** Added only to a "stay" line, only when the hand's change is on the very next notes of the passage. It says how the hand will go, not where each finger lands: "Right hand: stay. Then move 3 white keys to the left." / "Then pass the thumb (1) under." / "Then cross finger 2 over the thumb." The keys are named when it is time. "Then" keeps the dashed outline that "Next:" has.
8. **A stride** (level 6: "jump between bass and chord, thumb (1) on C") must be true on both sides: it does not put the thumb on C while the bass is due. In Wait for me it names a finger that plays: "jump between bass and chord, little finger (5) on G.", then "jump between bass and chord, thumb (1) on E." In time one line holds for both sides: "jump between bass and chord (chord: thumb (1) on C)".
9. **In time, and while listening**, a hand's line changes once for each place of the hand, not for each note, naming both ends of the hand or a finger that plays while it is up, and no wording is up for less than about a second at the speed chosen. So "move …" is used only when there is a second to read it, else the position, which stays true for the whole place; "Then …" the same. Where a hand stays less than a second in one place after another, one steady line says so and points to the finger numbers: "Right hand: quick moves here, follow the finger numbers." (They are on the keys only with drawn hands; otherwise on the music.) Wait for me has no clock and changes with every step.
10. **Nothing left to play:** the line is empty, its room stays, and the music does not move.
11. **A hand that does not play now** (the other one does): before its first notes, its position, to get ready; later "stay", with "Then …" under rule 7.
12. **Notes without finger numbers** (an imported file, a chord wider than a hand): keys, not fingers.
13. **One answer everywhere.** Full sentences, short symbols, the marks over the keys, VoiceOver, the hint strip's hand line (`FingeringTips`) and the finger number check read one value. The marks over the keys show where the hand is now, and no longer the next place instead of it.
14. **Fits the line:** 65 characters or fewer, as now, in every song; the finger that begins (rule 2) is a second sentence on top of that.

Settled lines, which the draft already gives and the tests should hold word for word:

- the clip, as in Part 1;
- the owner's own example of December ("keep your left hand with your first finger on C … now shift your left hand 2 spots to the right with your first finger on E"), as a made-up line C D E C (1 2 3 1), E F G (1 2 3): "stay. Then move 2 white keys to the right." → "move 2 white keys to the right, thumb (1) on E." → "stay, finger 2 on F.";
- Auld Lang Syne, bars 1 to 2, right hand, G (3), F (1), G (2): "stay. Then move 1 white key to the right." → "move 1 white key to the right, thumb (1) on F." → "stay, finger 2 on G." But at its start, C (1) and then three times F (2), today's "move 2 white keys to the right, thumb (1) on E" on the third F is wrong: finger 2 stays on F and only the thumb closes in. It reads "finger 2 on F.";
- Ode to Joy, bars 12 and 13, right hand, D (2), G (1), E (3), E (3): "stay. Then move 3 white keys to the left." → "move 3 white keys to the left, thumb (1) on G." → "move 3 white keys to the right, finger 3 on E." → "stay, finger 3 on E."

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
