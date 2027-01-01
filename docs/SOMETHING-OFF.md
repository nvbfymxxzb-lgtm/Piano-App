# "Something's off": a button to note a wrong spot

Plan, 25 December 2026 (coordinator chat; chosen by the owner: "Make a chat for number 1"). One chat builds it on the branch `claude/something-off`.

**Why.** On 24 December the owner saw a wrong line above the keys and had to film the screen to show it. The clip led to a fault in about a third of those lines. The owner is about to try many new things at the piano. Noting a wrong spot must take one tap, and the note must be exact enough to find the spot again without a clip.

## What the owner gets

1. **One tap while playing.** A small flag in the top bar of the practice screen, always in the same place, before, during and after a run. A tap notes the spot. The music, the waiting, the clicks, the grade and the hands-free round go on as if nothing had been pressed. No question, no sheet, no sound. The flag turns into a tick for about a second and a half, then back.
2. **Words are optional, and come later.** After a tap while nothing is playing, a small sheet offers to say what was off. After a tap during a run nothing opens by itself, then or at the end.
3. **A list**, "Things you noted", in Settings: song, bar, hand, day, what the line above the keys said, and the owner's words. For each: **Open this spot** (the practice screen with the same bars, hand, mode, speed and hints), **Add words**, **Delete**.
4. **One way to send it.** "Copy all" and "Save or send" give one plain text, readable by a person. The owner pastes it into the coordinator chat. Nothing leaves the iPad by itself.

## What it must never do

- Change a run: same grade, same saved recording, same reviews, practice log and streak with and without a tap. Not a pause, not a held key, not "went back".
- Slow a run (`docs/UX-PLAN.md`, "Speed budget"). Nothing is published on a key press, nothing is written to disk on the main thread during a run, and the practice screen is not rebuilt by a tap or by a moment being remembered. The flag is its own small view with its own state.
- Move the music, the keyboard or the controls by a point: the top bar keeps its height, and the web view never resizes.
- Give anything away by heart: in a hidden bar the note may hold what was hidden, but the screen shows nothing more than before.
- Send anything, or name the owner, the iPad or the MIDI devices in the text.

## What a note holds

The moment on the screen has often gone by when the finger arrives: in Wait for me the next chord is up, in time a bar has passed. So the practice model keeps **the last 12 moments** in a plain array (not `@Published`), added where every display is already set from one `DueNow.View` (`showDue`, `showHandHint`, and the opening position before Start), and a tap copies them.

| Part | What |
|---|---|
| Place | song id and title; hash of its notes (`Replay.hash`, as recordings use); bars, hand, mode, speed, step or Just play, by heart, a hard part's stage, warm-up or easier version |
| Moments | for each of the last 12: bar number, position in the piece, notes due with their finger numbers per hand, each hand's line as shown, "Then" part included, the drawn fingertips or "no picture", and how long before the tap it came up |
| Keys | the keys pressed in the last 10 seconds, with times, as already kept for the recording; the message on the screen (`feedback`) |
| Screen | window size, text size, music size, Hints, Hands, hand size, sentences or symbols, chord names on or off |
| App | which version (below) |
| Words | the owner's choice and text, both optional |

The choices, one tap each, none ticked at first: **The line above the keys · Finger number · The drawn hands · The music · The sound or the beat · The grade · Something else**. Under them a text field, "What was off? (optional)".

**No picture in this first version.** A screenshot would cost time during a run, and the parts above are enough to draw the spot again. "Open this spot" lets the owner take one by hand.

**Which version.** The app always says "0.1 (1)" today, so a note could not say whether its fault is already mended. The installer uses GitHub's ZIP of `main`, which carries no Git history. GitHub fills in `$Format:%h %cs$` in a file marked `export-subst` in `.gitattributes`: use that in one small bundled text file, check it on a real ZIP of your pushed branch, and fall back to "unknown" when it is not filled in. If this turns out to need a change to the installer, leave it out and tell the coordinator. (Since 1 January 2027 a second line in the file, `$Format:%ct$`, gives the moment in seconds, for "This version: …" at the bottom of Settings. Notes keep only the first line.)

