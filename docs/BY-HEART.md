# Learn it by heart

The owner's words (24 December 2026): of nine ideas they "like 5 best", finish a piece by heart, and "i would want that to be a setting or option, not forced to always play out by heart".

**Built 24 December 2026** and checked by automated tests and a simulated piano only: never tried on a real iPad or piano. Part 1 is what the owner was told they will get. Part 2 is what was asked for; "As built" at its end says where the app differs, and why.

## Part 1: what you will be able to do

1. **It is your choice, song by song.** Every song's page gets a button, "Learn it by heart". Nothing changes unless you press it: your steps, Just play and lessons stay exactly as they are.
2. **The music fades as you learn it.** You play a phrase with the music in front of you. Each time you play it right, a few more bars fade from the page, until you are playing the whole phrase from memory.
3. **A bar you miss comes back.** Play it with the music once more, and it fades again.
4. **Stuck? Show it.** One tap brings back the bar you are in, and one button brings back all the music, whenever you like. If you know the piece already, another button hides everything at once.
5. **Phrase by phrase, then together.** When you know a phrase, the app joins it to the one before, and at the end you play the whole piece by heart. A phrase that comes back in the song is learned once.
6. **It remembers.** The song's page says how much you know by heart. On another day it first asks you to play what you knew, because memory fades too.

## Part 2: what to build

### Rules that do not bend

- **Never forced.** By heart opens only from its button on a song's page. No page, plan, lesson, Today card or message starts it or asks for it, and no step needs it.
- **Everything else stays as it is.** How runs are graded, what earns a step or a skill, the reviews, the practice plan and older saved files do not change. A time through by heart is saved and counts exactly as one in Just play does.
- **A hidden bar is hidden everywhere.** While its notes are due, nothing on the screen names them or points at them (the list is under "Where a hidden bar can leak"). Otherwise the learner follows the dots and learns nothing.
- **Help is one tap away, always,** and asking for it is never a fault: the bar only comes back for the next time.
- **An ordinary run is not slowed** (`docs/UX-PLAN.md`, "Speed budget"). With by heart off there is no extra work for a note.
- "Bar", never "measure". No points, streaks, timers or scores.

### The rules, in the core and tested there

A **part** is a run of bars to know by heart. The parts of a song, in order: each phrase (`song.phrases`); after each phrase but the first, that phrase joined to the one before; at the end the whole piece. A phrase whose notes are all the same as an earlier one's (`PieceOutline.Kind.same`; `twins` in songs from chords) is known when that one is, and is not taught twice. A song of one phrase has one part.

For the part being learned the app keeps which bars are hidden.

1. A phrase starts with every bar shown. A joined part and the whole piece start with every bar hidden.
2. After a full time through:
   - a hidden bar with a mistake in it, or that was shown on the way, is shown the next time;
   - with no mistake in the whole part, more bars are hidden: a quarter of the part, rounded up, from its end backwards, so the learner always reads the start and plays on into what they know best. A phrase of any length is hidden in at most four goes;
   - a mistake only in bars that were showing changes nothing: the same again.
