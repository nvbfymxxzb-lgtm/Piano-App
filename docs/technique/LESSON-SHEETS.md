# Technique lessons for the piano app: what to build

This file is for the agent that builds the lessons in the app's repository. It holds the rules, six complete lesson sheets (N1 to N6), and the research behind them.

**How far to trust it.** The bars, note lengths and fingers of all the main exercises were checked by a script: every bar adds up, both hands match, and every thumb crossing or hand move is one the sheet names. The arpeggio fingers match the app's own lesson p3.4. **No piano teacher has checked any of it, and nobody has played it.** It is a draft.

## 1. Rules for building

1. **Read `AGENTS.md` and `docs/STATUS.md` first.** They bind you. If you cannot open the repository, say so and stop.
2. **Lessons are generated.** Edit `tools/build_lessons.py` (touch lessons: `tools/build_touch_lessons.py`) and run it. Never edit the JSON by hand.
3. **Saved progress must keep working.** Never rename or reuse a lesson id. Saved answers are kept by lesson id and by the *position* of each item in the lesson, so inserting, removing or moving an item in an existing lesson puts old answers on the wrong question. Add these as **new lessons with new ids** that follow the app's own pattern; N1 to N6 are only names used in this file. Do not change, merge, move or retire existing lessons in this round, and do not apply the T1 to T9 wordings yourself: the owner decided on them on 29 December (part 4).
4. **Build in this order:** N1, N2, N5 and N3 first, because they need no new kind of check. Then stop and show them. N4 and N6 come after the owner has seen those.
5. **Everything new is a draft** and says so, "not reviewed by a piano teacher". Never claim that it was tried on the real piano.
6. **Words:** "bar", never "measure", in anything the learner reads. Plain words, short sentences, no scolding. Never say what a hand did. Never say "proven".
7. **Music:** all exercises here are newly written. Record that as their source.
8. **Test** with the commands in `AGENTS.md`: at least the generator and the whole core suite (`cd PianoCore && swift test`), and for touch lessons `swift run pianotool touch lessons`. Report only what really ran.
9. **Use a branch of your own** and record it where `docs/STATUS.md` says who owns what. **Do not merge.**
10. **The repository is public:** no names, emails or personal details.

## 2. What the app can really check

This was read from the app's code. Where a sheet or the research says something else, this part wins.

- **An ordinary lesson exercise** can check right notes at your own pace, or right notes on the beat.
- **Even, joined, short, louder, heavy then light, hands together** are checked only by the touch lessons (`PianoCore/Sources/PracticeEngine/Touch/TouchJudge.swift`), at the learner's own speed, over a short row of notes with no rests.
- **Joined** looks at both hands as one. A key held in one hand hides the gaps in the other, so it cannot be used when the hands do different things.
- **Even** expects notes at equal distances.
- **Heavy then light** compares only the first and the last note of the row, and also wants the row joined. It works for one pair of notes, not for several pairs or pairs with rests between them.
- **"Hears"** (two versions to compare) exists in touch lessons only. In an ordinary lesson leave it out, or ask before building it.
- **Leaving out a chord note** for a small hand (N1, N5) would not count as right notes. Write the easier version as an exercise of its own, or offer it as playing without the app's check.
- "Three times" and similar are advice in the text; do not build a counter for it.
- Do not build anything marked *not built* without asking.

## 3. The six lesson sheets

### N1: One hand holds while the other moves

**Name, id, minutes, level:** One hand holds while the other moves, N1, 8 minutes, Level 3

**Comes after:** p6.1 (Five fingers, five keys). p6.1 has both hands moving together over five keys; N1 adds holding one key or chord steadily in one hand while the other hand plays moving notes.

**Goal:** Keep a held note or chord steady and soft in one hand while the other hand plays an even, joined line.

**Reads:**
In most songs, your two hands do different jobs at the same time. One hand often holds a long note while the other keeps moving.
The hard part is not the notes. It is keeping the holding hand soft. Watch for the holding hand pushing harder into the key each time the other hand moves.
Rest five fingers easily over five white keys, with no stretching. Let the held key stay down with just enough arm weight to keep it sounding. Listen to the moving line and aim for an even sound.
If a bar feels tangled, try each hand alone once, then put both hands together right away.

**Hears:** Two versions of Exercise 1 that differ only in the left hand: in Version A the left hand holds its long note smoothly across each full bar while the right hand steps; in Version B the left hand lifts off halfway through each bar, leaving an empty gap under the tune.

**Plays:**

**Exercise 1 — Left hand holds, right hand moves.** C major, 4/4, 60 beats a minute, at your own pace, three times:

```
Left:  C3:w/5 | G3:w/1 | C3:w/5 | C3:w/5
Right: C4:q/1 D4/2 E4/3 F4/4 | G4:q/5 F4/4 E4/3 D4/2 | E4:q/3 D4/2 C4/1 D4/2 | C4:w/1
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: in order, no moves.

**Exercise 2 — Right hand holds, left hand moves.** C major, 4/4, 60 beats a minute, with the beat, three times:

```
Left:  C3:q/5 D3/4 E3/3 F3/2 | G3:q/1 F3/2 E3/3 D3/4 | C3:q/5 D3/4 E3/3 D3/4 | C3:w/5
Right: E4:w/3 | G4:w/5 | E4:w/3 | C4:w/1
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: in order, no moves.

**Exercise 3 — Left hand holds a chord, right hand moves.** C major, 4/4, 66 beats a minute, with the beat, three times:

```
Left:  [C3/5 E3/3 G3/1]:w | [D3/4 F3/2 G3/1]:w | [C3/5 E3/3 G3/1]:h [D3/4 F3/2 G3/1]:h | [C3/5 E3/3 G3/1]:w
Right: E4:q/3 G4/5 F4/4 E4/3 | D4:q/2 F4/4 E4/3 D4/2 | E4:q/3 G4/5 F4/4 D4/2 | C4:w/1
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: in order, no moves.

**The app can check:**

 * Exercise 1: right notes.
 * Exercises 2 and 3: on the beat.
 * Not built: even, joined or short in one hand while the other does something else; whether the held key stays down.

**Only the learner can notice:**

 * Did your holding hand stay soft after the key reached the bottom, without pushing harder each time the other hand moved?
 * Did your shoulders stay low and your wrists stay level and loose?
 * Did your five fingers rest comfortably over five keys without stretching or cramping? (If the three-note chords in Exercise 3 feel tight, leave out the middle note.)

**Common mistakes:**

 * The held note cuts off early → Rest gentle arm weight on the held key and listen for it to keep ringing through the bar.
 * The moving notes go uneven → Keep your ear on the moving line; if a bar slips, try that one bar each hand alone once, then put both hands back together.
 * The left-hand chords in Exercise 3 land unevenly or feel tight → Let your fingers touch the three keys silently before dropping together, or play just the top and bottom notes.

**Easier, harder:**

 * Easier: Play Exercise 1 at 50 beats a minute holding C3 in the left hand for all four bars, or in Exercise 3 hold only the lowest note of each chord (C3 and D3).
 * Harder: Play Exercise 3 at 76 beats a minute with the moving right hand noticeably louder than the held left-hand chords.

**Stop if:** Stop right away if you feel pain, numbness, tingling, or rising stiffness in your wrist, hand, or arm. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F13, F15 (very weak), F16, F23, F28; tradition (hold-then-move coordination order) and study (external sound focus F13; performing-arts medicine guidance F4), medium confidence.

### N2: One hand short, the other joined

**Name, id, minutes, level:** One hand short, the other joined, N2, 8 minutes, Level 3

**Comes after:** N1 (One hand holds while the other moves). N1 keeps one hand still while the other moves; N2 moves both hands at the same time using two opposite touches—one short and light, the other smooth and joined.

**Goal:** Play a smooth, joined line in one hand while the other hand plays light, short notes at the same time.

**Reads:**
Many songs pair a smooth tune with light, short notes in the other hand. The trap is letting both hands copy each other: either both go choppy, or both turn heavy and joined.
Make short notes by bouncing lightly off each key from a loose wrist, staying close to the keys. Keep the joined hand smooth by letting go of each key right as the next note sounds.
Rest your fingers in a natural curve over five keys, with no stretching. Listen to the contrast between the two sounds. If both hands slip into the same touch, try one bar each hand alone once, then put them together right away.

**Hears:** Two versions of Exercise 1 that differ only in the left hand's touch: in Version A the left hand plays short, light quarter notes while the right hand plays a smooth, joined line; in Version B both hands play smooth and joined, losing the light bounce.

**Plays:**

**Exercise 1 — Left hand short, right hand joined.** C major, 4/4, 56 beats a minute, at your own pace, three times (left hand plays short and light in bars 1 to 3, then holds bar 4; right hand plays joined throughout):

```
Left:  C3:q/5 C3/5 C3/5 C3/5 | G3:q/1 G3/1 G3/1 G3/1 | C3:q/5 C3/5 G3/1 G3/1 | C3:w/5
Right: C4:h/1 E4/3 | D4:h/2 F4/4 | E4:q/3 G4/5 F4/4 D4/2 | C4:w/1
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: in order, no moves.

**Exercise 2 — Right hand short, left hand joined.** C major, 4/4, 56 beats a minute, with the beat, three times (right hand plays short and light in bars 1 to 3, then holds bar 4; left hand plays joined throughout):

