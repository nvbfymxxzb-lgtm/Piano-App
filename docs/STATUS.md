# Status

Replace each section when it changes; keep this file short (about 100 lines). Last updated 30 December 2026.
Finished work, word for word: `docs/archive/STATUS-2026-12-24.md` (to 24 December) and `STATUS-2026-12-10.md` beside it, with each change's files, checks and speed numbers. Read-only audits for Claude: `docs/audits/README.md`.

## Where things stand

- `main` is the one complete version, checked by the automated tests, the cloud simulator and a browser only. On 28 December the owner installed that day's version on the iPad and listened to two of the jazzy songs in Listen mode (the drawn hands kept vanishing; fixed on 29 December). **Nothing built since early December has been tried at the owner's piano.**
- **Songs:** 73, public domain or original (`docs/SONGS.md`). **Lessons:** 53.
- **Songs from chords** (new, 24 December): Songs → Add → From its chords. Tap, type or paste a song's chords; the app makes a two-hand part (the backing, not the tune) in one of seven ways of playing, with steps, finger numbers and a page for playing along with the recording. Notes and fingers are made by rule: drafts, checked by tests, a browser and the simulator only (`docs/PLAY-FROM-CHORDS.md`). **Tap the changes** (new, 25 December): play the recording, tap eight times with the beat and then once at each chord change; the app works out how long each chord lasts and the speed, and marks what it is unsure of. It goes by the taps and does not hear the recording. In simulation 99.7% of the lengths are right with taps scattered by 80 ms. Automated checks and the simulator only.
- **Teach me this song** (new, 25 December): a card on each song's page opens short lessons that name the song's patterns in plain words and lead through them step by step (`docs/TEACH-ME.md`). A draft made by rules; no teacher has read it, and it was never tried on a real iPad or piano.
- **The app leads** (new, 28 December): the big button on a song's page opens a lesson: my turn, your turn, and what you played decides what comes next (`docs/THE-APP-LEADS.md`). A draft; never tried on a real iPad or piano.
- **Touch lessons** (new, 28 December): seven short lessons under Theory in how to make the sound (`docs/TOUCH-LESSONS.md`). Drafts; never tried on a real iPad or piano.
- **Today's lesson** (new form, 28 December): one whole lesson from warm-up to a piece you know, in 5, 10 or 20 minutes (`docs/WHOLE-LESSON.md`). A draft; never tried on a real iPad or piano.
- **Learn it by heart** (new, 24 December): from its button on a song's page the music fades, a few bars at a time, until the song is played from memory (`docs/BY-HEART.md`). A draft; never tried on a real iPad or piano.
- **Captions above the keys** (rewritten, 25 December): each hand's line is about the notes to play now and names the fingers that play them; what comes next stands behind "Then". A checker reads every line of every song (`docs/CAPTION-AUDIT.md`). Automated only; not tried at the piano.
- **Practice:** steps, Just play, hands-free, Learn the hard parts first, Help me fix this, Hear my run, Hear the difference, phrase transitions, short passage reviews, the mastery map. **Theory:** lessons, rhythm practice, play by ear, chord changes. What each grades and saves: `docs/GRADING.md`.
- **Look:** Phase 8 (the look and feel) and Phase 9 (the Progress page) of `docs/UX-PLAN.md` are built. Plum is the left hand, teal the right, on every screen; the two colours are set only in `App/PianoTutor/Services/Theme.swift`.
- **Audit of 15 December** (`docs/AUDIT.md`): every finding is done except 9 (big imported files, not chosen by the owner) and 14 b (practice rules no core test reaches; a proposal is coming from the Clean-up chat).
- **Cloud build:** one per push, none for docs. A build GitHub dropped for want of a Mac restarts by itself (`AGENTS.md`). The speed check times this change against `main` on the same machine (`docs/UX-PLAN.md`, "Speed budget"); single runs vary, so a chance failure still happens. The owner can press "Re-run failed jobs" on the build's page.
- The owner prefers simulator pictures to checking on screen: send before and after pictures.

## The owner's next actions

**First: install.** In the app, Settings → "Save a backup of my progress", and do not delete the old app (that erases progress). Then `README.md`, "Getting it onto your iPad": double-click `Install Piano Tutor.command` (the same double-click is the weekly refresh). **No real install has been tried with it: this first run is the test.** Is your earlier progress still in the app afterwards? If it fails, `./setup.sh` and ⌘R in Xcode still work: give the same bundle identifier as before. (1)

**Then pick any one session, about 15 minutes each.** The number in brackets is the check's number in the old list. A note of what felt wrong is enough.

