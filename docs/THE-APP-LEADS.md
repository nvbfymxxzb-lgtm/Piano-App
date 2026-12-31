# The app leads

The owner's words: "teach it to me … breaks it down … a little bit more handholding structure" (25 December 2026). Of a first idea that only tidied the buttons: "That doesn't seem to be impactful enough" (27 December). To the plan in `docs/TEACHING-PLAN.md`, of which this is the first part: "Yes" (27 December 2026).

**Status: built 27 December 2026, waiting for the owner's yes to its pictures.** Checked by tests, made-up learners and the simulator only: nobody has tried it on a real piano, and no teacher has read its words. Part 1 is what the owner was told they will get. Part 2 is what to build. "As built", at the end, says where the app differs, and why. The research, and how sure each point is: `docs/TEACHING-PLAN.md`. The drawing the owner saw: `docs/design/teaching-plan/teaching-plan.jpg`, top row.

**The owner was promised real screens of two songs before anything is merged.**

## Part 1: what you will be able to do

1. **Press one button on a song's page.** It opens the lesson. You never have to work out which hand, speed or exercise comes next.
2. **"My turn", then "Your turn".** The app plays a few bars and you play the same ones. Your first right key starts your turn, so you need not touch the screen.
3. **Right the first time? It moves on.** Nothing is asked again just for the sake of it.
4. **A slip? Only that spot.** The app plays that bar, you play it until it is right twice, and then it goes back into the line.
5. **Stuck? It gets easier, not the same again:** one hand, slower, or the hand shapes as chords. If it still will not go, it waits for tomorrow, and tomorrow begins there.
6. **The dots leave the keys where you know the notes,** and come back where you slip.
7. **You end by playing what you know,** and nothing is marked.
8. **Tomorrow begins with today's bars,** to see what stayed.
9. **You stay in charge.** Skip, slower, show the dots, stop: always one tap. Everything the app can do today is still there.

## Part 2: what to build

### Rules that do not bend

- **The learner can overrule it.** Every turn can be skipped, repeated, slowed down or left. Nothing is locked, and nothing the app does today is taken away. All the song's steps can still be opened in any order.
- **Every sentence is true.** The line that says why is made from the run just played and from Teach me's findings, and a second piece of code, written apart, reads it back against them (as `TeachCheck` does). A bar is named only when the slip was in it, a hand only where the app can know it (an extra key has no hand). No scolding, no gushing, no "proven", nothing about how a hand or wrist moves: the app hears keys.
- **One progress, not two.** A turn with exactly a step's bars, hand, mode and speed is played *as* that step and earns its tick by the usual rules (`docs/GRADING.md`). No step's id, bars or credit changes. Older saved files open unchanged, `SafeProgressTests` stays untouched.
- **No new grading, player, keyboard or music view.** Every time through is an ordinary run on the practice screen, graded and saved like any other; one that is no step's is saved without a step, as in Just play.
- **An ordinary run is not slowed** (`docs/UX-PLAN.md`, "Speed budget"). With no lesson open there is no extra work for a note; in a lesson, a bar's help is looked up, never worked out, while playing.
- **The music is drawn once in a lesson.** The practice screen stays open from the first turn to the last, and cards lie over it. (The Entertainer takes over three seconds to draw. Teach me today opens and closes a screen for every step.)
- "Bar", never "measure". Plain words, short sentences. No points, streaks or timers (that hands need a rest after twenty minutes is said once, on the last page, with no time shown). It says somewhere that it goes by rules and is not a teacher.

### One lesson

The lesson is Teach me's (`TeachPlan`, `docs/TEACH-ME.md`): the same parts of the song, cards, strip and little pieces. New are who decides, and that it runs as one. Its steps, in their order, are the **route**; what you play decides what is added and what is left out. Each played step becomes two turns:

- **My turn.** The app plays the bars and the hand that come next, with the strip and the keys moving along. The first time a line comes up, it first sounds as it is: both hands, written speed. A tap on "Your turn", or the first right key, cuts it short.
- **Your turn.** It waits for the first right key. Keys before that are a hand finding its place: they are not mistakes and count for nothing. In Wait for me that key is the first note; In time it starts the count-in.

The route of a lesson:

