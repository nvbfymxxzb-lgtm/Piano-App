# Fingering: how the app chooses finger numbers and draws the hand

**Automated, and a draft.** No piano teacher has checked these fingerings. The rules below come from published research and teaching material. The checks are automated tests, and the app shows every number as a suggestion.

Finger 1 is the thumb and 5 the little finger, in both hands. In the right hand the thumb is the lowest finger; in the left hand it is the highest.

## What uses these rules

| Part | Where | What it does |
|---|---|---|
| Finger numbers for single notes | `tools/draft_fingerings.py`, run by `tools/build_songs.py` | Writes a finger on every single note of every song (hand-written and converted). |
| Chord fingers | `PianoCore/Sources/PracticeEngine/FingeringRules.swift` | Chooses fingers for a chord, around any fingers the music writes on its notes. `ChordFingers.suggested` works them out once per piece and hand size, and every place reads that table ("One finger number everywhere" below). |
| Hand lines | `PianoCore/Sources/PracticeEngine/HandPlaces.swift`, `HandCaptions.swift` | What each hand does for the notes due now, in words and drawn: "Left hand: thumb (1) on G, little finger (5) on C.", "Right hand: move 3 white keys to the left, thumb (1) on G.", "Right hand: pass the thumb (1) under to F." See "The hand-position hints" below. |
| Fingering tips | `PianoCore/Sources/Curriculum/FingeringTips.swift` | One line per measure in the hint box: the hand lines' changes (moves, thumb passes, crossings), and a chord's fingers the first time it comes. |
| Lesson | `tools/build_lessons.py`, lesson p2.5 "Choosing fingers" | Seven rules behind the numbers, each tied to a song. Lesson p3.2 gives the left-hand fingers for inversions. |
| Tests | `FingerNumbersAgreeTests`, `HeldKeysTests`, `FingeringRulesTests`, `FingeringTipsTests`, `FingeringLockTests`, `TeacherAuditTests`; `tools/test_draft_fingerings.py` | Every place shows the same number for every note, no song gets more numbers that do not go with a held key, the hard rules on every song, the chord table in every key, the tips, the lock on the finger numbers, and the search checked against trying every fingering. |

The generator and the app share one span table. A test reads the table from the Python file and checks it against the Swift one.

## One finger number everywhere

A finger number shows on the music, on the key and the drawn hand, in the hint sentences, in the hint strip, in the hard parts' drills, and on the few bars drawn for Today's lesson, for a rhythm to tap and for one hand change (`SongEntry.numberedScore`). Since 24 December 2026 they all read one source, so they cannot differ:

1. the finger written in the song (`tools/draft_fingerings.py`, or a recorded override), otherwise
2. the chord finger from `ChordFingers.suggested(for:size:)`: one table per piece and hand size, by note, worked out over the whole piece while a passage is prepared. A passage that starts part way, one hand alone and an easier version look their notes up in the same table, so they cannot differ from the whole piece. The same chord with the same written fingers is always fingered the same way.

A note with neither has no number in any place: the learner sees the key's letter alone. The drawn hand no longer lends a chord note the finger that happens to be over its key.

`swift run pianotool finger-numbers [song-id] [-v]` compares the places for every note of every song and warm-up, both hand sizes, both hands and each alone, reading the music's number back from the page's own file (`FingerNumbersCheck`). `FingerNumbersAgreeTests` fails on any difference and holds the list of notes with no number, by name, with the reason. It also checks every practice step's passage, the easier versions, the drills, the lesson patterns and sight reading.

The page then has to draw the numbers in the order of the notes. A stack of them is read from the top like the notes under it, but the music library put a second voice's numbers after the first's (The Easy Winners bar 51 read 5 1 2 for 5 2 1). `stackFingersByKey` in `notation.js` orders each stack by key, and the music display test checks every stack of every song.

One exception, on purpose: a file the learner imports is drawn as it came, without the app's suggestions, while the keyboard still suggests fingers for it.

## Sources

The owner's research guide (December 2026, corrected 6 December 2026) was the starting point. It recommends Parncutt et al.'s ergonomic model, standard scale, arpeggio and chord tables, a level policy, and hypotheses for the open questions in `docs/TEACHER-AUDIT.md`. Each part was checked against the sources below before it went into the app. The corrected guide replaces the first one. The first version's arpeggio chart (its Part 3.3) was never used here; the app has no arpeggio fingering data. The guide's Part 6 answers are treated as hypotheses to try at a keyboard (see "The guide's hypotheses" below).

