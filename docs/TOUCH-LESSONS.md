# Touch lessons

Part 2 of `docs/TEACHING-PLAN.md` (read that part first; the owner said yes on 27 December 2026, and on the same day asked for this head start). Seven lessons of three to four minutes in how to make the sound: even, joined, short and light, louder and softer, the tune on top, hands together, the pedal.

**Status: both halves are written (28 December 2026, branch `claude/touch-lessons`): the lessons, their screens, and the two ways in. Checked by automated tests and, for the screens, in the simulator only. Every limit and every sentence is a draft; nobody has played it, and no teacher has checked it.** "As built", at the end, says where the work differs from this page, and why.

## What the learner will notice

1. **Hear two versions** and say which one is joined (or even, or short …). One tap answers.
2. **One sentence on how.**
3. **Play five notes.** First the question "Were they joined?", one tap, then **a picture of your sound beside the one to aim for**.
4. **One goal, twice in a row.** Not there: the picture shows where, and one true sentence says it.
5. **The same touch in two bars of your song.** No fitting bars: the lesson ends without it.

## Now: the first half, without screens

1. **Measures.** Two are missing: short and light (how long each key is down, and whether it gets louder), and louder and softer (five notes that grow; two notes, heavy then light). The other five exist in `TechniqueMetrics` and `PedalReport`; check whether they hold for as few as five notes (`measure` was made for passages), and put what is new in files of its own. The hint after an ordinary run, the saved figures and the grades must stay exactly as they are.
2. **Goals.** For each lesson: met, not yet and why, or *cannot tell* (wrong notes, too few notes, keys without loudness, no pedal connected). Cannot tell is never "not yet".
3. **All limits in one place,** each marked "draft" with where it comes from. Loudness only compares notes of the same try: the numbers depend on the piano's Key Touch setting. The owner's playing will replace the drafts, so changing a limit must be a one-line change.
4. **Seven lessons as content,** in a generated file of their own (a new Python file in `tools/`, a new file in `Content/`), with the words for every step and outcome. The Roland FRP-1 is what the owner has; check what its cable sends for the pedal in our own code and notes, and guess nothing.
5. **The two versions to hear,** as timed keys with length, loudness and pedal, in the form `ComparisonPlayback` plays. The difference must be plain to a beginner, and be the only difference: the "not joined" version is no slower and no louder. The better one is not always first.
6. **The picture of the sound,** as shapes worked out in the core (like `HandSVG`): each note a bar, its length the time the key was down, its height or thickness the loudness, a gap seen as a gap, the pedal below. Never by colour alone. `pianotool` writes it as an SVG, yours and the goal side by side. Look at every one yourself.
7. **Two bars of the learner's song:** a function that finds them for each touch (joined: slurred or stepwise notes; short: staccato; the tune on top: a known tune hand; the pedal: marked changes), or says there are none. A count over all songs.
8. **A session that decides,** as `ByHeartSession` does: the core says what comes now, a later screen obeys. Every step can be skipped or repeated.
9. **The owner's ten minutes:** short numbered steps in plain words (five notes, each way, three times), using the app as it is today, and how the playing reaches us. Find out from the code which of today's saved data holds key-down, key-up, loudness and pedal; if none does, say so and propose the smallest addition. Do not build it yet.

**Later, the second half:** the screens, the button in the hint after a run ("Joined notes, 3 min"), the place in the warm-ups and under Theory, At the piano, the pictures and the owner's limits.

## Rules that do not bend

- **True sentences only.** The app hears keys and pedal. It cannot see a hand, wrist or shoulder, so it never says what one did. Advice on moving is one short sentence, apart from the rest, marked as a draft no teacher has checked.
- Plain words, short sentences, no scolding or gushing, no points or streaks. "Bar", never "measure". "Right" and "left" mean hands, so a good try is called something else ("No gaps.", "Evenly loud.").
- Public domain or original notes only; five-finger patterns are fine. No text, picture or exercise from a method book or another app.
- Nothing about the owner goes into the repository: no name, no email, no recordings of their playing.
- No microphone.

## Files

Yours: new files only (for example `PracticeEngine/Touch/`, `Curriculum/Touch/`, a new Python file in `tools/`, a new file under `Content/`, a new `pianotool` command in its own file, new tests), and this page. **Not yours now, "The app leads" is working in them:** everything under `App/PianoTutor/`, `Models.swift`, `LessonEngine.swift`, `Curriculum/Lead/`, `TeachMe/`, `build.yml`, `docs/STATUS.md`. `pianotool/main.swift` gets a line or two at most. If the lessons need one of these, write down what and why, for the second half.

## How it is checked