```
Left:  C3:q/5 D3/4 E3/3 D3/4 | E3:q/3 F3/2 G3/1 F3/2 | E3:q/3 C3/5 D3/4 G3/1 | C3:w/5
Right: E4:q/3 E4/3 E4/3 E4/3 | G4:q/5 G4/5 G4/5 G4/5 | E4:q/3 E4/3 F4/4 F4/4 | E4:w/3
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: in order, no moves.

**Exercise 3 — Waltz contrast: left hand short, right hand joined.** G major, 3/4, 66 beats a minute, with the beat, three times (left hand plays short and light in bars 1 to 3, then holds bar 4; right hand plays joined throughout):

```
Left:  G3:q/5 B3/3 D4/1 | G3:q/5 B3/3 D4/1 | G3:q/5 C4/2 D4/1 | G3:h./5
Right: G4:q/1 A4/2 B4/3 | D5:h/5 C5:q/4 | B4:q/3 C5/4 A4/2 | G4:h./1
```

 * Hand positions: left, finger 5 on G3, 4 on A3, 3 on B3, 2 on C4, 1 on D4; right, finger 1 on G4, 2 on A4, 3 on B4, 4 on C5, 5 on D5.
 * Beats: left 3, 3, 3, 3; right 3, 3, 3, 3. Four bars each.
 * Fingers: in order, no moves.

**The app can check:**

 * Exercise 1: right notes.
 * Exercises 2 and 3: on the beat.
 * Not built: one hand short while the other is joined; evenness when the hands do different things.

**Only the learner can notice:**

 * Did the short hand bounce off the keys from a loose wrist without stiffening your forearm or lifting your shoulders?
 * Did all five fingers fit naturally over the five keys with no tight curling or stretching?
 * Could you hear a clear difference between the short, bouncy hand and the smooth, joined hand?

**Common mistakes:**

 * Both hands turn choppy → Slow down to 48 beats a minute, work on one bar at a time, and keep your ear on the joined hand so its notes connect with no gaps.
 * Both hands turn joined and heavy → Release the short key right after it sounds, well before the next beat arrives.
 * The short hand sounds loud and stiff → Start with your fingertips resting on the keys instead of poking down from above.

**Easier, harder:**

 * Easier: Play Exercise 1 at 48 beats a minute, playing the left hand short only on beats 1 and 3 (resting on beats 2 and 4) while the right hand stays joined.
 * Harder: Play Exercise 3 at 76 beats a minute, then play it again with the touches swapped (left hand joined, right hand short).

**Stop if:** Stop right away if you feel pain, numbness, tingling, or rising stiffness in your wrist, hand, or forearm. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F13, F15 (very weak), F16, F24, F28; tradition (contrasting-touch steps and light wrist staccato) and study (external focus on sound F13; performing-arts medicine guidance F4), medium confidence.

### N3: Getting faster, with slow tries and short fast bursts

**Name, id, minutes, level:** Getting faster, with slow tries and short fast bursts, N3, 8 minutes, Level 3

**Comes after:** p4.4 (How to practise). p4.4 only gives a checklist mentioning slow loops and raising speed in small steps with no playing; N3 adds playable slow-and-fast-burst drills with target speeds, burst length, and a clear rule for when to stop speeding up.

**Goal:** Keep a short fast burst just as even and loose as a slow try, and stop raising the speed before tension or unevenness creeps in.

**Reads:**
Slow practice helps you learn notes and keep your hand easy, but fast playing can feel different from slow playing.
Instead of inching up one click at a time, alternate a slow try at 60 beats a minute with a short fast burst of one bar plus its landing note at 80 to 92 beats a minute. Keep your ear on an even sound rather than watching your fingers.
Stop speeding up as soon as notes turn uneven, you miss twice in a row, or your hand stiffens. Drop back 8 to 10 beats a minute and end with one easy try. Train each hand, because speed may not carry over from one to the other.

**Hears:** Two versions of Exercise 2 at 92 beats a minute that differ only in evenness: in Version A all eight eighth notes sound evenly spaced and matched in loudness into the landing note; in Version B the middle notes rush and bunch together before the landing note.

**Plays:**
Numbers used below (with source or guess):

 * Slow base speed: 60 beats a minute, 2 notes per beat (ABRSM Grade 1 scale guide; chosen as slow base speed = guess).
 * Fast burst speed (right hand): 92 beats a minute, 2 notes per beat (RCM Level 4 scale speed).
 * Fast burst speed (left hand): 80 beats a minute, 2 notes per beat (ABRSM Grade 3 / RCM Level 3 scale speed).
 * Burst length: 1 bar plus the landing note on beat 1 of bar 2 (9 notes) = guess.
 * Repetitions: 2 slow tries and 3 fast bursts per hand = guess.
 * Stopping rule: stop raising speed at the first sign of unevenness, 2 misses in a row (guess), or hand/wrist stiffness (F3, F4), then drop back 8 to 10 beats a minute (guess).

**Exercise 1 — Slow control try (right hand alone).** C major, 4/4, 60 beats a minute, with the beat, twice:

```
Right: C4:e/1 D4/2 E4/3 F4/4 G4/5 F4/4 E4/3 D4/2 | E4:e/3 D4/2 E4/3 D4/2 C4:h/1
```

 * Hand positions: right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: right 4, 4. Two bars.
 * Fingers: in order, no moves.

**Exercise 2 — Short fast burst (right hand alone).** C major, 4/4, 92 beats a minute, with the beat, three times (drop back to one try of Exercise 1 at 60 beats a minute between bursts if it feels rushed):

```
Right: C4:e/1 D4/2 E4/3 F4/4 G4/5 F4/4 E4/3 D4/2 | C4:h/1 r:h
```

 * Hand positions: right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: right 4, 4. Two bars.
 * Fingers: in order, no moves.

**Exercise 3 — Short fast burst (left hand alone).** C major, 4/4, 80 beats a minute, with the beat, three times (play once slow at 60 beats a minute first, then alternate slow and fast if needed):

```
Left:  C3:e/5 D3/4 E3/3 F3/2 G3/1 F3/2 E3/3 D3/4 | C3:h/5 r:h
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3.
 * Beats: left 4, 4. Two bars.
 * Fingers: in order, no moves.

**The app can check:**

 * Exercises 1 to 3: on the beat.
 * Not built: evenness at a set speed; the speed at which evenness breaks down.

**Only the learner can notice:**

 * Strain check: Did your wrist, forearm, and shoulders stay loose during the fast burst, letting go completely on the half rest?
 * Hand-size check: Did all five fingers sit comfortably over the five keys in a natural curve with no cramping or stretching?
 * Ear check: Did every note sound even in time and loudness, with your attention on the sound rather than on your fingers?

**Common mistakes:**

 * Notes rush or bunch in the middle of the burst → Drop back 8 to 10 beats a minute, do one slow try at 60 beats a minute, and try the burst again slightly slower.
 * The wrist locks up on the fast burst → Use the half rest in bar 2 to drop your arm weight and loosen your hand before the next try.
 * The left hand lags behind the right hand's speed → Keep the left hand at its own comfortable burst speed (72 to 80 beats a minute) and build it over several days.

**Easier, harder:**

 * Easier: Run the fast bursts at 72 beats a minute (right hand) and 68 beats a minute (left hand) (guess), stopping after half a bar (5 notes, C to G) before resting.
 * Harder: Raise the 1-bar burst to 104 beats a minute (RCM Level 5 scale speed) in each hand alone, stopping immediately if evenness or ease breaks down.

**Stop if:** Stop right away if you feel pain, numbness, tingling, or rising stiffness in your wrist, hand, or forearm. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F10, F11, F12, F13, F17, F28; study (submaximal speed building and no cross-hand transfer F11; external focus on sound F13; slow-practice survey F10; performing-arts medicine F4), tradition (alternating slow/fast bursts F12), and guess (burst length, exact drop-back, and stopping count); medium confidence.

### N4: Playing a broken-chord arpeggio, each hand alone, with the thumb crossing

**Built as p7.6**, "An arpeggio, one hand at a time" (`tools/build_lessons.py`; a draft). Left out: "Hears" and anything marked not built.

**Name, id, minutes, level:** Playing a broken-chord arpeggio, each hand alone, with the thumb crossing, N4, 10 minutes, Level 4

**Comes after:** p3.4 (Broken chords and arpeggios). p3.4 only has the learner hold 2 chords and plays no arpeggio; N4 adds playable two-octave broken-chord arpeggios for each hand alone, focusing on a smooth thumb crossing.

**Goal:** Play a two-octave broken-chord arpeggio in each hand alone with an even sound across the thumb crossing and no wrist twist.

**Reads:**
An arpeggio plays the notes of a chord one at a time across more than one octave. To keep it smooth, your hand moves into a new position at the thumb crossing.
Do not twist your wrist or lift your elbow to reach the next key. Let your forearm glide sideways as the thumb prepares, or let the whole hand shift cleanly into the new position. Release each key as the next sounds so your hand never stretches to hold the chord open.
Practise each hand alone first. Listen for an even line with no bump or pause at the crossing. If a stretch feels tight, use the small-hand option below.

**Hears:** Two versions of Exercise 1 that differ only at the crossing in bar 1: in Version A the thumb lands smoothly on C5 so all four beats in bar 1 sound even in time and loudness; in Version B there is a short hesitation followed by a loud accent on C5.

**Plays:**

**Exercise 1 — C major arpeggio (right hand alone).** C major, 4/4, 58 beats a minute (half the ABRSM Grade 1 arpeggio speed), at your own pace, three times:

```
Right: C4:q/1 E4/2 G4/3 C5/1 | E5:q/2 G5/3 C6/5 G5/3 | E5:q/2 C5/1 G4/3 E4/2 | C4:w/1
```

 * Hand positions: low position — right, finger 1 on C4, 2 on E4, 3 on G4; high position — right, finger 1 on C5, 2 on E5, 3 on G5, 5 on C6.
 * Beats: right 4, 4, 4, 4. Four bars.
 * Fingers: in order, with two crossings:
   * Bar 1, beat 4: thumb crossing — thumb (1) passes onto C5 after finger 3 on G4, moving to the new high position (1 on C5, 2 on E5, 3 on G5, 5 on C6).
   * Bar 3, beat 3: finger 3 crosses over thumb — finger 3 moves onto G4 after thumb (1) on C5, returning to the low position (1 on C4, 2 on E4, 3 on G4).

**Exercise 2 — C major arpeggio (left hand alone).** C major, 4/4, 58 beats a minute (half the ABRSM Grade 1 arpeggio speed), at your own pace, three times:

```
Left:  C2:q/5 E2/4 G2/2 C3/1 | E3:q/4 G3/2 C4/1 G3/2 | E3:q/4 C3/1 G2/2 E2/4 | C2:w/5
```

 * Hand positions: low position — left, finger 5 on C2, 4 on E2, 2 on G2, 1 on C3; high position — left, finger 4 on E3, 2 on G3, 1 on C4.
 * Beats: left 4, 4, 4, 4. Four bars.
 * Fingers: in order, with two crossings:
   * Bar 2, beat 1: finger 4 crosses over thumb — finger 4 moves onto E3 after thumb (1) on C3, moving to the new high position (4 on E3, 2 on G3, 1 on C4).
   * Bar 3, beat 2: thumb crossing — thumb (1) passes under finger 4 onto C3 after finger 4 on E3, returning to the low position (5 on C2, 4 on E2, 2 on G2, 1 on C3).

**Exercise 3 — A minor arpeggio (right hand alone).** A minor, 4/4, 63 beats a minute (half the ABRSM Grade 2 arpeggio speed), with the beat, three times:

```
Right: A3:q/1 C4/2 E4/3 A4/1 | C5:q/2 E5/3 A5/5 E5/3 | C5:q/2 A4/1 E4/3 C4/2 | A3:w/1
```

 * Hand positions: low position — right, finger 1 on A3, 2 on C4, 3 on E4; high position — right, finger 1 on A4, 2 on C5, 3 on E5, 5 on A5.
 * Beats: right 4, 4, 4, 4. Four bars.
 * Fingers: in order, with two crossings:
   * Bar 1, beat 4: thumb crossing — thumb (1) passes onto A4 after finger 3 on E4, moving to the new high position (1 on A4, 2 on C5, 3 on E5, 5 on A5).
   * Bar 3, beat 3: finger 3 crosses over thumb — finger 3 moves onto E4 after thumb (1) on A4, returning to the low position (1 on A3, 2 on C4, 3 on E4).

**The app can check:**

 * Exercises 1 and 2: right notes. Even in time and loudness only if built the way touch lessons are (see part 2).
 * Exercise 3: on the beat.
 * Not built: unevenness just at the thumb crossing.

**Only the learner can notice:**

 * Strain check: Did your wrist stay neutral and your elbow stay quiet at the crossing, with no twisting or lifting?
 * Hand-size check: Did you let go of each key before reaching for the next so your fingers never felt stretched across the chord?
 * Ear check: Did the crossing note sound the same volume and spacing as the notes around it?

