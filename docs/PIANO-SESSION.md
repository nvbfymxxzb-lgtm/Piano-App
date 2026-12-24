# Piano session checklist (Stage B)

Print this or keep it open beside the piano. It takes about an hour. You need the Mac, the iPad Pro, the Roland FRP-1, and, if you have one, a USB-B to USB-C cable for test 3.

Write your results in the blanks. At the end you send back **one file**, and the grading gets tuned to your piano from it.

## 0. Install the app (about 15 minutes the first time)

1. Follow "Getting it onto your iPad" in `README.md`: double-click **Install Piano Tutor.command** and do what its window says. The same double-click is the weekly refresh.
2. This installer has not been tried on a real Mac and iPad before you. If its window says something unclear or wrong, take a photo of it (cover the app ID and team) and write down which step it was.
3. After the update, check that your earlier practice progress is still in the app. If you see a second, empty Piano Tutor instead, don't delete either one: tell Claude.

☐ Your earlier progress is still there.

☐ The app opens on the iPad.

## 1. Pairing (Bluetooth)

1. Turn on the piano. **Close Roland's Piano Partner app** if it is open, because only one app can be connected at a time.
2. In Piano Tutor, open **Settings → Piano → Pair Bluetooth MIDI**, choose the piano, and wait for "Piano connected".
3. Repeat ten times. Each time, turn the piano off and on, or walk out of range and back, then reconnect.

| | Result |
|---|---|
| Successful connections out of 10 | ____ / 10 |
| Typical time to reconnect | ____ seconds |
| Did the piano need a Bluetooth mode setting? | ☐ No ☐ Yes: ______ |

## 2. Every key and the pedal

On the same screen, **Piano connection**, press all 88 keys from bottom to top, then press and release the pedal a few times.

| | Result |
|---|---|
| Every key lit up on the screen | ☐ Yes ☐ No, these didn't: ______ |
| Pedal shows Down, then Up | ☐ Yes ☐ No |
| Pedal values (written next to "Pedal") | Up: ____ Down: ____ |
| "Play a test note through the piano" made a sound from the piano | ☐ Yes ☐ No, it came from the iPad |

## 3. Timing (latency)

1. **Settings → Piano sound and timing → Measure it.** Press any key exactly with each click, by ear rather than by eye. Each trial shows how many taps landed, the middle value and the spread. Do **five trials** and write down each middle value and spread. The app offers a new correction only when two steady trials agree; accept it at the end if it matches your notes.
2. If you have the USB cable, connect it, turn Bluetooth off on the iPad, and measure five more times.

| | Run 1 | Run 2 | Run 3 | Run 4 | Run 5 |
|---|---|---|---|---|---|
| Bluetooth: middle / spread (ms) | | | | | |
| USB cable: middle / spread (ms) | | | | | |

If the five Bluetooth numbers are close together (within about 20 ms), one fixed correction works. If they are spread widely, Bluetooth is jittery, and the cable may be better for "In time" practice.

Leave the timing correction set from your last Bluetooth run. This number corrects the whole loop: the iPad's click, the connection, and your own habit of playing slightly ahead of or behind a click. It is not the piano's delay alone.

## 4. Is the grading fair?

1. Open **Songs → When the Saints Go Marching In → Phrase 1: in time, slowly** (60% speed).
2. Play it as well as you can, exactly with the clicks.

| | Result |
|---|---|
| You felt on time, and the app agreed | ☐ |
| You felt on time, but the app said **late** | ☐ |
| You felt on time, but the app said **early** | ☐ |
| A note you played right was marked wrong | ☐ Which bar? ____ |

## 5. Chords

In **Wait for me** mode, with **Chords must sound together** on in Settings, open any song with left-hand chords (for example Ode to Joy, Phrase 1: left hand). Then:

1. Play each chord as one crisp chord.
2. Play each chord slightly rolled, as a relaxed hand often does.
3. Play each chord very slowly, one note at a time.

| | Accepted? |
|---|---|
| Crisp chords | ☐ Yes ☐ No |
| Slightly rolled | ☐ Yes ☐ No |
| One note at a time | ☐ Yes ☐ No |

The aim is that crisp and slightly rolled chords pass and note-by-note does not. Write down what happened; the tolerance gets adjusted from your recordings.

## 6. Demonstration through the piano

On any song, press **Listen**.

☐ The piano played it with its own sound   ☐ The iPad played it   ☐ Nothing played

## 7. Disconnecting in the middle

