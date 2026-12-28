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


## A song from its chords (never tried on a real iPad or piano)

1. Open **Songs**, tap **Add**, then **From its chords**. Tap **Fill in an example**, then **Save**. This shows you a finished song before you make your own.
2. On the song's page, tap the round play button beside two or three ways under **How to play it**. Can you hear how they differ? Is the way marked as fitting you about right?
3. Tap the big blue button and work through the first few steps with the piano. Do the finger numbers feel natural? Write down any chord where your hand wants other fingers.
4. Now make a song of your own. Go back to **Songs → Add → From its chords**. Give it a name and put in the verse: tap the chords along the bottom, or type them, such as Em C G D.
5. Tap **Add a part** for the chorus. Under **Order**, put the parts in the order you hear them.
6. Play the recording and tap **Tap along** with the beat until the speed settles. Does the number sound right? If the song sways in slow groups of three, try **6/8**.
7. Tap a box, then another chord along the bottom. The box should change, and the next box should be chosen. Is that what you expected?
8. If you have a page of chords for a song, copy it and tap **Paste**. Only the chords should come in, none of the words. Are any chords missing or in the wrong bar?
9. Tap **Save**, then **Play along with the recording**. Start the recording and play. Do the chords change when the recording changes? If your part sounds too high or too low against it, tap **Change the chords** and use the − and + under **Move all the chords** until it matches. Write down how many steps it took.
10. Get lost on purpose, then tap the bar you hear. Does it carry on from there?
11. Close the app completely and open it again. The song and the steps you finished should still be there.
12. How long did it take from **Add** to playing your own song? Which step was slowest or least clear?

**Tap the changes** (about 5 minutes, with a recording you know well):

1. Open your song's chords. Under the parts, tap **Tap the changes**.
2. Start the recording and tap eight times with the beat, on any piano key. Does the page go on by itself?
3. Start the recording again from the beginning. Tap when the first part starts, then once at each chord change. Can you read the chord to come from the bench? Is there time to look at the next one?
4. Make a slip on purpose and press **Take back the last tap**. Then try **This part again**.
5. When a part comes back, the page should tell you to rest. Is it clear when to tap again?
6. Look at the result. How many chords have the wrong length? Were those the ones marked **Check**? Is the speed right? Write these down.
7. Press **Play this part** and start the recording at that part at the same moment. Do they stay together?
8. Press **Use these**, then **Undo**, then do it again and keep it. How long did it take, compared with setting the boxes by hand?
9. Try it once with the Music app on the same iPad: start the recording there and come back to the app. The page should still be waiting for you.

## Just play (never tried on a real iPad or piano)

1. Open a song and press **Just play**. Is it easy to find? Press **Start** and play a few bars. The dots and hands should guide you as usual.
2. Press **Stop**, then **4**. Press Start and play the four bars several times without touching the iPad. It should start again by itself each time, with no score in between. Does it ever miss the first note when you go straight round?
3. Tap a bar in the middle of the music. Four bars should start there. Tap a later bar: they should end there. Then try the arrows for the next four.
4. While playing, tap a bar further on. Does it carry on from there?
5. Press **Stop**, then **How it went**. Is that the last full time you played the bars?
6. Choose **In time** and one or two bars. Is the pause before each count-in too long, too short or right?
7. From a step, press **Just play** at the top, play a little, then **Back to the step**. Are you back where you were?

## Learn it by heart (never tried on a real iPad or piano)

1. Pick a song you play well. On its page press **Learn it by heart**, then **Start**, and play. Is it clear what to do? Do the bars fade at a good pace, or would you like more or fewer at a time?
2. Get stuck on purpose in an empty bar. Tap the bar, or press **Show this bar**. Is it easy to bring the bar back?
3. Can you still play it by heart the next day? Open it the same way: it asks you for what you knew.

## Something's off (never tried on a real iPad or piano)

Checked by automated tests and in the simulator only. Use it whenever something looks or sounds wrong, instead of filming the screen.

1. Open any song and press **Start**. While you play, tap the small **flag** at the top right, left of "Piano connected".
   ☐ The flag turns into a tick for a moment. ☐ The music, the clicks and your run go on as if nothing had been pressed.
2. Play to the end. ☐ The result is what you would expect without the tap, and nothing asks you about it.
3. Now tap the flag while nothing is playing. ☐ A small sheet asks what was off. Tap a choice or type a few words, or just press **Done**.
4. Open **Settings → Things you noted**. ☐ Both spots are there, with the bar and what the line above the keys said.
5. Press **Open this spot** on one. ☐ The practice screen has the same bars, hand, mode, speed and hints.
6. Press **Copy all** and paste the text into the chat with Claude. The lines of letters and numbers at its end are for Claude: leave them in. Nothing is sent unless you paste or send it.

## A lesson: the app leads (never tried on a real iPad or piano)

Try it with a song you do **not** know yet. Put the iPad sideways on the piano.

1. Open the song and press the big button, **Start lesson 1**. Read the first card, then press any key on the piano.
2. At **Find the chords**, hold the keys that light up. Does it go on when you have them all down?
3. At **My turn**, only listen and watch the keys. Is it too fast, too slow or right?
4. At **Your turn**, just play. Does your first key start it? Is any note lost at the beginning?
5. Make a mistake on purpose, twice in the same bar. Does it stay with that bar, and do its words fit what you did?
6. Play a line right a few times. Do the dots leave the keys at a good moment, or too early?
7. Try **Slower**, **Show the dots**, **Skip** and **Stop** once each. Did they do what you expected?
8. Is there enough time to read between two turns? Is any sentence wrong, obvious, or one too many? Write down the song, the lesson and the words, or press the flag.
9. Close the app in the middle and open the song again. Is it where you were?
10. Do the same song the next day. It begins with yesterday's bars. Is that worth the time?
11. Settings → **Say each step aloud**, one lesson long. Does it help, or is it in the way?
12. Did it feel like being taught?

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
