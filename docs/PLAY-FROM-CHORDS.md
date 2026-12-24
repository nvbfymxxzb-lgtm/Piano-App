# Play a song from its chords

**This is a plan (24 December 2026). Nothing is built yet.** The owner's goal: "play current modern songs … at my level". Part 1 says what it will do, in plain words. Part 2 is for the chat that builds it. Once it is built, that chat rewrites this page to say what the app does and what was checked.

## Part 1. What you will be able to do

1. **Add a song.** On the Songs page, Import becomes **Add**, with two choices: "From its chords" and "From a music file".
2. **Type or paste the chords** for each part: verse, chorus, bridge. Each chord becomes a box, one box to a bar. Tap a box to change the chord or how long it lasts. If you paste a page that has words on it, the app keeps the chords and drops the words.
3. **Put the parts in order**, for example verse, chorus, verse, chorus. You write each part once.
4. **Say how it goes:** four or three beats to a bar (or 6/8), and the speed, which you can tap along with the recording.
5. **Choose how to play it.** Each way of playing shows its level, its first bars and a Listen button. One that fits your level is already chosen, and you can change it later.
6. **Practise it like any other song:** steps, finger numbers, drawn hands, hints, Just play. A chorus that comes back three times is taught once.
7. **Play along.** Start the recording on your phone, or in the Music app on the same iPad, and play. The music follows your keys, so nothing has to be lined up.

**What it will not do.** It gives you the backing, not the tune. The app cannot hear or play the recording, look up a song's chords, or tell you whether the chords you found are right. No teacher has checked the parts it makes. No songs come with it: what you type stays on your iPad and in your own backup file.

**One thing to find out at your piano** (a minute, with the app you have now). Many songs are in a key with a lot of sharps or flats. The app can move a song to an easier key, and your piano's Transpose button would make it sound like the recording again. To learn whether the two work together: set Transpose to any number except 0, open Settings → Piano, and press one key. Does the key that lights up match the one you pressed?

## Part 2. For the chat that builds it

### Rules that do not bend

- **No real song's chords, title or words anywhere in the repository:** not in tests, the example, pictures, docs or commit messages. Use made-up progressions with made-up names, or pieces already in the app.
- **Pasted words are dropped at once:** never saved, shown again or logged. Nothing is fetched from the internet.
- **Say what it is:** "Made by the app from your chords", with the Draft tag. Never say it matches the recording.
- **A chord name the app does not know is marked and explained, never guessed and never quietly left out.**
- Grades, steps, credit and saved progress of every other song stay exactly as they are. Keep the speed budget in `docs/UX-PLAN.md`.

### Facts found while planning (in the code at 70a9d5e)

