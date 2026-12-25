# Piano Tutor

An iPad app that teaches piano step by step on your own Roland FRP-1, connected over Bluetooth MIDI or a USB cable.

- **Songs**: 62 pieces from easiest to hardest (levels 1–6). Each one is broken into steps, from listening and one hand at a time up to the whole piece at full speed. The full list is in `docs/SONGS.md`. You can also import your own MusicXML files (`.musicxml`, `.mxl`).
- **Theory**: 39 piano technique and music theory lessons, answered mostly on the piano, with rhythm practice, chord changes and playing by ear.
- **Hand guide** (Settings, or **Hands** on the practice screen): suggested finger numbers, and a hint that says where each hand goes and names every move, one note early. On **Full** ("Drawn hands"), also a light drawing of each hand on the keyboard, with every finger on the key the music gives it (spread for a stretch, closed on neighbouring keys). These are suggestions from the music; the app can't see your hands.
- **Fair grading**: *Wait for me* waits for the right notes; *In time* checks each note against the beat. A Bluetooth drop never counts as mistakes. Exact rules: `docs/GRADING.md`.
- **Comes back to pieces** the next day, then after 3, 7, 14 and 30 days, so they stick.
- **Carry on**: today's card on the Songs page reopens the passage from your last practice plan, with a slower retry or a check with the Hand guide hidden.
- Also: pedal checks, a one-minute "where to start" check, tap the music to go back, backups to Files.

## Getting it onto your iPad

One file does it: **Install Piano Tutor.command**. It gets the newest version, builds it and puts it on the iPad. **No real install has been tried with it yet:** it was tested with stand-ins for Apple's tools, and your first run is the real test.

**Never delete Piano Tutor from the iPad:** your practice progress is inside it. The installer updates the app in place and never removes it.

**The first time**

1. On the Mac, open [this download](https://github.com/nvbfymxxzb-lgtm/Piano-App/archive/refs/heads/main.zip) in Safari. In Downloads, open the folder **Piano-App-main** (double-click the ZIP first if there is no folder). If there are several, take the one with the newest date. Leave your earlier Piano-App folder where it is: the installer can read your settings from it.
2. Connect the iPad to the Mac with its cable, unlock it, and tap **Trust** if it asks.
3. Double-click **Install Piano Tutor.command**. Because it is a download, the Mac stops it the first time and says that Apple could not verify it. Click **Done** (not Move to Trash).
4. Open **System Settings → Privacy & Security**, scroll down to the line about "Install Piano Tutor.command" and click **Open Anyway**. Click **Open Anyway** again and type your Mac password. (On macOS 14 or older: hold Control, click the file, choose **Open**, then **Open** again.)
5. A Terminal window opens. If the Mac asks whether Terminal may look in Downloads, Desktop or Documents, click **Allow**.
6. The window shows the ID of the Piano Tutor already on your iPad. If it asks to update that one, type **y** and press Return. If it says the app is not on the iPad although you can see it there, answer that question with **y**: it then helps you find the right ID.
7. Wait while it builds; this takes several minutes. If the Mac asks to use a key in your keychain, type your Mac password and click **Always Allow**.
8. The app opens on the iPad. If the iPad says "Untrusted Developer": **Settings → General → VPN & Device Management** → your Apple ID → **Trust**. Then press Return in the window.

**Every week** (with a free Apple ID the app stops opening after 7 days)

1. Connect the iPad and unlock it. Finish any practice run first: the app closes while it is updated.
2. Double-click **Install Piano Tutor.command** on your **Desktop**. The first install puts it there. It should ask nothing.

If something is in the way (Xcode, the cable, the internet), the window says what to do. Do that and double-click the file again. If a run fails or you close it, the app on the iPad and your settings stay as they were.

If step 4 shows no **Open Anyway**: open the Terminal app, type `bash` and a space, drag the file into the window, and press Return.

The Mac needs Xcode 16 or newer, opened once, with your Apple ID added under **Xcode → Settings → Accounts**. Your app ID, Apple team and iPad are remembered only on your Mac, in `~/Library/PianoTutorInstaller`. To work on the app in Xcode instead, run `./setup.sh`.

Then connect the piano from the welcome screen. For Bluetooth, close Roland's Piano Partner app first, then use **Pair Bluetooth MIDI** inside this app.

## What has been checked

| Part | Status |
|---|---|
| App logic, songs and lessons | Automated tests pass (Linux and macOS). Every song passes when played perfectly. |
| iPad app | Builds and runs in the iPad simulator in the cloud, with scripted practice runs and screenshots. |
| One-click installer | Its decisions are tested with stand-ins for Apple's tools. **No real install on a Mac and iPad has been tried.** |
| Roland FRP-1 | The owner reports smooth iPad playback and scrolling over Bluetooth MIDI on the version before Continue practice. The rest of the checklist is in `docs/PIANO-SESSION.md`. |
| Arrangements, fingerings, levels | **Drafts.** No piano teacher has checked them. Open questions: `docs/TEACHER-AUDIT.md`. |

## Where to look

- `docs/STATUS.md`: where things stand and what's next.
- `AGENTS.md`: the guide for coding assistants (layout, commands, rules).
- `docs/archive/`: older plans and reports.

Not built, on purpose: microphone listening, photo/PDF recognition, free-tempo following, cloud sync, payments.