| Source | What was used | Read in full? |
|---|---|---|
| R. Parncutt, J. Sloboda, E. Clarke, M. Raekallio, P. Desain, "An Ergonomic Model of Keyboard Fingering for Melodic Fragments", *Music Perception* 14(4), 1997 ([PDF](https://static.uni-graz.at/fileadmin/_Persoenliche_Webseite/parncutt_richard/Pdfs/PaSlClRaDe97_FingeringModel.pdf)) | The span table (Table A) and the twelve rules. The paper tested the model against fingerings written by pianists. | Yes |
| D. Herremans, K. Sörensen, M. Balliauw, papers on piano fingering by local search ([preprint](https://dorienherremans.com/sites/default/files/ITOR_VNS_APF_preprint.pdf)) | Confirms the rules and the table. Their version has a wider table for large hands and extends the rules to chords. Not used: the app's student is an adult with an ordinary hand. | Preprint |
| C. Jacobs, refinements to the Parncutt model, *Music Perception* 18(4), 2001 ([abstract](https://acnpsearch.tweb-dev.unibo.it/singlejournalindex/82968845)) | Reports a better match with pianists after changing some rules. | Abstract only. The details were not available, so they are not used. |
| E. Nakamura, N. Ono, S. Sagayama, merged-output HMM for both hands, ISMIR 2014 ([PDF](https://eita-nakamura.github.io/articles/Nakamura_etal_MergedOutputHMMForPianoFingering_ISMIR2014.pdf)); E. Nakamura et al., the PIG dataset of pianists' fingerings ([arXiv:1904.10237](https://arxiv.org/abs/1904.10237)) | A statistical method learned from real pianists' fingerings. A possible later check of the rules. Not used yet. | Abstracts |
| Teaching pages on chord inversions: [Pianote](https://www.pianote.com/blog/?p=1264), [Piano With Jonny](https://pianowithjonny.com/piano-lessons/top-piano-chord-inversion-exercise/), [MuseScore](https://musescore.com/articles/all-about-piano/chapter/chapter-12-more-chords-and-inversions) | The usual fingers for triads and their inversions, to check the chord model. | Yes |
| [Skoove, Für Elise tutorial](https://www.skoove.com/blog/fur-elise-piano-tutorial) | A printed teaching fingering for the opening of Für Elise. | Yes |

The guide also cites C.P.E. Bach, Neuhaus, Chopin's teaching, Cortot, Banowetz, Verbalis, Fitch and others for the principles. Those principles (long fingers on black keys, the thumb as pivot, few hand moves, the same notes on the same fingers, the music first) agree with the twelve rules and are what lesson p2.5 teaches.

## The single-note generator

For each line of single notes, the generator finds the fingering with the lowest cost. The search is exact: it remembers the fingers on the previous two notes, so the rules that look at three notes in a row (4, 5 and 7) are scored exactly. This is how the paper's own program works (its Figure 6). `tools/test_draft_fingerings.py` checks it against trying every fingering of short fragments of up to 8 notes, at every level and in both hands. The search must find the same lowest cost. A search that remembered only the previous finger fails that check. The cloud build runs it.

The cost comes from the twelve rules of Parncutt et al.:

1. **Stretch:** two fingers further apart than is comfortable.
2. **Small span** and 3. **large span:** closer or further apart than relaxed.
4. **Position-change count** and 5. **position-change size:** over three notes, the first and third are further apart (or closer) than comfortable for their fingers. A full change (2 points) needs the thumb on the middle note, the middle note between the other two, and the outer notes beyond the practical span. Any other change is a half change (1 point). The size is the number of semitones outside the comfortable span.
6. **Weak finger:** fingers 4 and 5.
7. **3-4-5:** fingers 3, 4 and 5 in a row.
8. **3 to 4:** finger 3 followed by 4.
9. **4 on black:** finger 4 on a black key next to 3 on a white key.
10. **Thumb on black.**
11. **5 on black.**
12. **Thumb passing:** the thumb passes under, or a finger crosses over it.

The table gives, for each pair of fingers, how far apart their notes can be: relaxed, comfortable and the practical limit. Two fingers are never asked to reach beyond the practical limit. Beyond it the hand has to move.

The app adds these rules on top:

- **Five-finger positions.** Staying in one place costs nothing. Moving the hand costs something, and costs less on a long note, after a rest or at a leap of a fourth or more. So the hand moves where there is time to move.
- **Leaps.** For a leap of a fifth or more, the whole hand moves. The span between the two fingers does not matter then. The hand still travels no further than it must: leaping down to a low bass note, the left hand lands on finger 5, not the thumb, unless the notes after it need the thumb there.
- **A bass note under a chord.** When the left hand plays a bass note and then a chord above it (a waltz, stride or Gymnopédie bass), the bass note takes finger 5 and the hand moves in toward the chord. Between that bass note and the next note of the bass line the hand has left to play the chord, so no rule links the two: the next bass note can take finger 5 again. A chord in another voice of the same hand counts too.
- **One finger on two different notes** only when the hand has time to move (a rest or a long note before it) and the notes are more than a step apart.
- **Crossings.** The thumb passes under (rule 12). From level 4 a longer finger may also cross over a shorter one on a step (3 over 4, 4 over 5, 3 over 2), never a shorter one over a longer (5 over 4, 2 over 3).
- **Notes struck together in two voices** (24 December 2026). A note of a line that is struck with other notes of the same hand is part of a chord, so each finger on it also costs what it does to that chord, by the chord rule below. A line whose own best fingers suit its chords, and the keys the other voices hold, stays as it is; one that does not is fingered again, close to what it was, only near the places concerned. Before, each voice was fingered as if it were alone, and the numbers were taken off where the two could not be played together.
- **Held keys** (24 December 2026). While a key is down in one voice, ties joined, the hand's other voices have the fingers that go with it: another finger, on its own side, within practical reach. A finger that no hand can have there (the same one, or crossed) costs 32, one that is only too wide apart 16, since the pedal can hold a key on. Passing a finger over the thumb is for runs, not while the thumb's key is held. A chord in another voice needs fingers left for it too.
  - **All the voices of a hand are fingered together:** each is fitted to the fingers the others have, first voice to last and last to first, until nothing changes; then each clash that is left is tried from both its notes, with every finger. The cheapest hand found is kept. Unlike the search along one line, this one does not try everything: on 150 random hands of a held key and four notes it found the cheapest fingering 144 times.
  - **Letting go.** A key the hand cannot hold because it has to strike another more than a tenth away is let go of there (the pedal holds it); if a run of notes leads there, from the first of them out of reach of fingers 2 to 5. Such a key is best left with the outer finger, like a bass note.
  - **A line that waits.** When the hand has played other keys at two moments or more since a note was over, or has let go of it and leaps a fifth or more, no rule links that note to the next one of its line.
  - One note struck while a tie holds the rest of its chord is a note of the line and gets a finger.
- **The same notes get the same fingers.** After the search, a repeated cell (2 to 4 notes) or a repeated passage (6 notes or more) takes the fingers of its first appearance, if that costs little.

### Level policy

| | Levels 1–3 | Level 4 and up |
|---|---|---|
| Repeated note | Always the same finger | A change is allowed, at a cost |
| Thumb on a black key | Never | Allowed, at the paper's cost |
| Thumb crossings | Fewer (higher cost) | Paper's cost |
| Weak fingers, 3-4 | Half the paper's cost, so C D E F G is 1 2 3 4 5 | Paper's cost |
| Moving the hand | Costs more, especially in a run of short notes | Paper's cost |
| Stretches | Twice the cost: move rather than stretch | Paper's cost |
| A longer finger crossing over a shorter one on a step | Never | Allowed, at a cost |

### Hard rules (tested on every song)

`FingeringRulesTests.testEverySongFollowsTheHardFingeringRules` checks every single note of all songs:

1. Levels 1–3: no thumb on a black key.
2. Levels 1–3: a repeated note keeps its finger.
3. One finger never plays two notes a step apart.
4. Two fingers are never asked to play an interval beyond the table's practical limit, unless the interval is a fifth or more (the hand moves) or, from level 4, a longer finger crosses over a shorter one on a step.

Two notes with a left-hand chord between them, struck after a bass note (the bass rule above), are not checked as a pair: the hand left to play the chord. Nor are two notes of a line that waited while the hand played other keys at two moments or more. `testBassNotesUnderChordsTakeTheOuterFinger` checks that bass notes under chords take finger 5 or 4: 433 of 465 do, and most of the rest are black keys taken by finger 3. A note over a lower key that is still held is not the bass.

All songs pass.

## Chord fingers

The draft fingering writes no fingers on chords of one voice. Since December 9 the music shows the chord fingers below on every chord the score leaves unfingered (notes one hand strikes together, two or more keys), the same ones the drawn hand uses at the chosen hand size (`ChordFingers` in PracticeEngine; converted pieces get them added to their own file by `MusicXMLMarks`). They are shown, not stored, so the fingering lock does not hold them, and they turn off with the hand guide like the other draft fingers. `FingeringRules` tries every way of putting the chord's notes on different fingers, in order, and keeps the cheapest. The cost uses the same table: every pair of fingers must be within reach, a stretch costs, neighbouring fingers outside their relaxed span cost, finger 4 and the thumb on a black key cost a little, and the fingers should be spread like the keys.

That gives the usual fingers in all twelve keys (tested):

| Chord | Right hand | Left hand |
|---|---|---|
| Triad, root position | 1 3 5 | 5 3 1 |
| Triad, first inversion | 1 2 5 | 5 3 1 |
| Triad, second inversion | 1 3 5 | 5 2 1 |
| Seventh chord, root position | 1 2 3 5 | 5 3 2 1 |
| Seventh chord, first inversion | 1 2 4 5 | 5 3 2 1 |
| Seventh chord, second inversion | 1 2 3 5 | 5 3 2 1 |
| Seventh chord, third inversion | 1 2 4 5 | 5 4 2 1 |
| Octave, open fifth | 1 5 | 5 1 |

The rule tries, in this order (`FingeringRules.fingers`):

1. **In reach** at the chosen hand size, keeping the fingers written on the chord's notes.
2. **In reach of an average hand**, for a chord too wide for the smaller hand setting.
3. **Rolled:** only neighbouring notes have to be in reach of each other, as the hand opens along the chord (Clair de Lune, bars 26 and 72, left hand 5 3 2 1; The Easy Winners, bars 51 and 67, right hand 1 2 5).
4. **The outer keys alone**, 1 and 5. The keys between get no number: a thumb on two keys, a jump, or a note for the other hand is a teacher's choice.

A fingering the drawn hand could not hold (more than three white keys from thumb to index finger, or two between other neighbours) costs 5.5 more, or three quarters of that when only the thumb and index finger are less than a white key too far apart. Of fingerings within 1.0 of the cheapest, one there is a picture of a hand for wins, so a near tie never costs the learner the drawing.

Four notes in the library have no number (questions for a teacher, `docs/TEACHER-AUDIT.md` question 11):

| Piece | Bar | Note | Why |
|---|---|---|---|
| Träumerei | 6 | right A4, in G4 A4 A5 | An octave between fingers 2 and 5. The thumb on G and A together, or G in the left hand |
| Träumerei | 22 | right G4 and D5, in F4 G4 D5 A5 | A tenth with two keys inside, rolled, or shared with the left hand |
| Clair de Lune | 17 | left E♭2, in E♭1 E♭2 B♭2 | An octave and a fifth: a jump, or the pedal holds the low E♭ |

## The hand-position hints

One line per hand above the keys, and the same in symbols. Owner's request, 13 December 2026: "keep your left hand with your first finger on C … now shift your left hand 2 spots to the right with your first finger on E". On 24 December the owner found them "erroneous" and sent a clip; `docs/CAPTION-AUDIT.md` is the plan of the audit and holds the rules. Automated, from the draft finger numbers: no teacher has read them and nobody has checked them at the piano.

**What a line says** (`HandCaptions`, PracticeEngine; one `HandSay` read by the sentence, the symbols, VoiceOver, the hint strip and `FingerNumbersCheck`):

- **It is about the notes due now, from its first word.** What comes next is only added behind "Then", on a line that says "stay", and only when the hand changes on the very next notes: "Right hand: stay. Then 3 white keys to the left, thumb (1) on G." Since 1 January 2027 it says where to (`docs/CAPTION-AUDIT.md`, Part 10).
- **When in doubt it says less:** the fingers that play and their keys.
- **A place** begins where the key under the drawn thumb changes (`HandPlaces`, read from the drawn hands, so words and picture agree: `HandHintAgreesTests`). **A stay** is notes in a row in one place that the hand plays without travelling: each finger has one key, the fingers are in the order of the hand, and no two are further apart than at ease (`FingeringRules.spans`). When a finger needs another key, a new stay begins, also in the same place: the hand has opened or closed.
- **Which fingers it names.** While the hand has notes due, only fingers that play them: the one, or both ends of a chord ("move to the right, finger 3 on E."). A hand that stays is told "stay." alone, and its finger and key only after a wrong key. The dot and the lit key show those keys; a resting thumb on another key, however true, would send the thumb there. Where the player puts the hand down (before Start, on a passage's first notes in Wait for me, after going back), one finger does not show where the rest goes: both ends of the whole hand, and the finger that begins when it is neither, "Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E." While the hand waits for its notes, and in time, the line names both ends of the whole hand: also a finger that plays its key earlier or later in the same stay, if the picture has it there, or a resting thumb in a true five-finger position.
- **A distance** ("move 3 white keys to the right") only when every finger with a key before and after goes just that far, white key to white key, a black one within half a key, and only when it is true of the finger named too: from the key it had, or from the one the picture just showed it at rest on. White keys only, up to an octave ("an octave to the left"); beyond that "move far to the right". If only the way is clear: "move to the right, thumb (1) on D", but not when the notes themselves go the other way. Otherwise the position.
- **"Stay"** only inside a stay, from its second notes on. At a hand's first notes, after going back, and after a rest of a bar or more: the position.
- **"Pass the thumb under", "cross finger 2 over"** only from one single note to the next, a major third or less, the right way, with no rest between. A chord that jumps is a move (The Entertainer, bar 6, left hand).
- **A stride** (level 6 and up) names the side that plays: "Left hand: jump between bass and chord, little finger (5) on G." In time one line holds for both sides, "(chord: thumb (1) on C)", and on the last bass note before another chord it leaves the key out.
- **By level** (`HandPlaces.Rules`): the same move again within 3 seconds of the piece (6 from level 6) is not called a move again. From level 4 a shift of two semitones or less, and a return to a place visited twice in that time, are not either; from level 6 a major third or less. Such a change is said as a position, never left out. The level is the song's `hintLevel`, which is its own level except for the songs that moved on 30 December 2026 and keep the lines of their old level: *Für Elise (complete)* (level 6, lines of 5), *Late Bus Swing* (4, lines, drafted fingers and hard parts of 3), *Uneven Ground* (5, lines of 6) and *Velvet Hour* (2, hard parts of 3). `CaptionTests` and `HardPartsTests` check them.
- **In time and in Listen** a hand's line changes with its place, not with each note; it names both ends of the hand, or a finger that plays while it is up; and no wording is up for less than a second at the speed chosen. Where the hand changes place faster than that: "Left hand: quick moves here, follow the finger numbers."
- **A hand with nothing left to play** has an empty line. Its room stays, so the music does not move. Learn it by heart uses the same room in a hidden bar, and passes no next notes when they are hidden (`nextAtUs` nil): then no line says "Then".
- **Notes with no finger number** are named by their keys.

**On the keys:** a bar in the hand's colour over the keys of the place the hand is in now, and a "1" on the thumb's key. While a line says "Then", the key the hand goes to has a dashed ring with the finger's number, unless that key is asked for now. **In the music** a small dashed arrow (`setMoves` in `notation.js`) stands beside the note of each hand's next move, usually beside its finger number; the browser test `tools/notation-test/move-arrows.js` puts up every pair in every song. **The hint strip** shows a move only where this passage's own line says the same. Not shown with the hand guide Off.

**The checker** (`CaptionCheck`, `CaptionAudit`) reads the words as the learner does and compares them with the notes, their numbers and the drawn hand. It knows nothing of places and stays; the check before it did, and agreed with every mistake. On main it found a fault at 11,470 of the 34,318 moments of all 62 songs in Wait for me (whole, both hands and each alone). Now 0, with 2,674 true distances. `CaptionTests` also spoils every line of six songs in seven ways (another finger, another key, the other way, another distance, "stay" for a move, the next notes' line, the resting thumb): it finds all 12,955. `swift run pianotool captions <song-id> [first bar] [last bar] [left|right] [-in-time=60]` prints every moment with its line; without a song it counts the faults in all songs; `-every` also goes through every stretch of 1, 2 and 4 bars, going back, the next notes hidden, the smaller hand, warm-ups, hard parts, easier versions, lessons and songs from chords. `CaptionTests` keeps every count at 0, the settled lines word for word, and the lines useful (distances, "stay").

### Full sentences (Settings, "Hand hints")

The owner asked for plain sentences, readable from the bench; then (14 December 2026): "make it one of the settings. Either abbreviated text or full text." Settings → Hands → **Hand hints: Full sentences** (the default) or **Short**, the same answer as symbols: [1] C [5] G, "Stay", "Move" with an arrow and the distance, [3] → [1] under. The words are in `PracticeEngine/HandCueSentences.swift`.

- **Fingers** are 1 to 5, 1 = the thumb: "thumb (1)", "finger 3", "little finger (5)"; with a distance "finger 5", or the line would not fit. Same letter an octave apart: "on the A below".
- **Right and left, not up and down.** Every direction is "to the right" (toward higher notes) or "to the left". The owner said it that way ("2 spots to the right"), the arrows show it that way, and at the piano "up" and "down" are ambiguous for a beginner (up the page, up the staff, or up the keyboard).
- **"Then"** has a dashed outline in the hand's colour: not yet. The same dashes stand round the next key and, as an arrow, beside the next move's note in the music (`HandMove`).
- **Why** a hand moves (`HandWhy`): four short reasons from `docs/technique/MOVING-ALONG.md`, in the message line in Wait for me, each once while the screen is open and again after a slip. A gap is asked first: with time before it a move has "There is time here", and "Too far to reach" is said only without one and beyond the span of thumb and little finger. The exact limits, and how often each is said, are in `docs/CAPTION-AUDIT.md`, Part 10.
- **On screen.** One line per hand, left hand first, in title-3 type (headline on a short screen, i.e. sideways). The band under the message keeps a line per hand that plays in the passage for the whole passage. In a narrow window (Split View) or at the large text sizes a sentence may take two lines (two lines are kept for it); text is capped at the first accessibility size there; a sentence that still does not fit is drawn a little smaller, never cut or broken in a word.
- **Fits the line.** "Start with …" is a second sentence: on its own line where a hand has two, else behind the first; where it does not fit, its key is left out, then the line is drawn a little smaller, and in the tightest room (a narrow window with large text) only "Start with finger 3 on E." is left. Every other sentence of every song is 65 characters or fewer (`HandCueSentencesTests`), about 615 points in title-3 semibold measured with Inter, a font a little wider than the iPad's; the line upright on the 11-inch iPad is about 676 points even with the pedal box beside it.
- **Speed.** Every line of a passage is worked out when the passage is prepared; a key press only looks it up. The row is redrawn only when its words change.
- **Tests.** `CaptionTests`, `HandPlacesTests`, `HandCueSentencesTests`, `HandHintAgreesTests`, `FingeringTipsTests`.

## The drawn hands

In Drawn hands, the practice screen uses `PracticeHands` and `DrawnKeyboard`. Grading does not depend on any of this. Every key shows the note's own number or the chord suggestion the music shows ("One finger number everywhere" above); a letter alone marks the hand's key where there is neither. Each check and what is left: [finger numbers, checked](design/hands-study/fingering-review.md).

The [approved poses and asset sources](design/hands-study/jointed/) use a jointed hand with fixed bone lengths. The app scales the entire rendered hand with the white keys. The lookup in `PracticeEngine/HandPoses` uses a white or black thumb key, five offsets from the thumb in half white keys (`x` for an idle finger), then L or R. `index.json` gives the image rectangle and five projected pad centres in white keys. The images are sampled at 32 pixels per white key. Left and right are separate renders with coloured cuffs. Only the artwork is precomputed. The numbers and key highlights are placed on the actual keyboard as the music changes.

**Both hands are always drawn** (28 December 2026, after the owner's clip of Three Keys to the Beach, "the hands keep disappearing"; Last Stool at the Counter did the same). Two things had hidden them. The 504 pictures were made for the songs of early December, so a later song's new hand shape had none; and one rule hid both hands whenever one had no picture, did not fit the keys' depth, or the two pictures' frames touched. Measured on main over the 69 songs' 13,561 moments (average hand, both parts, sideways iPad): a hand was missing in 1,078 of them, in 26 songs, up to 46% of a song. Now none is (`PracticeHandsTests` fails if one ever is, over every song and warm-up, hand size and part):

- **New pictures.** `tools/hand-pictures/bend.py` makes one from the nearest first picture by turning the finger that is off its key at its knuckle. `tools/hand-pictures/pictures.txt` lists them (85, each looked at by an agent, not by a pianist); `index.json` marks them `added`. Six of them take the place of a first picture whose fingers could not all be on their keys (a seventh part, `_2`, in the name). They do not change which fingers are chosen (`hasPicture` counts the first ones only).
- **No picture of its own:** the nearest one is drawn, and the number is on the right key all the same. In the songs a finger then lies beside its key at 11 moments, reaches no hand makes easily. A song made from chords or imported can bring others.
- **Depth.** A finger on a white key may lie between the black keys when the hand also plays black ones.
- **Hands over one another** are both drawn, the one that plays, or plays more, on top. Where their fingers reach into each other by more than 1.25 white keys the resting hand is drawn faintly behind (76 moments); two playing hands only from 3 white keys.
- The hint words read the fingertips of the picture really drawn.

Hand positions can show each side separately before starting, while paused and while waiting for a note. A current thumb hint supplies the same anchor as the picture. A second finger is omitted from the hint if it would contradict the picture. Next still describes a future move. The geometry sweep lives in `PracticeHandsTests`.

### Previous outline renderer

The following measurements describe the earlier design. The command-line SVG previews and their geometry tests still use it as a reference. The practice screen no longer builds these outlines.

Rebuilt on 10 December 2026 at the owner's request: in a screenshot the right thumb "looked like an index finger. Not normal", and the owner asked for the fingers and proportions to be redone from research, in poses a human hand can make. The shapes come from `PracticeEngine/HandPicture.swift`; the app (`Practice/KeyboardView.swift`) and `swift run pianotool hand-svg out.svg 37 130` draw the same shapes.

**The hand** (`HandPicture.Anatomy`, millimetres, drawn at 0.95 of the figures below, between women's and men's averages):

- Lengths from the knuckle to the tip, straight: thumb 59, index 80, middle 87, ring 81, little 69. These are measured lengths from the finger's crease (49.5, 63.9, 70.7, 65.5, 53.3) plus the knuckle behind the crease. The thumb is about three quarters of the index finger.
- Widths from above where the digit leaves the hand, at its first joint and at the tip. The thumb is about a quarter thicker round than the index finger (19.7 against 15.4 mm across the last joint). It plays lying on its side, though, so from above it looks only a little wider than the index: 22, 19.5 and 18 mm against 19, 16.5 and 15.
- Joints along each finger in the measured proportions of its three segments (about 2.6 : 1.3 : 1), not the golden ratio sometimes claimed.
- Knuckles 20.5 mm apart (a hand about 82 mm across), in a gentle arch with the middle knuckle furthest forward.
- The thumb has its long bone, 46 mm, from the wrist inside the ball of the thumb to the thumb's knuckle; past the knuckle it has two segments.

**What a hand can do** (`HandPicture.Limits`):

- Each finger swings sideways at its knuckle up to 22 to 34 degrees.
- Neighbours spread at most 28 (index and middle), 26 (middle and ring) and 34 degrees (ring and little). They may lean together up to 18 degrees, as curled fingers do.
- A finger seen from above is 40% (well curled) to 100% (flat) of its length.
- The thumb is 72% to 100% of its length (55% to 95% passing under). Its long bone swings 12 to 62 degrees out from the palm, and past its knuckle it bends in up to 55 degrees.
- The whole hand turns up to 16 degrees and the knuckles spread from 92% to 115% of their spacing.

The measured active spreads are about 20 to 30 degrees a pair. The spread limits are a little wider, so the positions pianists hold in ordinary playing (a third between neighbouring fingers, a sixth from index to little finger) are in reach; a teacher should check them. A pose counts as one a hand cannot make when it goes past a limit by more than a small step (4 degrees, or 5% of a length), since hands vary.

**How a pose is found:** the fingertips are on their keys (fingers 2 to 5 at set depths). A hand that plays only white keys stays on their wide part, in front of the black keys; a hand that also plays a black key moves in toward the fallboard, its white-key fingers between the black keys (13 December 2026, from the uploaded model below; before, every hand was drawn moved in). The thumb plays near the front of its key, its tip where it reaches. The whole hand moves, turns and spreads its knuckles to suit them (`Body.solve`, a small search: in an unoptimised build on Linux about 0.65 ms a hand on average and 2.2 ms at most. The app works out every hand a passage will need on another thread as soon as the keyboard's size is known, `HandPictureCache`, so a run only looks them up). Every finger keeps its length: it reaches its key by curling or straightening, never by growing.

**Fingers that play nothing** (11 December 2026, UX plan 7.2): a finger with no note at that moment rests evenly between the playing fingers on either side (`HandShape.make`), at the white keys' depth even where its place falls on a black key's (`resting` in `HandPicture`). Since 13 December these places no longer strain the hand: an idle finger draws the hand toward its place as a playing finger does, but no limit counts against it, and it is drawn pointing at its place at a length a finger can have, so idle fingers stay evenly spaced and in order (`Body.restingTips`). An idle thumb that cannot reach its place relaxes to its natural angle, but never past the index finger. When the playing fingers alone ask more than a hand can do held still, the hand is placed as before, unless that strains it more (Clair de Lune's left hand, bar 1, with 2 and 5 a semitone apart; `testIdleFingersAreNotSqueezedWhenThePlayingOnesStrain`). Before, it was moved to the nearest white key, and in a stretch that left the hand splayed: in The Entertainer's first octave (thumb on D5, little finger on D6) fingers 2, 3 and 4 went to F, A and B, so 3 and 4 touched; seen from above they fanned out about 28, 3 and 25 degrees from their neighbours. On 11 December about 20, 22 and 16 degrees; since 13 December about 24, 25 and 16, the hand further out on the white keys. A finger outside the playing ones still sits one white key further on.

**Room for the fingers between** (13 December 2026): a hand position keeps two fingers together only if there is at least a semitone (half a white key) for each step between them (`HandShape.minStep`); otherwise the note starts a new position. Before, the drawing could pair notes from different moments that no hand holds at once, such as 3 on C♯ and 5 on D in Gravel Road, and the finger between was squeezed onto the same key: 69 of the 2,817 hand shapes in the songs had fingers stacked under half a key apart (Clair de Lune, Für Elise bar 65, The Entertainer bars 43–44 and others). Now none. `HandDrawingAuditTests` checks every shape of every song: no fingers stacked or crossed, every playing fingertip on its key, idle fingers evenly spaced, fewer than 20 shapes past a hand's reach (13 now; 82 before on the same check). Across the songs 1,166 of the 2,817 different hand shapes change, all of them from uneven to even spacing; a position where every finger plays, or where the even places are already white keys (such as Ode to Joy's five-finger position), is drawn as before. See it with `swift run pianotool hand-svg-song out.svg the-entertainer 1 2 37 130` (one row per change of hand in those bars).

The thumb points a little in toward the fingers (15 degrees is its natural lean), its nail on its outer side. Teachers describe it as playing on the side of its tip, with the thumbnails of the two hands facing each other. It is drawn as one shape with the hand, except when it passes under the hand (a scale), when the palm's edge shows over it.

**The thumb's joint** (13 December 2026; the owner: the left thumb "doesn't look like a real thumb because of the articulation"): the thumb is drawn as one outline bent at its joint (`HandPicture.thumb`). Its first segment leaves the ball of the thumb angled out from the palm, the joint shows on its outer side, and the last segment turns in to the key, with a broad round tip and the nail seen from the side; the palm's edge follows the first segment, so the ball of the thumb shows. Passing under the hand it stays nearly straight. Before, it was two straight pieces with a crease between them, and from above it read like a sixth finger. Both hands have the new thumb. At the same time the search that places a hand now tries its moves in the hand's own directions, mirrored for the left hand. It used to try them in screen directions for both hands, so for about one left-hand shape in twenty it settled on a pose a few points away from the mirrored right hand (99 of the songs' 2,011 different shapes were more than 2 points off at the app's key size). Now every left hand is the right hand mirrored. The right hand's poses are unchanged.

**The two hands side by side** (13 December 2026; the owner: in Chopin's Prelude in E minor the drawn hands lay on top of each other, so it was not clear which hand plays which key). Measured first with `pianotool hand-overlap`, which draws both hands at every moment a note starts in every song and samples their outlines every point (`HandOverlap`): on main 777 of 10,376 such moments overlapped, 12 more touched. By cause: 325 the hand positions (a hand's idle fingers filled in on the other hand's keys, or a key the hand played bars earlier still drawn, as the right thumb's B3 under the left hand in Chopin), 220 a key from a note at another time drawn where the other hand plays now, 184 the drawing (two thumbs a key or two apart, each with the ball of the thumb bulging toward the other), 15 notes a key or so apart, 33 the music itself (the hands share a key or cross). Now:
- Both hands are worked out together (`HandShape.pair`). A note sounding now is always kept. Any other note is kept only if it is at least a white key from the other hand's notes, on its own side; otherwise that finger plays nothing here. Idle fingers on the thumb side are filled in only up to that line: they close up to their neighbour (never under half a key), and an idle thumb with no room tucks under the hand (`HandShape.tuck`), drawn curled under the palm.
- A hand that plays nothing now and would lie on the other hand's keys waits beside it, moved away by whole white keys, all its fingers idle; a hand whose remembered notes are all under the other hand is shown at its next position instead (Für Elise, bar 15, where the E and D sharp pass between the hands).
- When the hands are within three white keys, each picture gets the line halfway between them (`HandShape.room`). The pose search keeps the thumb, the ball of the thumb and the palm on its own side (it turns the hand a little and tucks the thumb in, gentler than a hand's limits, so it never strains for it), and any edge still over the line is held to it, 1.5 points from it, so the hands meet as hands side by side touch.
- Result: 34 of the 10,376 moments still overlap, none touch. All 34 are where the music puts the hands on the same keys: the notes the two hands play at that moment cross (Träumerei and Clair de Lune, as their editions write them), share a key (Gymnopédie No. 1, both hands holding F sharp), lie under a white key apart, or leave the idle fingers between them no room (Clair de Lune's interlocked opening). There the left hand is drawn over the right, as before. `HandOverlapAuditTests` fails on any other overlap, or any point closer than 1.5 points, at two keyboard sizes, and if those moments pass 40. The other audits are unchanged: 0 stacked, crossed, off-key or unevenly spaced; the same 13 positions past a hand's reach as before.
- Fewer redraws (14 December 2026, after the speed check of PR #74 showed Clair de Lune with 15 stutters against main's 8): a hand that has not moved keeps its line while it still clears the other hand's, and a hand that moved takes the still hand's line when its own fingers clear it, so a hand is not drawn again only because the other hand moved. In Clair de Lune (whole) the hands change picture 698 times in a run, against 789 before this and 551 on main before PR #74 (the rest are hands whose fingers change: keys from other notes no longer drawn under the other hand, and the asked-key suggestions below).
- Cost: a picture with the other hand near takes about 0.27 ms against 0.17 ms (release build, the cloud machine's speed varies); 1,025 of the songs' 3,483 pictures have one. The pictures are still worked out ahead, off the main thread. Working out a passage's hand positions takes about 13% longer (The Entertainer, whole, 90 to 102 ms in a debug build), once when the passage opens.

**Every asked key under a drawn finger** (14 December 2026; the owner, in the A minor warm-up before Für Elise: the left hand was asked for keys while the drawn left hand was somewhere else). Checked at every moment notes start, in every song and every warm-up (`HandOnAskedKeysTests`): each note a hand is asked for must have one of that hand's drawn fingers on it. On main 748 of 16,332 such moments missed: 245 the warm-ups' left-hand bass notes, which had no finger number, so the drawn left hand stayed where the scale ended (or, right-hand-only warm-ups, was not drawn); most others chords fingered only in part, or split across two hand positions. Now:
- The warm-up's bass notes are written with finger 5 (`TheoryScores.chords`).
- A single note with no finger number, in a hand that has finger numbers or chords elsewhere in the passage, gets the finger already over that key, or the next finger out, one per white key (`HandShape.suggestedFinger`). In a passage with no finger numbers at all there is nothing to guess from, and no hand is drawn, as before.
- A chord the music fingers only in part, or whose usual chord fingers one hand cannot hold at once, gets the fingers a hand can hold that keep the music's, matched to the keys' distances (`HandShape.chordFingers`); a chord no hand can hold gets its outer fingers on its outer notes.
- A chord moves the hand as one: if one note does not fit the position so far, the whole chord starts the next position. It used to split, and the notes placed first were left out of the drawing.
- Result: 16,244 of 16,244 moments. 88 more are left out of the check because one average hand cannot hold their keys at once with the music's finger numbers (Clair de Lune 32, Solace 14, Träumerei 11, The Easy Winners 10, Morning Prayer 8, Rondo alla Turca 7, Glückes genug 4, The Entertainer 2): for the teacher's check of those fingerings. The test fails above 90.

**No fingers bunched by a key from another moment** (14 December 2026; the owner: in Minuet in G the left hand, holding B with finger 2, had fingers 5, 4 and 3 squeezed together, leaving C4 uncovered, though the hand had not moved). The chord G B D before it has no fingers written; the app suggests 5 3 1. The next notes, A with 3, B with 2 and C with 1, were counted in the same hand position (a hand can squeeze to two fingers a semitone apart), so the drawing still kept finger 5 on the chord's G and the thumb on its D: finger 4 was squeezed over G sharp and the thumb stretched past C. Now:
- A note starts a new hand position when, against a finger an earlier note placed, its keys are closer than 1.25 semitones a finger step and either finger is the app's suggestion. Fingers the music writes that close stay one position (Greensleeves: 2 on B, then 4 on C, finger 3 tucked).
- In the drawing, a key from another moment (not sounding now) that would squeeze the hand the same way is left out unless the music writes both fingers; that finger rests in its place instead (`HandShape.squeezes`).
- The Minuet's left hand now lies F G A B C, one finger to a key, with 3 on A, 2 on B and 1 on C.
- `HandEvenFingersTests` checks every moment of every song and warm-up: a finger that plays nothing, between two fingers on keys, has at least 1.25 semitones a finger step, unless both those keys sound then, both fingers are written in the music, or the two keys are one chord's. On main before this: 501 of 22,746 hand moments; now none. The other audits are unchanged (overlap 35 moments where the music puts the hands together; every asked key under a drawn finger; 0 stacked, crossed, off-key or uneven; 11 positions past a hand's reach), and the hands change picture no more often in a run (Clair de Lune 695, The Entertainer 1,086).

**Tested** (`HandPictureTests`):

- Every hand position the songs give that an average hand can hold, at two keyboard sizes, is drawn with no strain: 2,220 drawings (13 December 2026). A position counts as one a hand can hold when:
  - neighbouring fingertips are at most a third apart;
  - the thumb is at most an octave from the little finger;
  - the index finger is at most a sixth from the little finger and from the thumb.
- Wider positions (spread chords and arpeggios, which the hand plays by moving) are drawn as the nearest stretch. 22 of the 718 such drawings go past what a hand can do held still (142 of 836 before 13 December 2026); the test fails if that reaches 30.
- A hand on white keys only plays in front of the black keys; with a black key it moves in (`testAHandMovesInOnlyWhenItPlaysABlackKey`). Idle fingers never strain the hand, and stay at their places when it can hold them there (`testRestingFingersNeverStrainTheHand`).
- The thumb is built like a thumb, and bends 15 to 60 degrees at its joint; the left hand is the right hand mirrored, thumb, joint and nail (`testTheThumbBendsAtItsJointAndTheLeftOneIsTheRightOneMirrored`).
- Numbers and tips are on their keys.
- Fingers that play nothing are evenly spaced between the playing ones in every song's hands, and The Entertainer's first octave fans out evenly (`HandRestingFingerTests`).

**Sources read for this** (10 December 2026):

- Finger segment lengths: [PMC4349849](https://pmc.ncbi.nlm.nih.gov/articles/PMC4349849/).
- Joint widths: [PMC5702813](https://pmc.ncbi.nlm.nih.gov/articles/PMC5702813/).
- Hand length and breadth: [PMC9171874](https://pmc.ncbi.nlm.nih.gov/articles/PMC9171874/).
- Finger spread (abduction) ranges: [PMC6436119](https://pmc.ncbi.nlm.nih.gov/articles/PMC6436119/), [PMC4372184](https://pmc.ncbi.nlm.nih.gov/articles/PMC4372184/).
- The thumb against the index finger in length and thickness: [HealthPartners hand study](https://www.healthpartners.com/knowledgeexchange/display/document-rn49223).
- The golden ratio not borne out in finger bones: [Northwestern](https://www.kellogg.northwestern.edu/academics-research/research/detail/2003/the-fibonacci-sequence-relationship-to-the-human-hand).
- Pianists' hand spans (Wagner measured active spans for over 200 pianists): [PASK hand-span studies](https://paskpiano.org/earlier-hand-span-studies/), [measuring hand spans](https://paskpiano.org/measuring-hand-spans).
- The piano hand shape and the thumb: [Piano Basics (Baylor)](https://openbooks.library.baylor.edu/pianobasics/?p=711), [Fundamentals of Piano Practice](https://fundamentals-of-piano-practice.readthedocs.io/chapter1/ch1_topics/III.4.html), [tonebase](https://tonebase.co/piano-blog-posts/how-to-find-your-piano-hand-shape-in-less-than-a-minute), [MuseScore](https://musescore.com/articles/materials/piano/piano-hand-position).

Not checked: a teacher on the poses, or the owner on the real piano.

### Compared with the uploaded 3D hand model (13 December 2026)

The owner uploaded a hand model written for another app (TypeScript, `piano-hand-model.zip`; not added to this repository) and asked which is better. It is a 3D hand: 21 bones, every finger joint bent separately, the thumb rolled onto its pad, wrist bend and turn, a skin mesh; a solver places the hand on the keys and bends each finger toward its key. Run on the same positions (in Node, by the agent, not in the app):

| | Uploaded 3D model | The app's drawn hand |
|---|---|---|
| Fingertips on their keys | Near them: 1.5 to 12 mm off (a white key is 23.5 mm wide; the left-hand C–E–G–C chord missed by half a key) | On them, always; a pose a hand cannot make is reported as strain instead |
| Time per hand | 20 to 90 ms | 0.6 ms on average, 3.3 ms at most (unoptimised build on Linux) |
| Says when a pose is impossible | No (the angles are clamped silently) | Yes, and the tests use it |
| View | 3D, needs a 3D renderer | Flat shapes seen from the bench, already in the app |
| Anatomy | Similar lengths (thumb's long bone 47 mm against 46; fingers within a few millimetres); a narrower sideways swing at each knuckle (9 to 21 degrees against 22 to 34), but a wider hand (knuckles 24 mm apart against 20.5) | Measured sources, listed above |

The app's model is the better one for this app: it puts every finger on its key, is 30 to 150 times faster (the speed budget), and says when a hand cannot do what is asked. Two ideas from the uploaded model were better and are now in the app:

1. **A hand moves in only when it plays a black key.** The uploaded model plays white keys about 20 mm from the front edge, and moves the whole hand in (46 mm) when the position has a black key. The app drew every hand moved in. Now a white-key hand plays about 15 mm further out, in front of the black keys; 455 of the 1,514 different hand shapes in the songs are white keys only.
2. **Fingers that play nothing follow the hand; they do not steer it.** The uploaded model places the hand by the playing fingers, then relaxes the idle ones. The app let an idle finger's place pull the hand as hard as a playing finger, and 142 drawings of wide positions were past a hand's reach because of it; now 22 (with the next change).

Also found while checking every song against main (13 December): hand positions that stacked fingers on one key ("Room for the fingers between", above): 69 shapes on main, none now.

Not taken: the 3D mesh and joint angles (a 3D view is a larger change, with its own speed cost, and the drawing from the bench already shows the fingers), its chord fingering (the app's span table is fuller), its wrist turn for a thumb passing under (the app turns the whole hand), and its knuckle line, where the index knuckle sits a little ahead of the ring finger's (the app has the ring's ahead): no source found either way, so unchanged.

## Where this differs from the owner's guide

| Guide | App | Why |
|---|---|---|
| Left-hand triad, first inversion: 5 4 1 (piano.org) | 5 3 1 | Sources differ. The teaching pages above use 5 3 1, and in the span table 5 4 1 puts a fourth between fingers 1 and 4, narrower than they like. A teacher should decide. |
| Seventh chords (piano.org): right hand third inversion 1 2 3 4; left hand second inversion 5 4 2 1, third inversion 5 4 3 2 | 1 2 4 5; 5 3 2 1; 5 4 2 1 | The app follows the span table, so the drawn hand and the finger numbers use one rule: the wider gap goes between the fingers with more room. A teacher should decide. |
| Levels 1–3: raise the weak-finger rules (6–9) | Lowered, and a five-finger position cost added | With higher weights the model fingered Ode to Joy 2 2 3 5 and The Saints 1 2 3 4. Method books teach the five-finger position: C D E F G is 1 2 3 4 5. The black-key rules (10–12) are raised, as the guide says. |
| Table A as printed (an average adult male hand) | As printed, plus a "Hand size: Smaller" setting | Smaller takes 0.9 times the largest spans and the thumb's reach under the hand (to the nearest semitone, a half rounding down; the smallest spans are kept). It changes chord fingers in the hint box and the drawn hand only. In the songs that is 25 of about 2,400 chords, all wide two-note chords (a tritone with 2 and 5 becomes 1 and 3); close triads are unchanged. The printed finger numbers are generated once for an average hand and do not change; every printed step wider than a smaller hand reaches is already marked as a hand move. `HandSizeTests`. |
| Für Elise: keep the old app's opening, 2 1 on E–D♯ | 5 4 5 4 5, then 2 4 3 1 | No printed source was found for 2 1, which puts the thumb on D♯. Skoove's tutorial uses 4 3 on E–D♯ with the thumb on A. The app's 5 4 also keeps the thumb off D♯. A teacher should choose between 4 3 and 5 4. |

## The guide's hypotheses (Part 6)

The corrected guide calls these hypotheses to try at a keyboard, not rulings. None is built in as a special case: the draft comes from the rules above. Where it happens to agree, that is still only a draft.

| Hypothesis | What the draft does now | Try at the keyboard |
|---|---|---|
| Public-domain edition fingerings for Clair de Lune, Träumerei, the Turkish March, The Entertainer and the Album for the Young pieces | Not used. The draft is the app's own. | Compare with an edition. |
| Repeated notes: one finger at levels 1–3; planned substitution from level 4, taught first | One finger at levels 1–3 (a hard rule). From level 4 a change is allowed at a cost. No substitution lesson yet. | Träumerei's repeated notes. |
| Amazing Grace: A with 5, hop to the high D | A with 2, high D with 5: no hop and no 4–5 stretch | Both ways. |
| Thumb on a black key: never in a stepwise line at levels 1–3 | Never at levels 1–3 (a hard rule). Dust and Diesel no longer has one. | |
| Minuet in G: mark the detached quarters staccato | Not done: it changes what is graded | Owner's decision. |
| Canon in D: keep the small cross (thumb, then 2 on the note below) | Kept | Whether it feels natural. |
| Ember Hymn left hand 5 3 1 or 5 2 1; Iron Hooves without a 3–4 fourth | Both | |
| Chord fingers from a table, drawn faintly | From the span table (above), drawn faintly | The chord table differences above. |
| Clair de Lune bar 17 as a rolled chord | Not done: it changes what is graded | Owner's decision. |
| Greensleeves: finger 5 on the high G, move the thumb | Finger 5 on the high G | |

The hypotheses about Eliyahu HaNavi, Adon Olam, Hevenu Shalom and Shalom Aleichem no longer apply: those songs were removed.

## Not done yet

- **Held keys and the app's chord fingers.** The lines mind the keys held in another voice; the chords the app fingers do not, because a chord has the same fingers wherever it comes. That is most of what `HeldKeysTests` still counts (`docs/TEACHER-AUDIT.md`, question 9).
- **Pictures for the new chord shapes.** Made on 28 December 2026 ("The drawn hands" above). They are bent from other pictures, not rendered; a pianist should look at the wide ones.
- **Scale table check (a guard, not a fix).** `tools/test_scale_runs.py` fails if any song has a scale run of 8 or more in-key notes whose inner fingers differ from the standard table (the guide's Part 3). On 25 December 2026 five songs have such runs, and all pass: Canon in D, The Swan, The Easy Winners and both versions of Rhapsody in Blue, highlights. A rising right-hand run may also end 3 4 5 at its top, before a rest or a note at least a fourth lower. Runs of 6 or 7 notes (19 of them) often differ from the table, and that is expected: they start mid-scale or sit in a five-finger position. On its own the generator does not reproduce the table for black-key scales (F, B♭, E♭, A♭, D♭, G♭ major and their minors; at level 4 and up it may put the thumb on a black key in a run). A song with a long run in those keys would fail the guard; the planned fix is to apply the table as data for such runs.
- **Tempo.** A fingering is chosen once, for the song as written. It is not re-checked when the student plays faster.
- **Finger substitution (level 4).** Lesson P4.5 "Changing fingers on a repeated note" explains changing fingers on a repeat and silent substitution, linked to Old French Song, Träumerei and Für Elise (complete), whose printed numbers already change finger on repeated notes. It is text only: the app does not check which finger was used.
- **Composer's fingerings.** Debussy's first-edition fingerings for Clair de Lune, and other public-domain edition fingerings, are not in the app. The guide suggests offering them as the reference.
- **Minuet in G staccato quarters** and **Clair de Lune bar 17 as a rolled chord:** these change what is graded, so they wait for the owner.
- **Statistical check** against the PIG dataset of pianists' fingerings.
- **Arpeggio fingerings.** Lesson P3.4 shows the two-octave arpeggio fingering from the corrected guide's strings: C major both hands, G major, F major and A minor right hand (the same fingers as C), and D major left hand (5 3 2 1 3 2 1, the group with a black middle note). Then, marked "when you are ready", the black-key groups: E♭ major both hands (2 1 2 4 1 2 4 and 2 1 4 2 1 4 2, the pattern for E♭, A♭, D♭ major and C♯, F♯, G♯ minor), B♭ major both hands, B♭ minor in words, and the two all-black triads (F♯ major, E♭ minor), where the thumb has to take the black root. Strings copied from the guide's Part 3.3 table.

**Warm-up 6b, a chord one key at a time over one octave** (30 December 2026): right hand 1 2 3 5 3 2 1, left hand 5 4 2 1 2 4 5, in every key it comes in (C, F, G major, A, D, E minor; all on white keys). London College of Music's early grades give these fingers for C major and A minor; for the other four keys they are our choice.

## Changing a fingering

1. Change the rules in `tools/draft_fingerings.py`, or put a fixed fingering for one song in `FINGER_OVERRIDES` in `tools/build_songs.py` (a converted piece: its `finger_overrides`; 0 there leaves the note without a written finger, for the app's chord rule).
2. Run `python3 -B tools/build_songs.py`.
3. Run `cd PianoCore && swift test`. `FingeringLockTests` fails for every song whose numbers changed, from the first changed note. A student who has practised a fingering should not find it changed by accident.
4. Check the changed songs. If the change is right, update the lock: `UPDATE_FINGERING_LOCK=1 swift test --filter FingeringLockTests`. If the hard parts change too, `HardPartsTests` says so (`UPDATE_HARD_PARTS_LOCK=1`).
5. Say what changed, and why, in this file or in `docs/TEACHER-AUDIT.md`.

### Changes so far

- **6 December 2026:** the generator was rebuilt on the Parncutt model; all hand-written overrides were removed; chord fingers come from the span table. The lock was created.
- **6 December 2026, later:** two changes.
  - A leap lands on the finger that moves the hand least. In 14 songs this changed some numbers after a leap. For example, the Minuet in G now ends with finger 5 on the low G, not the thumb, and low bass notes in Glückes genug, the March of the Wooden Soldiers and Für Elise (complete) take finger 5. Broken octaves in the Turkish March are now 1–5, or 1–4 on black keys.
  - Only a longer finger crosses over a shorter one. This removed crossings such as 5 over 4 (Steel Horizon's bass), 2 over 3 (Old French Song) and 5 over 3 (Minuet in G, complete). They are now thumb passes or a finger crossing over the thumb. Seven songs changed.
  - The search was checked against trying every fingering (`tools/test_draft_fingerings.py`).
- **6 December 2026, after the cloud build's screenshots:** the bass rule. The Gymnopédie's left hand played its bass notes with the thumb and finger 3, and Brahms Lullaby's with 2 and 3. A bass note under a chord now takes finger 5. This changed the left hand in Brahms Lullaby, Cypress Porch Shuffle, Gymnopédie No. 1, the Turkish March, The Entertainer and a few notes of Clair de Lune, Für Elise (complete), Glückes genug, Old French Song and Träumerei.
- **8 December 2026, pre-audit:** First Spark (level 1), left hand. The lone G and F sit in the same five-finger place as the C–G fifth (fingers 5 and 1), so G keeps the thumb and F takes finger 2. The draft had G on 2 and F on 3, a needless move every other bar. Set in `FINGER_OVERRIDES`; the generator is unchanged, so no other song moved.
- **9 December 2026:** notes one hand strikes together in two voices of a converted piece. The draft fingers each voice on its own, so a chord split across voices could get the same finger twice or fingers out of pitch order (Träumerei bar 10: D5 and A4 both on 5). Where that happens, the finger numbers on those notes are now left off for a teacher to fill in, rather than printed wrong. 75 chords in 7 pieces lost their numbers: Clair de Lune 27, Träumerei 20, Morning Prayer 11, Glückes genug 6, Rondo alla Turca 5, Old French Song 4, The Entertainer 2. No finger that was kept changed. `StruckTogetherFingerTests` checks every song for this.
- **9 December 2026:** The Easy Winners (new), right hand, the opening run down and back up the A flat major scale: B flat 4, A flat 3, G 2, A flat 3, B flat 4, the standard scale fingering, which `tools/test_scale_runs.py` requires. The draft put the thumb on the low G. Set with `finger_overrides` on the converted piece in `tools/build_songs.py` (converted pieces can now take per-note fixes, like `FINGER_OVERRIDES` for arranged songs).
- **13 December 2026:** Hatikvah (new, branch `claude/hatikvah-1910`) added to the lock as the draft generator fingers it. No other song changed.
- **16 December 2026:** Minuet in G (first half), bar 8 of the right hand is now one A, a dotted half note, as in the Bach-Gesellschaft edition the app has as Minuet in G (complete) (audit finding 6, branch `claude/audit-fixes-songs`; it was B, then A). The lock loses that B (finger 3); the A keeps finger 2, and the right hand's fingers now read the same as the complete Minuet's for those bars. The generator is unchanged and no other song moved. The hard parts' sentence for the Minuet's bars 7–8 follows the new notes (`hard-parts-lock.txt`): "the hands play different rhythms" instead of a thumb passing under and a finger crossing over.
- **16 December 2026:** Swan Lake (main theme), Gnossienne No. 1, the Habanera and The Swan (new, branch `claude/new-songs-five`, `tools/new_classics.py`) added to the fingering lock and the hard-parts lock as the draft generator makes them. No other song changed. Draft, not checked by a teacher. Open question for a teacher: in the Gnossienne's A2 + E3–A3 bars the app fingers the E–A chord 5–2, so the hand moves twice a bar; 5 on A2, then 2–1 on E3–A3, would keep it still. The Swan's rising G major scale in bars 4 and 8 takes the standard scale fingering (thumb on G and C, `tools/test_scale_runs.py`) through `FINGER_OVERRIDES` in `tools/new_classics.py`; the draft generator alone had the thumb on E and A.
- **16 December 2026:** Rhapsody in Blue (love theme) (new, branch `claude/new-songs-rhapsody`, `tools/new_classics.py`) added to the fingering lock and the hard-parts lock as the draft generator makes them. No other song changed. Draft, not checked by a teacher.
- **17 December 2026:** Toccata in D minor (opening) (new, branch `claude/new-song-bach-toccata`, `tools/new_classics.py`) added to the fingering lock and the hard-parts lock. No other song changed. Draft, not checked by a teacher. Two places take `FINGER_OVERRIDES` in place of the draft: right hand bar 3 (A4, then E4 F4 C♯4 D4) takes 5 on A4, then C♯4-2 D4-3 E4-4 F4-5 (the draft had the thumb on A4 and again on E4, then 5 on the F beside it); left hand bar 10 takes 5 on D3, because the thumb holds G3 in the second voice (the draft had the thumb on both). The first falling figure is the edition's lower line (A4), not the A5 line: from A5, bar 2's last D5 is a fourth above bar 3's A4, and with the rests not counted as a hand move no fingering of bar 3 then keeps the thumb off C♯ (levels 1–3) and every move within reach. Open question for a teacher: the turn D–C♯–D at the end of each figure is fingered 1–2–1 in the right hand (2 crossing over the thumb) and 4–5–4 in the left.
- **17 December 2026:** Moonlight Sonata (opening) (new, branch `claude/new-song-moonlight`, `tools/new_classics.py`) added to the fingering lock and the hard-parts lock as the draft generator makes them, with one override: bar 4's last right-hand triplet, D–G♯–B, takes 1–3–5 (the draft had 1–2–3, putting 2 and 3 a minor third apart). No other song's fingers changed. Draft, not checked by a teacher.
- **20 December 2026:** Simplified Moonlight Sonata (new, branch `claude/new-song-simplified-moonlight`, `tools/new_classics.py`) added to the fingering lock and the hard-parts lock as the draft generator makes them, with no overrides, after its notes were corrected against Beethoven's text. No other song changed. Draft, not checked by a teacher.
- **24 December 2026, one finger number everywhere** (branch `claude/finger-numbers-agree`): the music, the keys, the drawn hands and the hints now read one table (above). Before, 75 notes showed one number on the music and another on the key, 82 had none, 181 were numbered in one place only, and 48 hints named a finger the music did not. Now none differ and four notes have no number. Draft: checked by the rules and the tests, not by a teacher.
  - **Why written fingers changed, and the lock with them:** each voice was fingered as if the hand's other voices were not there. Its numbers often left no way to play the notes struck with it, which is where most of the gaps came from, or did not go with a key still held: Maple Leaf Rag's bars 7, 23 and 71 had 3 on a held A♭ and 5 on the A♭ above it. The generator now fingers the voices of a hand together (above, "Held keys"), and gives fingers back to most of the notes left bare on 9 December. Changed: Clair de Lune, Glückes genug, Maple Leaf Rag, Minuet in G (complete), Morning Prayer, Old French Song, the Turkish March, Solace, The Easy Winners, The Entertainer and Träumerei: 1,197 of the numbers on their pages, chords included. No other song's written numbers changed; the Toccata in D minor has two more chord fingers (bar 8, left hand), shown and not stored.
  - **Set by hand** (`finger_overrides` in `tools/build_songs.py`, with the reasons there), where the generator cannot know or two fingerings cost nearly the same: Morning Prayer bars 20 to 22, left hand; Träumerei bars 3, 6, 7, 13, 14, 19 and 23, right hand, and bar 7, left hand; Clair de Lune bar 48, right hand, and bars 8, 29, 52 and 67, left hand; Glückes genug bar 19, right hand; The Easy Winners bar 8 and the opening run, right hand; Solace bars 85, 89, 93, 101, 105 and 109, right hand, which keep the fingering they had, and bars 44 to 47, 60 to 63, 116 to 126 and 132 to 148, left hand; Maple Leaf Rag bars 7, 23 and 71, left hand; the Turkish March bars 14 and 78, right hand, also as they were.
  - **Hard parts:** six of the picks move, because thumb passes, crossings and hand moves count toward them and there are fewer now: Clair de Lune bars 35–36 and 40–41 become 32–33 and 67–68, Glückes genug's 18–19 become 23–24, Old French Song's 30–31 become 21–22, Solace's 20–21 become 16–17 and The Entertainer's 98–99 become 5–6. A tick saved on one of the old parts no longer shows.
  - **Stacks of numbers on the page** now follow the keys when the notes are in two voices (above). Five were out of order before this change: Clair de Lune bar 23 (two), Solace bars 18, 34 and 82.
  - **Scales:** D flat major and B minor (four warm-ups) had no fingers of their own, so the music showed none; they now have the guide's (Part 3), the same table `tools/test_scale_runs.py` holds.
- **24 December 2026:** Canon in D (`pachelbel-canon-in-d`), new, branch `claude/canon-rhapsody`, `tools/new_classics.py`, added to the fingering, hard-parts and steps locks. No other song changed. Draft, not checked by a teacher. Some bars are set by hand (`FINGER_OVERRIDES`, with the reasons there), so that each left-hand pattern keeps the same fingers every time.
- **24 December 2026:** two new pieces, Letters on the Stairs and Ashes in the Orchard (branch `claude/modern-songs`, `tools/original_modern.py`), added to the fingering, hard-parts and steps locks. No other song changed. Draft, not checked by a teacher. Their numbers are written with the notes, bar by bar, not drafted by the generator, so that a pattern has the same fingers each time it comes; they keep the same hard rules (`FingeringRulesTests`). Where no numbers could keep them, a note was changed so that the hand is free before it moves. Four more pieces in that file waited, switched off, until 29 December.
- **25 December 2026:** Rhapsody in Blue, highlights (easier) and (fuller) (`gershwin-rhapsody-highlights-easier`, `-fuller`), new, `tools/new_classics.py`, added to the fingering, hard-parts and steps locks; Rhapsody in Blue (love theme) is gone from them, because the highlights replace it. No other song changed. Draft, not checked by a teacher. Many bars are set by hand, beside the notes: in the love theme 5 holds the long note over 3 2 1 (in the fuller version 1 and 5 hold an octave round 4 3 2), and a repeated key keeps its finger. The runs in bars 1 and 16 use the standard C major scale fingers (`tools/test_scale_runs.py`), after 2 3 for the opening's trill. In the easier version the run from bar 16 ends 3 4 5 at its top in bar 17, before an octave drop: the scale check now accepts that ending, for a rising right-hand run only, before a rest or a note at least a fourth lower. No other song passes because of it. In the fuller version the long E of bars 23 and 24 is not an octave, because 4 and 5 would have to span a fourth.
- **27 December 2026:** four new pieces, Last Stool at the Counter, The Umbrella Did It, Sunday Shoes on the Step and Three Keys to the Beach (branch `claude/four-jazzy-songs`, `tools/original_jazz_chords.py`), added to the fingering, hard-parts and steps locks. No other song changed. Draft, not checked by a teacher. Every number is written with the notes, chords included: in the right hand one finger for each key of the home position, with the bars that differ named; in the left hand one set for each chord shape, except the D minor chord of The Umbrella, which takes 4-2-1 from bar 13 so that the little finger is free for C sharp. Without them the generator moved the hand where it need not (Sunday Shoes' right hand, which stays in one place).
- **29 December 2026:** four new pieces, Every Window Singing, Ten Thousand Torches, Snow on the Observatory and Corner Shop Sunshine (`tools/original_modern.py`, branch `claude/four-saved-songs`), added to the same three locks. No other song changed. Draft, not checked by a teacher.
- **1 January 2027, places where the hand jumped for no reason** (branch `claude/finger-fixes`): six songs, set by hand with the reasons beside them (`tools/build_songs.py`, `tools/new_classics.py`, `tools/original_jazz.py`). The generator is unchanged, and no other song moved. None of these numbers is printed in an edition. Draft: not checked by a teacher, not tried at a piano.
  - **Greensleeves, right hand, bars 1 to 2:** E 4, D 3 (were 3, 2), so that B 2, G 1 follow without finger 2 twice. Bars 5 to 6 have the same notes with the same fingers.
  - **Canon in D (`pachelbel-canon-in-d`), right hand, bar 17:** the last C sharp has 4 (was 5), and the thumb passes onto D, as in the D major scale.
  - **Old French Song, left hand, bars 18 and 19:** 5 2 1 2 in both (were 4 5 1 2 and 4 5 2 1), as in bar 17; bar 19 has bar 17's very notes.
  - **Rooftop Strut, left hand, bars 6 and 12:** E A C sharp with 1 5 3 (was 4 3 1), as the same notes have in bars 5 and 11.
  - **Lamplight Waltz, left hand, bars 1 to 15:** the chords have 3 2 1 (the chord rule gives 5 3 1) after 5 on the low note, and bar 13's low B flat has 5 (was 4). Each bar is one seventh chord within an octave, so the hand no longer hops inside the bar. The bass rule is unchanged: for a wider bass it is still right.
  - **Minuet in G (complete), right hand, bar 15 and the first note of bar 16:** 5 4 3 2, 3 (were 4 3 2 1, 2), as in the first-half version. By the cost table the two are nearly equal; the gain is that nobody learns the bar twice, and the thumb stays off F sharp.
  - **Looked at and left as they are:** Greensleeves bars 9 to 10 and 13 to 14 (the high G needs 5, so the fingers of bars 5 to 6 do not fit; the hand moves on the long D), and bar 4 (a new phrase begins on that A); The Swan bar 9 (only the thumb on G sharp would be simpler, and levels 1 to 3 keep it off black keys); Prelude in E minor bar 12, Musette bar 15 and Canon bar 22 (the other fingers need a stretch at the edge of the table); Every Window Singing bar 17 (bars 12 to 13 are the same phrase with the same fingers); Träumerei bars 12 and 16 (octave leaps, where the whole hand goes anyway); Minuet in G, left hand, bars 13 to 15, where the two versions differ (nearly equal); Night Drive, left hand, bars 2 to 3 (C comes twice in a row, and at levels 1 to 3 a repeated key keeps its finger); The Entertainer, left hand, bars 5 and 9 (two different chords).
