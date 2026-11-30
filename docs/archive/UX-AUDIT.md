# Usability audit

Written for the owner of Piano Tutor. You are the player. You do not need to be a programmer to use this note.

This looks at every main screen: welcome and the starting-point check, connecting the piano, the song list and a song page, practice in both modes, the hand guide, the result after a run, theory tracks and lessons, rhythm-only tapping, the practice plan, Progress, Settings, import, and backup.

## How the pictures were taken

The iPad app cannot run on this Linux machine. The pictures come from the project's own cloud build, which boots an iPad simulator and drives a simulated piano through the same path a real MIDI piano uses.

**Before** (the app as it was): cloud build of commit `fef5048`, saved on the `ci-screenshots` branch. Copies of the shots this note refers to are in `docs/ux-audit/before/`. That build is the commit just under the Full hand guide. The screens below are otherwise the same ones you have now.

**After** (this change): the Build workflow on this pull request uploads an artifact named `screenshots`. The file names match (`01-welcome.jpg`, `03-song-detail.jpg`, and so on). Compare a before file here with the same name in that artifact.

The build also plays scripted runs (a slip, a clean run, a disconnect, pedal, rhythm-only taps) and checks what was saved. Those runs are the practice, result, and disconnect pictures (`14` through `19`, and `31` through `33`).

Judged against: Apple's iPad layout guidance, larger text, VoiceOver labels, contrast, tap size (about 44 points), colour-only signals, portrait and a narrow window, reading from a music-stand distance, clutter while playing, how many taps to start, plain wording, empty and error states, and whether a new player can find the next thing to do.

## What already works

These are worth keeping.

- **Songs, Theory, Progress, and Settings** are four tabs along the bottom. That is the right depth for an iPad. You are never buried.
- **Connecting the Roland** is written as steps you can follow: Bluetooth set to MIDI, close Piano Partner, pair inside the app, or use the USB cable. The connection screen has a live keyboard and a pedal readout (`10-connection.jpg`).
- **The practice screen in landscape** on an iPad Pro 11 already puts the music first, then one line of feedback, a keyboard, and a large Start button (`04-practice.jpg`). Portrait still fits that same bar (`25-practice-portrait.jpg` on the cloud build).
- **The keyboard does not rely on colour alone.** The next keys have a dot, a right key has a tick, a wrong key has a cross.
- **A result uses words and a symbol**, such as "Passed, with 1 slip", and the next action is a button ("Next step"). A disconnect says the run was not graded.
- **Where to start** asks plain questions ("I can find middle C…") and tells you it is only a suggestion (`20-placement.jpg`).
- **A practice plan** is short: a goal, one focus, one check, and Easy / About right / Hard (`21-plan.jpg`).
- **Settings** explains that progress lives only on the iPad, and what a backup does and does not include (`12-settings.jpg`).

## Fixed in this change

Each item was getting in the way, and the change is small enough that it does not touch the music, the grading, or the sheet-music tap (another change is adding tap-to-rewind).

### 1. Welcome sat in a narrow column on the left

- **Screen:** Welcome (`01-welcome.jpg`).
- **Problem:** On the iPad the words and the big blue button used the left side of the screen. The right side was empty. The first screen also never said that Songs, Theory, Progress, and Settings are along the bottom.
- **Why it matters:** The first screen is how you learn what the app is. A column stuck to the left looks unfinished, and the four tabs are easy to miss if nobody names them.
- **What changed:** The welcome text sits in a readable width in the middle. Connecting the piano comes before the optional one-minute check. One line names the four tabs.

### 2. "No piano" was small orange text

- **Screen:** Every screen with the status in the corner (`02-songs.jpg`, `04-practice.jpg`, `14-play-wait-one-slip.jpg`).
- **Problem:** "No piano" and "Piano connected" were orange or green words. On white, those colours are hard to read. The corner control is also the way back to pairing after you leave the welcome screen. Settings said "Not connected", the corner said "No piano", and the connection page said "No piano found yet".
- **Why it matters:** If the piano drops, you need to see that and know the words are a button. Pale orange in a corner is easy to miss from the piano bench.
- **What changed:** The corner control is a capsule you can tap. The words are the normal text colour ("Not connected" or "Piano connected"). The icon carries the colour. The same words are used on the connection page and in Settings.

