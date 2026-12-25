# Play a song from its chords

The owner's goal: "play current modern songs … at my level". You put in a song's chords, and the app makes a two-hand part you can practise like any other song and play along with the recording.

**The parts are drafts made by rules. No teacher has checked them, and nothing here has been tried on the real iPad or piano yet.** The checks below are automated, plus pages of music looked at in a browser.

## What you can do

1. **Add a song.** On the Songs page, **Add** has two choices: "From its chords" and "From a music file". A song you began and did not finish is there too, under "Not finished".
2. **Put in the chords.** One box is one bar. Tap the key's usual chords along the bottom, type them (`G D/F# Em C`), or paste a page of chords: the app keeps the chords and drops the words at once. Tap a box to change its chord or make it half a bar or two bars; with a box chosen, each chord button fills it and moves on to the next. "Fill in an example" shows a short made-up song.
3. **Put the parts in order.** Each part is written once, however often it is played.
4. **Say how it goes:** four or three beats, or 6/8; the speed, which you can tap along with the recording; the key, which the app works out; and moving every chord up or down.
   **Tap the changes** finds how long each chord lasts, and the speed: play the recording, tap eight times with the beat, then once at each chord change (below).
5. **Choose how to play it**, from Held chords to Driving. Each way shows its level and has a button to hear it. One that fits your level is already chosen. The first bars of the music change as you type.
6. **Save, and practise it like any other song.** A chorus that comes back is taught once. On the song's page you can change the way of playing or the chords whenever you like.
7. **Play along with the recording.** Start it on your phone or in the Music app on the same iPad, then play. The music follows your keys. Lost your place? Tap the bar you hear.

**What it does not do.** It gives you the backing, not the tune. It cannot hear or play the recording, look up a song's chords, or tell whether the chords you found are right. Nothing you put in leaves the iPad, except in your own backup file.

### Tap the changes

The button is under the parts, once there are chords. You start the recording on your phone or in the Music app and tap: on the large area, on any key of the piano, or with the space bar.

- **First the beat,** eight taps. If the song has begun by then, start the recording again.
- **Then one tap for each chord change.** The page shows the chord to come, the two after it, and how far along the part is. The first tap of a part is its first chord; it also ends the part before.
- **Each part is tapped once.** When it comes back, the page says to rest, and what to wait for.
- **A slip:** "Take back the last tap", or "This part again". Leaving the app starts only the part being tapped again. "Finish here" keeps the finished parts and leaves the others as they were.
- **The result comes before anything changes:** the boxes, the speed, and "Check" on each chord the app is unsure of. "All twice as long" and "All half as long" put right a beat tapped at half or double speed. "Play this part" plays its chords at that speed, to compare with the recording. "Use these" is one change, which Undo takes back.

**The app knows only when you tapped. It does not hear the recording and cannot say whether the result matches it.**

### For the owner to try at the piano

1. Add a song you know from its chords. How long did it take, and where did you get stuck?
2. Is the way it chose about right for you? Do the finger numbers feel natural?
3. Play along with the recording on the same iPad. Do you hear both? Can you keep up, and find your place again after losing it?
4. Set the piano's Transpose to any number except 0, open Settings → Piano and press one key. Does the key that lights up match the one you pressed? (It decides whether an easier key can be made to sound like the recording. Nothing in the app is built on Transpose yet.)

## Rules that do not bend

- **No real song's chords, title or words anywhere in the repository:** not in tests, the example, pictures, docs or commit messages. Made-up progressions with made-up names only.
- **Pasted words are dropped at once:** never saved, shown again or logged. Nothing is fetched from the internet.
- **Say what it is:** "Made by the app from your chords", with the Draft tag. Never say it matches the recording.
- **A chord name the app does not know is marked and explained, never guessed and never quietly left out.** The song cannot be saved until it is put right.
- Grades, steps, credit and saved progress of every other song stay as they are.

## How it works

Core, in `PianoCore/Sources/Curriculum/ChordSongs/`:

| File | What it does |
|---|---|
| `TypedChord.swift` | A chord name, its twenty kinds, and reading what was typed. Its own type: `ChordQuality` has nine kinds that the theory exercises loop over. |
| `ChordText.swift` | A line or a page of text into boxes, parts, order and capo. |
| `ChordSheet.swift` | What the making page holds: parts of boxes, order, beats, speed, key, how far it was moved. |
| `ChordWay.swift` | The seven ways to play, their order for each kind of beat, their pictures and lessons. |
| `ChordMusic.swift` | The rules that turn a sheet into notes, in the compact notation `SightReading` uses. |
| `ChordNotes.swift` | The notes as saved, and the `SongEntry` made from them with its phrases and steps. |
| `ChordSong.swift` | Saving, changing, deleting and restoring; steps done kept for each version of the notes. |
| `TapSpeed.swift` | The speed from taps. |
| `TapChanges.swift` | Tap the changes: which tap is for what (`TapChanges`), and what the taps come to (`TapResult`). No clock inside. |
| `ChordLengths.swift` | How many beats lie between taps: the beat and the lengths found together. |