**A. First look and connecting**
1. The welcome (it shows the first time the app opens): does its first page make you want to start? On the second page press a key: does it name the key you played? On the last page, does "I'm new to the piano" open First Spark, and is "Find my starting point" the blue button? (16, 36)
2. Is the new icon (dark notes over the keys, on bright green) easy to find on the Home Screen? (35)
3. Piano off: does the big button say "Connect piano", easy to find, and is the grey "Not connected" pill calm? Piano on: does it say "Start"? (2, 28)
4. Look round Songs, a song page, Theory, Progress and Settings. Is anything hard to read from the bench, the grey text above all? (16, 28)
5. A one-minute test for songs from their chords: set the piano's Transpose to any number except 0, open Settings → Piano and press one key. Does the key that lights up match the one you pressed? Set Transpose back to 0 afterwards.

**B. Finding something to play**
1. Songs, upright and sideways: does the blue "today" card make it clear what to play? Do the shelves scroll smoothly, and are the cards easy to scan and tap from the bench? (34)
2. Do the covers, drawn from each song's first notes, help you tell songs apart? (35)
3. On the "Ragtime & jazz" shelf, press "See all": only those songs? Can you find a song with the search, and with the filter by kind of music? (11, 34)
4. A song page, e.g. Ode to Joy: open "How this piece is built" and "Part by part". Do the letters and "same as" lines match what you hear? Do the cards and their ⓘ read well? Tap "Draft ⓘ" beside the level: is it clear what is still to be checked? (12, 16, 37)
5. "Warm up in C major": play it through. After leaving it, is the song's progress as it was? (12, 15)