### 3. Import and Filter were unnamed icons

- **Screen:** Songs, top right (`02-songs.jpg`).
- **Problem:** Two icons and no words. One filters the list. One imports a MusicXML file.
- **Why it matters:** Nothing else in the app mentions import. If the icon is unfamiliar, the feature does not exist for you.
- **What changed:** The buttons say **Filter** and **Import**. While a filter is on, the button says **Filtered**. If that filter matches nothing, the list says so and offers **Show all songs**.

### 4. A song page made you read before you could play

- **Screen:** Song page (`03-song-detail.jpg`, `34-song-entertainer.jpg`).
- **Problem:** Ode to Joy and The Entertainer open with the story of the arrangement, then a list of steps. The next step was only marked by bold text, part-way down. "What makes it hard" was small grey text on the right, which truncates when the line is long.
- **Why it matters:** The point of the page is to play the next step. The arrangement notes matter, and they are still there, but they should not be the only way in.
- **What changed:** The first row is **Start:** or **Continue:** and names the next step. "What makes it hard" is a full line under its own heading. Each step is labelled Done or Not done for VoiceOver.

### 5. "Where to start" named a lesson you could not open

- **Screen:** Where to start (`20-placement.jpg`), then Songs.
- **Problem:** The page says "Next: Landmark notes" and why. That row was not a button. After you saved, Songs did not show that lesson. It offered a piece instead, so the one next step the check just chose was gone.
- **Why it matters:** The check's only job is to give you one place to begin. If you have to hunt through Theory for the name, the check did not finish.
- **What changed:** The suggestion is a link to that lesson or song. If you save it and you have not already started a piece, Songs shows a **Start here** section with the same lesson. The piece is still listed under it, as "A piece at your level".

### 6. Every question on a lesson said "Connect your piano"

- **Screen:** A lesson such as Inversions (`06-lesson-chords.jpg`).
- **Problem:** Each piano question showed an orange "Connect your piano…" line and a **Show me the answer** button, including questions you were not on yet.
- **Why it matters:** The lesson looks like a stack of warnings. It also invites you to reveal every answer at once.
- **What changed:** Only the question you are on asks you to connect, and only that one offers **Show me the answer**. The later ones say to answer the earlier question first. The warning words are normal text colour, with an orange icon.

### 7. A passed run said you played 30 of 30 and also had a wrong note

- **Screen:** Result after a run (`14-play-wait-one-slip.jpg`).
- **Problem:** The title said "Passed, with 1 slip". Under it, "Played correctly" said "30 of 30" and "Wrong notes" said "1". In Wait for me a slip is a wrong try on the way to the right note, so both numbers were true, and they read as a contradiction.
- **Why it matters:** The result is the coaching. If the numbers disagree with the headline, you cannot tell whether to move on.
- **What changed:** The row is "Notes from the music". When every written note was played and there was a slip, a line says the wrong note was a try on the way, not a missing note. The count of those tries is "Wrong notes tried".

### 8. Deleting an imported song, and saving a backup

- **Screen:** Songs (swipe an imported song), Settings → Your progress and Diagnostics.
- **Problem:** A swipe deleted an imported song and its practice record immediately, with no question. Backup and diagnostics opened the system share sheet directly. On iPad that sheet often fails to appear unless it is anchored, so the file you just made can be unreachable.
- **Why it matters:** Those are the two ways progress leaves the iPad, or is thrown away.
- **What changed:** Delete asks first, and says the original file you imported is left where it is. Backup and diagnostics show the file name and a **Save or send** button (the system share sheet), plus a reminder that nothing is sent unless you send it. If a file cannot be opened, you get a message. A successful import says the song was added and that it is in the list at its level. Cancelling the file picker stays quiet.

### 9. A few settings and practice words were doing too much work

