# Piano Tutor

An iPad app that teaches piano step by step on your own Roland FRP-1, connected over Bluetooth MIDI or a USB cable.

- **Songs**: 46 pieces from easiest to hardest (levels 1–6). Each one is broken into steps, from listening and one hand at a time up to the whole piece at full speed. The full list is in `docs/SONGS.md`. You can also import your own MusicXML files (`.musicxml`, `.mxl`).
- **Theory**: piano technique and music theory lessons, answered mostly on the piano.
- **Hand guide** (Settings → Practice): suggested finger numbers, a "Move your hand" note before a shift, and on Full a light drawing of each hand on the keyboard, with every finger on the key the music gives it (spread for a stretch, closed on neighbouring keys). These are suggestions from the music; the app can't see your hands.
- **Fair grading**: *Wait for me* waits for the right notes; *In time* checks each note against the beat. A Bluetooth drop never counts as mistakes. Exact rules: `docs/GRADING.md`.
- **Comes back to pieces** the next day, then after 3, 7, 14 and 30 days, so they stick.
- **Continue practice** reopens the passage from your practice plan, with a slower retry or a check with the Hand guide hidden.
- Also: pedal checks, a one-minute "where to start" check, tap the music to go back, backups to Files.

## Getting it onto your iPad

You need your Mac with Xcode, the iPad and the piano.

1. In Terminal, go to the repository folder and run `./setup.sh`. It installs XcodeGen (through Homebrew), creates the Xcode project, runs the tests and opens Xcode.
2. In Xcode, select **PianoTutor**, open **Signing & Capabilities**, and choose your Apple ID as the **Team**. With a free Apple ID the app must be reinstalled every 7 days.
3. Plug in the iPad, choose it at the top of Xcode, and press **Run** (⌘R). The first time, trust the developer on the iPad: **Settings → General → VPN & Device Management**.
4. Connect the piano from the welcome screen. For Bluetooth, close Roland's Piano Partner app first, then use **Pair Bluetooth MIDI** inside this app.

## What has been checked

| Part | Status |
|---|---|
| App logic, songs and lessons | Automated tests pass (Linux and macOS). Every song passes when played perfectly. |
| iPad app | Builds and runs in the iPad simulator in the cloud, with scripted practice runs and screenshots. |
| Roland FRP-1 | The owner reports smooth iPad playback and scrolling over Bluetooth MIDI on the version before Continue practice. The rest of the checklist is in `docs/PIANO-SESSION.md`. |
| Arrangements, fingerings, levels | **Drafts.** No piano teacher has checked them. Open questions: `docs/TEACHER-AUDIT.md`. |

## Where to look

- `docs/STATUS.md`: where things stand and what's next.
- `AGENTS.md`: the guide for coding assistants (layout, commands, rules).
- `docs/archive/`: older plans and reports.

Not built, on purpose: microphone listening, photo/PDF recognition, free-tempo following, cloud sync, payments.