- **Made-up playing** with known gaps, lengths, loudness, spread and pedal, put through the real measures: each goal is met when it should be, missed when it should be, and stands well clear of its limit in both directions. Playing with human unevenness of a sensible size must be able to pass. The two versions to hear must fall on the two sides of the goal.
- A checker written apart from the wording reads every sentence back against what was played.
- The whole core suite and the crash probes, once at the end. Automated only: nobody has played it, so say "draft".

## The stop

Send the coordinator, in at most two messages: one whole lesson as the learner reads it (Joined) and the other six in short, the table of limits with their sources, the count of songs with fitting bars, the owner's steps, what differs from this page, and what is not done. Push to the branch with `[skip ci]`. **No pull request and no cloud build for the first half:** the same chat goes on with the screens when the coordinator says that "The app leads" is in.

## The owner's ten minutes

Today's app already saves what is needed. Every finished run of a **song** keeps each key's moment, loudness and release, and the pedal (`recordAttempt`, `TraceStore`: the last ten runs of each song), and Settings can put the recordings in one file. Lesson exercises and warm-ups save no recording, and neither does a run ended with Stop. So the tries are written as a small piece, `docs/touch-test/touch-test.musicxml`, imported like any score. No change to the app is needed.

**For the owner**

1. Get the file `touch-test.musicxml` onto the iPad (the chat sends it): tap it, then **Save to Files**.
2. Connect the piano. Plug in its pedal. Leave Key Touch as you always have it.
3. In the app: **Songs → Add → From a music file**, choose the file, then **Add to my songs**.
4. Open **Touch test** and press **Just play**. Check that it says **Wait for me** and **both hands**, then press **Start**.
5. Play all 33 bars. Every way comes three times, one bar each, at any speed you like. Lift hands and pedal between bars. A wrong key does no harm: go on.

   | Bars | Play it like this |
   |---|---|
   | 1–3 | Even and joined, as well as you can |
   | 4–6 | A small gap after each note |
   | 7–9 | Each note short and light |
   | 10–12 | Start softly, each note a little louder |
   | 13–15 | Two notes: the first heavy, the second light |
   | 16–18 | Both hands, the right hand clearly louder |
   | 19–21 | The same, both hands equally loud |
   | 22–24 | Both hands, each pair as one sound |
   | 25–27 | Four chords. Press the pedal after the first; at each new chord, up and down again |
   | 28–30 | The same chords, with the pedal held down all the way |
   | 31–33 | One hand, no pedal: start softly, grow to the top note, then fade again |
6. Play to the very last chord and let go, then press **Stop**. (Stop before the end throws the try away.)
7. **Settings → More settings → About and diagnostics → Export diagnostics → Create the file → Save or send**, and give the file to the chat. It holds your recent playing in every song, your settings, the piano's name in the app and the iPad's model; no name and no sound.

The chat then runs `swift run pianotool touch read <file>`: every try's gaps, lengths and loudness, and which pedal values arrived. **The file never goes into the repository**; only the new limits do. Bars 31 to 33 ("11 rise, fall") came on 30 December 2026, for a later touch lesson; a recording of the piece with 30 bars is not read, and the command says so in a sentence.

## As built (the first half)

| Part | Where |
|---|---|
| Limits, all drafts, one line each, with their source | `PracticeEngine/Touch/TouchLimits.swift` (`pianotool touch limits`) |
| Reading a try; the figures; met, not yet, cannot tell | `TouchTask.swift`, `TouchJudge.swift` |
| The two versions to hear | `TouchVersion.swift` |
| The picture, as shapes with no colours | `TouchPicture.swift` (`pianotool touch pictures <folder>`) |
| Lessons and all words | `tools/build_touch_lessons.py` → `Content/touch/touch-lessons.json` (`pianotool touch lessons`) |
| Sentences, session, bars of a song, checker | `Curriculum/Touch/` (`TouchLesson`, `TouchSession`, `TouchBars`, `TouchCheck`) |
| The owner's ten minutes | `TouchTest.swift`, `docs/touch-test/` |
| Tests | `TouchLessonTests` |

**The five measures the app has.** Hands together, balance and overlap give the same figures for five notes as `TechniqueMetrics` (a test compares them), and the pedal uses its rule unchanged. But its *verdicts* were made for long passages: a share of joins or an average hides one bad note in five, and its evenness figure counts the first and last note as exactly on time. So the lessons judge each note, and name the one that stands out. The hint after a run, the saved figures and the grades were not touched.

**Different from this page, and why**

