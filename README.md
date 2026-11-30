# Piano Tutor

An iPad app that teaches piano step by step on your own Roland FRP-1, over Bluetooth MIDI or a USB cable.

- **Songs**: 33 pieces ranked from easiest to hardest (levels 1–6): 11 starter arrangements written for this app, eight Jewish songs (traditional melodies, or tunes published before 1931, with a simple left hand written for this app: Hineh Ma Tov, Hevenu Shalom Aleichem, Eliyahu HaNavi, Ma'oz Tzur, Adon Olam, Hatikvah, Shalom Aleichem and Hava Nagila), seven original pieces in the style of rock and metal (also written for this app, copying no existing song), and seven well-known public-domain pieces converted from published scores: Tchaikovsky's *Morning Prayer*, *Old French Song* and *March of the Wooden Soldiers*, Schumann's *Träumerei*, Joplin's *The Entertainer*, Mozart's *Rondo alla Turca* (Turkish March) and Debussy's *Clair de Lune*. The originals are *Piston Row*, *Ember Hymn* and *Gravel Road* (level 2), *Foundation Fire* (level 3), *Dust and Diesel* (level 4), *Iron Hooves* (level 5) and *Uneven Ground* (level 6, in 7/8). Each of those song pages says the piece is an original in the style of a genre, not of a named band. Each piece is broken into steps: listen, each phrase hand by hand, hands together, slowly in time, joined phrases, the hardest bars, then the whole piece. You can also import your own MusicXML (`.musicxml`, `.mxl`) files.
- **Hand guide** (Settings → Practice, default Light): Off, Light, or Full. Light shows suggested finger numbers on the music and a short "Move your hand" line before a shift. Full adds a dashed outline on the keyboard picture of the five keys that hand covers, and moves it when the fingering changes place. It is advice from the score. The app cannot see your hands, and it never checks which finger you used.
- **Theory**, in two tracks:
  - *Piano technique & theory*: 6 units, 20 lessons: reading and rhythm basics (landmark notes, steps and skips, the two staves, rhythm on its own), setup, scales and fingering, chords, inversions and arpeggios, touch, balance, pedal, practising, and playing from chord symbols.
  - *Music theory*: 4 units, 12 lessons (rhythm and meter, intervals, keys, chords and progressions in major and minor).
  - Most questions are answered on the piano. Generated question sets give unlimited practice.
- **Grading** you can trust: *Wait for me* mode stops until you play the right notes. *In time* mode grades every note against the beat. A dropped connection never counts as mistakes, and the same performance always gets the same grade.
- **Go back in the music**: while a run is going, tap a measure you have already reached. Play continues from the start of that measure. *In time* gives you a count-in first. *Wait for me* moves the blue notes back and waits. Tapping further ahead does nothing, so a slip of the finger can't skip the music, and a tap outside the highlighted step does nothing. A bar that is played twice goes back to the most recent time it started. A run you went back in is practice only: it is not graded, it does not complete the step, and it does not count as a clean play-through or move the later-check schedule. The notes after the jump are still coloured so you can see them. Play the passage straight through when you want it to count. Before you press Start, tapping the music still chooses a loop.
- **Comes back to pieces**: once you play a whole piece cleanly at full speed, it returns for a check the next day, then after 3, 7, 14 and 30 days.
- **What stayed, not one big percentage**: the Progress screen leads with *later checks* (runs without help on a later day than the last time you played that passage the same way). Practice runs are counted separately, and trends only compare runs of the same passage, hand and mode.
- **Pedal checks**: in Gymnopédie, the Lullaby and the Prelude in C, the app checks each change: lifted with the new chord and pressed again soon after. It names a late or missing re-press and a re-press that catches the old chord. Moments marked release-only or hold-through are checked as such; unknown ones are not checked.
- **Never lose a session to Bluetooth**: if the piano disconnects in *Wait for me* mode, practice pauses and carries on when it reconnects. In *In time* mode the run stops and is not graded.
- **Backups and diagnostics**: save your progress to Files; export your recent runs so the grading can be tuned to your piano.
- **You choose how much help**: in *Wait for me* mode, pick lots of help (note names after one slip), some, or little (work it out; summary at the end).
- **Mixed practice**: once a song's phrases are learned, a "Mix the phrases" step plays them in a changing order. It feels harder than repeating one phrase and tends to be remembered better.
- **Chord names in the music**: where most measures spell a complete chord (Saints, Ode to Joy, Auld Lang Syne, Gymnopédie, Prelude in C), the names appear above the music, worked out from the notes. Each song's page lists them with links to the lessons that explain them. `pianotool chords` prints them for checking.
- **Note lengths**: after a clean run, the app reports how many long notes you held for their full length, and where you cut one short. The pedal counts as holding a note. It is information only for now and doesn't affect the grade.
- **One thing to listen for**: after a clean run the app suggests at most one change, described as the sound to aim for ("let the melody sing over the accompaniment"), not as instructions for your body.
- **Today's focus**: each song's page points to the two measures that have caught you most often lately, with one tap to practise them slowly.
- **Where to start**: a one-minute self-check across reading, rhythm, hands together and chords. The weakest area sets the starting level, and you get one next step with its reason. It is saved, and you can make it easier or harder. It suggests a start and never marks anything as learned.
- **Reading and rhythm on their own**: play the note shown on the staff; step, skip or repeat; then real two-measure phrases. *Rhythm only* lets you tap a passage's rhythm on any key, and explains each slip as measure, beat and milliseconds.
- **A short practice plan** (optional, 5, 10 or 20 minutes): a review if one is due, a focus loop on the goal you pick, a short check without help, and one tap on how it went. It ends with one next step.
- **"This grade seems wrong"**: notes your comment with that run's exact recording, which is then kept. It stays on the iPad unless you export diagnostics.
- **How it sounded**: after a passing run the app reports evenness of timing, legato joins, balance between the hands, and how together the hands land. Each figure is only given where the music's intent is known. Joins are counted only inside slurs or in pieces meant legato, never across staccato, slur ends, breaths, rests or repeated keys. Melody advice needs a known melody hand, and it works for left-hand tunes. Loudness evenness is only shown for pieces meant at one level. In *Wait for me* mode, note lengths are judged against your own steady pace, or not at all. It says plainly that it hears the result, not your hands.
- **Timing correction** (Settings → Timing → Measure it): tap along with clicks. Each trial shows its count, middle value and spread. A new value is offered only when two steady trials agree, and it is saved only when you confirm.

## Getting it onto your iPad

You need your Mac with Xcode, your iPad Pro and the piano. Clone this repository on the Mac first.

1. In Terminal, go to the repository folder and run `./setup.sh`.
   - It installs XcodeGen through Homebrew if needed, creates `PianoTutor.xcodeproj`, runs the core tests and opens Xcode.
   - If you don't have Homebrew, install it from https://brew.sh first.
2. In Xcode, select the **PianoTutor** target, open **Signing & Capabilities**, and choose your Apple ID as the **Team**.
   - Change the bundle identifier from `com.yourname.pianotutor` to anything unique.
   - A free Apple ID works, but the app then has to be reinstalled every 7 days. The paid developer program removes that limit.
3. Plug in the iPad, choose it as the run destination, and press **Run** (⌘R).
   - The first time, the iPad asks you to trust the developer: open **Settings → General → VPN & Device Management**.
4. In the app, follow the welcome screen to connect the piano:
   - **Bluetooth:** close Roland's Piano Partner app, then use **Pair Bluetooth MIDI** inside this app. Bluetooth MIDI does not pair from iPad Settings.
   - **Cable:** a USB-B to USB-C cable from the piano's USB Computer port works straight away.
   - **Check:** use **Settings → Piano → Connection** to confirm every key lights up and the pedal shows Up and Down.

## What has and has not been checked

| Part | Status |
|---|---|
| Core logic, all bundled songs and lessons | **269 automated tests pass** on Linux (Swift 6.0); the cloud build runs them again on macOS. Every bundled song passes when played perfectly and reads back from its notation file unchanged. Every lesson question has a valid answer. Scale, chord and interval spellings in all keys match hand-made tables. Tests that pin the review fixes are in `Tests/PianoCoreTests/ReviewBatch*.swift`. |
| iPad app | **Compiles** for the iPad simulator in the cloud build, and launches. A simulated piano plays seven scripted runs through the same path real MIDI uses. After each run, the build checks what the app saved: result, error-free or not, counts, review box and recordings. It also takes screenshots of every main screen, including large text and portrait/landscape, for inspection by eye. |
| Sheet-music drawing and note highlighting | Every note the app grades is found in the drawn score, for all 33 songs (browser test, including the long converted scores, the Jewish songs and the original rock pieces). |
| Your Roland FRP-1 and iPad | **Not tested.** The simulator has no Bluetooth or MIDI. Nothing about pairing, latency, the pedal, MIDI echo, choosing between several inputs, or the timing correction has been tried on the real piano. Follow `docs/PIANO-SESSION.md`. |
| Lesson content, song arrangements and musical intent | Drafts. **No piano teacher has reviewed them.** Three level-1 pieces carry a checking record, with every check still pending. The eight Jewish songs and the seven original rock pieces carry the same kind of record: where the notes come from, that the piano part is a draft written here, and that every check is still pending. No song shows a "checked" badge, because none has a musician's sign-off. `docs/TEACHER-AUDIT.md` is an automated teacher-style review, not a sign-off from a person. Melody hand, touch and pedal tasks are the author's draft judgements. Technique advice is informational until checked on the piano and by a teacher. |

## Converted published scores

The seven pieces listed above are not written out by hand like the starter songs. They are converted from the Mutopia Project's public-domain editions (see `tools/sources/mutopia/SOURCES.md`) by `tools/midi_to_musicxml.py`, which checks every note against the published MIDI file. The converted files are in `PianoCore/Sources/Curriculum/Content/scores/`.

- **Kept:** every note's pitch, start and length, plus the key, time signature and tempo.
- **Rebuilt:** barlines, rests, ties, voices and note spelling (from the key signature, so a few accidentals may be spelled differently from the printed edition).
- **Not kept:** phrasing, dynamics, articulation, ornaments and pedal marks. *The Entertainer* has its repeats written out in full, so its measure numbers don't match the printed edition.
- **Grace notes are left out** (the Turkish March has many), because the app does not grade ornamented measures.
- **Chords wider than a tenth** (one measure of *Clair de Lune*) are shown but not graded, since no hand can play them at once.
- **Suggested finger numbers** are an unchecked draft from the same drafter used for the starter songs (`tools/draft_fingerings.py`). Single notes only; chords have none. They are not the printed edition's fingering, and no musician has checked them. The song page says so.
- **Not teacher-checked.** Their records list every check as pending.

## Definitions used in grading and progress

- **Graded run**: passed or not yet. Interrupted runs (the piano disconnected mid-run in time) and runs over notation the app does not check are never graded or counted.
- **Passed** allows a slip or two. **No mistakes (error-free)** means passed with no missed, wrong or extra notes and no hints. Timing is reported separately.
- **Later check (retention)**: a run with no hint triggered and no note names on screen, of the same passage, hand and mode as an earlier run, on a later calendar day, at that run's speed or faster. A slower or helped run is practice (acquisition).
- **Task credit**: a step or lesson task is completed only by the passage, hand and mode it asks for (in-time tasks at their speed or faster). Changing the controls makes the run free practice. Saved lesson answers never count again: a review needs fresh answers.
- **Unknown stays ungraded**: if the app cannot tell what the music intends (melody hand, touch, dynamics, pedal task), it says nothing about it.
- **Went back**: a run where you tapped the music to jump to an earlier measure. It is not graded, the same as a run the app cannot check. Stopping with the Stop button still saves nothing at all.

## Cloud build

Every push to `main` or a `claude/...` branch runs `.github/workflows/build.yml` on a GitHub-hosted Mac. It:

1. runs the core tests;
2. generates the Xcode project and builds the app for the iPad simulator;
3. launches the app on several screens and takes screenshots.

The screenshots are saved to the `ci-screenshots` branch, which is replaced on every build. The build uses your GitHub Actions minutes. On a private repository, Mac minutes count ten times; one build takes about 4 minutes.

## Project layout

```
Piano-App/
  setup.sh, project.yml         make the Xcode project (XcodeGen)
  .github/workflows/build.yml   cloud build: tests, iPad build, screenshots
  App/PianoTutor/               the iPad app (SwiftUI)
    Services/                   MIDI, sound, shared state, connection, progress, settings
    Practice/                   practice screen, notation view, keyboard drawing
    Songs/  Theory/             the two sections
    Resources/notation/         sheet-music page (OpenSheetMusicDisplay 1.9.0, BSD-3-Clause)
  PianoCore/                    Swift package with all the logic, testable without an iPad
    Sources/MusicModel          notes, timing, repeats, song text format, MusicXML writer
    Sources/ScoreImport         MusicXML and compressed MXL import, with safety limits
    Sources/PracticeEngine      wait/rhythm grading, technique figures, lesson steps, coach
    Sources/Difficulty          difficulty score, levels and "what makes it hard"
    Sources/TheoryKit           scales, chords, keys, intervals, exercise generators and checkers
    Sources/Curriculum          skills, lessons, songs, saved progress; Content/ holds the JSON
    Sources/pianotool           command-line helper: rank, check a file, grade a recording
    Tests/                      core tests (`swift test`)
  tools/build_songs.py          edit songs here, then run it to regenerate the song files
  tools/build_lessons.py        edit lessons here, then run it to regenerate the lesson files
  tools/notation-test/          browser test for the sheet-music page
  docs/ROADMAP.md               what happens next, stage by stage
  docs/PIANO-SESSION.md         printable checklist for testing with the piano (Stage B)
  docs/song-proof-sheets.pdf    every song printed for checking against an edition (Stage C)
  tools/proof-sheets/           makes the proof-sheet PDF
  docs/research/                the uploaded continuation plan, app study and research library
  docs/PLAN.md                  the refined plan (v3); docs/ORIGINAL-PLAN.md is the first plan
```

Run the core tests on the Mac with `cd PianoCore && swift test`. Other `pianotool` commands, run from the `PianoCore` folder:

- `swift run pianotool check song.mxl` reports what the app makes of a MusicXML file before you import it.
- `swift run pianotool diagnostics PianoTutor-diagnostics-….json` re-grades every recording in an exported diagnostics file. Add `--offset-ms 40`, `--on-time-ms 90`, `--accept-ms 220` or `--chord-ms 150` to see how other timing settings would have graded the same playing.
- `swift run pianotool ratings PianoTutor-progress-….json` compares your "how did it feel" ratings with the computed levels.

## Changing content

Songs and lessons are generated from the Python scripts in `tools/`. Edit those scripts, run them, and run `swift test`. The Jewish songs are in `tools/songs_jewish.py` and the original rock and metal pieces are in `tools/original_rock.py`. `tools/build_songs.py` registers both, so another batch of songs can be added in its own file. The tests reject a song whose measures don't add up, a lesson question without a valid answer, or a misspelled chord.

## Known limits and next steps

1. **Hardware check with the FRP-1:** follow `docs/PIANO-SESSION.md`. Check:
   - repeated pairing and reconnecting;
   - every key and the pedal;
   - removing one of two inputs;
   - USB and Bluetooth routes;
   - five timing-correction trials per route;
   - MIDI echo when the app plays through the piano;
   - block and rolled chords, and a sustained ending;
   - that a recording replays to the same grade;
   - backup and restore, and a few days of real practice.
2. **Teacher or edition check:**
   - the three recorded pieces against a chosen edition (pitches, rhythm, bass, accidentals, repeats, ties, phrasing, hand stretches);
   - fingering and comfort;
   - pedal tasks and phrasing goals;
   - the difficulty levels.
3. **Demonstration sound without the piano:** the iPad fallback uses the system's plain sampler tone.
4. **Not built, on purpose:** microphone listening, photo/PDF recognition, free-tempo following, cloud sync, more repertoire and payments.
