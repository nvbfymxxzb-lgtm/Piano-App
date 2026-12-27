# Touch lessons

Part 2 of `docs/TEACHING-PLAN.md` (read that part first; the owner said yes on 27 December 2026, and on the same day asked for this head start). Seven lessons of three to four minutes in how to make the sound: even, joined, short and light, louder and softer, the tune on top, hands together, the pedal.

**Status: at work since 27 December 2026, everything except the screens.** The screens wait until "The app leads" (`docs/THE-APP-LEADS.md`) is merged. "As built", at the end, says where the work differs from this page, and why.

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