1. On a new day, **what stayed** (below).
2. Teach me's card, and the shapes on the keys where it has them.
3. One hand, the other hand, both hands (Wait for me).
4. Teach me's pattern from memory. It is called "Your turn" today: call it **"From memory"** everywhere, because "Your turn" now means something else.
5. In time, slowly (the song's 60% step).
6. With the line before it: the two lines one after the other, once each, then joined (`j…`). One sentence says why; the app's "Mix the phrases" step has it already.
7. **Play it for yourself:** from the start of the song to the end of this line, or the last lines when that is longer than about a minute and a half. No marks, no result.
8. **The end:** what you have now, what was left for tomorrow, what comes next time.

**Faster when it goes well.** When every turn of two lines running was right the first time, the next line begins with both hands, and says so. If that goes wrong, the table below brings it back to one hand.

**The whole song** comes in stretches that double (two lines, four, eight, all of it) at 70%, then all of it at full speed, then "Perform". A stretch of more than about three minutes of music is a lesson by itself. (Teach me gives The Entertainer one last lesson of 86 minutes.)

**Length.** About ten minutes. After about fifteen minutes of playing it ends at the next good place and says so, with "Go on" beside it.

### What comes next

A *slip* is a missed, wrong or extra note. A *place* is one bar, or two side by side. *Right* is a pass with no slip and, In time, on the beat by the usual rule. The first row that fits decides:

| You just played | The app goes on with |
|---|---|
| Stopped, cut off, or gone back to an earlier bar | The same turn waits. It counts for nothing |
| Right | The next turn on the route |
| In time, right keys, off the beat (`TimingAdvice`) | Uneven, early or late all through: the rhythm of those bars tapped once, then 15 points slower, then the turn's own speed. Late after a move: the join alone, the last notes before it and the first ones after, slowly with the beat; then the turn again |
| Slips in the same place for the third time in this lesson | Something easier, each once, in this order: the hand that slipped by itself (when both played); slower, then without the beat (when In time); the shape as one chord (where `TeachStep.drillEntry` can make one). Then back up. Still not right: "Leave bar 4 for tomorrow", and the route goes on |
| Slips in one place | **The spot.** My turn: that bar, slower. Your turn: that bar, right twice in a row; once with the bar on each side; then the whole turn again, unless it had already passed |
| Slips in two places | Each gets its spot |
| Slips in more places | Less at once: the hand with more slips, or half the line; then the whole |

- The spot's own goes follow the same table: a slip there starts its "twice in a row" again, and counts towards the third time.
- **One faster try** (30 December 2026, `docs/technique/RESEARCH-ADDITIONS.md`, part 4): a bar or two that have just come right twice in a row with the beat come once at a faster beat, 60% → 80% or 70% → full speed, before they come with the bars beside them at the usual speed. At most once in a lesson; only where nothing easier was needed, not on a bar from last time, and never without the calm turn after it. It is only a try: a slip in it does not count, a clean one ticks nothing, and only its minutes are saved.
- **Never the same request four times running,** and at most ten goes at one spot in a lesson.
- In a stretch of more than eight bars, at most the two worst places get a spot.
- These rules are a start. The made-up learners below will show where one feels wrong: change it, and say so in "As built".

**What stayed** (first turn on a new day). The last line that went right with both hands, the way it last went: no My turn before it, no help on the keys. A bar left for today comes with it. Right: it says so, and the next line begins. Slips: the table above, for those bars only. One to three minutes. (It takes the place of Teach me's minute from memory at that point.)

### Help on the keys

Three levels, for each bar and each hand:

| Level | On the keys | Above the keys |
|---|---|---|
| All | dots, finger numbers and key names; drawn hands when the learner has them on | the hand's line |
| Hands | only where the hands lie (the coloured bars) | the hand's line |
| Music | nothing but right and wrong keys once played | the message only |

- A bar starts at All. One level less after a right try of that bar with that hand, one more after a slip in it.
- **Never less help in the same turn that adds the other hand or the beat.** One new thing at a time.
- "Show the dots" brings everything back for this turn. After three wrong keys on the same notes that bar's dots come back by themselves.
- As soon as the levels differ, the strip says each bar's in words ("music only", "dots on the keys"), as in the drawing.
- Choosing Hints or Hands by hand turns this off for the song: from then on the learner's choice holds. It says so once, and one tap turns it on again.
- **What a run saves about its help must be true:** when any of its bars showed key names, it is saved as one with names shown (`AttemptSpec.noteNamesShown`). The later checks and the mastery map read that.
- The words must fit the level: "Play the keys with a dot." is wrong where there are none.

### The screens

1. **The song's page.** In the header: the big button ("Start lesson 1", "Go on: lesson 2") with one line on what comes ("Bars 5–8: bars 1–4 again, only bar 8 is new. About 7 min.", or on a new day "First bars 1–4 again, to see what stayed."). **Just play stays beside it** (the owner asked for that button on 23 December); for a song from chords, so do Play along with the recording and Change the chords. The ring counts lessons. All the other ways in stand below under one heading, **"More ways to practise"**, folded to one row that names what is in it; once opened it stays open: See all the lessons (Teach me's page), Listen, Warm up, By heart, today's focus, hard parts, easier ways in, the mastery map, every step. What tells about the song (how it is built, the chords, about, the rating) stays outside it. The once-per-song offer of the hard parts stays; its "Skip: play the song" leads to the lesson. A song Teach me has no plan for keeps today's page.
2. **The lesson:** the practice screen with the drawing's two boxes, "My turn" and "Your turn", where the row of steps is; the music; the strip; one line on what to do and a smaller one on why; the keys; at most four buttons at a time. Title "Lesson 1 · Bars 1–4", under it "Left hand". The "Something's off" flag stays. **Look at it first at 1180 × 820 sideways**, the owner's iPad: both staves in view, nothing jumping between turns.
3. **Cards** (Teach me's own) lie over it; "Go on" or any piano key goes on.
4. **The end:** true sentences only ("Both hands, in time at 60%. Bar 4 took four tries, then it was right twice in a row."), "Go on: lesson 2", "Done for today".
5. **Teach me's lesson screen makes way for this one,** so that there are not two kinds of "lesson 1". Whatever it could do must still be possible: any lesson, any part of a lesson in any order, Hear it, skip. Its page with the map and all the lessons stays.
6. **No piano connected:** My turn plays, Your turn says "Connect your piano to take your turn" with the usual button, Skip works, nothing is saved.
7. Last, and small: **the Songs page's blue card and the small "Continue" link** open this lesson where today they would open the song's next step, and say so ("Lesson 2: bars 5–8"). A review, Carry on, Start here and the 5, 10 and 20 minute lessons stay as they are (they are Part 3 of the plan).
8. Last, and small: **a switch in Settings, "Say each step aloud"**, off at first: the iPad's own voice says the line before My turn, never while music sounds.

Between two turns there is time to read (about three seconds, keys and pedal up: `HandsFreePause`), and a tap goes on at once. Two sizes of text, narrow windows and VoiceOver as everywhere. Colour never tells anything alone.

### Steps nobody needed

A step without a tick is **not needed** when a ticked one asks for at least as much: its bars include these bars, with both hands or the same hand, In time if this one is (one that waits is covered by either), at this speed or faster. It is also not needed when its phrase is note for note an earlier phrase (`PieceOutline`) whose same step is ticked or not needed. "Perform" is never covered.

- One function in the core, worked out when shown, never saved. It says "not needed", never "passed" or "done".
- It answers "what is next", "how far" and "is the song finished" everywhere, or the Songs page would go on asking for steps that the lesson has made pointless. Look at every place that reads `completedSteps` (`grep` finds 48 lines) and decide for each; list the decisions in the pull request. "Every step done" must not be said where some were not needed.

### What is saved

One new optional entry by song beside `AppProgress.teachMe`: where the lesson stands (so that leaving and coming back goes on at the same turn), the bars left for tomorrow, each bar's and hand's help level, the lines skipped, the day, and whether the learner chose the hints. Read leniently, so that a damaged entry loses only itself; in the backup, the reset and "Delete this song", as `byHeart` and `teachMe` are. A lesson is done when its own steps are ticked or not needed. A skipped line is "skipped", never "done", and the big button goes on to the next.

### Facts already found in the code (check them; the code wins)

- **By heart is the precedent for a whole session on one practice screen:** the core decides (`ByHeartSession`), `Practice/PracticeByHeart.swift` obeys. After each saved run `completeObservation` → `continueJustPlay` → `continueByHeart(after:spec:)`, then `start(silencing: false)`, or `.betweenTakes` with `HandsFreePause`. New bars go in through `passageChanged()`, which does not draw again. Put the new code in a `PracticeLead.swift` of its own: `PracticeViewModel.swift` has 2,869 lines.
- **A turn as a step:** `apply(step:)`, then `start()`; the credit follows from `startedAssignment`. A turn without a step: as `chooseBars` does.
- **Help for one bar at a time:** `fromMemory` already switches off dots, names, hand lines, drawn hands, pedal and chord box for the bar due (`showDue`, `refreshKeyboard`, `refreshHandPosition`). `PracticePreset` and `helpSettings` hold the usual levels.
- **The first key that starts a run:** `handle(_:timeUs:)` does it for Just play's next round (`startUs = min(startUs, timeUs)`).
- **My turn** is `playDemo()`, which ends in `demoFinished()`.
- **Small exercises:** `openTapRhythm`; `PitchDrill` and `TransitionDrill` (a bar at a slower speed, two clean goes, nothing saved) open as sheets over the screen. `TeachStep.drillEntry` (and `HardParts.drillEntry`) make another little song, so it needs a practice screen of its own, as Teach me's "Find the chords" has now.
- **Which bar a slip belongs to:** `evaluations[].measureIndex`; By heart has already solved the extra key without a note. `troubleMeasures` does not list every bar.
- `continueHandsFree`, `focusCoach`, the transition offer, Help me fix this and the result card must all keep quiet in a lesson.
- Scripted lessons for pictures: `TeachMeLaunchScreen.swift` (`-uiScreen teach:…`) and `-uiAutoPlay teach-lesson`.

### Left over from earlier work, small, in the files you will have open

- Pictures 44 and 45 in `build.yml` need `WAIT=20` (they were taken before the music was drawn).
- In a narrow window "bars 5–8" can break after the dash; the small line under the song's title is cut off there with large text (picture 74k).

### Not in this version

Touch lessons and Today's lesson (Parts 2 and 3 of the plan), By heart inside a lesson, statistics about how well it teaches, sound effects, a setting to bring the old button back (the steps are one tap away), anything that guesses from more than the runs of this song. One line each in the pull request for any other idea.

### How it is checked

1. **Made-up learners play every song in the core tests, through the real grader,** over several made-up days: always right; always wrong in one bar; a weak left hand; right keys but uneven; slips by lot; getting worse as it goes. Songs from chords and one-handed songs too. For each: every lesson and every day ends; never the same request four times; a weak bar gets its spot and a bar without a slip never does; a bar left for tomorrow opens tomorrow; help follows its rules; the ticks are those the usual rules give. Count the goes, against today's step list.
2. **`swift run pianotool lead <song-id> [learner]`** prints lessons turn by turn: whose turn, bars, hand, mode, speed, each bar's help, the line on the screen, how it went. Without a song: every song and learner, the counts and the broken rules.
3. **Every sentence** is read back by the checker; a wrong one put in on purpose must be caught.
4. **In the cloud build:** scripted lessons (right all the way; a slip in one bar twice, to its spot and back; a bar left for tomorrow; left in the middle and opened again; the next day), with the right ticks saved and nothing else changed; the same grades as today for every other scripted run; the speed check.
5. **Pictures, series 79,** each stopped at that moment of a really played scripted lesson, at 1180 × 820 sideways first. The Mac job has about 45 minutes to spare (limit 200): drop the pictures of screens that go, and keep the new ones to about twenty.
6. **The owner** sees the pictures of two songs, then says yes or no.

### Pages to change with it

`docs/TEACH-ME.md` (its rule "Never forced. It opens only from its button": the owner agreed on 27 December that the song page's main button opens the lesson), `docs/GRADING.md` (a paragraph on what the lesson saves, and "not needed"), `docs/PIANO-SESSION.md` (what the owner should try, in short steps), `AGENTS.md` (the new command), and "As built" here. Not `docs/STATUS.md`: the coordinator keeps it.

### Two stops

- **A, after the core and before the screens.** Send the coordinator the printed lessons of Ode to Joy (every learner), Minuet in G, Für Elise, The Entertainer (first lessons and last ones), Clair de Lune and a song from chords, with the table over all songs. What the app decides, and how it says so, *is* the feature: the screens wait until it reads like a good teacher. "Not needed", what is saved and their tests need not wait.
- **B, after the pictures.** The coordinator shows the owner two songs. The pull request stays open until their yes.

## As built

**Where it is.** Core, `PianoCore/Sources/Curriculum/Lead/`: `LeadPlan` (the route: Teach me's lessons, then the song joined up), `LeadSession` (what comes after each run), `LeadHelp` (what the keys show, by bar and hand), `LeadHold` (shapes to find; a key that belongs to the next shape too may stay down), `LeadWords` and `LeadCheck` (the sentences, and the code that reads them back), `LeadOffer` (the big button), `StepNeeds` and `StepsFar` (not needed), `LeadLearner` and `LeadTrial` (the made-up learners). App: `Practice/PracticeLead.swift` runs a lesson on the practice screen, `Practice/LeadViews.swift` draws it from one value, `LeadLook`, that changes between turns only; `TeachMe/LeadPlans.swift` keeps the plans; `TeachMe/LeadLaunchScreen.swift` has the scripted lessons. Tests: `LeadTests`, `LeadTrialTests`, `StepNeedsTests`.

**Printing the lessons:** `swift run pianotool lead ode-to-joy uneven`.

**Different from the brief, and why**

| Brief | Built | Why |
|---|---|---|
| Find the chords is a card | It lies over the music only, and the lesson's own keys light up under it. It goes on when they are held | Reading where a chord is, is not finding it |
| One hand, then the other, then both | A lesson whose hands were played together already begins "Both hands at once" | Nothing is asked again just for the sake of it |
| Joining: the lines once more, then together | Only the line that was not just played | The other one was played a minute ago |
| My turn before every turn | None before a stretch of the whole song | Half a minute of listening to known bars |
| A slip goes to its spot | The first slip in a run that passed asks for that bar once; from the second on it stays until right twice running | One slip is often no more than that |
| Easier: one hand, slower, chords | Also one bar of two; at most ten goes for a place, three the same running | The made-up learners went round in circles |
| A beat that does not come | Tapped, then slower; then it waits for tomorrow, without the bars being called wrong | The notes were right |
| A turn given up | Nothing that asks more of those bars comes that day | It was asked for the harder thing straight after |
| What waited comes back until it goes | It opens two days at most, the look back takes two and a half minutes at most | A day must not be only yesterday |
| Skip | "Skip: I know these bars" ends the lesson, "Skip this" passes over a spot, a join or a card | Two different wishes |
| The lesson's steps with numbers along the top | "Parts" beside each lesson on the lessons' page | The same, any part in any order |

**Rules worth knowing before changing it**

- The core knows no screen, sound or clock. The app hands it each finished run and shows what it says next.
- Nothing about a lesson is published on a key press. `leadLook` changes between turns, and when a bar's dots come back.
- What the keys show less is taken from `PracticeHands`, not from the grader: the grades of a run are the same with and without dots.
- Bars the app cannot check (Clair de Lune 17–20) are "played, not checked": the lesson goes on and says so.
- A turn that is one note (or one chord) for that hand cannot be played with a slip: the right key that starts it ends it too, and a key pressed before it is no mistake.
- The faster try (`LeadAsk.Kind.faster`, `isOnlyATry`) is the one graded turn that is not a run of the song: the app takes a way of its own for it (`PracticeViewModel.finishTry`), and `LeadTrial` checks that it leaves nothing behind in the lesson either.
- A lesson never ticks "Listen". Once a song is started, Listen is not what comes next (`SongProgress.nextStep`), as in the practice plan.
- The scripted lessons in `build.yml` and `LeadTests.testWhatTheScriptedLessonsAsk` hold the same lists.
- "First try" is said only when nothing played before had all of those bars in it, with those hands and at least that beat, on any day and in any lesson (`LeadProgress.tried`). A line played once more before it is joined says "No slips, and on the beat." A song begun before 30 December 2026 did not keep this, so nothing in it is called a first try. Until then the app forgot what it had tried when it left a lesson, and said "First try" of bars played the day before; `LeadCheck` looked only inside one lesson and mostly missed it.

**Not checked:** any of it on a real iPad or piano; the words by a teacher; whether three seconds are enough to read, whether the help goes at the right moment, whether the minutes are right.