1. Start **Wait for me** on any phrase and play a few notes.
2. Turn the piano off. The app should say practice is **paused**.
3. Turn the piano back on and reconnect. You should carry on from the same notes, and the result should not count missed notes for the gap.

☐ Paused when disconnected   ☐ Carried on after reconnecting   ☐ Nothing was marked wrong for the gap

## 7b. Two connections at once

1. With Bluetooth connected, also plug in the USB cable. **Settings → Piano** should ask "Which one is your piano?", rather than listening to both.
2. Choose one and play a phrase: each key should count once.
3. Unplug (or turn off) the connection you chose while the other stays connected. The app should say the piano disconnected; the other connection must not take over.

☐ Asked which to use   ☐ Each key counted once   ☐ Removing the chosen one showed "disconnected"

## 7c. A grade that seems wrong

If any run in this session got a grade that seemed wrong, tap **This grade seems wrong** on its result and say why in a few words. That recording is then kept and included in the export below.

## 8. Send the results back

1. **Settings → About and diagnostics → Export diagnostics**, then save the file to Files (or AirDrop it to the Mac).
2. Attach the file in the chat if you want it reviewed. The GitHub repository is public.
3. Include this sheet's answers. A photo of the filled-in page is fine.

From those, the next build uses timing windows fitted to your piano, and the README records the measured figures.


## Just play (never tried on a real iPad or piano)

1. Open a song and press **Just play**. Is it easy to find? Press **Start** and play a few bars. The dots and hands should guide you as usual.
2. Press **Stop**, then **4**. Press Start and play the four bars several times without touching the iPad. It should start again by itself each time, with no score in between. Does it ever miss the first note when you go straight round?
3. Tap a bar in the middle of the music. Four bars should start there. Tap a later bar: they should end there. Then try the arrows for the next four.
4. While playing, tap a bar further on. Does it carry on from there?
5. Press **Stop**, then **How it went**. Is that the last full time you played the bars?
6. Choose **In time** and one or two bars. Is the pause before each count-in too long, too short or right?
7. From a step, press **Just play** at the top, play a little, then **Back to the step**. Are you back where you were?

## Hear the difference (never tried on a real iPad or piano)

1. Play Ode to Joy, bars 1–4, In time at 80%. Press one wrong key and play one note clearly late. On the result, press **Hear the difference**.
2. Press **Compare**. Is it easy to hear what went wrong? Is it always clear whether **Your playing** or **Example** is sounding? Is the one-second gap between them right?
3. Does your playing sound like what you did: loud and soft notes, the pedal, the late note? Try it through the iPad and through the Roland.
4. Turn **Click the beat** off and on. Does the click help you hear the late note, or get in the way? Is it too loud?
5. Try 50% and 75%, and the three choices under **Listen to**. Do both versions keep the same speed?
6. Press Compare, then **Back to result** while it plays. The sound should stop at once, and the result should be as it was. Do the same by leaving the app, and by switching the piano off.
7. Press **Practise bar …**. The right bar, hand and mode should open, slower. If you are holding a key or the pedal, it should wait for you to press Start.
8. Do it once more after a Wait for me run with a long wait in it. The wait should be shorter, and nothing should be said about timing.
9. Can you read the music and the marks from the bench?

## Practise a phrase transition

1. Open Ode to Joy and choose **Join phrases 1 and 2**. At 70%, play bars 1–8. Arrive a little late on the first chord of bar 5 while keeping the other notes on the beat. Do it twice.
2. Tap **Practise bars 4–5**. Hear bar 4 beat three, the held notes, and the arrival in bar 5. At 55%, play the short change three times cleanly, then both complete bars.
3. Hold the sustain pedal after a take. The click should wait. Try **Stop** during the count-in, then **Resume**. Try disconnecting while it counts. Reconnect and start the take again.
4. Return to bars 1–8 at 70%. Play the change on time. Look for “You came into bar 5 on time.” Check saved progress. It should have three more graded runs than when you started.
5. With both Bluetooth and USB when available, check that a clean join offers no drill and the music is readable from the bench.

## Try the mastery map

1. Connect the Roland. Open Songs → Ode to Joy → Mastery map. Choose Right and tap bars 5–8. Check that the right hand and those bars open.
2. Play the phrase, return to the map and check that the other hand is unchanged. Wait for me should show no speed.
3. Turn on Practise without hints or hand cues. Play the same phrase in time. Check the best speed, close the app and reopen it to make sure the result stays.
4. On another day, play those bars again with the same hand and no help at the same speed or faster. Check the later result on the map.
