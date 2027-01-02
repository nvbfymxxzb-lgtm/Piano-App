# Teach me this song

The owner's words (25 December 2026): "I need help learning how to learn the songs … teach it to me or something that just kind of breaks it down … if you're switching back and forth between two chords, mention that … one chord and then another chord, and then a third chord, and then you go back to the first one, there's some kind of pattern … call that out for the user … it's not really like playing this song, I'm just like playing a chord at a time or a key at a time … more comprehensive and more educational."

**Built 25 December 2026** ("As built", at the end, says where it differs from the plan). Nobody has tried it on a real piano, and no teacher has read its words. **Since "The app leads" (`docs/THE-APP-LEADS.md`, December 2026) its lessons run as one,** on the practice screen: the page with the map and all the lessons is still here, the lesson screen described below is not. Part 1 is what the owner was told they will get. Part 2 is the plan it was built from. Pictures: `docs/design/teach-me/` (`0-side-by-side.jpg`); drawings, not app screens.

## Part 1: what you will be able to do

1. **Press "Teach me" on any song's page.** Nobody makes you: Start, Just play, By heart and Learn the hard parts first stay as they are.
2. **See what the song is made of first.** "It is 16 bars long, but there is less to learn than that: the left hand plays only two chords, C and G, back and forth."
3. **Learn it in short lessons, one part of the song at a time.** A part that comes back is a short lesson: "You know this: only the last bar is new."
4. **Each lesson goes the same way.** The app names the pattern and shows it. You find the shapes on the keys. You play them in the song. The other hand, the same way. Both hands. Then the pattern once without help.
5. **The pattern stays in view while you play.** A strip shows C · G · C · C G with the one you are on filled in, so you always know where you are and what comes next.
6. **It tells you the trick, not only the notes.** "Your thumb stays on G. The other two fingers step one key to the left, and then back."
7. **It says so when there is no pattern.** Then it teaches those bars in smaller pieces, and claims nothing.

## Why it should work, and how sure we are

Found by web search on 25 December. **Only summaries of these papers were read** (the sites cannot be opened from the cloud), and none of them tests a feature like this one with adult beginners. So nothing in the app says "proven", and the owner's own practice is the real test.