**C. Wait for me, and fixing a mistake**
1. Ode to Joy, phrase 1, with one wrong key. Is the × on the right note, is the result line clear, and does "Practise bar N" start that bar? (6)
2. The same again, then "Help me fix this". Is the slow demonstration clear, do two clean goes bring the passage back by itself, and does "You got … this time" appear when the note is right? Then turn the piano off half way and press Back to result: nothing should be saved. (17)
3. Press "Hear my run". Does it sound like what you played, pedal included? Does Stop bring the result back? (10)
4. Play a step with no mistakes. Does the moment after it (the tick's bounce, the gold marks, the ring) feel like a small "well done"? Do the buttons say what they do ("Once more", "Next: …")? (33)
5. Prelude in C: does the "Pedal" box say Press, then Lift, press at each new chord? Then keep the pedal down and tap bar 1 to go back: does it say Lift, press there too? (16)

**D. In time, and hands-free**
1. The Entertainer: does the music show from the start, and does In time feel as smooth as before? (5, 7)
2. Ode to Joy, "nearly full speed": right after each note, do the keyboard dot and the blue note on the music already show the next one? Does anything ever show a note you have already played? Can you tell that blue note from the deep orange early and late marks? (21, 28)
3. Start an In time run, press the Home button for a few seconds, come back: it should be stopped with "Nothing was saved", and no burst of clicks. (8)
4. Loop, then "Start hands-free" (goal 100%). Does each try start by itself once your hands and the pedal are up? After two clean runs on the beat, does the speed go up by 5? Keep the pedal down after a try: the next count-in should wait, and Stop should keep the runs already played. Is the Loop box readable? (20)

**E. Hand hints**
1. Minuet in G, both hands, Wait for me. Before starting, does the line say where each thumb goes (left on D, right on G), and do the coloured bars over the keys match? (22)
2. Can you read "Left hand: thumb (1) on D, little finger (5) on G." from the bench, upright and sideways, and both hands' sentences side by side when sideways? (25, 30)
3. Play to bar 3: on the last note of bar 2, does the right hand's line say "stay. Then move to the right.", and on the first note of bar 3 "move to the right, finger 4 on E."? Does the line always match the dot? (21, 22, 25)
4. Do the finger numbers feel right under your hands? They are drafts. (22)
5. Settings → Your hands → Hand hints: switch to Short and back. Which do you prefer? (25)
6. Auld Lang Syne, right hand, bar 2: does "move 1 white key to the right, thumb (1) on F." come when your hand has to move? (27)
7. Your clip: Für Elise (complete), the hard part "A♯ diminished seventh chord", "In the music", Wait for me. Does each line match the dots and the drawn hand? (new, 25 December)
8. Ode to Joy, both hands, before Start: is "thumb (1) on C, little finger (5) on G. Start with finger 3 on E." clear? (new, 25 December)

**F. Drawn hands** (the Hands button → "Drawn hands")
1. Ode to Joy: do they look like natural hands, with the fingertips in front of the black keys? Are the finger numbers readable, the hint strip's picture clear at a glance, and the small "Draft" tag at the right of the keys enough? (4, 18, 37)
2. Minuet in G, bars 1 to 4: after the first chord, does the left hand lie one finger to a key (F G A B C), none bunched? Each time the line says "Then move …", does the drawn hand move by that much, and never without a word? (26, 27)
3. Für Elise: do the fingertips move in when finger 4 plays D♯? From bar 15, and in Chopin's Prelude in E minor, do the hands sit side by side, never one on top of the other? Can you tell at a glance which hand, plum or teal, plays which key? (18, 23)
4. Für Elise's page, "Warm up in A minor": in the chords at the end, is the left little finger on each bass key, and the right hand on the chord? (24)

**G. The iPad held sideways**
1. Settings → Music size at "Music stand". Gymnopédie and Clair de Lune from bar 5, then the Arabesque with "Show chord names above the music" on: both staves in view, still readable? The Arabesque should be drawn larger than before. (3)
2. Are Hints, Hands and Loop easy to find in the top bar, and is it clear they are gone while you play? Does Loop's panel open just under it? Is the one row of controls under the keyboard easy to reach? (29)
3. Is the bigger message under the music easier to read? Does the key in the title line ("G major") help, or add clutter? (30)
4. Is the line of steps above the music easy to follow, with yours in blue? Is it clear how to reach another phrase (tap its pill)? Press "All … steps": does the list open, and a tap start that step? (16, 31)
5. Upright again: does the fade at the bottom of the music look right, or should it go? (16)

**H. Hard parts**
1. The Entertainer's page: is the "Learn the hard parts first" card clear, and does it match what you find hard? (32)
2. Open the first part (the left-hand chord) and play "Find it and hold it" in Wait for me: does the step get its tick when you go back? Try the last step slower: does it say "done at 80%"? (32)
3. On a song above your level that you have not started, press Start: does the offer come once, and does "Skip: play the song" start it as before? (32)

**I. Lessons, Progress and Settings**
1. Theory: is the "Next" lesson clear, and does the switch between "At the piano" and "Music theory" feel right? Do Theory, a lesson and Progress look like the rest of the app? (14, 38)
2. Open a hand-position lesson (P6, near the start). Does the heading look right, does the text start at the same edge as the heading, are the shifts and chord patterns clear, and do the song phrases start? In a lesson's "Tap the rhythm", is the result readable from the bench? (9, 14, 16, 38)
3. Progress, after a few days: do the seven bars match the days you played? Does the top card name a passage you really played, and is its success line true? Does "Open lesson" start what to play next? (19, 39)
4. "Practise this now": right song, bars, hand and speed? Under "Your songs", does tapping a song's bars open that passage? "See saved checks by passage" → "Only show checks that didn't pass": does a tap start that passage? (19, 39)
5. Today's lesson (one whole lesson, once it is merged): does it go from part to part without your having to choose? Is a warm-up from memory a good first two minutes? Is the line at the top clear, and do the minutes match the clock? (16)
6. Settings: is every setting you use still there, also behind "More settings"? Tap an ⓘ: is the full text in the bubble, and does a tap outside close it? In Split View (a third of the screen), does Settings show its rows? (13, 16)

**J. Newer features, with their steps written out elsewhere. Pick one or two:**
- [Something's off](PIANO-SESSION.md#somethings-off-never-tried-on-a-real-ipad-or-piano): a good first one, since it helps you report everything else
- [Teach me this song](PIANO-SESSION.md#teach-me-this-song-never-tried-on-a-real-ipad-or-piano): with a song you do not know yet; the one to try next
- [Learn it by heart](PIANO-SESSION.md#learn-it-by-heart-never-tried-on-a-real-ipad-or-piano)
- [A song from its chords](PIANO-SESSION.md#a-song-from-its-chords-never-tried-on-a-real-ipad-or-piano), and there "Tap the changes" with a recording of a song you know well
- [Just play](PIANO-SESSION.md#just-play-never-tried-on-a-real-ipad-or-piano)
- [Hear the difference](PIANO-SESSION.md#hear-the-difference-never-tried-on-a-real-ipad-or-piano)
- [A phrase transition](PIANO-SESSION.md#practise-a-phrase-transition)
- [The mastery map](PIANO-SESSION.md#try-the-mastery-map)
- [Play by Ear](PLAY-BY-EAR.md#real-ipad-and-roland-frp-1-check)
- [Chord changes](CHORD-CHANGES.md#real-ipad-and-roland-frp-1-check)
- Finger numbers (new, 24 December): Träumerei bar 3 left hand, Morning Prayer bar 12, Solace bar 43, Clair de Lune bar 10: do they feel natural while the long notes are held?
- Rhythm practice (new pages, 24 December): tap one exercise on the iPad and one on a piano key, turn the iPad sideways at the result, go back: is your best result kept?
- No steps written yet: today's 5, 10 or 20 minute lesson with a short passage review in it, and the practice screen's Hints choices (Teach me, Guide me, Score only).

**The long one, about an hour:** `docs/PIANO-SESSION.md`, sections 1 to 8 (connecting, timing, whether the grading is fair, chords). It sends back one file that the grading is tuned from.

**At the desk, when you like**

- **Songs still to be compared by you.** The coordinator chat compared these with their sources at your request; you have not: Swan Lake (main theme), Gnossienne No. 1, the Habanera, The Swan, Rhapsody in Blue, highlights (easier and fuller; you heard both recordings and like them), Canon in D (the long one), Toccata in D minor (opening), Moonlight Sonata (opening), Simplified Moonlight Sonata. Open `docs/song-checks/` (each source page beside the app's music) and say if any bar differs. The Simplified Moonlight is meant to differ from your PDF where the PDF differed from Beethoven; `docs/song-checks/simplified-moonlight-sonata.md` lists each bar.
- **Three Joplin rags** were added before that check: compare Maple Leaf Rag, The Easy Winners and Solace with Mutopia pieces 23, 352 and 482 (links in `tools/sources/mutopia/SOURCES.md`); say if any should come out.
- **Old branches:** see the end of this file.

## Open questions and known limits

- Grading, pedals and reconnecting are untested on the real iPad and Roland (`docs/PIANO-SESSION.md`). So are VoiceOver and resizing Split View by hand.
- Fingerings and arrangements are teacher-unchecked drafts: `docs/TEACHER-AUDIT.md`, "Open questions, gathered" (every song has a section there; automated, not a teacher's). Missing and conflicting finger numbers: `docs/design/hands-study/fingering-review.md`. Song fingerings and position cues changed on 21 December (PR #112) still need a try at the piano.
- Hatikvah: you compared it with the printed page on screen and it matches; not yet played on the piano.
- Drawn hands (new since PR #130, 24 December): in about 2 of 100 positions, mostly where the hands cross or share keys, the app shows coloured key labels and no hand (2,920 of 128,352 checked layouts). A finger that is not playing can rest between two keys. In the Hand positions close-up the right hand may need a scroll. The figures in `docs/FINGERING.md`, "The two hands side by side", were measured with the earlier drawing.
- The mini and 13-inch iPads draw a song two or three times the first time it is opened sideways, then once. On a mini held sideways, Clair de Lune and The Entertainer with chord names scroll, and the last line of Rhapsody in Blue, highlights (fuller) is 11 points too tall. On a mini held upright, five rags have a line with little room above the fade.
- In Full sentences the hint box's own fingering line still uses the short symbols.
- Speed: on Clair de Lune, PR #138's key press to screen first looked 1.2 times main's (20 pairs from cloud builds). Two longer trials on 24 December, with the rule for deciding written down first, found no slowdown: 44 rounds, 0.99 times main's (95% range 0.91 to 1.08; a cloud Mac, not your iPad). One round swings by about 28%, so after a red speed check on this piece measure again before looking for a cause.
- Speed: key press to screen came out above `main` in some builds of 24 to 27 December and below it in others (The Entertainer: 38.8 against 34.7 ms, 29.0 against 30.5, 38.0 against 34.5, 44.1 against 40.3, 33.0 against 34.6; Clair de Lune: 43.0 against 36.6, 34.8 against 35.3, 37.4 against 34.8, 40.8 against 58.9, 45.6 against 41.9). All passed. Single runs range from 23 to 48 ms, so this looks like chance. To look for a slow drift, compare with 63e9e840, the `main` before PR #141.
- In a narrow window with large text, the title of Today's lesson's opening page is still cut off ("Today's les…", picture 81j), and so is the hint that lists the key signature's black keys (picture 78d).
- "Drawing the music…" once stayed on for good on main's build of e260dda (cause unknown). Since PR #99 the app asks again and then offers Try again. Since PR #138 the words stay until the page has shown the music, so a cold start should no longer show an empty page (2 of 45 cloud builds had one; that this gap caused them is likely, not proven).
- Songs from chords, possible later: an easier key that still sounds like the recording, with the piano's Transpose (needs session A's one-minute test). The app cannot tell whether the chords you found are right.
- The brochure's pictures (`docs/brochure/`) are from 13 December: old hand colours, no "Your week at the piano". Rebuild with `node docs/brochure/make.js`.

## Decided by the owner

- Dark mode is dropped. The owner's iPad is the regular 11-inch (1180 × 820 points sideways). The drawn hands are ChatGPT's (PR #130, merged by the owner on 24 December); their look is finished.
- Add no converted song until the owner checks it against the source.
- Possible later, if the owner asks: the Toccata's opening short trill written out as notes.

## Overnight list

**No such task runs now:** on 27 December 2026 it was not among the account's scheduled tasks, so nothing starts by itself at night. How it worked, should the owner want it again: a scheduled task started a fresh cloud session every night at 12am New York time (set up 10 December 2026). It works only on the items below, top first, one pull request at a time, and merges each once the cloud build passes. It stops without changes when this list is empty, when any pull request is open, or when "Who owns what" names work in progress. Only the owner adds items; a session takes an item off when it is merged.

**The list is empty.**

If an item's build still has no Mac runner after its automatic restarts, or its speed check fails twice with no app change behind it, leave it open, say so in one comment, and stop. Send the coordinator one line for each pull request opened, merged or stuck.

## Who owns what

- **Coordinator** (owner's request, 11 December): the "Main piano chat" session (find it with list_sessions). Before starting work, check this section and send it one line; it sets the merge order when two chats touch the same files. Check with it before editing `App/PianoTutor`.

- (A chat asks the coordinator before touching another's files, and only the coordinator merges and edits this file.)
- **Waiting for the owner: the limits of the touch lessons.** What counts as joined, even or louder is a guess until the owner has played for about ten minutes (`docs/touch-test/touch-test.musicxml`, steps in `docs/TOUCH-LESSONS.md`, "The owner's ten minutes"; `swift run pianotool touch read <file>` reads the result). The recording never goes into the repository.
- **The drawn hands no longer vanish** (merged 29 December, `claude/hands-stay`, tested commit 127d86d4; owner's clip of 28 December): both hands show at every moment of all 69 songs; before, one or both were missing at 1,078 of 13,561 moments in 26 songs. 85 new pictures bent from the first ones, looked at by an agent only (`docs/FINGERING.md`, "The drawn hands"). Checked by tests and the simulator; not yet seen on the owner's iPad.
- **Four technique lessons under Theory** (merged 29 December, ChatGPT's PR #156, tested commit e3eba217): the unit "Independent hands, leaps and speed" at the end of "At the piano": one hand holds while the other moves; one hand short, the other joined; a left-hand leap, prepared early; getting faster. Three exercises each, newly written. The app checks notes and time; the learner listens for the touch. Drafts: no teacher has reviewed them and nobody has tried them on the real piano. Sheets, rules and research: `docs/technique/LESSON-SHEETS.md`. The new wordings for older lessons in part 4 wait for the owner.
- **Clearer words in the older technique lessons** (merged 29 December, PR #159, tested commit a2fc5968): 22 passages in P1 to P6 reworded to agree with P7 and the touch lessons (hand shape, thumb crossing, chords, practising, pedal); the owner approved all 22. Words only: no exercise, question, answer or finger changed. Drafts, not checked by a teacher and not tried on the real piano.
- **Five jobs of the night, merged together** (30 December, PR #166, which closes PRs 161 to 165; the owner was sent the wording and said yes to all). The cloud build passed on commit 2e1fd23d; the last wording changes (to 2150f355) were tested on Linux only until `main`'s own build. All drafts: automated checks, a browser and the simulator only; no teacher has reviewed them and nobody has tried them on the real iPad and piano.
  - **Lessons on shaping a phrase** (unit P8, three lessons, nine exercises): Listen plays their shape; bars 31 to 33 are new in the ten-minute piano test, and a recording of the older 30-bar piece gets a plain sentence. `docs/technique/PHRASE-LESSONS.md`.
  - **Five scale lessons** (unit P9, "Scales, the next step", 18 exercises) and **warm-ups 13 to 18**. `docs/technique/SCALE-LESSONS.md`.
  - **A minute of reading in every lesson**: four new bars after the song in 20, 10 and 5 minutes, and once more after a slip; rhythm and ear take turns. Repaired on the way: "First try" is said only when it was, today's card names only the parts its lesson has. `docs/WHOLE-LESSON.md`.
  - **One clear path**: a line at the end of each lesson at the piano names what comes next; each touch lesson and warm-up names its lesson. With 5 minutes chosen, a tap on a warm-up now opens it. `docs/technique/ONE-PATH.md`, words in `ONE-PATH-LINES.txt`.
  - **Fairer song levels**: Musette in D and Arabesque 5 to 4, Für Elise (complete) 5 to 6, by the exam boards' lists (`docs/SONGS.md`). No note, finger or step changed.
- **In work, first: the player's level** (the owner's yes, 30 December, and their word: "my level is not level 6"; chat "Piano: A minute of reading every day", branch `claude/daily-reading`, started again from `main`): the hardest level where a whole song was played, slowly, with both hands; one rule for Good next pieces, the hard parts and reading. Until it is merged one step of the complete Für Elise counts as level 6, so the owner should install after it. Owns `SongShelves.swift`, `HardParts.swift`, `SightReading.swift`.
- **In work: five more song levels** (the owner's yes, 30 December; chat "Piano: Fairer song levels", branch `claude/song-levels` started again from `main`, or `claude/more-song-levels`): Late Bus Swing 3 to 4, Für Elise (theme) 5 to 4, Uneven Ground 6 to 5, Iron Hooves 5 to 4, Velvet Hour 3 to 2. Owns the song sources in `tools/` and `docs/SONGS.md`.
- **In work: four small additions from the research** (the owner's yes, 30 December, wording to be shown first; chat "Piano: Does everything we teach match the research?", branch `claude/one-path` started again from `main`, or `claude/research-additions`): a one-octave broken-chord warm-up, a reminder of breaks, "How to practise" as the first lesson, now and then a faster try after a slow one in The app leads.
- **Left for later:** warm-up 1 in a narrow window with large text squeezes the four notes of bar 1 (picture 81h); the browser test does not draw the warm-ups.
- **All teaching checked against the research** (30 December, `docs/technique/TEACHING-CHECK.md`; the owner's word: techniques and suggestions must rest on research and on what universities teach). 26 of 35 ideas rest on a source that was opened: 19 supported, 5 partly, 2 spoken against (speed in steady small steps is not shown to be best; the "bump" after the thumb is not a known pattern). Four practice studies are behind paywalls and unread.
- **Four modern songs and a "Pop & film" shelf** (merged 29 December, PR #160, tested commit 34b7e972; the owner asked for them): Every Window Singing, Ten Thousand Torches, Snow on the Observatory and Corner Shop Sunshine, all level 3, original. With Letters on the Stairs and Ashes in the Orchard they have a shelf of their own, second after Classical. One note mended (Corner Shop Sunshine, bar 7). Drafts: automated checks and the simulator only; nobody has played them on a real piano and no teacher has seen them. Small, left for later: under "Good next pieces" the fifth piece stands alone in a narrow window, and a long title is cut off upright.
- **Small screen repairs** (merged 30 December, PR #158, tested commit 546bb65d; the owner asked for them): the list of Today's lesson adds up to the time chosen; during a look back the title names its bars; in a narrow window with large text the title, the line under it and the time left can be read in full; "bars 5–8" stays on one line in more places. New pictures 78d, 81i, 81j. Automated tests and the simulator only, not tried on the real iPad and piano.
- **Two more technique lessons** (merged 29 December, PR #157, tested commit e6a9e0fa; the owner asked for them): the two-note slur (p7.5) and an arpeggio, one hand at a time (p7.6), so the unit "Independent hands, leaps, slurs and speed" has six. Lesson music can now show slur curves and staccato dots (signs in `TinyNotation.swift`); other songs' music is byte for byte as before. Lesson p7.2 is mended: its short notes have dots, and playing them short no longer brings the advice to hold them. A test plays all 18 exercises of the unit as taught and finds no advice against the lesson. Drafts: no teacher has reviewed them and nobody has tried them on the real piano.
- **The clean-up button works** (GitHub, Actions, "Clean up finished branches", "Run workflow", "Delete the finished branches"): on 30 December the owner used it for the first real deletion. All 110 finished branches went, and nothing else (compared before and after). `tools/ci/finished_branches.txt` now names the seven branches of 30 December instead. Rules: `tools/ci/clean_up_branches.py`.
- **Merged on 28 December:**
  - **A key written in both hands counts once** (Codex's PR #154, merged with its repairs as PR #155): where both hands' notes ask for the same key at the same moment, one press now answers both (before, a right run got a false "missed"): Ode to Joy, Ember Hymn, Auld Lang Syne, Uneven Ground and the fuller Rhapsody. Notes played in bars the app does not grade no longer count as mistakes (Clair de Lune). `docs/GRADING.md`, "One key, one strike" and "Bars the app does not grade"; the grader is now `eval-4`, and older recordings keep the result they had. Everything that presses keys by itself (made-up learners, `pianotool`, the scripted runs) uses one rule, `strikes`; `StrikesTests` plays every song by it in both modes without a mistake. Automated tests and the simulator only, not tried on the real piano.
  - **A whole lesson** (PR #153), part 3 of the plan and the last: Today's lesson runs from start to end by itself in 5, 10 or 20 minutes: a warm-up (twelve that grow), what stayed from yesterday, the song (led as in The app leads), a minute of rhythm, playing by ear or reading, and something you know. It takes the place of the old practice plan's page; a lesson begun there opens where it stood with "Just carry on". `docs/WHOLE-LESSON.md`. Checked by automated tests, made-up learners (862 lessons) and scripted lessons in the simulator only; not checked by the build: real touches, VoiceOver, turning the iPad, a piano that disconnects in the middle. It also repaired two faults: in The app leads' "Find the chords" a key kept down now counts for the next shape, and the touch lessons' sounding version is easy to read.
  - **Touch lessons** (PR #152, tested commit 1c0de426), part 2 of the plan: seven lessons of three to four minutes (even, joined, short and light, louder and softer, the tune on top, hands together, the pedal). Hear two versions, play a few notes, see a picture of your sound beside the one to aim for, reach one goal twice in a row, then two bars of your song. Under Theory, At the piano, and from a button in the result's Details when the hint is about that touch. `docs/TOUCH-LESSONS.md`. Checked by automated tests, made-up playing and the simulator only (only Joined notes was played from start to end there); every limit is a draft. "Short and light" finds no fitting bars in any of the app's songs.
  - **The app leads** (PR #151; the owner saw the real screens of Ode to Joy and Minuet in G and said yes), part 1 of the plan for better teaching: the big button on a song opens a lesson in which the app plays a few bars, you play them, and what you played decides what comes next. The older ways to practise are folded under "More ways to practise". How it works and what differs from the plan: `docs/THE-APP-LEADS.md`, "As built". Checked by automated tests, made-up learners on all 69 songs and scripted lessons in the simulator only; no teacher has read its words. **Next: the owner tries it at the piano.** Open: is there time to read each line, does the help go at the right moment, are the minutes right, does a lesson stay too long with a bar that keeps slipping (made-up learners who err a lot played about three times as many goes as with the step list).
- **Merged on 27 December:**
  - **Four jazzy songs** (PR #150; the owner's request for something jazzy or bluesy, level 3 to 4, with little hand movement): Three Keys to the Beach (bossa, level 3), Last Stool at the Counter (late-night blues), The Umbrella Did It (cool groove) and Sunday Shoes on the Step (soul blues), level 4. Original pieces in `tools/original_jazz_chords.py`, with hand-written finger numbers; a full chord sounds nearly throughout, because the owner found the thinner first drafts not well harmonized (`JazzyPiecesTests` keeps that, and the few hand moves). Computer-made drafts: the owner heard recordings of two of them in passing (a first impression, not a verdict); nobody has played them on a real piano and no teacher has seen them.
  - **Small repairs** (PR #149; the owner's choice): in a narrow window with large text the message, the button names and the step's place can be read in full; the pedal box says "Lift, press" instead of "Press" when the pedal is already down as the chord comes up (decided once for each chord, not followed live); everything in a greyed bar is the same grey, a bar line or slur shared with a bar in the passage stays black (`tools/notation-test/faded-bars.js` checks every song in a browser); Greensleeves' short notes of one beat share a beam. Automated tests and the simulator only, not tried on the real iPad and piano.
- **Merged on 25 December:**
  - **Teach me this song** (PR #148, 26 December UTC; the owner's request): on each song's page, short lessons that say what the song is made of (chords that alternate, bars that come back, a hand that stays), one hand and then the other, a strip of boxes under the music, "Your turn" from memory, and a one-minute look back on a new day. Its playing steps are the song's own steps; the rest is in `AppProgress.teachMe`. The sentences are made by rules and read back against the notes by a separate checker (`pianotool teach`: 2,075 sentences in 65 songs, 0 faults); no teacher has read them. Automated tests and the simulator only, not tried on the real iPad and piano. How it was built and where it differs from the plan: `docs/TEACH-ME.md`. The Mac job now takes about 140 minutes; its limit is 200, which `main` would reach only with two stalled test runners and a second look in one build (220 would cover it).
  - **"Something's off" button** (PR #146; the owner's choice): a flag in the practice screen's top bar notes a wrong spot with one tap, without touching the run. Settings → Things you noted lists the spots: open, add words, delete, copy or send. `swift run pianotool noted <file>` reads the text the owner sends and compares each spot with today's app. Checked by automated tests and in the simulator (four scripted runs with a tap save the same as without); not tried on the real iPad and piano. A note from a lesson exercise cannot be opened again from the list. Plan: `docs/SOMETHING-OFF.md`.
  - **Tap the changes** (PR #147): `TapChanges.swift` and `ChordLengths.swift` in the core, `TapChangesView` and `ChangeTapper` in the app. The saved format did not change. How it works, the figures and the limits: `docs/PLAY-FROM-CHORDS.md`. Not covered by the build: real touches, the space bar, leaving the app, VoiceOver.
  - **Bright green app icon** with dark notes (the owner's choice, 26 December, in place of the yellow one of the 25th); drawn by `tools/icon/draw_icon.py`.
  - **Captions above the keys** (PR #143; the owner's request with a clip): each hand line is about the notes due now and names fingers that play them; before Start also where the whole hand goes. In Wait for me about a third of the lines were wrong or misleading before (11,470 of 34,318, whole songs); the checker finds none now. It reads every line of every song (`pianotool captions -every`), and `CaptionTests` fails on a faulty one, new songs included. Automated only, not tried at the piano. Rules: `docs/CAPTION-AUDIT.md`.
  - **Two songs in modern styles** (PR #144): Letters on the Stairs (level 2) and Ashes in the Orchard (level 4), both on the Rock shelf, picked by the coordinator chat on the owner's word ("add 2 and save the rest ready to push another time"). Original pieces; drafts, automated checks only, not tried on a piano, no teacher.
  - **Rhapsody in Blue, highlights** (PR #145): an easier (level 4) and a fuller version (level 5), 34 bars, about 72 seconds, in place of the 8-bar love theme. A song can now change its speed on the way (`tempos`). The owner turned down a first long version, heard both of these and likes them; the notes were compared with the 1927 edition by the coordinator chat (automated), not by the owner. Progress saved for the love theme stays under its old id and is not moved.
- **Merged on 24 December:**
  - **Canon in D in full, and the missing signs** (merged, PR #142, 25 December UTC): the long Canon (45 bars, level 4) beside the short theme (level 2); the owner heard the recording and said it is good. Its notes come from Mutopia piece 2047 (CC BY 4.0, credited in the app) and were compared with the edition by the coordinator chat (automated); the owner has not compared the notes. The music page now prints every sharp, flat and natural a player needs, which changes how ten songs are drawn; a test checks every song's signs. The by-heart button wraps in a narrow window.
  - **Learn it by heart** (merged, PR #141): a button on each song's page, never forced; the music fades a quarter of a phrase at a time as it is played right, and any bar can be brought back. `docs/BY-HEART.md`, `Curriculum/ByHeart.swift`, `Practice/PracticeByHeart.swift`; progress in `AppProgress.byHeart`. Automated checks and simulator pictures only.
  - **Play a song from its chords** (merged, PRs #139 and #140): new files in `PianoCore/Sources/Curriculum/ChordSongs/` and `App/PianoTutor/ChordSongs/`. Decisions and their reasons: `docs/PLAY-FROM-CHORDS.md`. Progress is kept separately for each way of playing and each version of the chords; the typed chord names always show.
  - **Music shown before Start** (merged, PR #138): the page says "loaded" only once the browser has shown the drawing.
  - **Finger numbers agree** (merged, PR #136): one finger per note on the music, the key, the drawn hand, the hints and the small music panels. Automated checks only; every number is still a teacher-unchecked draft, and four notes have none (Träumerei bars 6 and 22, Clair de Lune bar 17). No test covers chord numbers on "Rhythm only" for a passage.
  - **Practice plan and Rhythm practice pages** (merged, PR #135): "Today's lesson" (plan A), the Rhythm practice list, exercise and result with the best result kept per exercise and speed (`AppProgress.rhythm`), and the Theory page's "Short exercises". Drawings beside the finished pages: `docs/design/practice-pages/`. Automated checks and simulator pictures only; VoiceOver not run.
  - **Clean-up** (merged, PRs #132 and #133) and **early plays** (merged, PR #134): playing a piece before its review is due never moves the review; after a failed review the card names the real day.
  - **Sturdier Mac tests** (merged, PR #137): on builds of `main` the core tests run first on the Mac and try again when Apple's test runner does not start; the automatic restart no longer waits for a build GitHub has lost. Both have since worked on `main`'s own builds.

Which files each finished feature covers is in `docs/archive/STATUS-2026-12-24.md`, "Who owns what".

## Branches

The owner deletes branches with the clean-up button or on GitHub's Branches page (agents get HTTP 403). On 30 December 110 finished ones were deleted. Left:

- **Keep:** `main`, `ci-screenshots`, `claude/modern-songs-listen` (recordings of the four modern songs, until the owner has heard them; Corner Shop Sunshine still has the old note in bar 7), `claude/jazzy-samples-listen` (recordings of the four jazzy songs, until the owner has heard them all).
- **Finished, for the clean-up button:** the seven in `tools/ci/finished_branches.txt`.
- **In work:** the branches named under "Who owns what".
- **Can be deleted, but hold a few commits that never went into `main`:** recordings of the Canon and the Rhapsody (`claude/canon-rhapsody-listen`), pictures and speed or Mac trials (`claude/blissful-knuth-ec0ai3`, `claude/key-press-experiment`, `claude/hand-closeups`, `claude/look-8-2-test-practice`, `claude/look-8-2-test-rest`, `codex/rhythm-intel-validation`, `codex/transition-intel-validation`), early drafts of the look that was then built in other branches (`claude/look-8-8-theory-progress`, `claude/look-8-chain-test`), and the declined hand drawing (`claude/hand-look-draft`).