**Common mistakes:**

 * A loud thump or late pause on the crossing note → Let your forearm glide sideways early toward the new position, and keep the thumb light as it lands.
 * The hand feels stretched or cramped between notes → Release each key slightly early and shift the whole hand into the new position rather than holding keys down to bridge the gap.
 * Fingers 5 and 4 feel tight in the left hand (Exercise 2) → Switch to the small-hand left-hand fingering below (5-3-2-1).

**Easier, harder:**

 * Easier (for a small hand): Play at 48 beats a minute (guess), release each key cleanly so you shift rather than stretch, stop after one crossing without reaching up to finger 5 (C4:q/1 E4/2 G4/3 C5/1 | G4:q/3 E4/2 C4:h/1 in the right hand), and in the left hand use 5-3-2-1 (5 on C2, 3 on E2, 2 on G2, 1 on C3, crossing finger 3 over thumb onto E3) instead of 5-4-2-1 so fingers 5 and 4 do not stretch across a major third.
 * Harder: Play Exercises 1 to 3 as eighth notes (2 notes per beat) at 63 beats a minute (ABRSM Grade 2 arpeggio speed), with the beat, each hand alone.

**Stop if:** Stop right away if you feel pain, numbness, tingling, or pulling across the back of your hand or wrist. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F17, F18, F19, F28, plus Parncutt (1997) from Section 4; exam syllabus (ABRSM Grades 1–2 arpeggio speeds and hands-separate order F17), study (octave-boundary instability F18; kinematic adaptation across tempi F19; hand-span data F28), and tradition (arpeggio fingerings and small-hand adaptations F28), medium–high confidence.

### N5: A left-hand leap, prepared early

**Name, id, minutes, level:** A left-hand leap, prepared early, N5, 8 minutes, Level 4

**Comes after:** p6.2 (Moving to a new position). p6.2 teaches right-hand position shifts only; N5 trains left-hand leaps (from a fifth up to an octave), preparing the move early on a rest, and then keeping a simple right hand steady while the left hand leaps.

**Goal:** Move your left hand early during the rest before a leap so the new note or chord lands cleanly and right on the beat.

**Reads:**
Left-hand leaps show up in waltzes, rags, and chords. A leap feels rushed when the hand leaves too late.
Use the rest or long note before a leap to look ahead to the new key and move your whole hand there early. Let your fingers touch the new key silently before you play it. Feel nearby black-key groups to check your place.
Keep your wrist loose and let your arm carry your hand in a small, low arc. Never stretch your fingers open to bridge a leap. Move your whole hand instead, and keep your chord shapes relaxed for your hand size.

**Hears:** Two versions of Exercise 2 that differ only in landing timing: in Version A the left hand moves early during each rest and lands squarely on the beat; in Version B the left hand leaves late and arrives behind the beat after each leap.

**Plays:**

**Exercise 1 — Small leap of a fifth (left hand alone).** C major, 4/4, 60 beats a minute (guess), at your own pace, three times:

```
Left:  C3:h/5 r:h | G3:h/5 r:h | C3:q/5 r:q G3:q/5 r:q | C3:w/5
```

 * Hand positions: low position — left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; high position — left, finger 5 on G3, 4 on A3, 3 on B3, 2 on C4, 1 on D4.
 * Beats: left 4, 4, 4, 4. Four bars.
 * Fingers: in order, with four whole-hand moves:
   * Bar 1 (during the half rest on beats 3–4): move the whole left hand up a fifth to the high position (5 on G3, 4 on A3, 3 on B3, 2 on C4, 1 on D4).
   * Bar 2 (during the half rest on beats 3–4): move the whole left hand down a fifth to the low position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).
   * Bar 3 (during the quarter rest on beat 2): move the whole left hand up a fifth to the high position (5 on G3, 4 on A3, 3 on B3, 2 on C4, 1 on D4).
   * Bar 3 (during the quarter rest on beat 4): move the whole left hand down a fifth to the low position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).

**Exercise 2 — Octave leap to a chord (left hand alone).** C major, 4/4, 60 beats a minute (guess), with the beat, three times:

```
Left:  C2:h/5 r:h | [C3/5 E3/3 G3/1]:h r:h | C2:q/5 r:q [C3/5 E3/3 G3/1]:q r:q | C2:w/5
```

 * Hand positions: low position — left, finger 5 on C2, 4 on D2, 3 on E2, 2 on F2, 1 on G2; high position — left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3.
 * Beats: left 4, 4, 4, 4. Four bars.
 * Fingers: in order, with four whole-hand moves:
   * Bar 1 (during the half rest on beats 3–4): move the whole left hand up an octave to the high position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).
   * Bar 2 (during the half rest on beats 3–4): move the whole left hand down an octave to the low position (5 on C2, 4 on D2, 3 on E2, 2 on F2, 1 on G2).
   * Bar 3 (during the quarter rest on beat 2): move the whole left hand up an octave to the high position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).
   * Bar 3 (during the quarter rest on beat 4): move the whole left hand down an octave to the low position (5 on C2, 4 on D2, 3 on E2, 2 on F2, 1 on G2).

**Exercise 3 — Octave leap with a simple right hand.** C major, 4/4, 56 beats a minute (guess), with the beat, three times:

```
Left:  C2:h/5 r:h | [C3/5 E3/3 G3/1]:h r:h | C2:h/5 r:h | [C3/5 E3/3 G3/1]:w
Right: E4:w/3 | G4:w/5 | E4:w/3 | C4:w/1
```

 * Hand positions: left low position — finger 5 on C2, 4 on D2, 3 on E2, 2 on F2, 1 on G2; left high position — finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3; right position — finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: left 4, 4, 4, 4; right 4, 4, 4, 4. Four bars each.
 * Fingers: right, in order, no moves; left, in order, with three whole-hand moves:
   * Bar 1 (during the half rest on beats 3–4): move the whole left hand up an octave to the high position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).
   * Bar 2 (during the half rest on beats 3–4): move the whole left hand down an octave to the low position (5 on C2, 4 on D2, 3 on E2, 2 on F2, 1 on G2).
   * Bar 3 (during the half rest on beats 3–4): move the whole left hand up an octave to the high position (5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3).

**The app can check:**

 * Exercise 1: right notes.
 * Exercises 2 and 3: on the beat.
 * Not built: a late landing after a leap as a check of its own.

**Only the learner can notice:**

 * Prep check: Did your fingers touch the next key or chord shape silently before the beat arrived?
 * Strain check: Did your shoulder stay low and your wrist stay loose as your arm moved in a low arc, without jabbing down from above?
 * Hand-size check: Did the chord in the high position feel easy for your hand, with zero stretching to bridge the leap?

**Common mistakes:**

 * Landing late or hitting a neighbor key → Look ahead to the target key as soon as you play the note before the rest, and move right away so your fingers wait on the new key before playing.
 * The chord lands unevenly or loud → Shape your fingers silently on the surface of C3, E3, and G3 before letting your arm weight drop.
 * The left hand misses when the right hand joins in Exercise 3 → Keep your eyes on the left-hand target key; the right hand does not move, so let your right fingers stay put by feel.

**Easier, harder:**

 * Easier: Play Exercise 2 and Exercise 3 at 48 beats a minute (guess), playing a single note (C3/5) instead of the three-note chord [C3/5 E3/3 G3/1], or repeat Exercise 1's fifth leap with the right hand before trying the octave.
 * Harder: Play Exercise 3 at 72 beats a minute (guess), changing bars 1 to 3 to quarter notes and quarter rests (C2:q/5 r:q [C3/5 E3/3 G3/1]:q r:q) while the right hand holds each whole note.

**Stop if:** Stop right away if you feel pain, numbness, tingling, or tightness in your wrist, shoulder, or hand. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F22 (visual/tactile sensory feedback review only; Bangert 2014 gave mixed results and is not relied on for varied distances), F23, F28; tradition (early silent chord preparation and low-arc arm transfer F23), study (visual/tactile keyboard guidance F22; performing-arts medicine F4; hand-span comfort F28), and guess (tempos and rest lengths); medium confidence.

### N6: The two-note slur

**Built as p7.5**, "The two-note slur" (`tools/build_lessons.py`; a draft), with a curve over each pair: `TinyNotation`'s slur sign, `(E4:q/3 D4/2)`. Left out: "Hears" and anything marked not built.

**Name, id, minutes, level:** The two-note slur, N6, 8 minutes, Level 3

**Comes after:** the touch lesson joined notes (after p4.1). joined notes teaches connecting notes smoothly without gaps, and louder and softer teaches changing loudness across a line; N6 combines both inside a single two-note pair—dropping into a heavier first note, joining into a lighter second note, and letting go slightly early before the next pair.

**Goal:** Play each pair of notes in one smooth motion—heavier on the first note, lighter on the second, and letting go early before the next pair.

**Reads:**
A two-note slur links two notes into one musical sigh: heavier on the first note, lighter on the second, with a small breath after the pair.
Let gentle arm weight drop into the first key with a soft wrist. Roll smoothly into the second key, then lift your wrist lightly so the second note sounds softer and lets go slightly early.
Keep your fingers in a natural curve and never squeeze or press harder after the first key reaches the bottom. Start with one hand alone and listen for a clear drop-and-lift sound on every pair.

**Hears:** Two versions of Exercise 1 that differ only in the shape of each pair: in Version A the first note of each pair is gently heavier and joined into a lighter second note that lifts off cleanly; in Version B every note is equally loud and flat, with no heavy–light shape.

**Plays:**

**Exercise 1 — Spaced two-note slurs (right hand alone).** C major, 3/4, 60 beats a minute (guess), at your own pace, three times (slur beats 1–2 in each bar: heavier on beat 1, lighter on beat 2, lifting cleanly into the rest on beat 3):

```
Right: E4:q/3 D4/2 r:q | F4:q/4 E4/3 r:q | G4:q/5 F4/4 r:q | D4:q/2 C4/1 r:q
```

 * Hand positions: right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: right 3, 3, 3, 3. Four bars.
 * Fingers: in order, no moves.

**Exercise 2 — Spaced two-note slurs (left hand alone).** C major, 3/4, 60 beats a minute (guess), at your own pace, three times (slur beats 1–2 in each bar: heavier on beat 1, lighter on beat 2, lifting cleanly into the rest on beat 3):

```
Left:  G3:q/1 F3/2 r:q | F3:q/2 E3/3 r:q | E3:q/3 D3/4 r:q | D3:q/4 C3/5 r:q
```

 * Hand positions: left, finger 5 on C3, 4 on D3, 3 on E3, 2 on F3, 1 on G3.
 * Beats: left 3, 3, 3, 3. Four bars.
 * Fingers: in order, no moves.

**Exercise 3 — Connected pairs in a phrase (right hand alone).** C major, 4/4, 66 beats a minute (guess), with the beat, three times (slur beats 1–2 and beats 3–4 in bars 1 to 3, and beats 1–2 in bar 4; let go slightly early off the second note of each pair so there is a tiny breath before the next pair):