3. A part is **known** after a full time through with every bar hidden, none shown on the way, and no mistakes. For the whole piece an ordinary pass is enough (`docs/GRADING.md`: a slip or two).
4. A time through that stopped, was cut off, or went back to an earlier bar changes nothing.
5. Only both hands together (or the piece's only hand) make a part known. With one hand the bars fade in the same way, and nothing is ticked. A change of hand starts the part's fading again.
6. On a later day the first thing offered is a **check**: the known phrases from the start of the piece, up to the first one not known, all hidden, once through. A phrase with a mistake or a shown bar goes back to "not yet known", with only those bars showing.
7. "Hide all" hides the whole part at once. "Show the music" brings everything back and stops the fading until "Hide it again".

What is saved for each song: the known parts, each with its day, and the hidden bars of the part being learned. It goes in `AppProgress` (a new field, read leniently, so that a damaged entry loses only itself), into the backup, and Reset clears it as it clears steps. For a song from chords it belongs to that version of the notes and goes when the song is deleted, as `hardPartsDone` does in `ChordSongs/ChordSong.swift`.

### The screen

- **The song's page:** one quiet button, "Learn it by heart", in the row with Listen and Warm up. Once begun it says how far: "By heart: 3 of 8 phrases". Every song has it: the app's, imported ones and songs from chords.
- **The practice screen,** opened by heart. Where the steps strip sits, a strip with the phrases and which are known, to go to any of them, and "Show the music" and "Hide all". While playing, one line in its place, as today.
- **It goes round like Just play:** after each time through it starts again with the next bars hidden, and no result card in between. One line under the music says what changed: "Bars 3 and 4 are hidden now." "Bar 3 is back."
- **A hidden bar** looks like music whose notes have faded: the staff lines and bar lines stay, and the notes, finger numbers, chord names and everything else in it are gone. It is not a grey box. The bar being played has a soft blue edge, so that the learner sees where they are.
- **When a hidden bar is finished it shows its notes again**, with their ticks: the learner sees what they played. It is hidden again for the next time through.
- **Stuck:** a tap on the hidden bar, or a button "Show this bar" (for VoiceOver, and because a tap on the music is easy to miss). After three wrong keys on the same notes it shows by itself. Wrong keys turn red as always; the message never names the note while the bar is hidden.
- **A part known:** the round stops, and a small card in the style of the result card says "Phrase 1 by heart", with "Next: phrase 2" as the big button and "Once more" beside it. The last part has a warmer one.
- Wait for me by default, both hands; the hand, the mode and the speed can be changed as on any practice screen. Listen shows everything while it plays.

### Facts already found in the code (check them; the code wins)

- **Just play is the nearest thing:** `PracticeEngine/JustPlay.swift`, and in `PracticeViewModel.swift` `justPlaying`, `chooseBars`, `continueJustPlay`, `stopPressed`, `checkRoundPause`. Each time through is an ordinary run without a step, graded and saved. By heart can be the same with a part, its covers and its own strip. Keep new code in new files (`Curriculum/ByHeart.swift`, `Practice/ByHeart….swift`): the view model has 2,600 lines.
- **Covering bars needs no new drawing.** `notation.js` measures every bar once per drawing (`measureBoxes`; `lines` holds each line's full height, with finger numbers and chord names), and `setRange` laid pale boxes over bars outside the passage (since 27 December 2026 it colours their shapes instead). A cover over a bar's own width and its line's full height, with the staff lines drawn on it, hides everything at once and costs nothing per note. In the first bar of a line the box also holds the clef and the key and time signatures, which should stay.
- **Badges sit above covers:** `.pt-mark` has z-index 3, and the current note gets a "•" badge. So do not mark the current note inside a hidden bar.
- **The music follows the current note** (`setCurrent` scrolls to its first key). With no note marked, bring the hidden bar's line into view another way (`scrollToMeasure`, `keepLineInView`).
- **A tap on the music** goes to `measureTapped`: during a run it goes back to that bar, and in Just play a tap further on plays on from there. By heart, a tap on a hidden bar shows it and moves nothing; a tap on a finished bar goes back as usual.
- **Mistakes by bar:** `AttemptReport.evaluations` have a `measureIndex` and a classification, and `SlipMarks` places wrong keys in Wait for me. `troubleMeasures` is sorted worst first and may not list every bar. An extra key has no note to sit on: give it to the bar where the music stood, and test it.
- **A bar with nothing to play** (rests, a note held over) counts as right. An opening pickup belongs to the first phrase.

**Where a hidden bar can leak** (each needs a check): the dots and note names on the keyboard, the drawn hands, the coloured bars over the keys, the hand sentences, "Next: move …" said one note early, the chord box and the coming chords beside it, the finger symbols in the strip, the pedal cue, the current note on the music, the messages after a wrong key ("Not F. The note is E."), VoiceOver's labels for all of these. With any bar of the part hidden, the chord box and "Next" lines are simplest left off altogether.

### Not in the first version

Fading only the finger numbers or one hand; keeping the chord names while the notes are hidden; reminders; by heart in the practice plan or the Today card; several songs in a row as a little concert (the owner's likely next wish). One line each in the pull request for any other idea.

### How it is checked

- **Core tests** for every rule above, with phrases of 1 to 8 bars, one-hand pieces, a pickup, a phrase that comes back, a bar of rests, saving, a damaged entry, reset, backup, and every song in the library: always a next thing to do, never a part that cannot be finished.
- **Browser** (`tools/notation-test/`): in every song, with every bar hidden, no ink is left but staff lines, bar lines, clefs and key and time signatures; with single bars hidden, their neighbours keep all of theirs.
- **Scripted runs in the cloud build:** a phrase played right until it is known (how many bars were hidden each time, and that it is still known after the app is opened again); a slip in a hidden bar; a bar shown on the way.
- **Pictures:** half hidden, stuck with the bar shown, and known, at the owner's 1180 × 820 sideways, upright and in a narrow window; the song's page before and after; one song from chords.
- **Speed check:** within its limits, like every build.

### As built

The rules are in `Curriculum/ByHeart.swift`, every line the learner reads while a bar is hidden in `ByHeartScreen.swift` (both tested in `ByHeartTests`); the app's part is `Practice/PracticeByHeart.swift` and `ByHeartViews.swift`; the music page's is `cover`, `here` and `findInk` in `notation.js`, tested in every song by `tools/notation-test/by-heart.js`. The first drawings are in `docs/design/by-heart/`.

Different from the plan above:

- **The notes themselves disappear; no box is laid over them.** Clefs, key and time signatures and the staff stay exactly as drawn, and a slur or a low note that reaches past a bar line needs no special case. Everything drawn that is not known to be one of those is hidden, so a mark the code has never met disappears rather than gives a bar away.
- **The same music elsewhere on the page is hidden too**, in the other parts of the song: a copy two lines down would be read. A bar in the part itself that is meant to show stays, even when it equals a hidden one. For the same reason a finished bar stays hidden while the same tune is still to come.
- **The hidden bars are remembered for each part**, not only the last one, so going to another phrase and back loses nothing.
- **Fewer parts where one would repeat another:** two phrases have no "Phrases 1 and 2" beside "The whole piece"; a join whose notes are the same as an earlier one's is taught once; a phrase with nothing to play goes with its neighbour; bars before the first phrase belong to it.
- **Knowing it all:** the whole piece known makes every part known, and a check of every phrase without a mistake makes the whole piece known. A song of one phrase uses the strict rule (no mistakes), not the ordinary pass.
- **No Hints, Hands or Loop menus, no chord box and no "How it went"** on this screen. With the hand guide on, the hands and their lines guide the bars that show; in a hidden bar they go and the space they take stays, so nothing moves.
- The other hand's part, when only one hand is played, is heard but its keys are not shown.
- "Show the music" while playing counts that time as practice: nothing more is hidden and nothing comes back.

### For the owner to try at the piano (goes into `docs/PIANO-SESSION.md`)

1. Pick a song you play well and press "Learn it by heart". Is it clear what to do? Do the bars fade at a good pace, or would you like more or fewer at a time?
2. Get stuck on purpose. Is it easy to bring the bar back?
3. Can you still play it by heart the next day?