Screens, in `App/PianoTutor/ChordSongs/`: `ChordMakerView` (the page) and `ChordMaker` (its state), `TapChangesView` and `ChangeTapper` (its state), `WayCard`, and `OwnSongLaunchScreen` (`-uiScreen own:<page>`, for the cloud build). The design is in `docs/design/play-from-chords/`.

**See its music without an iPad:** `swift run pianotool from-chords <file.txt> [folder] [--beats 6/8] [--speed 54] [--move -2] [--steps]` prints each way's level and writes its MusicXML. Files to try are in `tools/chord-songs/`.

### Decisions, and why

- **The notes are saved with the song**, so a later change to the rules never alters a song being learned. The rules run again only when the chords, key, speed or way are changed.
- **Steps done belong to the notes that were played.** The song's entry id carries a mark made from its notes. Other notes have their own steps done, and going back brings the first ones back. Saving a change that leaves some behind asks first.
- **The names above the music are always the typed ones**, in the key's spelling, whatever Hints is set to: these songs are their chords.
- **These songs do not count** towards the learner's level, the starting-point questions, sight-reading's level or today's suggestion (unless already begun). Their level is the app's estimate of its own part.
- **An easier key is offered only when it lowers the level**, and it says the part then differs from the recording.
- **Pasted words** are never kept. On a pasted page a line with any word that is no chord is left out whole. A line typed or pasted into the field is refused when most of it is words; otherwise a word that is no chord is marked, so a slip can be mended.
- **Finger numbers** are printed when a hand's keys change and at each new bar, not over every repeat; the drawn hands and hints have them all. A suspended fourth from its root (D G A) takes 1 4 5 in these songs, so that only one finger moves when it settles; a whole step with a minor third on top (D E G for Cadd9) takes 1 2 4, so that the thumb stays on the lowest key.
- **The key** is the one the chords fit best, and the chords that start the song and each part, and end the song, count for more. That is what tells E minor from G major. The learner can choose another.
- **In 6/8 the writer beams eighths in threes.** The drawing alone left them as loose flags. The rule is in `MusicXMLWriter`; no other song's file changed.
- **Playing along is Just play** (whole song, Wait for me, no clicks). The app's sound mixes with the Music app's (`SoundPlayer`, `.mixWithOthers`).

### How the lengths are found from taps

- **All the taps of a part are judged together.** Many ways of counting the part are followed from its first tap, each with its own idea of where the beat is and how long it lasts. A tap moves that idea a little, so one late tap does not make one chord long and the next short, and the beat may drift slowly. The way that lies nearest to the taps with the most usual lengths wins: whole bars, then half bars, single beats last. A part begins and ends on a bar line.
- **"Check"** marks a chord when other ways of counting that give it another length are together more than about a tenth as likely, or when a tap beside it lies four times further from the beat than the learner's usual tap.
- **One tap covers neighbouring boxes that sound the same** (A♯ and B♭ too). Boxes that already say the right length stay as the learner made them; three bars become a box of two and one of one.
- **A wait of more than eight bars** (or twice what the boxes say, 32 bars at most) means the learner stopped: the part starts again.

**How well it does, in made-up songs tapped by a simulated hand** (automated, nobody has tried it with a real recording). Parts of 4 to 24 chords; 4/4, 3/4 and 6/8; 60 to 180 beats a minute; whole bars, halves, and a mixture with single beats and long chords; the tapped beat up to 4% off; the band drifting by up to 3% over a part; 1,000 parts of each of the nine sorts:

| Taps scattered by | Chords right | Wrong ones marked "Check" | Right ones marked too |
|---|---|---|---|
| 40 ms | over 99.9% | (one chord was wrong, and it was marked) | 0.2% |
| 80 ms | 99.7% | 68% | 1.3% |
| 100 ms | 98.8% | 67% | 3.4% |

Taking the beat from eight taps with the same scatter gives the same figures within 0.2 points. **Where it is weaker:** when one tap in twenty is four times as far off as the others, 99.4% are right at 40 ms and 97.4% at 80 ms, and only about a third of the wrong ones are marked. A learner who does not know the song well, and is late at each surprise, taps more like that. Someone who is always late by the same amount loses nothing. `TapChangesTests` repeats a smaller run (40 parts of each sort) and fails below 99% at 40 ms, 95% at 80 ms, or when fewer than half of the wrong ones are marked.

### Tests

`ChordTextTests`, `ChordMusicTests` and `ChordSongTests`: names and pages of text, random and very long text; every root, kind, way and beat count (bars add up, only the chord's own notes, the typed bass lowest on its first beat, a finger for every note, within a smaller hand's reach, hands never meet, the ways get harder in the order shown); saving, damaged files, reset, restoring; steps done kept for each version. `TapChangesTests`: exact taps give exact lengths for every beat kind; parts that come back, slips, stops, leaving early; half and double; the figures above. The cloud build taps through the example by the path Core MIDI uses, uses the result, undoes it, uses it again, saves it, and reads it back after a new start.

## Left out of the first version

The tune, words, hearing or playing the recording, finding chords online, reading a PDF or photo, keeping in step with the recording, swung rhythm, changing the way of playing inside a song, drums and bass. First in line afterwards: working with the piano's Transpose.