```
Right: E4:q/3 D4/2 F4/4 E4/3 | G4:q/5 F4/4 E4/3 D4/2 | C4:q/1 E4/3 F4/4 E4/3 | D4:q/2 C4/1 r:h
```

 * Hand positions: right, finger 1 on C4, 2 on D4, 3 on E4, 4 on F4, 5 on G4.
 * Beats: right 4, 4, 4, 4. Four bars.
 * Fingers: in order, no moves.

**The app can check:**

 * Exercises 1 and 2: right notes.
 * Exercise 3: on the beat.
 * One pair played on its own (the "Easier" version): heavy then light, only if built the way touch lessons are (see part 2).
 * Not built: heavy then light over several pairs in a row; the small gap after each pair.

**Only the learner can notice:**

 * Strain check: Did your wrist stay loose as it dropped slightly on note 1 and floated up on note 2, without tightening your forearm or lifting your shoulders?
 * Hand-size check: Did all five fingers sit comfortably over the five keys in a natural curve with no squeezing or stretching?
 * Ear check: Did the two notes inside each pair join smoothly, followed by a clear tiny breath before the next pair?

**Common mistakes:**

 * Both notes sound the same loudness → Exaggerate the contrast at first: sink gently into the first note, then float your wrist upward as the second key goes down slower.
 * The first note sounds harsh or poked → Start with your fingertip resting on the key surface and let arm weight drop in, rather than hitting from above.
 * The pairs blur together in Exercise 3 → Shorten the second note just enough to feel your wrist lift before dropping into the next beat.

**Easier, harder:**

 * Easier: Play only the first bar of Exercise 1 (E4:q/3 D4/2 r:q) four times in a row at 50 beats a minute (guess) until the drop–lift motion feels effortless.
 * Harder: Play Exercise 3 at 76 beats a minute (guess) in the left hand alone an octave lower (E3:q/3 D3/4 F3/2 E3/3 | G3:q/1 F3/2 E3/3 D3/4 | C3:q/5 E3/3 F3/2 E3/3 | D3:q/4 C3/5 r:h).

**Stop if:** Stop right away if you feel pain, numbness, tingling, or stiffness in your wrist, hand, or forearm. Rest your hands in your lap; if the feeling comes back in another session, see a doctor.

**Sources, how sure:** F3, F4, F13, F24, F25, F28; tradition (two-note slur drop–transfer–lift gesture F24), study (key-down speed as driver of loudness F25; external sound focus F13; performing-arts medicine F4), and guess (tempos); medium–high confidence.

## 4. Decisions for the owner or a piano teacher

Do not decide these yourself. Collected during the research:

* Where to place N1–N6 and whether to reorder existing lessons (G7, G8):
   * Whether to move p4.4 (How to practise) and N3 much earlier in the course so learners get practice method before scales, chords, and touch.
   * Whether to merge overlapping lessons (p5.2 with p5.4; p3.3 with p6.3) and formally link p4.2/p4.3 and the twelve daily warm-ups to the seven touch lessons and N1–N6.
 * Updating existing lesson text (T1–T9):
   * Whether to apply the softened/revised wording for T1–T9 (including the updated T5) across the 27 existing draft lessons so they do not contradict N1–N6.
   * **Decided by the owner and done on 29 December 2026:** 22 passages in 11 of the lessons P1 to P6 were reworded, using the ideas and not the wordings in part 5, C.2. No exercise, question, answer, finger number or item position changed. Drafts, not reviewed by a piano teacher.
 * Rebalancing Level 5 repertoire:
   * Level 5 currently spans from Burgmüller's Arabesque (RCM Level 3) to complete Für Elise (RCM Level 7 / ~ABRSM Grade 5), while Level 6 jumps to ABRSM Grade 8 (Maple Leaf Rag, Clair de lune). Only the owner can decide whether to re-grade songs or leave the six levels as they are.
 * Which "not built" MIDI checks to build next (Section 1 & Section 8):
   * Prioritizing which new measurements are worth engineering after this first pass: one hand short while the other is joined (N2), a late landing after a leap (N5), unevenness just at the thumb crossing (N4), the speed at which evenness breaks down (N3), or the top note of a chord louder than the rest (for future voicing lessons).
 * Grading tolerances, velocity ratios, and completion rules:
   * Setting the exact timing window for "on the beat" and "both hands landing together", the velocity difference required for "heavy then light" (N6) across different keyboard sensitivity settings, and how many clean tries or spaced revisit days count as mastery (all currently guess).
 * How the app grades small-hand adaptations:
   * Deciding whether small-hand alternatives (such as leaving out the middle note of a chord in N1, playing a single note instead of a triad in N5, or switching to 5-3-2-1 in N4) need a dedicated "smaller-hand mode" so the app does not flag adapted chords as wrong notes.
 * Pedagogical judgement calls where schools disagree (teacher review):
   * Having a piano teacher review the exact wording and feel of thumb-under vs. lateral forearm shift (N4, p2.1–p2.4), and deciding how often to suggest optional self-filming or a single live check-in with a teacher (permitted under Section 8) for posture and wrist alignment.
 * Session time split (Section 8 default):
   * Confirming whether ~25% of a 5-, 10-, or 20-minute session remains the right share for technique, and whether exercises from N1–N6 should rotate into the daily warm-ups.
 * Digital-piano half-pedal support:
   * Testing whether the connected piano sends continuous sustain-pedal MIDI data or simple on/off switches, and deciding whether future pedal lessons stay binary (full clear only) or add half-pedal work.
 * What goes into the next batch of lessons (after N1–N6):
   * Choosing the next priorities among the remaining gaps: two-octave hands-together scales (G4), two voices in one hand (11 songs across Levels 3–6), playable repeated-note finger changes (p4.5), or dedicated pedal-by-ear exercises linking p4.3 to the pedal.
 * Verifying ABRSM Grades 4–5 directly:
   * Checking the official ABRSM 2025–26 / 2027–28 PDFs directly for the exact Grade 4–5 scale and arpeggio key lists before writing Level 4–5 scale lessons, since those official files could not be opened in Round 1.

## 5. The research behind the lessons

Written by Gemini from search extracts and previews; **no source was read in full.** A second check corrected F11, F15, F22, T5 and the level of *Clair de lune*. "Section" numbers point to the research brief, which is not attached; "Section 4" there was the list of sources and "Section 8" the owner's defaults (technique about a quarter of a session, octaves reachable but not held or repeated for long). Gemini's own first list of new lessons (its part E) was replaced by the six sheets in part 3.

Research scope and access note. In this environment, sources were inspected via search excerpts, abstracts, and published previews rather than full-document downloads. Every finding below states honestly whether the source was read in part (substantial excerpt) or as a summary (abstract or secondary summary); none was read in full. Unopened files are listed explicitly in Section F.
Changes to the order of the questions and scope. Keep the order of Groups 1 to 10 as written, with one adjustment: fold hand-size screening from Group 9 into Group 1 for early setup, because hand span affects chord comfort, bench distance, and stretch safety before octaves appear. All ten groups remain intact below.
Challenges to G1–G8 (Section 2).
 * G1 (Independent hands): Agree, with nuance. The app already has a hands together touch lesson for landing together, so the true missing core is asymmetrical independence (one hand holding while the other moves, contrasting touch, contrasting rhythm).
 * G2 (Told, not played): Agree for p3.4 and p4.5; soften for p4.2 and p4.3. The touch lessons the tune on top and the pedal already provide playable practice for balance and pedal, even though nothing links them to p4.2 and p4.3. Arpeggios (p3.4) and repeated-note finger changes (p4.5) have no playable touch-lesson counterpart.
 * G3 (Body setup): Strongly agree. One static checklist in p1.1 misses warning signs beyond arm ache (stiffness, fatigue, numbness, tingling), break reminders, and hand-size adaptations.
 * G4 (Scales stop early): Agree. Both ABRSM and RCM move to two-octave hands-together scales by Grade 2–3 / Level 3, and minor scales hands together by Grade 2–3 / Level 3; stopping at one octave hands together only in C leaves a wide gap before Level 5–6 repertoire.
 * G5 (No way to get faster): Agree. "Raise it in small steps" reflects only one tradition and omits submaximal-speed consolidation, alternating tempi, and external focus on sound.
 * G6 (Missing topics): Agree, with priority split. Two-note slurs, chord preparation, left-hand leaps, and one-hand voicing matter immediately at Levels 3–4; octaves and parallel thirds/sixths belong later (Grades 6–8 in exam syllabuses).
 * G7 (Order): Agree. Placing p4.4 (How to practise) at the end of Touch, balance and pedal hides practice method behind four units that depend on it.
 * G8 (Overlaps): Agree on p5.2/p5.4 and p3.3/p6.3; disagree on p1.1/p6.1. p1.1 (posture and hand shape) and p6.1 (five-finger playing) serve distinct jobs (setup vs. first five-key control) and should stay separate.