- **Screen:** Settings (`12-settings.jpg`), practice controls, Progress.
- **Problem:** "Strict chords (notes together)" had no explanation. The help picker did not say it only applies in Wait for me. A free-practice warning was an orange sentence ("changed from the step, so it will not complete it"). Progress used green or orange words for Secure, Learning, and "getting better". While you play, the app said "Play the blue notes", which depends on seeing blue. The count-in number was pale blue on top of the music.
- **Why it matters:** You choose these while you are away from the bench, or you read them from the bench. The words have to be plain, and they have to be readable without relying on the colour.
- **What changed:** The switch is "Chords must sound together", with one sentence on what on and off mean. Help says it is used in Wait for me. The free-practice line is normal text: this run will not be ticked off. Skill rows use an icon plus the words Secure, Learning, or Not started. A trend says "improving" or "more lately" in the sentence. Practice says "Play the keys with a dot" (the keys already show a dot, not only a colour). The count-in number sits on a solid backing.

### 10. Large text, tap size, and a narrow window

- **Screen:** Songs at large text (`26-large-text-songs.jpg`), practice at large text (`28-large-text-practice.jpg`), lesson checklists, rhythm-only (`24-rhythm-tap.jpg`).
- **Problem:** At the larger text size the level circle stayed 40 points and sat in the middle of a tall row. "Speed 100%" wrapped onto two lines. Some checklist rows and the Pair button were a little under the 44-point target. A ticked checklist row did not tell VoiceOver it was ticked. Rhythm-only, like Welcome, sat in a short column on the left. In a narrow split view the practice controls, which are one long row on the full iPad, would not fit.
- **Why it matters:** Large text is an accessibility setting, and the level mark is how you scan the list. Split view is on because the app allows it.
- **What changed:** The level mark grows with the text and lines up with the title. The speed label stays one line. Pair, checklist rows, and **Show me the answer** meet the 44-point target. A ticked row is selected for VoiceOver. Rhythm-only uses the same readable width as a lesson. If the practice window is too narrow for one row, the controls stack, and each one stays a full-size control. On the full iPad the single row you already have is unchanged.

The sheet music on the practice screen has a VoiceOver label (the song and the measures).

## Done after you asked for the rest

These were the open recommendations. They are in the app now. Compare the before pictures in this folder with the same file names in this pull request's `screenshots` artifact. `40-split-playing.jpg` is new.

1. **Bigger staff from the bench.** Settings → Practice → Music size. The usual size is **Music stand** (larger than the old drawing). **Closer** fits more of the page. **Larger** is the biggest and scrolls more. The before picture is `04-practice.jpg`.
2. **Hand, mode, and speed hide after Start.** While a run is going you see one line, such as "Both hands · Wait for me · Speed 80%". Listen, Stop, help, and loop stay. The pickers come back when you stop. `40-split-playing.jpg` is taken during a waiting run.
3. **Staff marks are not colour alone.** A played note still turns green, and it also gets a ✓. A wrong note gets ×, a miss gets –, early and late get ‹ and ›, and the notes to play get •. The tick sits beside the note and does not take taps. The tap code on the music is unchanged, so the other rewind change can merge.
4. **"Not checked by a musician"** lives only under **About this arrangement**, including the note about draft fingerings. It is no longer repeated at the top of the song page. See `03-song-detail.jpg` and `34-song-entertainer.jpg` after the build.
5. **Not started skills are folded.** Progress shows the skills you have begun. The rest sit under "Not started (count)", closed until you open it (`09-progress.jpg`).
6. **Later checks start with a plain sentence.** "You came back to 2 passages. 2 of them held up." The definition of a later check is still underneath.
7. **"This grade seems wrong"** sits under the result headline, above the note counts (`14-play-wait-one-slip.jpg`).
8. **Import shows the file before it is added.** You see the title, the estimated level, the measure count, and any import notes, then **Add to my songs** or Cancel. A bad file still explains why it was refused. Nothing is saved until you add it.
9. **Theory tracks use short names.** The switch says **At the piano** and **Music theory**, so the largest text size can fit. The line under it still says "Piano technique and theory" in full (`05-theory.jpg`).
10. **Narrow width, the Split View layout.** The simulator cannot open real Split View. The build draws the practice screen at 400 points wide, about a third of the iPad, while a run is waiting (`40-split-playing.jpg`). Hand, mode, and speed are hidden, and the other controls stack. A real Slide Over or half-screen check on the iPad is still worth a look.
11. **RH and LH on the hand guide** are 14 points, bold, instead of 9 (`37-hand-guide-full.jpg`, `38-hand-guide-both.jpg`).
12. **C3 and C4 on the keyboard** are larger, and they shrink only if the key is too narrow (`04-practice.jpg`).
13. **The staff follows the iPad's text size.** Music stand size is multiplied by the text-size setting, and lesson snippets grow with it. There is a ceiling so a system of music still fits (`28-large-text-practice.jpg`, `27-large-text-lesson.jpg`).
14. **A song is listed once.** If it is under Review today, it is not repeated under Continue or in its level. The Continue song is not repeated in its level. A skill filter still lists every match, because that list is the answer to the filter (`02-songs.jpg`).
15. **Scrolling the music honours Reduce Motion.** The page already knew how. The app now tells it when the iPad setting is on. Taps on the music are unchanged.
16. **A trouble spot names the measure.** The result says "Measure to work on" and the measure number, instead of a bare "1".