"This grade seems wrong" on the result card stays as it is; it keeps the run's recording. The list may show those grades too if that is simple; if not, leave it.

## Where it lives

- **Core** (testable on Linux): a new file in `PianoCore/Sources/Curriculum/`, e.g. `NotedSpots.swift`: the note, the ring of moments, the text to send, and reading that text back. Pure values, no UI.
- **Saving:** in `AppProgress`, like `gradeFeedback`, so the backup holds it; at most 100 notes, the oldest leave first, and the list says so near the limit. An older backup without it opens as before. Reset keeps the notes (the owner typed them, like `chordSongs`), and its text says so. During a run a note stays in memory and is saved with the run's own save, at Stop, on leaving the screen, and when the app goes to the background (`saveNow`). Check first what a save of the whole progress costs; never let one start because of a tap in the middle of a run.
- **App:** the flag in `PracticeTopBar` (Equatable; look at how `ConnectionBadge` and `PracticeTools` do it); the list on its own page from Settings; the share sheet that `ProgressAndSettings.swift` already has (`FileToShare`, `.sharing`).
- **Reading a note:** `pianotool noted <file>`: for each note its place and moments, then what today's app says at the same moment (as `pianotool captions` works it out), "same" or "changed", and the caption checker's verdict. A song whose notes have changed since is said to have changed. This is what makes the button useful to the chats.

**The flag's looks.** A plain flag, `flag`, in the top bar's own style, 44 points to press, left of the connection pill. Words beside it ("Something's off") only where there is room, never at the cost of the title or Hints, Hands and Loop; in a narrow window the flag alone. VoiceOver says "Something's off. Notes this spot for later." and announces "Noted". Theme colours only (`Theme.swift`), never the red or orange of a mistake. Say "bar", never "measure". Do not copy another app's wording or layout.

**The text to send.** Per note a few lines a person can read ("3. Für Elise (complete), bar 61, right hand, Wait for me. You said: …. The line said: …. Notes due: F A D (1 2 5)."), then the same in full for the tool, in one compact block at the end of the text. Check that it survives being copied and pasted: no smart quotes needed, no very long lines, and a note that arrives damaged costs only itself.

## Not in this job

Pictures, sound, notes made on other pages (a plain "Add a note" in the list, with words only, is enough for those), sending by itself, the four saved songs, any repair of what the notes will find.

## Proof

1. **Core tests:** the ring keeps the last 12 in order, and across going back, a new round and a new passage; a note survives the text and back, for a bundled song, an imported one and one from chords, with quotes, line breaks and emoji in the owner's words; 100-note limit; old backup, new backup, reset; a damaged note costs only itself; `pianotool noted` finds the same line at the same moment for a spread of songs at all levels, in Wait for me and in time.
2. **The run is untouched:** scripted runs (`-uiAutoPlay`) that tap the flag in the middle, one in Wait for me and one in time, save the same grade and counts as the same script without a tap; and one by heart. Wire them into the cloud build's check like the others.
3. **Speed:** the speed check against `main` as it is, and the flag tapped in none of its runs (they must stay comparable). Read key press to screen in the log, pass or not.
4. **Pictures,** series 75: the flag before a run and during one, the tick, the sheet, the list with three notes and empty, upright, sideways 11-inch, narrow, and with large text. Look at every one yourself before reporting.
5. Everything that already exists still passes: core tests, crash probes, Python checks, the display tests, the caption checker.

## Docs

`docs/PIANO-SESSION.md` gets one short section with numbered steps, in plain words. `docs/GRADING.md` gets one sentence: noting a spot never changes a run. `AGENTS.md` gets `pianotool noted` under "Commands". Only the coordinator edits `docs/STATUS.md`. Everything is checked automatically and in the simulator only, until the owner has tried it: say so.
