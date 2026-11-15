# Piano Tutor

An iPad app that teaches piano step by step on your own Roland FRP-1, over Bluetooth MIDI or a USB cable.

- **Songs**: 11 starter pieces ranked from easiest to hardest (levels 1–5). Each piece is broken into steps: listen, each phrase hand by hand, hands together, slowly in time, joined phrases, the hardest bars, then the whole piece. You can also import your own MusicXML (`.musicxml`, `.mxl`) files.
- **Theory**, in two tracks:
  - *Piano technique & theory*: 5 units, 17 lessons (setup, scales and fingering, chords, inversions and arpeggios, touch, balance, pedal, practising, and playing from chord symbols).
  - *Music theory*: 4 units, 12 lessons (rhythm and meter, intervals, keys, chords and progressions in major and minor).
  - Most questions are answered on the piano. Generated question sets give unlimited practice.
- **Grading** you can trust: *Wait for me* mode stops until you play the right notes. *In time* mode grades every note against the beat. A dropped connection never counts as mistakes, and the same performance always gets the same grade.
- **Comes back to pieces**: once you play a whole piece cleanly at full speed, it returns for a check the next day, then after 3, 7, 14 and 30 days.
- **Clean runs first**: the Progress screen leads with the share of runs played without a mistake, and how your mistakes per run are trending.
- **Pedal checks**: in Gymnopédie, the Lullaby and the Prelude in C, the app checks that you change the pedal with each new chord.
- **Never lose a session to Bluetooth**: if the piano disconnects in *Wait for me* mode, practice pauses and carries on when it reconnects. In *In time* mode the run stops and is not graded.
- **Backups and diagnostics**: save your progress to Files; export your recent runs so the grading can be tuned to your piano.
- **You choose how much help**: in *Wait for me* mode, pick lots of help (note names after one slip), some, or little (work it out; summary at the end).
- **Mixed practice**: once a song's phrases are learned, a "Mix the phrases" step plays them in a changing order. It feels harder than repeating one phrase and tends to be remembered better.
- **Chord names in the music**: where most measures spell a complete chord (Saints, Ode to Joy, Auld Lang Syne, Gymnopédie, Prelude in C), the names appear above the music, worked out from the notes. Each song's page lists them with links to the lessons that explain them. `pianotool chords` prints them for checking.
- **Note lengths**: after a clean run, the app reports how many long notes you held for their full length, and where you cut one short. The pedal counts as holding a note. It is information only for now and doesn't affect the grade.
- **One thing to listen for**: after a clean run the app suggests at most one change, described as the sound to aim for ("let the melody sing over the accompaniment"), not as instructions for your body.
- **Today's focus**: each song's page points to the two measures that have caught you most often lately, with one tap to practise them slowly.
- **Where to start**: a one-minute self-check on the welcome screen suggests a song level and first lessons.
- **How it sounded**: after a clean run the app reports evenness of timing and loudness, legato joins, balance between the hands, and how together the hands land. It says plainly that it hears the result, not your hands.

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
| Core logic, all bundled songs and lessons | **85 automated tests pass** on Linux and on macOS. Every bundled song passes when played perfectly and reads back from its notation file unchanged. Every lesson question has a valid answer. Scale and chord spellings in all keys match a hand-made table. |
| iPad app | **Compiles** for the iPad simulator in the cloud build, and launches. Every main screen has been checked in simulator screenshots. A simulated piano plays scripted runs through the same path real MIDI uses: a clean wait-mode run, a disconnect, a disconnect then reconnect, and an in-time run with a wrong note. Each result is checked by screenshot. |
| Sheet-music drawing and note highlighting | Every note the app grades is found in the drawn score, for all 11 songs (browser test). |
| Your Roland FRP-1 and iPad | **Not tested.** The simulator has no Bluetooth or MIDI. Bluetooth MIDI support comes from retailer listings. Things to try first: pairing, demonstrations through the piano's speakers, the pedal, and the timing correction (Settings → Timing → Measure it). |
| Lesson content and song arrangements | Drafts. **No piano teacher has reviewed them.** Facts and answers are machine-checked, and technique advice is kept to widely agreed basics. Some songs were written out from memory, and each song's page says so. Compare them with a printed edition. |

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
    Tests/                      85 tests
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

Songs and lessons are generated from the two Python scripts in `tools/`. Edit those scripts, run them, and run `swift test`. The tests reject a song whose measures don't add up, a lesson question without a valid answer, or a misspelled chord.

## Known limits and next steps

1. **Hardware check with the FRP-1:** follow `docs/PIANO-SESSION.md`.
   - pairing, and the latency figures in the plan (docs/PLAN.md §10);
   - whether the piano plays notes the app sends;
   - pedal values;
   - the timing correction.
2. **Demonstration sound without the piano:** the iPad fallback uses the system's plain sampler tone. Bundling a properly licensed piano sample set would sound better.
3. **Not built yet:** PDF/photo sheet-music recognition, microphone listening, MIDI-file import, and the free-tempo follower. See the plan's later phases.
4. **Content:**
   - More songs at levels 5–6.
   - The difficulty levels are fitted to only 11 pieces. Rank correlation with the assigned levels is 0.89, which is a rough calibration.
   - A one-off lesson with a teacher to check your hand position is still recommended.