## Still not done here

- **Real Split View on the iPad.** The cloud picture is the same width, not the system gesture.
- **Taps on the sheet music.** Another change is adding rewind there. This branch does not edit that click.
- **VoiceOver on each piano key.** The keyboard stays one object ("the highlighted keys are C, E, G"), which matches playing a real piano while the picture is a map. Per-key reading would be a different design.
- **The demonstrations switch** is still in both Settings and the connection screen. Each place is where you are when you need it.
- **Nothing on the Roland or a real iPad.** The simulator has no Bluetooth.

## Screenshot index

Before copies in this folder, from the cloud build of `fef5048`:

| File | Screen |
|---|---|
| `ux-audit/before/01-welcome.jpg` | Welcome |
| `ux-audit/before/02-songs.jpg` | Songs, with sample progress |
| `ux-audit/before/03-song-detail.jpg` | Ode to Joy |
| `ux-audit/before/04-practice.jpg` | Practice, landscape, Minuet |
| `ux-audit/before/06-lesson-chords.jpg` | Inversions lesson |
| `ux-audit/before/12-settings.jpg` | Settings |
| `ux-audit/before/14-play-wait-one-slip.jpg` | Result after one slip, simulated piano |
| `ux-audit/before/20-placement.jpg` | Where to start |
| `ux-audit/before/26-large-text-songs.jpg` | Songs at large text |
| `ux-audit/before/34-song-entertainer.jpg` | The Entertainer |

The same cloud build also has, under the artifact name `screenshots` on later runs: theory, scales lesson, a theory lesson, Progress, the connection page, a scale inside a lesson, chord symbols on the staff, disconnect and reconnect, pedal, portrait practice, large-text lesson and practice, the practice plan, rhythm-only, and the long scores (The Entertainer and Clair de Lune). This pull request's Build artifact is the after set, including the Full hand-guide shots `37`, `38`, and `39`, and `40-split-playing.jpg` (practice at a one-third width, during a run).

![Welcome before: text in a left-hand column](ux-audit/before/01-welcome.jpg)

![Songs before: orange "No piano", unnamed icons](ux-audit/before/02-songs.jpg)

![Song page before: no Start button at the top](ux-audit/before/03-song-detail.jpg)

![Practice before: music, one feedback line, keyboard, one control row](ux-audit/before/04-practice.jpg)

![Lesson before: every question says connect the piano](ux-audit/before/06-lesson-chords.jpg)

![Result before: 30 of 30 and 1 wrong note](ux-audit/before/14-play-wait-one-slip.jpg)

![Where to start before: the next lesson is not a link](ux-audit/before/20-placement.jpg)