- **Short and light asks for ten notes,** five joined and then the same five short. "No louder" needs something to compare with, and loudness may only be compared inside one try.
- **Louder and softer has two parts** (five that grow, then heavy and light), each with its own two versions and its own twice in a row.
- **"Were they joined?" is asked once for each part,** before its first picture, not on every try. After three tries that are not there yet, the two versions are played again.
- **The two bars of the song are not marked.** The goals are made for the exercise's notes; the lesson says "Nothing is marked here. Listen for yourself."
- **The picture stands on one line, not on a staff:** as tall as loud, as wide as long, so a gap is a hole. What stands out has a word and a hatched frame. The one to aim for is drawn at the learner's own speed and loudness.
- **"Yes" and "It was the other one" answer the tap**, so that "right" is never praise.
- **`ComparisonPlayback` has no pedal,** so notes the pedal holds are written as longer notes. They sound the same.
- **The pedal of the FRP-1:** nothing in our code or notes says what its cable sends, and a web search found nothing. The app counts a value of 64 or more as down. The owner's file will show the values.

**Two bars of a song** (`pianotool touch bars -v`; the 69 songs, 28 December): even 34, joined 28, short **0**, louder 28, the tune 66, together 59, the pedal 7. Every song has bars for at least one.
- Short: no song in the app has staccato dots in its notes, so today this lesson always ends without bars, except with an imported score that has them.
- Joined: a song marked as of mixed touch counts only where it has slurs, and the app's own songs have none written.
- Louder: the app does not keep a score's swells, so these are bars where the tune climbs five notes. That it should grow there is our musical advice, not the score's.

## As built (the second half)

| Part | Where |
|---|---|
| Listening: when a try starts, when it is over, the pause, the pedal, the cable | `Curriculum/Touch/TouchRun.swift` (tested without a screen) |
| What is saved, the lesson behind a hint, the song for the two bars | `Curriculum/Touch/TouchOffer.swift`, `AppProgress.touch` |
| The screen, the picture, the two ways in | `App/PianoTutor/Touch/` |
| The cloud build's pictures, series 80, and what each scripted lesson saved | `TouchLaunchScreen.swift`, `.github/workflows/build.yml` |

**The limits: a good try is hardly ever refused now.** Two were loosened: hands together from 50 to 65 ms, and a gap between joined notes from 30 to 45 ms. In made-up playing (each key 15 ms early or late, 4 steps louder or softer; not measured from anyone), 2000 tries of each kind:

| | A good try passes | The other version is refused | A good try with one plain slip is refused |
|---|---|---|---|
| Even | 99.2% | 100% | 100% |
| Joined | 99.5% | 100% | 100% |
| Short | 100% | 100% | 100% |
| Louder (growing) | 100% | 100% | 99.5% |
| Heavy, light | 99.7% | 99.4% | 97.8% |
| The tune on top | 100% | 100% | 100% |
| Hands together | 99.1% | 100% | 99.8% |
| The pedal | 100% | 100% | 100% |

The price: a pair of keys up to 65 ms apart, or a gap up to 45 ms, passes without a word. `testHumanUnevennessCanPass` keeps every lesson above 98 in 100 good tries. For heavy and light, for the tune and for the pedal "one plain slip" is a whole try with nothing louder, or one pedal change left out.

**Decisions**

- **Playing starts a try.** From the sentence on how, and from a picture, the first note of the exercise starts the next try, so the hands can stay on the piano. Not when the goal is met, not on a question, and not straight after other notes than the ones asked for (then after 0.7 s of quiet).
- **A try that stops is handed in by itself** 6 s after its last key, or 2.5 s when every note was played but a key or the pedal stays down.
- **The pedal lesson shows whether a pedal arrives** before anything is judged ("No pedal heard yet. Press it once to see that it arrives."). A try without one is "can't tell", never "not yet", and takes nothing away.
- **Saved: one entry for each lesson finished,** with how many times and the last day (`touch`). Finished means that every goal was met; a lesson with a part skipped saves nothing. It is in the backup, is cleared by the reset, whose message names it, and changes no song, step, grade, skill or practice time.
- **The two bars at the end** come from the song the learner came from, otherwise from the song practised last that has bars for this touch. With none, or for short and light, the lesson ends without them. They can be read and heard there, or played with nothing marked.
- **The button in the hint** is in the result's Details, where the hint is, only after a passed run and never in a lesson of The app leads. Uneven timing opens Even notes, hands apart opens Hands together, a covered tune opens The tune on top, gaps in joined notes open Joined notes. "Let the long notes ring for their full length" opens nothing, because it is about counting. The pedal's lines open The pedal when a change was not clean and the hint has no button of its own. At most one button.
- **The hint's words are unchanged,** so they do not name a bar as the example on this page does ("There were gaps in bar 5"): the saved figures have no gaps by bar.
- **On the Learn page** (called Theory until January 2027) the next one is on the blue card at the top, and all seven are a page of their own, one line under "Touch and warm-ups".

**Left out:** the place in the warm-ups (another piece of work has them), and louder, softer and short as a hint after a run, which the app does not measure there.

**What waits:** the owner's ten minutes, then the limits from them, then `TouchLimits.areDrafts`.