| Idea | What was found | What we do with it |
|---|---|---|
| See the whole first | Expert pianists look for a piece's main ideas before its details, and use its form to find their way ([Chaffin and others, 2003](https://musiclab.uconn.edu/wp-content/uploads/sites/290/2013/10/Seeing-the-Big-Picture-Piano-Practice-as-Expert-Chaffin-2003.pdf); few pianists, all experts) | The map comes first, and lessons follow the song's parts |
| Learn groups, not single notes | Beginning group-piano students who drilled pitch patterns first got better at pitch, rhythm and keeping going; the study is small (43), and a later paper reads its effect as slight ([Pike and Carter, 2010](https://repository.lsu.edu/music_pubs/40)) | Name the group, find it on the keys, then read it |
| Meet the pieces before the task, in small steps you control | Knowing the names and parts first, and learner-paced steps, help beginners with complex lessons ([Mayer and Pilegard, 2014](https://www.cambridge.org/core/books/cambridge-handbook-of-multimedia-learning/principles-for-managing-essential-processing-in-multimedia-learning-segmenting-pretraining-and-modality-principles/4110A2275F6DCD02DAB1F8B37BA7E5CE); not music) | "Find the shapes" before the music; one idea on a card; Next is the learner's |
| Show it, then take the help away | Worked examples help beginners, and removing their steps one by one leads to doing it alone ([a review](https://escholarship.org/content/qt2854h4v0/qt2854h4v0.pdf); not music) | The strip is full, then has gaps, then is gone |
| Recall it | Recalling a movement shapes the memory of it in a way that studying it again does not ([Tempel and Frings](https://www.uni-trier.de/fileadmin/fb1/prof/PSY/AKP/Sekretariat/Paper/How_motor_practice.pdf)) | "From memory" near the end of each lesson |
| Come back another day | Small signs for it: 29 musicians learned nine notes, and only those who came back 24 hours later grew more accurate ([2012](https://journals.sagepub.com/doi/10.1177/0022429411424798), summary only). A study that found no gain tried only gaps of up to 15 minutes, so it says nothing about the next day ([2017](https://pmc.ncbi.nlm.nih.gov/articles/PMC5553926), read) | A one-minute look back when a new day starts; no promises |

## What the songs hold (measured 25 December, all 65)

Per bar and hand, from the exported scores: in the middle song, **94%** of the left hand's bars use a movement (rhythm and up-and-down shape) that comes back in the song, and **62%** play exactly the keys of an earlier bar. The right hand: 78% and 22%. So the left hand's patterns are nearly always there to be named; the tune's are mostly shape, rhythm and "the same again but for the end". Fewest left-hand bars with the same keys as an earlier one: Chopin's Prelude in E minor (none), the Moonlight opening (8%, though its movement comes back in 77%), Clair de Lune (10%), Morning Prayer and both Minuets (12%).

Real examples, checked by hand, which the finder must reach or beat (**the bar it is judged by**):

| Song | What a good teacher would say |
|---|---|
| Ode to Joy, left | Only two chords in the whole song, C and G, back and forth. The thumb stays on G; the other two fingers step one key to the left, and back. In bars 9 to 12 there are two in every bar. |
| Ode to Joy, right, bars 1–4 | Five keys side by side, one finger each. The tune starts in the middle, walks up to the top, walks all the way down, and comes back to the middle. |
| Night Drive, left | Two keys, back and forth, four times in a bar. Four places, always in this order: A, F, C, G. Three times round; the last line goes A, F, G and home to A. |
| Auld Lang Syne, left | Low, middle, high, middle in 12 of its 16 bars. From F to C the top note stays and the two lower ones step down; from F to B♭ the bottom note stays and the two upper ones step up. |
| Gymnopédie No. 1, left | Two bars, back and forth, all the way: a low note, then a chord. |
| Clair de Lune | No simple pattern in these bars: take them two at a time. |

## Part 2: what to build

### Rules that do not bend

- **Every sentence is true of the notes.** Each is made from a finding that names its bars, hand and keys, and a second piece of code, written separately, checks it against the score. A test does this for every sentence of every song and keeps the faults at 0, as `CaptionTests` does. "Only", "always", "every" and numbers are exact, or are not said. (The coordinator's own first drawing said the chords in bars 9–12 "change twice as often". They do not quite.)
- **Never forced.** Until 27 December 2026: "It opens only from its button." The owner then agreed that the big button on a song's page opens the lesson. Just play stays beside it, and everything else is one row further down.
- **Nothing is locked.** Every step can be skipped, repeated or left. A miss is never a scolding.
- **One progress, not two.** A step that plays the song's own bars *is* the song's own step (`p0.lh`, `p0.both.60`, …) and earns its tick by the usual rules (`docs/GRADING.md`), so nobody plays the same thing twice for two lists, and a step already ticked shows as done here. No step's id, bars or credit changes. Only what the song has no step for (look, find the shapes, your turn) is saved apart.
- **Fingers and hand moves** in its words come from where the music, the keys and the captions get them. Never a second opinion.
- **An ordinary run is not slowed** (`docs/UX-PLAN.md`, "Speed budget"). Findings are worked out off the main thread and kept; the strip is a small view of its own that changes only when the group does.
- "Bar", never "measure". Plain words, short sentences, no Roman numerals. No points or streaks. The page says it is worked out by the app and not checked by a teacher.
- No second player, grader, keyboard or score view: reuse the practice screen, `HardParts.drillEntry`'s way of making a small piece, `KeysPicture`, `PartsOverview`, `NotationSnippet`, `ExerciseChecker`.

### 1. The pattern finder (core, first)

`Curriculum/TeachMe/`: pure, tested on Linux. For each hand and part it works out findings as data (kind, bars, keys, how much of the part they cover), then picks what to say, then words it. Data first, words last, so the checker can test the data.

- **Which shape follows which** (the owner's main request). One shape all the way; back and forth between two; away and home (C, F, G, C); three or four in an order that comes round, and how many times; a change on the last one; how often they change, and when that itself changes. A *shape* is what the hand holds in a bar or half bar: its chord when the notes spell one, else its keys ("A and E together").
- **What the hand does with it.** The same movement every bar, only the place changes: struck together; low then chord; two keys rocking; low, middle, high, middle; one after the other upwards.
- **How to get from one to the next.** Which finger stays, which move, how far and which way; or the whole hand moves by so many keys.
- **The tune.** Walks up or down; stays on five keys, one finger each; repeats a note; the same shape again higher or lower; the same rhythm in every bar; bars 3–4 are bars 1–2 with a new end.
- **The two hands.** Which starts, whether they strike together, who moves while the other holds.
- **What comes back** in the song: from `PieceOutline`, not worked out again.

Picking: the finding that covers most with least comes first; **at most two on a card and one "trick"**; none that says the same thing twice, and none too weak to help. When nothing is worth saying, the honest line, and pieces of one or two bars.

`swift run pianotool teach <song-id>` prints the map, lessons and every sentence with its bars; without a song it checks all of them and counts the faults.

**Stop here and send the coordinator the printed lessons** for: Ode to Joy, Night Drive, Auld Lang Syne, Gymnopédie No. 1, Minuet in G, Hatikvah, Für Elise (theme), The Entertainer, Clair de Lune, and a made-up song from chords. The wording is the feature; the screens wait until it reads like a good teacher.

### 2. The lessons (core)

One lesson for each part that is new or nearly the same as an earlier one, in order; a part that is the same is played where it comes back and never taught again. The last lesson joins the song and points to Just play and By heart. Aim at 5 to 10 minutes; a part of more than about eight steps is split.

| Step | What happens | Saved as |
|---|---|---|
| **Look** (first hand) | One card: the pattern in a line or two, the shapes on the keys with fingers, the strip, the trick. **Hear it** plays these bars with this hand while the strip moves along | apart |
| **Find the shapes** | A tiny piece: each shape as one chord, in the pattern's order, Wait for me. For a movement this is its frame: the hand learns the places before the rhythm | apart |
| **In the song** | This hand's bars as written, Wait for me, with the strip | the song's step |
| **Look**, then **In the song** (other hand) | As above; "Find" only when it helps (a tune on five keys needs none) | as above |
| **Both hands** | Wait for me, with the strip of the first hand | the song's step |
| **From memory** | The first hand's pattern again with the strip blank: "What comes after C?" The learner answers by playing it. Two wrong tries or "Show me" fill it in. No mark | apart |
| **In time, slowly** | The song's 60% step | the song's step |

- Start with the hand whose pattern is simpler to say; say which, and why, in one short line.
- **A nearly-same part:** one card on what changed ("the last bar goes to C instead of G"), that bar, then both hands.
- **A hard part in these bars** (`HardParts.plan`): one line that opens its page. Not taught twice.
- **A new day:** the lesson page first offers one minute of "From memory" on the last lesson. One tap skips it.
- Songs from chords, imported songs and one-hand songs work too, or the button is not shown. For songs from chords the parts have the learner's own names, and changed chords start the lessons they change again (as By heart does).

### 3. The screens

- **Song page:** a card right under the header: "Teach me this song", the one most telling line about this song, and "Start lesson 1" or "Go on: lesson 2". "How this piece is built" stays below, and neither repeats the other word for word.
- **Teach me page** (picture 1): the map in two or three lines, Hear the song, the lessons with ticks and minutes.
- **Lesson** (picture 2): one step at a time, "Step 1 of 8", one big Next. After a pass in the practice screen the lesson goes on by itself to the next step's card; after a miss, "Again" and "Go on" are both there.
- **Practice screen** (picture 3): only when opened from a lesson, the strip takes the chord hint's place, so nothing jumps, and the finger line stays. In a narrow window or sideways it is one line and may show the bars around the present one.
- The strip never tells by colour alone (filled against outlined, and VoiceOver says "Bar 2 of 4, G"). Large text wraps, never cuts.

### Saved progress

One new optional entry, `AppProgress.teachMe`, by song: the look, find and turn steps done, and the day of the last lesson. Old files open unchanged; Backup, Restore and Delete this song cover it (follow `byHeart` in `Models.swift` and `ChordSong.swift`). `SafeProgressTests` must pass untouched.

### Not in the first version

Reading the cards aloud; asking the app free questions; theory lessons inside a song; a place in Today's lesson; hands-free; new tunings for level 6 pieces; moving hands on the cards; anything from the internet. All words are made by rule on the iPad.

### How it is checked

1. Core tests: every sentence of every song against the notes, by code that shares nothing with the finder; made-up scores for each kind of finding, and near misses that must *not* be named (C G C F is not "back and forth"); a bad sentence put in on purpose must be caught; every song opens lessons that end; each played step matches a real step of the song; time to work out the longest piece.
2. The strip's groups cover each lesson's bars with no gap or overlap.
3. The cloud build: a scripted run through a whole lesson of Ode to Joy (its ticks land on the song's steps, and nothing else changes), the same grades for the runs it has today, the speed check, and pictures (series 77): the song page, map, both cards, the strip full, half blank and blank, a nearly-same lesson, an honest "no pattern" card, a song from chords; upright, sideways, narrow, large text.
4. Then the owner, with a song they do not know yet: does it feel like being taught? Is any sentence wrong, obvious, or one too many?

## As built

**What "The app leads" changed.** `LeadPlan` takes this plan's lessons, cards and patterns and adds what comes next, the help on the keys and the song joined up; `LeadSession` runs them. `TeachLessonView`, with its numbered steps, is gone: any lesson, and any part of one ("Parts"), opens from the lessons' page. "Find the chords" and "From memory" are part of the lesson. Pictures: series 79 instead of 77. What stands below about the lesson screen is how it was before.

**Where it is.** Core: `PianoCore/Sources/Curriculum/TeachMe/`. The finder reads the notes (`TeachNotes`, `TeachFinder`), `TeachPlan` picks and makes the lessons, `TeachWords` words them, `TeachStrip` follows the boxes and asks "From memory", `TeachProgress` is what is saved. `TeachCheck` reads each finished sentence back and checks it against the score; it shares no code with the finder. Screens: `App/PianoTutor/TeachMe/`. Tests: `TeachMeTests`.

**Printing the lessons:** `swift run pianotool teach ode-to-joy`; without a song, every song is checked and the faults counted (27 December: 69 songs, 2,085 sentences, 0 faults). It also takes a file of chords (`../tools/chord-songs/slow-ballad.txt`).

**What it checks for "nothing here".** Until 27 December 2026 such a card said "No simple pattern here", which helped nobody. Now it says what to do, "Two bars at a time", and is still checked as the claim it was. The checker looks for the plain patterns by itself and calls it a fault when the card missed one. 85 cards say it, in the harder pieces.

**Different from the plan, and why**

| Plan | Built | Why |
|---|---|---|
| After a pass the lesson goes on by itself | By itself, after two seconds, only when there were no mistakes; any button stops it. A pass with slips keeps its result card, with "Go on" first and "Once more" beside it | The card names the bar to work on, and it would be gone before it was read |
| "From memory" with the strip blank | A screen of its own: the empty boxes and a keyboard, no music. The keys on the piano or on the screen answer | The music would give the answer away |
| "Step 1 of 8", one big Next | The same, with the steps' numbers along the top; each opens its step, done or not | "Nothing is locked", in one tap |
| A shape is what the hand holds in a bar or half bar | Also in a beat, or in two bars, when that is where the pattern is | Gymnopédie's pattern is two bars long |
| Minutes for the song | Only for each lesson | A sum for a long piece says more than anybody knows |

**Rules worth knowing before changing it**

- The boxes say G where the music writes G/B. The first card with such a chord says so, once in a song.
- A lesson counts as done when the song's own steps in it are ticked, wherever they were played.
- Lessons are saved by the song's id. A chord song whose chords change gets a new version, so the lessons start again; ticks of parts that did not change come along, as with By heart.
- Changing a sentence: change `TeachWords`, teach `TeachCheck` to read it, and run both the tests and `pianotool teach`. A sentence the checker cannot read is a fault.
- The lines at the top of the lessons' page and on the song's page show `TeachLine.full`, which puts "Left hand:" before the sentence, and the checker reads that same text. Said without its hand, "Only two chords, C and G" would be about the whole song: the first pictures showed it so, and it is now a fault.
- A sentence that names some bars for a movement names all the bars its words fit (`TeachFinder.movesLike`). A test makes 200 songs by lot and checks every sentence, because imported songs hold what the app's own do not.
- The checker runs only in tests and in `pianotool`, never in the app.
- Songs whose bars cannot be told apart by their numbers have no card, because every sentence names bars.
- The strip is full while a hand is learned, empty in "From memory", and gone in the slow run in time at the end. A stretch longer than the lesson, or than 12 bars, has none.

## How the hands move

**Built 1 January 2027, a draft.** No teacher has read the sentences and nobody has tried them at a piano. The owner asked for "easier ways to remember a pattern, for example, of like how the left hand moves or how the right hand should be shifting". The lessons named the chords and shapes; now they also say how a hand gets from one to the next.

**What the learner gets**

- On a card, **"The way:"** one or two sentences, and a small picture under them or beside them: "Home is the thumb on D. In bar 2 it goes two keys to the left, to B, and in bar 3 it is home again."
- In lessons whose hand goes round a few places, **"Find the places"**: one key for each place, in order, the learner says or thinks the finger and the key first. Later the same **from memory**. Both can be skipped.
- On the page with the lessons, **"How the hands move"**: each hand, the whole song, music that comes back said once. It is folded up until asked for.

**What it can say** (`TeachRoutePattern`): the hand never moves; one place, with one finger crossing over and back; home, away and home again; the keys one finger lands on, in order; back and forth between two; a jump in every bar; a rag's low notes; after each rest the same finger; bars with the same fingers in another place; the same pass several times; the thumb begins each place; only one move; the one move to know. Nothing fits: the card says nothing about it, and the whole song's list says once that there is no simple pattern.

**Where things are.** `TeachPlaces` reads every move from the same code as the lines above the keys and the drawn hand (`HandPlaces`, `HandCaptions`), so a card never says something else than they do. `TeachMoves` finds the places and the pattern in them, `TeachMoveWords` words it, `TeachRoutePicture` has the picture's sizes, `TeachMoveCheck` reads every sentence back from the finger numbers alone. Screens: `TeachWayViews`. Tests: `TeachMovesTests`. Pictures: series 85.

**Rules**

- **A reason only when the notes bear it out.** The reasons are those of `docs/technique/MOVING-ALONG.md`, each with its "say it only when", and the checker tests that condition by itself. None fits: none is given.
- A rest or a long note before a move is the reason. "Lift the hand and set it down" is not said of a move of one or two keys, except after a rest.
- "Too far to reach" only where the notes before and after lie more than an octave apart, there is no gap, and the sentence does not say a small number of keys.
- "The next keys are under your fingers" is true of nearly every move, so it is said once in a song.
- Three moves are as many as a sentence holds, and the keys come first: "Your thumb lands on E, C, G, D: two keys to the left, four to the right, then three to the left."
- A card whose title says it already ("One chord all the way", "Five keys, one finger each") has no second sentence that the hand stays.
- One thing to remember on a card: the trick or the way. Both only where fingers that stay "between your two fingers" help with a list of places.
- The exercise comes only where the lesson has no chords or shapes to find and has room for two more steps. No lesson was cut in two for it, and the song's own steps, their bars and what they tick are as they were.
- In the picture a place has its key's name, not a number: a number on a key is a finger here. The arrows, the names and the order show the way without the colour.
- The picture beside a sentence about one move shows that move and nothing else: the note before a pass and the one it lands on, or one finger before and after. The checker holds its arrow against the number of keys in the sentence. It ends on the key the sentence says a finger lands on; where it cannot, the sentence stands without a picture.
- "Go on" stays in sight on an 11-inch iPad held sideways at normal text size: the chord pictures stand in one row, smaller the more keys there are, and the trick and the way share one box with the picture beside them. Estimated from the length of every text, not measured: 53 of 831 cards hid the button before, none should now; where a line stands above the card, the button's lower edge is cut off on 11. Large text has to be scrolled.
- The finger numbers decide. If a song's fingers are changed, the sentences follow by themselves; the tests hold exact words only for songs whose numbers nobody doubts.

**Counted on 1 January:** 73 songs, 3,183 sentences, 0 faults. In 14 lessons the places are an exercise.

**A guess:** which sentence is worth remembering when several are true (the order in `TeachMovesFinder.pattern`), and that one key for each place is enough to keep the way in mind.

**Not checked:** any of it on a real iPad or piano; the words by a teacher; whether the minutes are right.
