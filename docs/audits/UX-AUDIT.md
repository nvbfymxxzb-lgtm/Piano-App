# Piano Tutor: UI and UX audit (read-only)

**Audited:** branch `main` at commit `f57cdab` ("STATUS: first build against the new speed baseline"), 7 Dec 2026. `main` already contains `claude/audit-fixes`, `cursor/combined-install` (PR #6), `cursor/audit-fixes-5-6` (PR #7) and `claude/three-songs`, so it is the newest branch that combines all the work.
**Screenshots:** the `ci-screenshots` branch, made from build `66819b0` (one commit before `f57cdab`; the only change after it is to the status doc).

**How each point is known:**
- **[screenshot]**: seen in the cloud build's **simulator** screenshots. These are not checks on a real iPad. The simulator is a **13-inch** iPad (every image is 3:4). The "sideways" images are that same screen laid out sideways and scaled down. Nothing was shot on an 11-inch iPad or an iPad mini.
- **[code]**: read in the source, with the file and line given.
- **[guess]**: worked out from the code or screenshots but not seen. Needs a check on the iPad.

Nothing in the repo was changed. Nothing here is teacher-checked or real-piano-checked.

---

## Part 1: Broken or wrong

### B1. The two "move your hand" cues disagree, and the hint strip says "get there early, on the note before" when there is no note before
- **What:** in a phrase step, the hint strip says, for example, "Left hand moves: finger 5 to G. Get there early, on the note before." on the **first note of the passage**. At that same moment the cue line under the music says nothing about moving; it shows "Tap an earlier measure to go back to its start."
- **Where:** practice screen, hint strip and cue line.
  - The hint strip's tips are worked out over the **whole piece** (`PianoCore/Sources/Curriculum/FingeringTips.swift:11,16`, through `HarmonyHints.make`, `HarmonyHints.swift:38`).
  - The cue line uses only the **current passage** (`App/PianoTutor/Practice/PracticeViewModel.swift:527`, `553–562`).
  - So the first note of a passage counts as a "move" in one and not in the other.
- **How known:** [screenshot] `45-hands-clair-landscape` (bar 5, "Right hand moves: finger 1 to G♭") and `46-hands-gymno-landscape` (bar 5, "Left hand moves: finger 5 to G"). In both, the cue line shows no move. [code] as above.
- **Who and how badly:** anyone practising a phrase step with the hint box on, which is the default and most steps. Two cues that disagree undermine trust in both, and "on the note before" is impossible advice at the start of a passage. **High.**
- **Fix:** work the strip's move tips out from the same passage notes the cue line uses, or drop the move tip on a passage's first note. Use one sentence in both places (see C3).

### B2. Fingering tips still show with the hand guide Off, and during "check without help" runs
- **What:** Settings says Off means "No finger numbers from the app, and no hand-move cues". But the hint strip keeps showing "Left hand chord C E G: fingers 5 3 1" and "Right hand moves: finger 1 to …". The strip also stays on during the practice plan's check without help (the `unassisted` and `hideHandGuide` screens), which hide note names and the hand guide.
- **Where:**
  - The strip is switched only by its own setting (`PracticeView.swift:70–76`).
  - The fingering line is always added (`HarmonyHints.swift:38`).
  - The Off wording is in `PianoCore/Sources/Curriculum/Models.swift`, `HandGuideLevel.explanation`.
- **How known:** [code].
- **Who and how badly:** learners who turn the guide off on purpose, and every check without help, which then isn't one. **Medium-high:** the app breaks its own promise.
- **Fix:** hide the strip's fingering part when the hand guide is Off. Hide the whole strip when `unassisted` or `hideHandGuide` is set.

### B3. Start works with no piano connected
- **What:** with no piano, the screen first says "Connect your piano to be graded…". Pressing Start still begins a run, and the message is replaced by "Play the keys with a dot." In Wait for me it waits forever. In In time it runs to the end with nothing heard. [guess] It is probably graded as all notes missed, and may be saved as a failed run.
- **Where:**
  - `PracticeViewModel.swift:671–684`: `start()` has no connection check.
  - `PracticeView.swift:1056–1062`: Start is disabled only during Listen or the release tail.
  - `PracticeViewModel.swift:362`: the message is shown only before Start.
  - A disconnect is handled only when the connection changes during a run (`PracticeViewModel.swift:896–904`), not when there never was one.
- **How known:** [code]. What gets saved is a [guess].
- **Who and how badly:** anyone who opens a song before the Bluetooth link is up, which is common after the iPad wakes. It is confusing and may record a false failure. **High.**
- **Fix:** while not connected, turn Start into "Connect piano", which opens the connection steps. Or keep Start but show "No piano connected: nothing will be graded" and save nothing.

### B4. Held sideways on 11-inch iPads and the iPad mini, a whole line of music probably doesn't fit at "Music stand" size, and no test would notice
- **What:** the screen keeps the whole current line (both staves) in view only when the line fits.
  - Every screenshot is of a 13-inch screen.
  - The browser test that "checks every measure of every song" (`tools/notation-test/test.js:11,45,63`) has three gaps:
    - it draws at zoom **1.0**, but the app's default "Music stand" is **1.5** (`Models.swift`, `MusicSize.zoom`);
    - its window is 1180×560;
    - it **skips** any line taller than the window.
- **Rough estimate [guess]:** sideways on an 11-inch iPad (834 points tall), the space left for music is about **300 points**. That is the screen minus the step strip, the hint strip (56), the cue line, the keyboard (112), the hand caption and two rows of controls (`PracticeView.swift:16,75,85`). Line heights measured from the 13-inch screenshots at stand size:
  - Minuet: about 260 points.
  - Clair de Lune: about 310.
  - Gymnopédie, with the bass rests and finger numbers below: about 390.
  - So some lines will not fit. When that happens the page shows the top of the line and scrolls only to keep the current note visible, so the low bass notes can drop below the hint strip. The iPad mini sideways (744 points) is worse.
- **Who and how badly:** sideways is the main way the screen is used on a music stand. If the guess is right, the bass staff gets cut off while playing. **High if confirmed.**
- **Fix:**
  1. Run the browser test at zoom 1.5, with windows sized like the music area on 11-inch (about 1194×300) and mini (about 1133×230) screens held sideways. Fail when a line doesn't fit instead of skipping it.
  2. Add 11-inch and mini sideways screenshots.
  3. In the short sideways layout, fold the hint strip into one line beside the cue line, and put the controls on one row while idle. Or choose a zoom per song so one line always fits.
- Keep the speed budget: the score is still drawn once.

### B5. With large text, step names are clipped, the hint strip is cut short, and the music shrinks to about one and a half lines
- **What:**
  - The step chips show only half of "Phrase 1" and "Hands together" (cut at the top and bottom).
  - The hint strip ends in "Next: G major. Keep G; the other…".
  - The connect message takes two lines.
  - The controls take three rows, so the music area holds just over one line.
- **Where:**
  - The hint strip has a fixed height of 56/66 points while its text grows (`PracticeView.swift:75`, `1222–1223`).
  - The step strip is a `LazyHStack` inside a horizontal `ScrollView` held with `.fixedSize` (`PracticeView.swift:713–731`). [guess] The lazy stack measures the chip height wrongly at large sizes.
- **How known:** [screenshot] `28-large-text-practice` (accessibility-large text, portrait). [code] as above.
- **Who:** anyone using a larger iPad text size, often older learners reading from the bench. **Medium-high.**
- **Fix:**
  - Size the hint strip with `@ScaledMetric`, or at accessibility sizes show one column at a time.
  - Use a plain `HStack` for the chips, or give them a scaled minimum height.
  - Consider not letting the iPad text size enlarge the music as well; "Music size" already does that.

### B6. In Split View, the "the app cannot see your hands" sentence is cut off
- **What:** at one-third width:
  - the caption reads "…put each finger. The app can…";
  - the three hint columns each show a couple of words ("Left hand chord C E G: fingers…");
  - each line of music holds one measure;
  - the drawn hands' finger numbers are too small to read.
- **Where:**
  - The caption is limited to one line with `.lineLimit(1).minimumScaleFactor(0.8)` (`PracticeView.swift:89–96`).
  - The strip always has three columns (`PracticeView.swift:1188–1221`).
- **How known:** [screenshot] `40-split-playing`.
- **Who and how badly:** Split View users. The honesty message about the hands is the part that is lost. **Medium.**
- **Fix:** shorten the caption ("Suggested position. The app can't see your hands.") and allow two lines. Stack the hint strip into one column when narrow.

### B7. Note names use sharps even in flat keys
- **What:** the app's own note names always use sharps. In a piece where the music shows B♭, the app says A♯. This affects:
  - keyboard key names (`PracticeViewModel.swift:1109`, `SpelledPitch.from(midi:)` with its sharps default);
  - wrong-note feedback, "Not A♯4. The note is …" (`:852`);
  - the cue line, "Move your hand: finger 2 on A♯4" (`:562`);
  - VoiceOver's keyboard description (`KeyboardView.swift:120–125`).
- **Example songs:** flat keys such as Auld Lang Syne (F), Clair de Lune (D♭) and the F-major part of The Entertainer.
- **By contrast:** the hint strip uses the score's own spelling (`FingeringTips.swift:14–15`), so the strip and the cue line can name the same key differently.
- **How known:** [code].
- **Who:** beginners in flat keys, who are told a name that isn't on the page. **Medium.**
- **Fix:** take the name from the score note (`pitch.name`) wherever a note is known. Otherwise use flats when the key has flats.

### B8. Long messages are cut to one line when the iPad is sideways
- **What:** when the screen is short (sideways), the main feedback line is held to one line (`PracticeView.swift:230`: `lineLimit(compact ? 1 : 2)`, shrinking to 70% at most). Two long messages can't fit:
  - the disconnect message, "The piano disconnected. Practice is paused and nothing is marked wrong. Reconnect and carry on where you stopped.", about 110 characters (`PracticeViewModel.swift:904`);
  - the Easier ways opening message, about 190 characters (`:365`).
- The calming part ("nothing is marked wrong") is what gets cut.
- **How known:** [code]. In portrait the disconnect message already needs two lines ([screenshot] `15-play-disconnected`).
- **Who:** sideways users when Bluetooth drops. **Medium.**
- **Fix:** shorter versions: "Piano disconnected. Paused; nothing marked wrong." and "Grey notes are left out and not graded. Press Start."

### B9. "This line:" on the hint strip is not the line on screen
- **What:** the strip's "This line" is always a four-bar group counted from the first full bar (`HarmonyHints.swift:32,61–62`). On screen a line holds anything from 1 to about 7 bars, depending on width and music size.
- **How known:** [screenshot] `46` shows 7 bars on the line, while the strip lists bars 5–8 as "This line". `40` shows one bar per line. [code] as above.
- **Who:** anyone matching the strip to the music. **Low-medium:** confusing rather than harmful.
- **Fix:** say "Bars 5–8:" with real bar numbers, or "This phrase:", using the song's phrases.

### B10. Some chord descriptions are wrong in specific cases
- **What:** each case below is from `HarmonyHints.swift`.
  - **Role ignores the chord's type** (`:178–188`). Any chord on the home note is called the "Home chord", including a D7 in D major, which leads away to G, or a C minor in C major.
  - **Numerals blur two chord types** (`:174`). Major-seventh and dominant-seventh chords both get a plain "7". Gymnopédie shows "Gmaj7 … IV7" and its Dmaj7 would show "I7", which most chord charts read as a different chord.
  - **The key comes only from the key signature** (`:85`). A passage that changes key without a new signature gets numerals and "comes home to G" for the old key.
  - **"Four steps up from home"** (`:183`) is ambiguous. The IV chord's root is the 4th note of the scale but only three steps above home, so a learner counting keys or steps will get it wrong.
- **How known:** [code]. [screenshot] `46` shows "IV7" beside "Gmaj7". The chords in the screenshots I spot-checked were otherwise right:
  - Ode to Joy: C, G/B = I, V; "Keep G" for C→G is right.
  - Prelude in C: C → Dm7 → G7 → C, and "Keep C" is right.
  - Gymnopédie: Gmaj7 / Dmaj7, "Same chords as bars 1–4".
  - Minuet and Clair de Lune: key hints and key signatures right.
  - Chord fingers G B D = 5 3 1 and B D G (first inversion) = 5 3 1 are the usual left-hand fingers.
- **Who:** learners using the numerals to learn harmony. **Low-medium.**
- **Fix:**
  - Give a role only when the chord type fits the key.
  - Write "maj7" for major sevenths.
  - Hide the numeral for chords outside the key.
  - Reword IV as "Built on the 4th note of the scale; often leads back to D."

### B11. "Passed, with 1 slip" but every note on the music is green
- **What:** the result says "Passed, with 1 slip. That was secure. Move on to the next step." and outlines bar 1, yet every note in bar 1 has a green tick. A wrong extra key isn't drawn anywhere, so the learner can't tell what the slip was. "Secure" next to "1 slip" is also a mixed message.
- **How known:** [screenshot] `14-play-wait-one-slip`.
- **Who:** every learner who reads the result. **Medium.**
- **Fix:** mark the wrong press on the music (a small ✕ badge at that beat, one extra element and no redraw) or name it in the panel ("You played F where E was due, bar 1"). Drop "secure" when there was a slip.

### B12. Changing Hand size doesn't reach a practice screen that is already open
- **What:** the hint strip's chord fingers are worked out once, using the hand size at that moment (`PracticeViewModel.swift:39–40`, `lazy`). Nothing watches the Hand size setting (`PracticeView.swift:120–126`). The drawn hands pick up the new size on the next run (`:527`), so the strip and the drawn hands can show different fingers. Settings is its own tab, so the practice screen stays open behind it.
- **How known:** [code].
- **Who:** anyone trying Average and then Smaller. **Low.**
- **Fix:** watch `handSize` and rebuild the hints and the guide.

---

## Part 2: Could be better

### C1. The drawn hands are hard to find
- **What:** Full is reached only through the Settings tab, then the Practice section, the 9th row down. The practice screen has no switch, and the default is Light.
- **How known:** [screenshot] `39-settings-hand-full`, `04-practice`. [code] `ProgressAndSettings.swift:203`.
- **Who:** every new learner. **Medium.**
- **Fix:** add a "Hands" button beside "Some help" and "Loop" with Off / Numbers / Drawn hands. It is disabled during a run, like the others. The welcome page could say where it is.

### C2. The drawn hands' finger numbers are tiny and sit in the black-key area
- **What:**
  - Fingertip numbers are 10–14 points (`KeyboardView.swift:166`). From the bench they are unreadable in the screenshots.
  - The fingertips are drawn at the far end of the keys, among the black keys, so a finger on D can look as if it is on D♯. Example: [screenshot] `37` crop, right-hand finger 2.
  - The "cannot see your hands" caption is small grey text.
- **How known:** [screenshot] `37`, `43`, `45`, `46`. [code].
- **Who:** Full users. **Medium.**
- **Fix:**
  - Put the finger number inside each key's dot (the dot now shows R or L), in the lower, white part of the key, at 16 points or more.
  - Keep the hand colour for R and L.
  - Show the caption larger, once per screen, or as the first line of the cue line when Full is turned on.

### C3. The move cue's wording and icon
- **What:**
  - "Move your hand: finger 5 on G2" doesn't say which hand.
  - It uses octave numbers ("G2") that the hint strip doesn't use.
  - Its icon shows up-and-down arrows (`PracticeView.swift:237`, `arrow.up.and.down.circle`), but hands move sideways.
- **How known:** [code].
- **Fix:** one sentence in both places, for example "Left hand: move so finger 5 is on G". Use the `arrow.left.and.right` icon.

### C4. The hint strip is busy and small for reading from the bench
- **What:**
  - It has three columns of 15–17 point text that change every bar during a run.
  - The tip column is grey on grey, about 3:1 contrast [guess], below the 4.5:1 guideline for small text.
  - The Roman numeral appears with no label ("C major I"), and the "I" looks like a stray bar line.
  - Reading three columns at tempo in In time isn't realistic.
- **How known:** [screenshot] `04`, `13`, `37`. [code] `PracticeView.swift:1185–1231`.
- **Fix, two options:**
  - (a) During In time, show only one line (the fingering tip, else the chord) and keep the rest for Wait for me and idle.
  - (b) Keep three columns, but use primary-colour text one size larger and write "Chord I".
  - Either way, add "Automated, not checked by a teacher" to the setting's explanation. The code comment says so, but the screen doesn't.

### C5. The "Some help" button looks like a request for help
- **What:** the button's title is the current help level, with a lifebuoy icon.
- **How known:** [screenshot] `04`.
- **Fix:** label it "Hints: Some", or "Note-name hints".

### C6. Very many steps
- **What:** a 16-bar level-1 song has 29 steps. Clair de Lune has 106 ("Step 9 of 106"). The strip shows about 8.
- **How known:** [screenshot] `02`, `45`.
- **Fix:** group the strip and the song page by phrase ("Phrase 2 · 3 of 6"), with finished phrases folded closed.

### C7. Retrying takes an extra tap
- **What:** "Try again" only clears the marks (`PracticeView.swift:607–608`), so Start is needed afterwards. "Next step" also needs Start. The result panel shows Try again while Start is visible below it.
- **How known:** [code], [screenshot] `14`.
- **Fix:** make Try again and Next step start the count-in straight away, or drop Try again and make Start the prominent button.

### C8. No reading ahead when sideways; the page turns exactly on the next line's first note
- **What:** the page moves only when the current line isn't fully visible (`notation.js:199–211`). Sideways, the next line is hidden behind the hint strip, so the learner can't glance ahead before the turn.
- **How known:** [code], [screenshot] `43`.
- **Fix:** turn the page when the current note reaches the last bar of the line. Still no redraw and no animation, with Reduce Motion still respected.

### C9. The top of the first line is clipped
- **What:** the tempo mark "♩=108" is cut at the top.
- **How known:** [screenshot] `04`, `43`.
- **Fix:** include the tempo text in the line's measured top, or add top padding.

### C10. A music-load error is a dead end with raw technical text
- **What:** it shows "This score could not be drawn: <script error>" on a frosted card, with no button.
- **Where:** `NotationView.swift:76`, `PracticeView.swift:256–262`.
- **How known:** [code].
- **Fix:** "This piece couldn't be shown." with "Back to songs" and "Try again" buttons. Put the technical text behind "Details".

### C11. The hint strip after a run describes the wrong bar
- **What:** after a run, the strip shows the last bar played, not the outlined "measure to work on".
- **How known:** [screenshot] `14`: the strip describes bar 4 while bar 1 is outlined.
- **Fix:** when the result shows, show the hint for the outlined bar.

### C12. Wording a non-musician may trip on
- **What:**
  - "Level 1 · Consolidate" for the first level, and "Even figuration" (`SongsView.swift:373`).
  - Music size "Closer" actually means *smaller* music (`Models.swift`, `MusicSize.title`).
  - "secure", "later check(s)", "Easier ways in".
  - Song tags "You: about right".
  - "Step 4 of 29: Phrase 1: hands together" (two colons).
  - The connection steps name one brand's companion app.
- **How known:** [screenshot] `02`, `39`, `15`. [code].
- **Fix:**
  - "Level 1 · First pieces", "Smaller music".
  - "Passed cleanly", "Review on a later day".
  - "Melody first (easier versions)".
  - "Your rating: about right".
  - "Step 4 of 29 · Phrase 1, hands together".

### C13. The count-in is shown over a blur
- **What:** the count-in number sits on a blur over the music (`.regularMaterial`, `PracticeView.swift:66`). UX-PLAN's rule is "no material or blur over the music during a run".
- **How known:** [code].
- **Fix:** use a solid background.

### C14. Speed risk
- **What:**
  - The practice screen watches both the app model and the practice model, so its whole body is rebuilt on every key.
  - The keyboard isn't `Equatable`, and it redraws every key, each with its own small stack of shapes.
  - The new baseline already allows 108 stutters over 50 ms in The Entertainer (simulator).
- **How known:** [code] `PracticeView.swift:5–6`, `KeyboardView.swift`. [code] `docs/UX-PLAN.md` speed budget.
- **Fix:** UX-PLAN's own first step: move the held notes into a small object that only the keyboard watches, and make each key view equatable.

### C15. Small visual gap on the Today card
- **What:** the Today card leaves an empty gap before "Review Ode to Joy". It looks like a missing icon.
- **How known:** [screenshot] `02`.
- **Fix:** add the icon or remove the gap.

**Accessibility that is already good (keep it):**
- Marks on the music and keys pair colour with a tick or ✕.
- R/L letters on the hand dots.
- 44-point minimum tap sizes on controls.
- VoiceOver labels on steps, controls and the keyboard, including "Advice from the music, not a check of your hands", and the result announced aloud.
- Reduce Motion respected by the page turn and "well done".
- The welcome page says "It cannot see your hands" plainly.
- [code]/[screenshot].

---

## Top 5 changes to make first
1. **Make the hand-move cues agree** (B1 + C3). Use the same passage notes and one sentence in both places, and never say "on the note before" on a passage's first note.
2. **Make sure a whole line fits when the iPad is sideways on 11-inch and mini screens** (B4 + C8). Test at the app's real zoom and those window sizes, add those screenshots, and tighten the short sideways layout.
3. **Block or redirect Start when no piano is connected** (B3).
4. **Fix the hint strip:**
   - respect Hand guide Off and checks without help (B2);
   - size it for large text and Split View, without losing the "can't see your hands" sentence (B5, B6);
   - make "This line" name real bars (B9).
5. **Put a hand guide switch on the practice screen and enlarge the finger numbers** (C1 + C2).

Close behind: name notes as the score spells them (B7), and show the slip on the music (B11).

---

## Questions only the owner can answer at the real piano
1. With the iPad sideways at "Music stand" size, play Gymnopédie (bar 5 on) and Clair de Lune (bar 5 on). Do you always see both staves, including the lowest bass notes, of the line you're playing?
2. From the bench, without leaning in, can you read the hint strip and the finger numbers on the drawn hands?
3. During In time, does the hint strip help, or does it pull your eyes off the music? Would you rather see it only in Wait for me?
4. In Full, do the drawn hands match where your hands actually go in Ode to Joy bar 1, Minuet bar 1 and Gymnopédie bar 5? Does "Smaller" fit your hand better?
5. In In time at 60% and 80%, does "Move your hand" appear early enough to act on?
6. With the piano switched off, open a song and press Start, in Wait for me and in In time. What happens, and does a "Not yet" appear in Progress afterwards?
7. Does the page turn at a comfortable moment, or would you like to see the next line sooner?
8. Do 29 steps for a short song feel right, or would fewer, bigger steps suit you?
9. Do you use a larger iPad text size? If so, how does the practice screen look?
