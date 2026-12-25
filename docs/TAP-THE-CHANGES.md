# Tap the changes: quicker songs from chords

Plan, 25 December 2026 (coordinator chat; chosen by the owner: "Quicker songs from chords", "Make a chat for 4"). One chat builds it on the branch `claude/tap-the-changes`. Read `docs/PLAY-FROM-CHORDS.md` first: its "Rules that do not bend" hold here too.

**Why.** A page of chords from the internet says which chords come, not how long each lasts. Today every chord goes in as one bar, and the learner has to count along and put each box right by hand. That is the slowest part of adding a song. Here the recording plays, the learner taps once at each chord change, and the app works out the lengths and the speed.

## What the owner gets

1. On "A song from its chords", once there are chords: a button **Tap the changes**, near the parts, with one line: "Play the recording and tap at each chord change. The app works out how long each chord lasts."
2. **First, the beat.** "Start the recording, on your phone or in the Music app. Tap with the beat." After eight taps it goes on by itself; the recording keeps playing.
3. **Then the changes.** The page shows the part's name, the chord to come in very large letters, the two after it, and how far along the part is. One tap means "this chord starts now". The first tap of a part is its first chord on its first beat.
4. **Each part is tapped once.** The app follows the song's order. When a part comes back that was tapped already, it says so: "Verse again. Rest, and tap when the Chorus starts." The first tap of the next part also ends the one before. After the last chord: "Tap when it ends."
5. **Tap anywhere on the large area, or press any key on the piano, or the space bar.** The owner sits at the piano.
6. **A slip is cheap.** "Take back the last tap" and "This part again" are always there. Parts already done stay done. Leaving early keeps what is finished and leaves the other parts as they were.
7. **The result, before anything changes:** each part with its boxes and bars, the speed, and the chords the app is unsure of marked "Check". Two buttons put a wrong beat right in one tap: "All twice as long", "All half as long". **Use these** puts it into the song as one change that Undo takes back; **Leave it as it was** drops it.

The app never hears the recording: it knows only the times of the taps. It must say nothing that suggests otherwise, and never that the result matches the recording.

## Working out the lengths (core, `TapChanges.swift` in `ChordSongs/`)

Input: the beat's taps, the times of the change taps, the part's chords, `ChordSheet.Beats`. Output: boxes with lengths, the speed, and which ones are unsure. Pure values, no clock inside.

- **Chords the ear cannot tell apart are one tap.** Neighbouring boxes with the same chord are joined before tapping and laid out again afterwards. A silence (N.C.) is a change like any other. A box the app does not know counts as a chord and keeps its mark.
- **Fit the beat and the lengths together.** The tapped beat is a first guess, a few per cent off. Find the beat, close to that guess, for which the gaps between changes are nearest to allowed lengths, over the whole part and not gap by gap; let it drift slowly, as a live band does. A late tap makes one gap long and the next short, so judge by where a tap falls on the running count of beats, not by each gap alone.
- **Prefer what songs do.** Whole bars first, then half bars, and a single beat only when the taps say so clearly. A part starts on a bar line and ends on one. `Box` takes quarters of a bar: 1, 2, 3, 4 and 8, and a box of a bar or more starts a new bar (`ChordSheet.pack`): a chord that lasts three bars, or a bar and a half across a bar line, becomes two boxes with the same name. In 3/4 a bar divides two and one; in 6/8 in halves. Test that `pack` gives back exactly the lengths found.
- **Unsure is said, not hidden:** when the second best length is nearly as good, or a gap fits nothing.
- **Limits:** 200 bars, speeds 30 to 220; a gap of many bars (the learner stopped) ends the attempt with a plain message, never a chord of 40 bars.

**How good it must be, measured by a test with made-up songs** (fixed random seed; every beat kind; 60 to 180 beats a minute; parts of 4 to 24 chords; whole, half and mixed lengths; the beat guess up to 4% off; a drift up to 3% over a part): with taps scattered by 40 ms, at least 99 of 100 chords right; by 80 ms, at least 95 of 100, and at least half of the wrong ones marked "Check". These are aims. If they cannot be met, say what was reached and where it fails; do not make the test easier. Write the figures into `docs/PLAY-FROM-CHORDS.md`.

## The screen (`App/PianoTutor/ChordSongs/TapChangesView.swift`)

- **The time of a tap is when the finger lands**, not when it lifts: no plain `Button` for the tap area. Use the touch's own time stamp, and for the piano the time stamp from Core MIDI (`MIDIManager.receive`). A chord pressed on the piano is one tap, as are two touches within 0.15 s (`TapSpeed`).
- A tap shows at once: the next chord moves up and the area flashes softly. No sound from the app while tapping, so the recording is heard. Respect Reduce Motion.
- The page fills the screen, readable from the piano bench: the chord to come at least as large as the count-in number. It works upright, sideways on an 11-inch iPad, in a narrow window and with large text. The screen does not go dark while tapping.
- Leaving the app and coming back (to start the recording in the Music app) must not spoil anything: a part being tapped is started again, finished parts stay. The recording goes on playing in the background, since the app's sound already mixes (`SoundPlayer`).
- VoiceOver: the area is one button, "Tap at the change to G"; the chord to come is not read out over the recording.
- State in its own small object. `ChordMaker` gets only what is needed to begin and to take the result through its existing `change`, so Undo and the half-second save work as they do now.
- Say "bar", never "measure"; colours from `Theme.swift`; copy no other app's wording or layout.

**If it is simple:** on the result, "Play this part", which plays its chords at the found speed from the moment it is pressed, so that it can be started together with the recording to check it. Leave it out if it needs more than the existing `app.play`.

## Not in this job

Hearing the recording, the microphone, finding chords, the tune, keeping in step with a recording while practising, changes to the seven ways of playing, the piano's Transpose, and saving the taps: only the lengths and the speed are kept, in the sheet as it is today. The saved format does not change.

## Proof

1. **Core tests:** the simulation above; exact taps give exact lengths for every beat kind and every length; joined chords; three bars, a bar and a half, one beat and three; parts that come back; taking back a tap; leaving early; a stop in the middle; half and double; the limits; unknown chords and N.C.; everything not tapped is unchanged.
2. A small command to look at it without an iPad, e.g. `pianotool tap-changes <file.txt> --taps <times>`, or a mode of `from-chords`: only if it helps you test.
3. **Made-up chords and names only**, in tests, pictures, docs and commit messages.
4. **Cloud build:** a scripted run (`own:tap…` in `OwnSongLaunchScreen`, not in `PianoTutorApp.swift`) that taps through the example by the same way real taps come, uses the result and saves it; the build checks the lengths and the speed. Pictures, series 76: the beat, the changes, a part that comes back, the result with a "Check", the button on the making page; upright, sideways 11-inch, narrow, large text. Look at every one yourself.
5. Everything that exists still passes, the speed check among it (the practice screen is not touched).

## Docs

`docs/PLAY-FROM-CHORDS.md`: what it does, the figures, and "tap the changes" taken off the list of what is left out. `docs/PIANO-SESSION.md`: a few numbered steps in plain words, in the section for songs from chords. Only the coordinator edits `docs/STATUS.md`. Automated checks and the simulator only, until the owner has tried it: say so.