Settling the ABRSM Grades 1–5 conflict (Section 4). The earlier claim that ABRSM keeps scales hands separately until Grade 3 is wrong. Secondary transcriptions of the ABRSM 2025–26 and 2027–28 Practical Grades specifications confirm that C major is hands together (1 octave) at Grade 1, G, F major and A, D minor are hands together (2 octaves) at Grade 2, and D, A major and E, G minor are hands together (2 octaves) at Grade 3, with new keys generally introduced hands separately one grade earlier and brought hands together the next grade. Access caveat: the official ABRSM PDF links in Section 4 could not be opened directly; the key lists for Grades 1–3 and speed table for Initial–Grade 8 come from secondary sites quoting the 2025–26 / 2027–28 syllabus, while complete official key rows for Grades 4–5 remain unverified from the primary PDF (see Sections D and F).
### A. Levels
The app's six levels compress roughly six exam grades into Levels 3 to 6, with a wide internal jump inside Level 5.
| App level | App piece (Section 1) | Exam board match | Notes | Link (read depth) |
|---|---|---|---|---|
| Level 3 | Petzold, Minuet in G (BWV Anh. 114), first half | RCM Level 3 (full piece); ABRSM Grade 2–3 (full piece; Grade 3 in 2023–24, Grade 2 for companion Minuet in G minor in 2027–28) | First half only sits around RCM Level 2 / ABRSM Grade 1–2 | Piano Syllabus DB (part); Informance ABRSM 2023–24 (summary) |
| Level 3 | Slow twelve-bar blues | Found nothing (no single standardized classical grade for an unnamed slow 12-bar blues) | Searched RCM/ABRSM/Trinity syllabuses; Trinity Grade 5 includes a 12-bar stylistic improvisation, while simple 12-bar blues patterns appear in beginner adult method books (Adult Piano Adventures Book 1) | Hal Leonard Adult Piano Adventures sample (part); Trinity Grade 5 guide (part) |
| Level 4 | Petzold, Minuet in G (whole) | RCM Level 3; ABRSM Grade 2–3 | Standard late-elementary Baroque dance | Piano Syllabus DB (part) |
| Level 4 | Tchaikovsky, Old French Song, Op. 39 No. 16 | RCM Level 4 (2022); ABRSM Grade 3 (2019–20) | Confirms App Level 4 ≈ ABRSM Grade 3 / RCM Level 3–4 | Free-scores syllabus listing (summary) |
| Level 5 | Burgmüller, Arabesque, Op. 100 No. 2 | RCM Level 3 (Etude) | Sits noticeably below App Level 4's Old French Song on RCM | Piano Syllabus DB (summary); Lisa Tahara RCM Level 3 (summary) |
| Level 5 | Beethoven, Für Elise, WoO 59 (complete) | RCM Level 7 (complete); roughly ABRSM Grade 5 standard | Huge gap inside App Level 5: Arabesque (RCM 3) to complete Für Elise (RCM 7 / ~ABRSM 5) | PianoBubble grade check (summary) |
| Level 6 | Scott Joplin, Maple Leaf Rag | ABRSM Grade 8 (2025–26 syllabus); AMEB Piano for Leisure Grade 7 | Demands sustained left-hand stride leaps and stamina | Scribd ABRSM 2025–26 score (part); Piano Syllabus DB (summary) |
| Level 6 | Debussy, Clair de lune | ABRSM Grade 8; RCM Level 10 in other listings of the 2022 syllabus, Level 8 in the source Gemini used (not settled); AMEB PFL Grade 7 | App Level 6 is about ABRSM Grade 8 | OnJoueQuoiApres (summary); Piano Syllabus DB (part) |
Mapping takeaway for technique levels: A learner at App Level 3–4 corresponds to ABRSM Grade 2–3 / RCM Level 3–4, moving toward ABRSM Grade 5–8 / RCM Level 5–8 in App Levels 5–6.
### B. Findings
| No. | Group | Finding, one sentence | Kind of evidence, who, how many people | Link; read in full, part or summary | Fits this learner? | What it means for a lesson |
|---|---|---|---|---|---|---|
| F1 | 1. Body | Playing-related musculoskeletal disorders (PRMDs) are common in pianists (reported prevalence 26–93%), but the systematic review found no consensus on specific piano risk factors due to weak study designs. | Review (Bragge, Bialocerkowski & McMeeken 2006; 12 quality-assessed studies of pianists out of 482 citations) | Occupational Medicine; summary (abstract) | Partial (mostly students/pros, not 20-min amateurs) | Do not promise injury prevention; state safety checks plainly as comfort and strain reduction. |
| F2 | 1. Body | A 2018 systematic review confirmed high upper-extremity pain prevalence in keyboard players, associating pain likelihood with female sex, ageing, playing behaviours, and sedentary lifestyle. | Review (Amaral Corrêa et al. 2018, PM&R; keyboard musicians across included studies; exact N not in excerpt) | PubMed 29705171; summary (abstract) | Partial (adult age and desk/sedentary habits apply) | Include brief posture/ease resets for adult learners arriving from desk work. |
| F3 | 1. Body | Among 363 conservatoire piano students, 82.6% reported at least one PRMD (most often wrist, then shoulder, finger, arm), with pain, fatigue, and stiffness as top symptoms; skipping warm-ups and skipping breaks were linked to more and worse symptoms. | Study (cross-sectional online survey; Zhao et al. 2024; 363 Chinese conservatoire piano majors) | Frontiers in Psychology; part | Partial (high-hour conservatoire students, self-reported) | Ask learners to watch for fatigue and stiffness—not only sharp pain—especially in wrist and shoulders, and start sessions gently. |
| F4 | 1. Body | Performing-arts medicine guidance recommends balanced sitting bones, hanging elbows, neutral wrists neither high nor low, aligning forearm with fingers 3–5 rather than thumb, releasing keybed pressure after sound, never playing through pain, and stopping to seek specialist help if pain arises. | Performing-arts medicine guidance (BAPAM, The Healthy Pianist, Roskell & Trouli, 2020 factsheet) | BAPAM 2020 PDF; part | High (practical, safe without supervision) | Anchor recurring self-checks on four cues: shoulders low, elbows hanging, neutral wrist, release pressure after key bottom. Stop for pain, numbness, or tingling; see a doctor if it returns. |
| F5 | 1. Body | Expert pianists organize loud/struck octave keystrokes from shoulder to fingers with lower finger flexor–extensor co-activation (less stiffening) than novices, who stiffen and push mainly from elbow/wrist; pressed vs. struck touches use distinct joint-torque chains. | Study (biomechanics/EMG; Furuya & Kinoshita 2008: 7 experts vs. 7 novices; Furuya et al. 2010: expert pianists) | Furuya & Kinoshita 2008 (part); Furuya et al. 2010 (part) | Partial (small lab samples, mostly experts) | Teach arm support and letting go of unnecessary finger tension, without claiming one single "arm-weight" motion fits every touch. |
| F6 | 1. Body | In fast playing, temporal and loudness precision depend on overall keystroke efficiency—how smoothly finger and wrist joints work together toward key depression—rather than a single rigid hand posture. | Study (motion capture + MIDI; Goebl & Palmer 2013; 12 trained classical pianists) | PLoS ONE e50901; part | Partial (trained pianists, fast task) | Soften rigid "ball-holding" finger rules to "natural curve" and smooth finger–wrist cooperation. |
| F7 | 1. Body | A comparative literature review of Lhevinne vs. Taubman piano schools found no empirical outcome studies directly comparing injury rates across piano schools; it suggested active finger flexion (reducing flat-finger joint load) plus low-intensity warm-ups. | Review (2023/2024 literature review in Res. Stud. Music Educ. 46(3)) | ResearchGate RSME 46(3); part | High (synthesizes school claims against kinematics) | Present Taubman and traditional schools neutrally; never claim one school is proven injury-proof. |
| F8 | 1. Body | Found nothing on controlled clinical outcome studies (e.g., RCTs) testing the Taubman approach; searching for "Taubman" piano "outcome study" OR "randomized" OR "clinical trial" returned only a qualitative self-study plus small pilot interviews of professional pianists (Yong 2020, UWA DMA thesis). | Found nothing (for clinical trials); qualitative thesis (Yong 2020, 1 pianist + professional pilot group) | Yong 2020 UWA Thesis; summary (abstract/TOC) | Low (pros, qualitative self-report) | Treat Taubman ideas (alignment, avoiding stretches, forearm rotation) as respected teaching tradition, not clinically tested medicine. |
| F9 | 1. Body | Found nothing on empirical studies testing warm-ups or break schedules specifically for 5-, 10-, or 20-minute adult piano sessions; BAPAM recommends a 10-minute break per ~45 minutes of practice, and adult practice guides suggest 2–3 minutes of easy warm-up in a 10–20 minute session. | Found nothing (for short-session trials); performing-arts medicine + teacher opinion | Cross-Eyed Pianist / BAPAM summary (part); TuneLark adult routine (part) | High (directly matches session length) | For 5–20 min sessions, advise 1–3 min of easy warm-up, micro-pauses (drop hands to lap) whenever tension builds, and stopping immediately for pain. |
| F10 | 2. Practice | In a survey of 256 adult instrumentalists, 96.5% used slow practice to manage information load, avoid ingraining errors, solve problems, and build motor foundations, though respondents also noted pitfalls (over-analysis, different movement mechanics at slow speeds); this is self-report, not a causal test. | Study (survey + qualitative analysis; Allingham & Wöllner 2022/2023; 256 adult instrumentalists) | Allingham & Wöllner 2023 (part); TempoTick synthesis (part) | High (adult musicians) | Use slow practice to learn notes and reduce cognitive load, not as a rigid rule that slow motions stay identical at speed. |
| F11 | 2. Practice | Practising sequential piano finger patterns at a submaximal speed for 4 days (50 trials/day) increased maximum playing speed, lasted at a 2-month retention test, and transferred partially to untrained patterns in the same hand (not the other hand). | Study (controlled experiment; Furuya, Nakamura & Nagata 2013; 12 musically naïve adults—6 trained, 6 controls) | BMC Neuroscience 14:133; part | High, but one small study, and the number of people was not confirmed by a second check (adult novices, 20-min sessions, delayed retention) | Submaximal-speed practice genuinely builds speed over days, and each hand needs its own training because speed may not carry over from one hand to the other. |
| F12 | 2. Practice | Comparing tempo schedules yields mixed, thin evidence: one piano dissertation (Donald 1997, cited second-hand) reported alternating slow/fast reached fluency in fewer trials than slow–medium–fast increments, while Henley (2001, 60 wind players) found no tempo-schedule difference over 6 trials. | Secondary summary of 2 studies (Donald 1997 piano dissertation, unread directly; Henley 2001, 60 high-school wind players) | TempoTick review of slow practice; part | Partial (indirect / mixed instruments) | Offer both gradual metronome steps and slow-then-fast short bursts rather than prescribing only slow increments. |
| F13 | 2. Practice | Focusing attention on the produced sound (distal external focus) yielded more even timing at retest and transfer than focusing on finger movements (internal focus) among 12 less-skilled pianists, whereas 4 advanced pianists showed no difference. | Study (experiment with retest/transfer; Duke, Cash & Allen 2011; 16 musicians: 12 less-skilled pianists, 4 advanced) | Duke, Cash & Allen 2011; part | High (adult non-expert pianists, retention/transfer) | Keep body cues brief at setup, then direct the learner's attention to the sound (evenness, tone, melody) while playing. |
| F14 | 2. Practice | Found nothing on controlled experiments testing whether standalone technical exercises transfer to real repertoire pieces better than extracting drills from pieces, or testing the optimal technique percentage inside 5/10/20-minute sessions; adult coaching templates allocate roughly 20–25% (e.g., 3 min warm-up + 5 min technique in 20 min; 2 min in 10 min). | Found nothing (for transfer RCTs); teacher opinion (TuneLark 2026) | TuneLark adult routine; part | High (matches app session lengths) | Keep Section 8's ~25% default for technique (roughly 2–3 min in 10 min, 5 min in 20 min) and tie technical drills directly to song patterns. |
| F15 | 3. Independent hands | One learner, the author herself, learned three pairs of pieces and found hands together from the start more efficient; Rubin-Rabson (1939) found no reliable difference for memorizing. **Very weak evidence.** | Self-study (Brown 1933, one person) + study (Rubin-Rabson 1939) | Brown 1933 preview (part); Rubin-Rabson 1939 preview (summary) | Unclear | Each hand alone first where a passage is hard, then together early in short pieces. |
| F16 | 3. Independent hands | Exam boards progress bimanual coordination from contrary motion (mirror symmetry, Grade 1) and parallel scales (Grade 1–2) to contrasting articulation/dynamics in repertoire (Grades 2–4); pedagogy workshops bridge this by playing one hand detached/staccato at half speed against the other legato. | Exam syllabus summaries (ABRSM, LCME) + teaching tradition (Nancy Bachus, NCKP 2013) | LCME 2026 PDF (part); Nancy Bachus NCKP 2013 notes (part) | High (matches Levels 3–4, 2–4 min drills) | Sequence independent-hand training: mirror → parallel → one holds / one moves → one short / one joined → one loud / one soft → contrasting rhythms. |
| F17 | 4. Scales & evenness | Major boards introduce hands-together scales by Grade 1–2 (ABRSM: C major HT 1 oct Grade 1; G/F/Am/Dm HT 2 oct Grade 2; LCME: C/G HT 1 oct Grade 1) and RCM moves to 2-octave HT major/minor scales at Level 3 (eighth notes at ♩ = 80) and Level 4 (♩ = 92). | Exam syllabuses (LCME 2026 official excerpt; ABRSM 2025–28 & RCM 2022 secondary charts) | LCME 2026 PDF (part); ABRSM Scales Guide (part); RCM 2022 Charts (part) | High (benchmarks for App Levels 3–4) | Extend app scale work beyond one-octave C major to two-octave hands-together keys (C, G, D, F, A minor, D minor) with explicit tempo targets. |
| F18 | 4. Scales & evenness | In two-octave C major scales at 120 BPM (4 notes/beat), timing instability peaks specifically at the octave boundary (motor-chunk transition), and human listeners are poorest at detecting delays right at that octave boundary. | Study (MIDI + perceptual test; van Vugt, Jabusch & Altenmüller 2012; pianists playing 30 runs each; simulated 33-pianist model) | Frontiers in Psychology 2012; part | Partial (trained pianists, fast speed, but directly diagnostic) | Expect unevenness at octave/thumb-crossing joins—and because the ear misses it there, use slow-group focus and future app feedback across the join. |
| F19 | 4. Scales & evenness | Kinematic studies (Engel et al. 1997, cited in a 2026 systematic review) show pianists adapt scale-crossing kinematics with tempo, moving away from purely static thumb-under mechanics as speed rises; AMEB still teaches "smooth passing of the thumb under the hand" while Taubman/arm-shift traditions avoid twisting via lateral forearm movement. | Review (2026 piano biomechanics systematic review excerpt) + exam board guide (AMEB) + teaching tradition (Taubman / RSME review) | PMC12812707 (2026) (summary); AMEB guide (part); RSME 46(3) (part) | High (resolves T4 safely) | Teach gentle early thumb preparation with a quiet lateral forearm glide—never twisting the wrist—and note that faster scales rely more on shifting the whole hand. |
| F20 | 4. Scales & evenness | Finger independence is constrained more by hand anatomy than nerves, yet 4 days of short piano phrase practice (50 trials/day) improved ring/pinky individuation in 10 non-musicians; conversely, modern pedagogy and Taubman-aligned reviews warn that mindless high-finger Hanon/independence drilling or stiffly holding non-playing fingers invites tension and overuse risk. | Secondary summary of study (Furuya et al. 2014, 10 novices, 4 days) + review (RSME 46(3)) + teacher opinion (Private Piano NYC) | Finger independence summary (part); RSME 46(3) (part); Hanon modern guide (part) | High (unsupervised adult safety) | Do not include held-finger (fixed-finger) drills or high-finger Hanon drilling; build evenness through short, relaxed, sound-focused musical groups. |
| F21 | 4. Scales & evenness | Found nothing on controlled studies testing whether dotted rhythms or metric accents improve piano scale evenness more than straight-rhythm practice (searched "piano" "speed bursts" OR "chunking" OR "metronome" and scale evenness literature; only motor-chunking diagnostics like van Vugt 2012 appeared). | Found nothing (empirical comparison of dotted-rhythm/accent drills) | Found nothing | High (flags what is tradition vs. study) | Rhythmic grouping and light accents can be offered as a well-known teaching tradition, not a tested requirement. |
| F22 | 5. Chords & leaps | A pilot study with 36 music students (piano minor) on wide left-hand leaps gave **mixed results** for practising varied distances; separately, a review reports more errors when players cannot see their hands. | Study (Bangert, Wiedemann & Jabusch 2014) + review | Bangert 2014 PMC4128393 (part); Sensory feedback review (part) | Yes (non-major pianists, digital piano) | Look at the target key early. Do not claim that varied leaps are better. |
| F23 | 5. Chords & leaps | Chord pedagogy emphasizes preparing the chord shape silently on the key surface before releasing arm weight cleanly, rather than jabbing from above; chord simultaneity and inversion drills begin at RCM Preparatory–Level 3 and Alfred/Faber Book 1, with stride/waltz leaps growing sharply by Level 4–6. | Performing-arts medicine (BAPAM 2020) + exam syllabus (RCM 2022) + method contents (Alfred Book 1) | BAPAM 2020 PDF (part); RCM 2022 Charts (part); Alfred Book 1 TOC (summary) | High (direct fit for Level 3–4 chords & waltz/stride prep) | Add a silent "touch-and-shape before drop" step for chords and a "leap early, land silently, then play" drill for waltz/stride basses. |
| F24 | 6. Articulation & slurs | Intermediate teaching tradition distinguishes two core staccatos—wrist staccato (light knocking motion close to keys) and finger staccato (light flicking)—and treats the two-note slur as a single "drop–transfer–gentle lift" strong–weak gesture; repeated notes use either single-finger bounce/vibrato or alternating fingers (e.g., 3–2–1) in one gesture depending on speed. | Teaching tradition (Nancy Bachus, NCKP 2013; Entrada Piano curriculum) | Nancy Bachus NCKP 2013 (part); Entrada Piano curriculum (part) | High (app can already judge heavy-then-light and short notes) | Teach two-note slurs early (heavy-then-light + clean release), distinguish light finger vs. wrist staccato in plain words, and explain when to keep vs. change fingers on repeated notes. |
| F25 | 7. Dynamics & voicing | When pianists voice a melody louder than accompanying notes, the louder key automatically sounds ~20–30 ms earlier at hammer-string contact largely as a velocity artifact—nearly disappearing at finger-key contact—confirming that loudness (key speed) is the primary physical driver of voicing, though digital keyboard contact timing varies by model. | Study (acoustic/MIDI measurement; Goebl 2001, JASA; 22 pianists on Chopin Ballade/Etude plus earlier 6-pianist replications) | Goebl 2001 OFAI PDF; part | High (direct MIDI velocity relevance) | Teach dynamics and voicing explicitly as key-down speed (faster keystroke = louder voice), and train voicing inside one hand by letting arm weight lean toward the melody finger while other fingers stay light. |
| F26 | 8. Pedal | Syncopated (legato) pedalling is introduced in late-beginner adult books (Alfred Book 1) and Grade 3–5 sight-reading/repertoire; teachers stress listening for "muddy vs. clear" sound and giving the pedal enough full-up clearance. On digital pianos, half-pedalling works only with a continuous (not on/off switch) pedal, and this app does not know whether half-pedal MIDI data arrives. | Method TOC (Alfred Book 1) + syllabus guide (Trinity Grade 5) + teacher/player forum discussion (low-evidence opinion) | Alfred Book 1 TOC (summary); Trinity Grade 5 guide (part); Piano World half-pedal thread (part) | High (matches app MIDI limitation) | Keep pedal lessons focused on ear-guided full-clear syncopated changes and knowing when not to pedal (e.g., Baroque dances like Petzold's Minuet); mention half-pedalling only as a brief advanced note dependent on hardware, never judged by the app. |
| F27 | 8. Pedal | Found nothing on empirical studies comparing teaching sequences for syncopated pedalling or testing digital-piano half-pedal training in adult learners (searched "syncopated pedaling" OR "legato pedaling" piano pedagogy steps ear "half-pedal" digital piano MIDI CC64). | Found nothing (controlled pedal-pedagogy studies) | Found nothing | High (clarifies tradition vs. research) | Base pedal step order on consensus teaching tradition (heel planted, quiet silent foot motion → single-chord catch → two-chord clear-and-catch by ear). |
| F28 | 9. Octaves & small hands | Hand-span research (Boyle, Boyle & Booker 2015, secondary summary) found average female 1–5 span of 7.9 in (20.1 cm) vs. smallest male 7.8 in (19.7 cm), with all internationally acclaimed pianists studied having 8.5 in (21.6 cm) or more; Deahl & Wristen (2017) document injury risk from forcing stretches and prescribe rolling, releasing notes early, redistributing between hands, or omitting doubled notes. | Secondary summary of survey (Boyle et al. 2015) + pedagogy/biomechanics book preview (Deahl & Wristen 2017) + BAPAM 2020 | Ana Popa summary of Boyle 2015 (summary); Deahl & Wristen 2017 preview (part); BAPAM 2020 PDF (part) | High (essential for safe unsupervised adults) | Let learners test comfortable 1–5 reach on white keys (e.g., 7th vs. 8th vs. 9th without strain). Never force static stretches; explicitly allow rolling, splitting between hands, or omitting an inner/doubled note. |
| F29 | 9. Octaves & small hands | Exam boards delay dedicated octave scales and double-note scales well past App Levels 3–4: RCM introduces staccato octave scales at Level 9; ABRSM introduces single-hand scales in thirds at Grade 7 and sixths at Grade 8; Trinity introduces scales in thirds at Grade 7–8. | Exam syllabus summaries (RCM 2022 charts; ABRSM 2025–28; Trinity) | RCM 2022 Charts (part); ABRSM Scales Guide (part); Trinity Digital TW (part) | High (sets safe timing) | Do not introduce continuous octave or double-third drills at Level 3–4; start only with isolated relaxed sixths/octaves in very short bursts (30–60 sec) from Level 5, always with an easier option. |
| F30 | 10. Later topics | Chromatic scales begin early—hands separately at ABRSM Grade 2 / RCM Level 2 and hands together at RCM Level 5 / Trinity Grade 3–4—whereas trills/ornaments, rapid repeated-note bursts, and 3-against-2 polyrhythms are not standardized as Grade 1–4 technical tests (only 1 bar of 3-against-2 appears in the app's Level 3–4 songs, and the app cannot judge trills or grace notes). | Exam syllabus summaries (ABRSM, RCM, Trinity) + Entrada Piano curriculum | ABRSM Scales Guide (part); RCM 2022 Charts (part); Entrada Piano (part) | High (saves lesson space for higher-impact skills) | Introduce 1-octave chromatic scale around Level 4–5 (first step: 1–3 on white–black, 1–2–3 on adjacent white keys). Defer trills, fast repeated-note drills, and 3-against-2 until Level 5–6 (first step for trills: 3-note turn/two-note slur; for 3:2: slow tap "together–right–left–right"). |
Level, prerequisites, and minute share by group (summary of Section 3 requirement):
 * Group 1 (Body): Starts Day 1 (p1.1), recurring 30–60 sec check inside every session; prerequisite: none.
 * Group 2 (Practice): Starts Day 1 (move conceptually ahead of p4.4); shapes all 5/10/20 min sessions (~20–25% technique, ~75–80% music/repertoire).
 * Group 3 (Independent hands): Starts Level 2–3 (ABRSM Grade 1–2); prerequisite: steady 5-finger control (p6.1) and hands together touch lesson; deserves 2–4 min/session.
 * Group 4 (Scales/arpeggios): 1-oct HT starts Grade 1, 2-oct HT starts Grade 2–3 / RCM Level 3; prerequisite: p2.1–p2.4 and even notes; deserves 2–5 min/session.
 * Group 5 (Chords/leaps): Basic triads Grade 1 / Level 1, inversions Level 2–3, wide leaps Level 4–6; prerequisite: p3.1–p3.3, p6.2; deserves 2–3 min/session.
 * Group 6 (Staccato/slurs/repeated notes): Two-note slurs & basic staccato Level 2–3 (staccato scales ABRSM Grade 5, AMEB Grade 3); prerequisite: joined notes & short and light; deserves 2–3 min/session.
 * Group 7 (Dynamics/voicing): Hand-to-hand balance Level 3–4, one-hand voicing Level 4–6; prerequisite: louder and softer & the tune on top; deserves 2–3 min/session.
 * Group 8 (Pedal): Simple syncopated pedal late Level 2–4; prerequisite: clean chord changes without pedal (p3.3, the pedal); deserves 1–2 min/session.
 * Group 9 (Octaves/double notes/small hands): Small-hand screening Day 1; single octaves/sixths Level 5, full octave/double-note scales Grade 7–9 (defer); 1 min max when introduced.
 * Group 10 (Chromatic/trills/3:2): 1-oct HS chromatic Grade 2 / Level 2 (App Level 4); trills, fast repeated notes, 3:2 defer to Level 5–6.
### C. Disagreements
**1. Major Pedagogical and Scientific Disagreements**
| Question | View A (and who holds it) | View B (and who holds it) | Evidence | Suggested default for this learner | How sure |
|---|---|---|---|---|---|
| How should force reach the keys? | Finger action / high-finger tradition: independent finger lifting builds articulation and strength (historical 19th-c. Hanon/Czerny tradition; parts of Russian/Lhevinne training). | Arm weight & coordinated rotation: gravity, arm weight, and forearm rotation support fingers; excessive finger lifting causes tension (Matthay, Breithaupt, Ortmann, Sándor, Fink, Taubman, BAPAM). | Biomechanics shows experts coordinate shoulder–elbow–wrist–finger with less co-contraction and adapt torque chains for pressed vs. struck touch; no RCT proves one school injury-free. | Coordinated arm support + gentle natural finger action: let the arm support the hand and keep non-playing fingers quiet; never drill high-lifted or locked fingers. | Medium–High |
| Scale crossings: thumb-under or arm shift? | Thumb-under: pass the thumb smoothly under the palm ahead of time while keeping the wrist steady (traditional exam guides, e.g., AMEB). | Thumb-over / lateral arm shift: avoid tucking/twisting the thumb under; shift the forearm and hand laterally into the next position (Taubman, Sándor, Fink, Deahl & Wristen). | Kinematics (Engel et al. 1997, cited in 2026 review) shows pianists change crossing mechanics with tempo; twisting the wrist increases mechanical strain. | Quiet thumb preparation + lateral forearm glide: at slow–moderate speeds, guide the thumb smoothly without twisting the wrist or elbow; at faster speeds, let the whole hand shift over cleanly. | Medium |
| Hands separate or hands together first? | Hands separate first (widespread studio tradition). | Hands together from the start (Brown 1933). | Very weak: Brown tested only herself; Rubin-Rabson (1939) found no reliable difference. | Each hand alone first where it is hard, then together early in 1- to 2-bar pieces. | Low |
| How to build speed? | Gradual metronome steps: play without errors slowly, then raise BPM in small steps (traditional pedagogy; slow practice used by 96.5% in survey). | Alternating slow/fast & short speed bursts: slow practice uses different movement mechanics than fast playing; alternate slow control with short fast bursts (Donald 1997; modern motor-learning critique). | Submaximal practice improves max speed over 4 days (Furuya 2013, N=12); Donald (1997) favored slow/fast alternation, while Henley (2001) found no schedule difference. | Both tools: start slow for accuracy and ease, build speed mostly at a comfortable submaximal pace, and test short 1–2 bar bursts near target tempo so the hand feels fast-tempo geometry. | Medium |
| Do isolated drills (Hanon, held-finger) help? | Yes, if mindful: simple five-finger patterns diagnose evenness and warm up fingers when played slowly and loosely. | No / risky: isolated high-repetition or fixed-finger drills waste time, fail to match real repertoire demands, and risk tension/overuse without supervision (Taubman school; RSME 2023 review). | Short phrase practice improved novice finger individuation in 4 days without held-finger drills (Furuya 2014 summary); no controlled trial proves Hanon outperforms repertoire drills. | Skip held-finger and mindless Hanon drills. Keep exercises short (1–4 bars), musical, and directly linked to patterns in the learner's songs. | High |
| Should one fingering never change? | Fixed fingering: always use the exact same fingering so motor memory stays consistent (standard beginner pedagogy). | Adaptive fingering: standard fingerings assume medium-large hands; smaller hands should adjust fingerings, redistribute notes, or repeat fingers to avoid strain (Deahl & Wristen 2017; BAPAM 2020). | Hand-span data confirms wide anatomical differences; forcing stretches is linked to discomfort/strain in small-handed pedagogy. | Choose a comfortable fingering early, then keep it consistent—and explicitly permit changing a printed fingering if it forces a painful stretch. | High |
**2. Verdicts on T1–T9 (Section 2)**
| ID | Original sentence | Verdict | New wording |
|---|---|---|---|
| T1 | Sit on the front half of the bench, forearms about level with the keys. | Soften | "Sit balanced on the front half of the bench with feet planted, at a height where your shoulders stay low and your forearms sit roughly level with the white keys." |
| T2 | Fingers curve as if holding a small ball; the wrist is level with the hand. | Change | "Let your fingers keep their natural, relaxed curve—not rigidly curled—and start with a neutral wrist that stays flexible rather than locked high or low." |
| T3 | "Play from the weight of your arm rather than by pressing hard with the fingers alone." | Soften | "Let the natural weight of your arm support your fingers instead of pushing hard into the keybed, and release extra pressure as soon as the note sounds." |
| T4 | The thumb passes under early; do not twist the wrist or lift the elbow. | Change | "Guide your thumb smoothly toward its next key while your forearm glides sideways—avoid twisting your wrist or lifting your elbow; at faster speeds, let the whole hand shift cleanly into the new position." |
| T5 | Learn each hand alone before putting them together. | Soften | "Learn each hand alone first where a passage is hard, then put both hands together early in short 1- to 2-bar pieces." |
| T6 | Choose a speed with no mistakes, then raise it in small steps. | Soften | "Start slow enough to play accurately and with ease; raise the speed gradually, or alternate slow controlled tries with short 1- to 2-bar bursts near your goal speed." |
| T7 | Joined: hold each note until the next key reaches the bottom. | Soften | "Joined (legato): listen for a smooth link with no gap or muddy overlap—let go of each key right as the next note sounds." |
| T8 | Pedal: lift as the new chord sounds, or a split second after, and press straight down again. | Soften | "Pedal: keep your heel on the floor, lift fully to clear the old sound right as the new chord lands, then press down again—use your ear to check for clean changes with no blur." |
| T9 | Move rather than stretch; keep one fingering, always the same. | Soften | "Move your hand rather than forcing a stretch. Pick a fingering that fits your hand comfortably, then stick with it so your hand learns one reliable pattern." |
### D. Numbers
Note: ABRSM speeds below are published as "a general guide" (not hard pass minimums); RCM and Trinity speeds are published as minimums. ABRSM key lists for Grades 4–5 were not readable directly from the unopened official PDF and are marked accordingly.
| Metric | Context / Level | Value (BPM, notes/beat, octaves, reps, days) | Source / Link (or guess) |
|---|---|---|---|
| ABRSM Grade 1 scales | C maj HT (1 oct); G, F maj & A, D min HS (2 oct); C contrary (1 oct) | ♩ = 60, 2 notes/beat (eighth notes) | Occasional Orchestra / ABRSM 2025–28 & AuralRoom |
| ABRSM Grade 1 arpeggios | G maj, A min HS (1 oct) | ♩ = 58, 2 notes/beat | Occasional Orchestra & AuralRoom |
| ABRSM Grade 2 scales | G, F maj & A, D min HT (2 oct); D, A maj & E, G min HS (2 oct); C contrary (2 oct); chromatic on D HS (1 oct) | ♩ = 66, 2 notes/beat | Occasional Orchestra & AuralRoom |
| ABRSM Grade 2 arpeggios | D, A maj & E, G min HS (2 oct) | ♩ = 63, 2 notes/beat | Occasional Orchestra & AuralRoom |
| ABRSM Grade 3 scales | D, A maj & E, G min HT (2 oct); B♭, E♭ maj & B, C min HS (2 oct); E contrary (2 oct); chromatic contrary on D (1 oct) | ♩ = 80, 2 notes/beat | Occasional Orchestra & AuralRoom |
| ABRSM Grade 3 arpeggios | D, A maj & E, G min HT (2 oct); B♭, E♭ maj & B, C min HS (2 oct) | ♩ = 72, 2 notes/beat | Occasional Orchestra & AuralRoom |
| ABRSM Grade 4 scales / arpeggios | 2 octaves (exact Grade 4 key list not verified from official PDF) | Scales ♩ = 100 (2 notes/beat); Arpeggios ♩ = 80 (2 notes/beat) | AuralRoom / ABRSM 2025–28 |
| ABRSM Grade 5 scales / arpeggios | 2 octaves; staccato arrives at Grade 5 (exact Grade 5 key list not verified from official PDF) | Scales half-note = 60 (4 notes/beat = ♩ 120, 2 notes/beat); Arpeggios half-note = 44 (4 notes/beat) | AuralRoom / ABRSM 2025–28 |
| RCM Level 3 scales & chords | D, F, B♭ maj; B, D, G min (HT, 2 oct); chromatic HS (1 oct); broken/blocked triads HS (2 oct) | Scales ♩ = 80 (2 notes/beat); Broken triads ♩ = 69 (3 notes/beat, triplets); Blocked triads ♩ = 120 (1 chord/beat + rest) | RCM 2022 Technical Charts |
| RCM Level 4 scales | D, A, B♭, E♭ maj; B, G, C min (HT, 2 oct); chromatic HS (1 oct) | Scales ♩ = 92 (2 notes/beat); Chromatic ♩ = 104 (2 notes/beat) | RCM 2022 Technical Charts |
| RCM Level 5 scales | HT, 2 oct; chromatic HT (1 oct) | Scales & chromatic ♩ = 104 (2 notes/beat) | RCM 2022 Technical Charts |
| RCM Level 6 arpeggios | Tonic root-position arpeggios HS (2 oct) | ♩ = 92 (2 notes/beat) | RCM 2022 Technical Charts |
| Trinity Grade 5 scales & arpeggios | 2 octaves, HT (D♭, B maj; B♭, G♯ min; chromatics; dim 7th) | Scales min. ♩ = 110 (legato/staccato); Arpeggios min. ♩ = 90 (notes/beat not specified in excerpt) | MelodyMakers Trinity Grade 5 |
| Submaximal speed training | Adult novices, 20-min/day finger sequences | 50 trials/day across 4 consecutive days; speed gain retained at 2 months | Furuya et al. 2013 |
| Scale evenness lab benchmark | Trained pianists, 2-oct C major scales | ♩ = 120, 4 notes/beat (8 notes/s), 30 runs | van Vugt et al. 2012 |
| Practice break guideline | Longer sessions (health guidance) | 10-minute break per ~45 minutes of playing | Cross-Eyed Pianist / BAPAM |
| Short-session time split | Adult 10-min / 20-min sessions | 20 min: 3 min warm-up + 5 min technique (~25% technique); 10 min: 2 min warm-up | TuneLark Adult Routine |
| Hand-span benchmark (1–5) | Adult pianists | Average female 7.9 in (20.1 cm); smallest male 7.8 in (19.7 cm); international concert sample 8.5+ in (21.6+ cm) | Ana Popa summary of Boyle et al. 2015 |
| App exercise reps & revisit spacing | Short 3–10 min app lessons | 3–5 clean reps per drill; revisit across 3–4 separate days over 1–2 weeks | guess (informed by spaced-practice principles in Section 4, no exact app-specific trial) |
| App Level 3–4 scale speed target | Intermediate app target (2 oct HT) | ♩ = 66–80, 2 notes/beat (Level 3) → ♩ = 80–92, 2 notes/beat (Level 4) | Aligned to ABRSM Grade 2–3 & RCM Level 3–4 |

## 6. Sources

**Exam syllabuses and repertoire grading**
 * AuralRoom ABRSM Scales (2025–28 summary, part): https://auralroom.com/abrsm-scales/piano
 * Occasional Orchestra ABRSM Scales Guide (part): https://www.theoccasionalorchestra.co.uk/beginners-guide-to-music-scales/
 * Kakehashi Foundation ABRSM 2027–28 PDF excerpt (part): https://www.kakehashi-foundation.jp/abrsm/information/requirements/pdf/piano2027-2028.en.pdf
 * Scribd ABRSM 2027–28 Practical Grades excerpt (part): https://www.scribd.com/document/1099585230/Piano-Practical-Grades-Qualification-Specification-2027-2028-PDF
 * Scribd Joplin Maple Leaf Rag ABRSM Grade 8 2025–26 (part): https://www.scribd.com/document/825482717/Maple-Leaf-Rag-Joplin-ABRSM-Grade-8-Piano-Exam-Syllabus-2025-2026
 * RCM Piano Syllabus 2022 AWS PDF excerpt (part): https://rcmusic-kentico-cdn.s3.amazonaws.com/rcm/media/main/about%20us/rcm%20publishing/piano-syllabus-2022-edition.pdf
 * Color In My Piano RCM 2022 Technical Charts (part): https://colorinmypiano.com/download/RCM_2022_Technical_Requirements_Charts_Prep-10.pdf
 * MelodyMakers Trinity Grade 5 guide (part): https://melodymakers.ae/blog/trinity-grade-5-piano-exam
 * Scribd Trinity Digital Technical Work (part): https://www.scribd.com/document/524821370/Piano-2018-20-Digital-TW-2-2
 * LCME Piano Technical Work 2026 PDF (part): https://lcme.uwl.ac.uk/media/41tdqqrc/lcme-piano-technical-work.pdf
 * Haydn Music Center AMEB overview (part): https://www.haydnmusiccenter.com.au/en/articles/ameb-piano-grades-explained
 * Forte Music AMEB exam transcription PDF (part): https://static1.squarespace.com/static/578b24529f745617d62b7052/t/5a671c4ee4966b0ac3c8046d/1516706897545/Exam+Info+Download.pdf
 * Piano Syllabus DB — Petzold Minuet in G (part): https://pianosyllabus.com/x-detail.php?ref=671830931
 * Informance ABRSM 2023–24 Grade 3 Minuet in G (summary): https://www.youtube.com/watch?v=8XHry8WzLuc
 * Free-scores — Tchaikovsky Old French Song (summary): https://www.free-scores.com/sheetmusic?p=aNqUcQEz0x
 * Piano Syllabus DB — Burgmüller Arabesque (summary): https://pianosyllabus.com/x-detail.php?ref=386005836
 * Lisa Tahara RCM Level 3 Arabesque (summary): https://www.youtube.com/watch?v=NAw7AWFoXcM
 * PianoBubble — Beethoven Für Elise grade check (summary): https://pianobubble.com/what-piano-grade-is-fur-elise-by-beethoven/
 * Piano Syllabus DB — Joplin Maple Leaf Rag (summary): https://pianosyllabus.com/x-detail.php?ref=853593380
 * Piano Syllabus DB — Debussy Clair de lune (part): https://pianosyllabus.com/x-detail.php?ref=2932
 * OnJoueQuoiApres — Debussy Clair de lune (summary): https://www.onjouequoiapres.com/oeuvres/2266-debussy-claude-suite-bergamasque-clair-de-lune?lang=en
**Performing-arts medicine**
 * Bragge, Bialocerkowski & McMeeken 2006 (summary): https://academic.oup.com/occmed/article-abstract/56/1/28/1374563
 * Amaral Corrêa et al. 2018, PubMed 29705171 (summary): https://pubmed.ncbi.nlm.nih.gov/29705171/
 * Zhao et al. 2024, Frontiers in Psychology / PMC11513592 (part): https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1386661/full
 * BAPAM, The Healthy Pianist, 2020 PDF (part): https://www.bapam.org.uk/wp-content/uploads/2020/03/TheHealthyPianist_BAPAMFactsheet.pdf
 * Cross-Eyed Pianist / BAPAM health summary (part): https://crosseyedpianist.com/tag/pianists-health/
**Movement, biomechanics, and learning studies**
 * Furuya & Kinoshita 2008 (part): https://www.researchgate.net/publication/5856652_Organization_of_the_upper_limb_movement_for_piano_key-depression_differs_between_expert_pianists_and_novice_players
 * Furuya et al. 2010 (part): https://www.researchgate.net/publication/45187321_Control_of_multi-joint_arm_movements_for_the_manipulation_of_touch_in_keystroke_by_expert_pianists
 * Goebl & Palmer 2013, PLoS ONE (part): https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0050901
 * van Vugt, Jabusch & Altenmüller 2012 (part): https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2012.00495/pdf
 * Furuya, Nakamura & Nagata 2013, BMC Neuroscience (part): https://www.researchgate.net/publication/258212976_Transfer_of_piano_practice_in_fast_performance_of_skilled_finger_movements
 * Finger independence summary citing Furuya et al. 2014 (part): https://note.com/nody4423/n/n8d8d190c4297?hl=en
 * Bangert, Wiedemann & Jabusch 2014, PMC4128393 (part): https://pmc.ncbi.nlm.nih.gov/articles/PMC4128393/
 * Bangert, Wiedemann & Jabusch 2014, ResearchGate (part): https://www.researchgate.net/publication/264750732_Effects_of_variability_of_practice_in_music_a_pilot_study_on_fast_goal-directed_movements_in_pianists
 * Bangert, Wiedemann & Jabusch 2014, PubMed (summary): https://pubmed.ncbi.nlm.nih.gov/25157223/
 * Duke, Cash & Allen 2011 (part): https://www.scribd.com/document/461247194/2011-Duke-Focus-of-Attention-Affects-Performance-of-Motor-Skills-in-Music
 * Allingham & Wöllner 2023 (part): https://www.researchgate.net/publication/365812506_Putting_practice_under_the_microscope_The_perceived_uses_and_limitations_of_slow_instrumental_music_practice
 * TempoTick slow-practice review (part): https://www.tempotick.com/articles/how-slow-should-you-practise
 * Brown 1933, ResearchGate preview (part): https://www.researchgate.net/publication/232473229_The_relation_between_two_methods_of_learning_piano_music
 * Rubin-Rabson 1939, ResearchGate preview (summary): https://www.researchgate.net/publication/232538429_Studies_in_the_psychology_of_memorizing_piano_music_I_A_comparison_of_the_unilateral_and_coordinated_approaches
 * Training the Musical Brain — hands together (part): http://trainingthemusicalbrain.blogspot.com/2012/03/hands-together.html
 * Goebl 2001, OFAI technical report PDF (part): https://www.ofai.at/papers/oefai-tr-2001-26.pdf
 * Sensory feedback in music review (part): https://www.researchgate.net/publication/342358369_Sensory_feedback_in_music_performer-instrument_interactions
 * 2026 piano biomechanics systematic review, PMC12812707 (summary): https://pmc.ncbi.nlm.nih.gov/articles/PMC12812707/
 * Lhevinne & Taubman PRMD literature review, RSME 46(3) (part): https://www.researchgate.net/publication/374344421_An_analysis_of_musculoskeletal_disorder_risk_factors_associated_with_common_pedagogical_principles_of_the_Lhevinne_and_Taubman_piano_schools_A_literature_review
 * Yong 2020, UWA DMA thesis (summary): https://research-repository.uwa.edu.au/files/93531217/THESIS_DOCTOR_OF_MUSICAL_ARTS_YONG_Raymond_Wei_Huat_2020.pdf
**Pedagogy, methods, and schools**
 * Baylor Piano Basics (summary): https://openbooks.library.baylor.edu/pianobasics/chapter/fundamentals-of-piano-technique/
 * Faber Adult Piano Adventures sample PDF (part): https://www.halleonard.com/bin/MiscEducationalKeyboardAdultpianopdf2023.pdf
 * Alfred's Basic Adult Piano Course Book 1 TOC (summary): https://ivytech.ecampus.com/alfreds-basic-adult-piano-course-lesson/bk/9780882846163
 * Deahl & Wristen 2017 preview PDF (part): https://api.pageplace.de/preview/DT0400.9780190616861_A35484651/preview-9780190616861_A35484651.pdf
 * Ana Popa summary of Boyle et al. 2015 (summary): https://www.anapopa.com/tai-chi-and-piano-blog/the-arpicembalo-small-hands-and-very-soft-cats
 * Nancy Bachus NCKP 2013 workshop notes (part): https://colorinmypiano.com/2013/07/26/nckp-2013-5-the-technique-behind-intermediate-repertoire-by-nancy-bachus/
 * Entrada Piano curriculum list (part): https://entradapiano.com/list/
 * Private Piano NYC Hanon guide (part): https://privatepianonyc.com/technique-practice/hanon-exercises-modern-pianists/
 * TuneLark adult practice routine (part): https://www.tunelark.com/blog/music-practice-routine-for-adults/
 * Piano World half-pedal discussion (part): https://forum.pianoworld.com/ubbthreads.php/topics/1656586/187/what-is-half-pedal.html
 * USC ETD 5994 verifying Sándor/Fink/Matthay/Breithaupt/Ortmann (summary): https://scholarcommons.sc.edu/cgi/viewcontent.cgi?article=5994&context=etd
 * USC ETD 9743 verifying technique schools (summary): https://scholarcommons.sc.edu/cgi/viewcontent.cgi?article=9743&context=etd
 * Scribd Fytika Piano Pedagogy verifying Frances Clark Center (summary): https://www.scribd.com/document/764247496/585-FYTIKA-Piano-Pedagogy
 * Scribd Programa Real Conservatorio verifying Gurlitt/Köhler (summary): https://www.scribd.com/document/394590206/programa-real-conservatorio
