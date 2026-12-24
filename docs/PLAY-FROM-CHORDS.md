# Play a song from its chords

The owner's goal: "play current modern songs … at my level". You put in a song's chords, and the app makes a two-hand part you can practise like any other song and play along with the recording.

**The parts are drafts made by rules. No teacher has checked them, and nothing here has been tried on the real iPad or piano yet.** The checks below are automated, plus pages of music looked at in a browser.

## What you can do

1. **Add a song.** On the Songs page, **Add** has two choices: "From its chords" and "From a music file". A song you began and did not finish is there too, under "Not finished".
2. **Put in the chords.** One box is one bar. Tap the key's usual chords along the bottom, type them (`G D/F# Em C`), or paste a page of chords: the app keeps the chords and drops the words at once. Tap a box to change its chord or make it half a bar or two bars; with a box chosen, each chord button fills it and moves on to the next. "Fill in an example" shows a short made-up song.
3. **Put the parts in order.** Each part is written once, however often it is played.
4. **Say how it goes:** four or three beats, or 6/8; the speed, which you can tap along with the recording; the key, which the app works out; and moving every chord up or down.
5. **Choose how to play it**, from Held chords to Driving. Each way shows its level and has a button to hear it. One that fits your level is already chosen. The first bars of the music change as you type.
6. **Save, and practise it like any other song.** A chorus that comes back is taught once. On the song's page you can change the way of playing or the chords whenever you like.
7. **Play along with the recording.** Start it on your phone or in the Music app on the same iPad, then play. The music follows your keys. Lost your place? Tap the bar you hear.

**What it does not do.** It gives you the backing, not the tune. It cannot hear or play the recording, look up a song's chords, or tell whether the chords you found are right. Nothing you put in leaves the iPad, except in your own backup file.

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

Screens, in `App/PianoTutor/ChordSongs/`: `ChordMakerView` (the page) and `ChordMaker` (its state), `WayCard`, and `OwnSongLaunchScreen` (`-uiScreen own:<page>`, for the cloud build). The design is in `docs/design/play-from-chords/`.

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

### Tests

`ChordTextTests`, `ChordMusicTests` and `ChordSongTests`: names and pages of text, random and very long text; every root, kind, way and beat count (bars add up, only the chord's own notes, the typed bass lowest on its first beat, a finger for every note, within a smaller hand's reach, hands never meet, the ways get harder in the order shown); saving, damaged files, reset, restoring; steps done kept for each version.

## Left out of the first version

The tune, words, hearing or playing the recording, finding chords online, reading a PDF or photo, keeping in step with the recording, swung rhythm, changing the way of playing inside a song, drums and bass. First in line afterwards: **tap the changes** (tap once at each chord change while the recording plays, and the app works out how long each lasts), and working with the piano's Transpose.