- **Making music from rules exists:** `SightReading.piece` writes compact notes (`SongSource`), `TinyNotation.parse` turns them into a score, and `SongEntry` does the rest. Do the same. In that notation a single note can carry a finger (`C3:q/5`) and a chord cannot (`[C3 G3]:w`): chord fingers come from `ChordFingers`. The speed is always in quarter notes a minute, also in 6/8, where the beat is a dotted quarter: 50 taps a minute there means 75.
- **Where a song comes from:** `SongOrigin` has `bundled` and `imported`, and neither fits. An imported song does not get the app's finger numbers. A bundled one would turn up in suggestions, the starting-point questions and the learner's level. Add a third and decide each of the 25 or so places that ask (`grep -rnE "\.origin|\.imported|\.bundled" App PianoCore/Sources`).
- **Chord names:** `ChordQuality` has nine kinds, and `ChordFinder` and the theory exercises loop over all of them, so adding kinds there changes other features. Give typed chords their own type. `SongEntry.chordNames` holds `ChordSpec`, which cannot say sus4 or add9, and `ChordFinder` guesses names from the notes: for these songs the printed names must be the ones that were typed.
- **The music display prints a chord by its kind, not by our text:** a sixth comes out as "Cmaj6". An added ninth needs a `<degree>`, which `MusicXMLWriter.harmonyElement` does not write yet, and then comes out as "C(9)". The display's rules have `setChordSymbolLabelText` and `addChordName` to put both right. It already has names for sus2, sus4, 7sus4, 5, m6, 9, maj9, m9 and N.C. Found by reading its code: check each one in the browser.
- **Steps:** `LearningPath.generate` made 29 steps for 16 bars, so an 88-bar song would get about 130, mostly the same chorus again. `SongEntry.steps` can be replaced after the entry is made.
- **Playing along:** the app's sound already mixes with other apps (`SoundPlayer`, `.mixWithOthers`), the screen stays on while a piano is connected, Wait for me follows the player, and Just play carries on from a bar tapped further on. Every piano key arrives in `AppModel.receive`.
- **Levels, from a quick trial** (automated, 16 bars at 92, the app's own estimate, code thrown away). Four plain chords in three keys:

| Way of playing | Right hand | Left hand | C | E♭ | B |
|---|---|---|---|---|---|
| Held chords | a chord a bar | one bass note | 1 | 1 | 1 |
| Two to a bar | two chords | root, then fifth | 1 | 1 | 2 |
| On every beat | four chords | root, twice | 1 | 2 | 2 |
| Flowing left hand | a chord a bar | root, fifth, octave, fifth in quarters | 2 | 3 | 3 |
| Rolling left hand | two chords | the same in eighths | 3 | 4 | 4 |
| Rolling right hand | the chord's notes in eighths | an octave, held | 3 | 3 | 4 |
| Driving | chords off the beat | root in eighths | 3 | 4 | 4 |

So the way of playing alone covers levels 1 to 4, and an easier key often takes off another level.

### What to build

1. **Chord names.** Roots with ♯ or ♭ (also # and b); major, m, 5, 6, m6, 7, maj7, m7, sus2, sus4 (also plain "sus"), 7sus4, add9 (also add2 and 2), madd9, 9, maj9, m9, dim, dim7, m7♭5, aug; any bass note after a slash; N.C. Read the usual other spellings too (M7, Δ, min, -, °, ø, +). A name it does not know keeps its box, marked, with a hint of what to type instead. A song with a marked box can be saved but not played.
2. **From text to boxes.** A chord is one bar unless there are bar lines: `| C | G Am |` shares a bar between its chords. `%` repeats the bar before, `x2` repeats the line, `[Chorus]` or `Chorus:` starts a part. A line holding anything but chords is words: leave it out and say how many lines were left out. Guitar pages set two traps: "Tuning: E A D G B E" is not six chords, and "Capo 2" means the recording sounds two semitones above the chords as written, so ask, and offer to move them. Set limits on length and bars, and say so kindly. After reading, the boxes are the song: half a bar, one bar or two bars, for one box or a whole part.
3. **From boxes to music.** The same boxes always give the same notes.
   - *Right hand:* three notes at most, in the position nearest the chord before, chosen over the whole part, lowest note about G3 to E4. For a sixth, seventh or ninth play the notes that give the chord its colour and leave the root to the left hand (E G B over C is Cmaj7).
   - *Left hand:* the typed bass note on the first beat. Below C3 use only roots, fifths and octaves, because close notes that low sound muddy. The hands never cross or share a key. The trial did not check this, and its octave patterns would have run into low right-hand chords.
   - *Ways of playing:* start from the table. Keep the ones that sound different, easiest first, each also in 3/4 and 6/8. Use the names lessons P5.2 to P5.5 teach, and link to the lesson.
   - *Two chords in a bar:* strike each and cut the pattern to fit. N.C. is a rest. The last bar is held.
   - *Fingers:* every note gets one: the pattern's own for single notes, `ChordFingers` for chords.
   - *Key:* worked out from the chords, shown, and easy to change. "Move all chords" by −6 to +6 semitones covers a capo, a guitar tuned down and an easier key. Suggest an easier key only when it lowers the level, and say by how much the part then differs from the recording. How the owner's piano behaves when transposed is not known: build nothing on it.
   - *Level:* the app's own estimate, as for every song. Choose the hardest way that is not above the learner's level (`SongShelves.level`).
4. **Steps.** Teach each different part once: right hand, left hand, together, then in time slower and nearly full speed, with long parts cut into phrases of about four bars. Then the joins between parts, then the whole song, slowly and at full speed. A chorus learned once is learned wherever it comes back: ticks, the mastery map and reviews must not show the same chorus as three unplayed ones. Find the smallest change that does this.
5. **Saving.** In `AppProgress`, a few kilobytes a song, so that the backup holds it: the owner typed it by hand. A damaged song loses only itself. Reset keeps the songs and says so (`ProgressResetTests` fails until the text names them). Restoring a backup brings its songs back and never removes one that is here. Save the notes together with the boxes, so that a later change to the rules never alters a song someone is learning. When the chords, key or way of playing change, the notes change: never show ticks or bests for notes that were not the ones played, ask before anything is lost, and bring the ticks back when the learner returns to an earlier way. Opening the app must not get slower: measure it with 30 songs of 90 bars.
6. **Screens.** Songs: Import becomes Add; the Imported shelf holds both kinds, under a name that fits both. The making page is one page, not a row of questions: name, parts and boxes, order, beats, speed, key, ways of playing, and the first bars of the music, which change as you type. The key's usual chords are buttons, so most songs need little typing. "Fill in an example" puts in a short made-up song. A half-made song is kept when you leave, and deleting a part can be undone. Sideways with the iPad's keyboard up, the boxes being filled must stay in view. No autocorrect, automatic capitals or smart punctuation. The song's page gets the ways of playing near the top, Change the chords, and Delete. Chord names belong above this music: the Hints choices other than "Teach me" turn them off, so decide what these songs should do.
7. **Play along.** A button on the song's page: Just play, the whole song, Wait for me, no clicks, with one line: "Start the recording, then play. Lost your place? Tap the bar you hear." Make sure that opening the practice screen never stops the Music app.

### How it is checked

- **Core tests** over every root, kind of chord, way of playing and beat count: bars add up; only the chord's own notes, with the typed bass lowest on its first beat; every note has a finger, and every chord is within reach of a smaller hand; the hands never meet; the ways get harder in the order shown; the same boxes give the same notes. Random and very long text never crashes. Saving, damage, reset and restoring. Keep these quick.
- **A `pianotool` command** that turns a text file of chords into each way's MusicXML with its level. Draw a few songs with it in the browser test, every kind of chord among them, and look at the pages as a pianist would: easy to read, comfortable under the hand, something a teacher would accept?
- **A scripted simulator run:** fill in the example, save it, play a phrase in Wait for me, pass, start the app again: the song and its tick are still there.
- Then every core test, the crash probes, the music display test, and the cloud build with its pictures, crash reports and speed check.

### Order of work

1. **Pictures first, before any app code:** the making page (empty, half filled, finished; upright and sideways with the keyboard up), the ways of playing, and the song's page, with made-up content, in `docs/design/play-from-chords/`. One strong design, not three. Push them (no build starts) and send them to the coordinator. Do not wait for an answer: go on with the core.
2. The core with its tests, then the command and the drawn pages.
3. The screens, following any changes the owner asked for.
4. One pull request and as few code pushes as possible.

### Left out of the first version

The tune, words, hearing or playing the recording, finding chords online, reading a PDF or photo, keeping in step with the recording, swung rhythm, changing the way of playing inside a song, drums and bass. First in line afterwards: **tap the changes** (tap once at each chord change while the recording plays, and the app works out how long each lasts), and working with the piano's Transpose.

### For the owner to try at the piano, once it is built

1. Add a song you know from its chords. How long did it take, and where did you get stuck?
2. Is the way it chose about right for you? Do the finger numbers feel natural?
3. Play along with the recording on the same iPad. Do you hear both? Can you keep up, and find your place again after losing it?
