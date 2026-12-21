# Simplified Moonlight Sonata: audit of the hints and hand instructions

**Scope.** Following the owner's note that the piece "actually sounded good" when played, the notes got only a light sanity pass. Most of the effort went into the hint strip (chord name, Roman numeral, role, pattern line, "Next:" memory tip, fingering tip) and the hand instructions (finger numbers, hand positions, move cues, drawn hands), bar by bar.

**Where the piece lives.** Branch `main`, commit `00f1a51` ("STATUS: Simplified Moonlight Sonata merged (#110)").
- Song data: `PianoCore/Sources/Curriculum/Content/songs/beethoven-moonlight-sonata-simplified.json` (level 5, D minor, 69 bars; generated).
- Builder: `tools/new_classics.py`. Source: `tools/sources/own-arrangements/simplified-moonlight-sonata.pdf`. Note comparison: `docs/song-checks/simplified-moonlight-sonata.md`.
- Logic: `PianoCore/Sources/TheoryKit/Theory.swift` (`ChordFinder`), `PianoCore/Sources/Curriculum/HarmonyHints.swift`, `PianoCore/Sources/Curriculum/FingeringTips.swift`, `PianoCore/Sources/PracticeEngine/HandPlaces.swift`, `HandGuide.swift`, `HandCueSentences.swift`, and `App/PianoTutor/Practice/PracticeViewModel.swift` (`fingeringTip`).

**How it was checked.** The app's own code was built and run on the song: the hint strip for every bar (`HarmonyHints.make`), the hand places with their announced flags (`HandPlaces`), the drawn-hand shapes at every note (`HandGuide.Prepared.shapes`), and the notes with their finger numbers from the song JSON. Each label and cue was compared with the notes in that bar. Nothing in the repo was changed. No teacher or real piano was used.

**Tags.** [code] = read from the app's output or source. [judgement] = a musical or wording judgement. [verified against source] = compared with the arrangement or Beethoven comparison in the song-check document.

**Bar numbers** are the app's bars.

---

## Summary

| Section | Findings |
|---|---|
| Note errors | 0 confirmed (light pass) |
| Fingering and hand-guide errors | 8 (2 high, 4 medium, 2 low) |
| Hint and label errors | 11 (5 high, 4 medium, 2 low) |
| Could be better | 5 |
| Questions for the owner at the piano | 4 |

Nearly every problem comes from general PianoCore rules, not from this song's data. The main causes are four:
1. **Chord labels only accept exactly 3 or 4 different notes, and they try the left hand alone first.** So bars with 5 or more notes, or bars where the left hand spells a smaller chord than both hands together, get no label or the wrong one.
2. **A bar with no label shows the previous chord**, and a bar labelled only in its second half drops its first chord.
3. **The drawn thumb drifts when it is not playing**, especially in the left hand when finger 2 is on a black key. Hand places are read from the drawn thumb, so the drift becomes false "move your hand" cues.
4. **The "crosses over the thumb" test also fires when the same key is played again with another finger**, or when a left-hand finger steps up beside the thumb.

---

## 1. Note errors

**None confirmed.** [verified against source] The song-check document records that the app already follows Beethoven wherever the arrangement differed by more than simplification (for example bar 20 F♯, bar 21 C♯ diminished, bar 27 D–F–B, and the octave slips). The app's notes match that document's "App" columns. The owner reports the playback sounds good. Simplifications (single bass notes instead of octaves, triplet rewriting of dotted rhythms, shortened melody notes) were not flagged, as asked.

One simplification affects a label rather than the sound: see H7 (bar 26, where Beethoven's bass C♯ is left out).

---

## 2. Fingering and hand-guide errors

The printed finger numbers in the song data look sensible throughout (light pass). The problems below are in the cues and drawn hands that PianoCore works out from them.

### F1. Bar 11, left hand: three false "move" cues inside one repeated figure. Severity: **high**. General bug.
- **App shows:** "Move left hand 3 white keys to the left: thumb (1) on G, 4 on E♭." then "Move left hand 3 white keys to the right: thumb (1) on C, 4 on E♭." then "Move left hand 3 white keys to the left: thumb (1) on G, 2 on G♭." [code]
- **Notes:** the left hand plays E♭3/4 – G♭3/2 – C4/1 twelve times in the bar. The hand stays in one place. [code]
- **Correct:** no move cue. "Left hand: stay, thumb (1) on C."
- **Root cause:** the drawn left hand. When finger 1 plays C4 the thumb is drawn on C4. When finger 2 plays G♭3 (a black key) the thumb is drawn back on G3, and when finger 4 plays E♭3 the thumb is drawn on G3 too. [code, shape dump] `HandShapeTable.steadyThumb` (`HandGuide.swift:718`, the limit at `:728`) keeps a resting thumb only if it moves by 1 white key or less, so a 3-key drift is kept. `HandPlaces.build` (`HandPlaces.swift:311` onwards) starts a new place whenever the key under the drawn thumb changes, and reads places from the drawn hands. The repeat filter (`HandPlaces.swift:425`, `quietFigures`, `visits >= 2`) silences only the later repeats, so the first three still show. The fingering tips take every announced place (`FingeringTips.swift:50`).
- **Scope:** general. Any broken chord where the thumb rests while another finger plays a black key can do this, mostly in the left hand.
- **Fix:** in `steadyThumb`, keep the resting thumb whenever the fingers that play still fit under it in the same hand position, not only within 1 white key. Also, do not start a new place when the thumb is not playing and every note of the new place is played by a finger already placed in the previous place.

### F2. Bar 12, beat 1, left hand: cue puts the thumb on F, but the thumb plays A♭. Severity: **medium**. General bug.
- **App shows:** "Move left hand 4 white keys to the left: thumb (1) on F, 4 on D♭." then "Move left hand to the right: thumb (1) on A♭, 2 on F." [code]
- **Notes:** D♭3/4 – F3/2 – A♭3/1, twice, then D3/5 – F3/3 – A♭3/2. [code]
- **Correct:** one move to the bar-11 position's neighbour: "Left hand: thumb (1) on A♭, 4 on D♭." The second cue, moving the thumb from F to A♭ inside the same chord, should not appear.
- **Root cause:** same as F1. At the first D♭3 the drawn thumb rests on F3 (shape dump), so the place is named from F. The thumb really plays A♭3 one triplet later. [code]
- **Fix:** as F1. Also, name a place's thumb from the thumb's own note when the thumb plays within that place (`HandPlaces.swift`, the `thumbNote` search already finds it but is used only for the spelling).

### F3. Bars 6 and 44, beat 1, right hand: "5 crosses over the thumb to A" when the same A is played again. Severity: **medium**. General bug.
- **App shows:** bar 6 "Right hand: 5 crosses over the thumb to A." Bar 44 shows "Right hand: 2 crosses over the thumb to A." [code]
- **Notes:** bar 5 ends A4/5, A4/1. Bar 6 starts A4/5. So A4 is played by 5, then 1, then 5 again. Bar 43 ends A4/1, and bar 44 starts A4/2, again the same key with a new finger. [code]
- **Correct:** no crossing. The finger changes on the same key (5 takes over from the thumb), or the hand shifts back so that 5 is on A. Wording such as "Right hand: change to finger 5 on A" fits.
- **Root cause:** `HandPlaces.swift:386`: `near, before.finger == 1, f != 1, !along` calls it a crossover. `near` is `abs(first.midi - before.midi) <= 4`, which includes 0, so the same key counts. [code]
- **Fix:** require `first.midi != before.midi`, and for a repeated key with a new finger say "change finger" or say nothing.

### F4. Bar 22, left hand: "2 crosses over the thumb to A". Severity: **medium**. General bug.
- **App shows:** "Left hand: 2 crosses over the thumb to A." The drawn thumb is on B3. [code]
- **Notes:** bar 22 left hand D3/2 G3/1 B♭2/4, then D3/2 G3/1 A3/2, then D3/5 F♯3/3 A3/1. Finger 2 goes from G3 up to A3, beside where the thumb is. [code]
- **Correct:** no crossing. At most a small shift.
- **Root cause:** the same test at `HandPlaces.swift:386`. For the left hand, `!along` means the new note is higher than the last, which is the thumb's own side, so a finger stepping up next to the thumb is called a crossover. A real left-hand crossover goes down, past the thumb.
- **Fix:** for the left hand, count a crossover only when the new note is lower than the thumb's key or lower than the previous note by more than a step in the crossover direction. Check against the drawn thumb key.

### F5. Cues name a key the hand does not play. Severity: **medium**. General wording issue.
- **Bar 47, right hand:** "Move right hand 4 white keys to the right: thumb (1) on C, 2 on C♯." The right hand plays only C5 (finger 3, then finger 1). Finger 2 is drawn resting on C♯5, a semitone above the thumb, which looks cramped and odd. [code]
- **Bar 16, right hand:** "Move right hand 2 white keys to the right: thumb (1) on B, 3 on D♭." The right hand plays D♭5/3 and B4/1, so this one is right, but the same rule produces both.
- **Start, left hand:** "Left hand: thumb (1) on D, little finger (5) on G." The left hand plays only D3 in bar 1. G2 is the unused end of the five-finger span. [code] Low.
- **Root cause:** `HandPlaces.swift:368–375` picks the "other" finger to name: first any note played by 5, else the first note, else the highest finger that plays. When none of these gives a played note other than the thumb, `highest` can be a finger whose key is only filled in. The start line uses `spanWords` (`HandCueSentences.swift:71`), which always names both ends.
- **Fix:** name the second finger only when it plays a note in that place. Otherwise name only the thumb, or name the finger that plays the place's first note.

### F6. Bar 59, beat 3, right hand: "Move right hand 6 white keys to the left: thumb (1) on A, 5 on the A above." Severity: **low**. Mostly right, confusingly worded.
- **Notes:** A4/2 on beat 1, then A4/5 on beat 3, then bar 60 returns to the opening triplets A3 D4 F4. [code]
- **Correct:** the hand does drop an octave to get ready for bar 60, so a move is fair. But the cue is attached to the same A4 the player is already holding with 2, and "6 white keys" does not say it is an octave lower.
- **Fix (wording):** "Right hand: move down an octave, 5 on A (thumb (1) on the A below)." Or put the cue on the first note of bar 60.

### F7. The hint strip shows one fingering tip per bar, and not always the first one in the bar. Severity: **medium**. General.
- **App shows:** bar 6 strip tips are listed as "Move right hand 4 white keys to the right: thumb (1) on A." (beat 4) before "Right hand: 5 crosses over the thumb to A." (beat 1). Bars 63 and 65 list the later move before the earlier crossover. The strip shows only the first suitable tip (`PracticeViewModel.fingeringTip`, around line 723). [code]
- **Correct:** the strip should show the first change in the bar, in playing order.
- **Root cause:** `FingeringTips.swift:52` sorts moves (0) before crossings (1), so a later move can come before an earlier crossover. Only one tip is shown per bar, so the others are lost.
- **Fix:** sort by time, and show the tip for the next change coming up in the bar rather than a fixed first tip.

### F8. Move distances are worded three ways. Severity: **low**. General.
- **App shows:** "2 white keys to the right", "to the right" with no count (bars 12, 32, 35, 37, 38, 40, 41, 50, 57), and in the full sentences "1 key to the right" when a black key is involved (bars 3, 4, 7). [code]
- **Correct:** one consistent count, for example always "N keys", or always give a count.
- **Root cause:** `HandPlace.distanceText` (`HandPlaces.swift`, around line 86) drops the count when either thumb key is black. `HandCueSentences.moveWords` (`HandCueSentences.swift:83`) then counts every key instead. By design, but the mix reads as inconsistent.
- **Fix:** use one counting rule in both, or always give the number.

**Checked and fine:** bar 5 right-hand moves (thumb to C for D4/2 F4/3, then thumb to A4), bar 5 left hand up to thumb on A3, bar 19 right hand down to thumb on D4 with 5 on C5, bar 23 left-hand shifts, bars 33 and 62/64 arpeggio shifts (the thumb really moves to D, F and A as the arpeggio climbs), bar 35 thumb passes under to G, and bar 67 left hand down to the low D octave. These match the finger numbers. [code][judgement]

---

## 3. Hint and label errors

### H1. Bar 4: "E♭ major", "Borrowed from outside D minor". Severity: **high**. General bug.
- **Notes:** bass A2. Right hand A3 C♯4 G4, A3 D4 F4, A3 D4 E4, G3 C♯4 E4. This is the dominant, A7 (with D as a suspension). [code][verified against source]
- **Correct:** "A dominant seventh", V7, "Pulls back home to Dm."
- **Root cause:** `ChordFinder.identify` needs exactly 3 or 4 pitch classes (`Theory.swift:292`). Bar 4 has six (A C♯ D E F G), and each half has five or six, so the bar gets no label. `HarmonyHints.harmony` then shows the previous chord, E♭ from the second half of bar 3 (`HarmonyHints.swift:116–122`). The pattern "Bars 1–4: Dm → Dm7 → B♭ → E♭" repeats the wrong chord. Bar 3's tip "Next: D minor. No notes are shared" skips the dominant.
- **Fix:** let a label ignore notes that are held or pass by step (here D resolves to C♯), or allow a chord missing one tone when the other tones fit. When a bar has no label, show nothing, or the key, rather than the previous chord. Or mark a carried label as carried.

### H2. Bars 32, 63 and 65: "D minor", i, "Home chord of D minor." Severity: **high**. General bug.
- **Notes:** bar 32 bass A2, right hand E4 B♭4 G4 C♯4 … C♯5: A C♯ E G B♭, A7 with a flat ninth. Bars 63 and 65 bass A2, right hand C♯5 E5 B♭4 G4 … B♭4 A4 G4: the same A7♭9. The song-check document calls bar 66 of the arrangement (app bar 65) "an A7 chord with a flat ninth". [code][verified against source]
- **Correct:** "A dominant seventh" (A7♭9), V7, "Pulls back home to Dm."
- **Root cause:** five pitch classes, so no label (`Theory.swift:292`). The previous D minor is carried (`HarmonyHints.swift:122`). In bars 33–34 the "Next: A dominant seventh" tip then points past bars that are themselves dominant.
- **Fix:** as H1. Recognise a dominant seventh with an added flat ninth or a missing fifth.

### H3. Bar 34: "D minor", i. Severity: **high**. General bug.
- **Notes:** bass A2, right hand D4 G♯4 F4 B4 G♯4 D4 …: G♯ B D F over A, a G♯ diminished seventh. [code][verified against source]
- **Correct:** "G♯ diminished seventh" (or "A dominant seventh" if read as the dominant with no root; G♯ diminished seventh is the usual reading).
- **Root cause:** five pitch classes (A B D F G♯), no label, D minor carried from bar 33. Same lines as H2.

### H4. Bar 20: "G minor", iv, but only from beat 3. Severity: **high**. General bug.
- **Notes:** beats 1–2: C5 melody over C3 D3 F♯3, which is D7 over F♯ (the song check corrected the printed F3 to F♯3 for this reason). Beats 3–4: B♭2 D3 G3 with B♭4, G minor. [code][verified against source]
- **Correct:** "D dominant seventh, then G minor", V7 – iv.
- **Root cause:** the first half has only C D F♯, three notes that `identify` does not match to a chord with a missing tone, so only the second half gets a label (`m20@1/2 G minor`). `HarmonyHints` lists the chords that start in the bar (`starting`), so the unlabelled first half is dropped and the bar is named by its second chord. [code]
- **Fix:** allow a seventh chord with its fifth missing when the bass and the seventh are present. When only the second half is labelled, do not present it as the whole bar's chord. Label the first half from the previous chord only if that chord is still sounding.

### H5. Bars 11, 47 and 56: the chord is named from the left hand alone, leaving out the right-hand note. Severity: **high** (bar 11), **medium** (47, 56). General bug.
- **Bar 11:** app "C diminished". Notes E♭3 G♭3 C4 with A♭4: A♭–C–E♭–G♭, A♭ diminished seventh. Correct: "A♭ diminished seventh". [code][verified against source]
- **Bar 47:** app "E diminished", ii°. Notes E3 G3 B♭3 with C5: C–E–G–B♭, C dominant seventh. Correct: "C dominant seventh", VII7. [code][verified against source]
- **Bar 56:** app "E diminished". Beats 1–3 are E3 G3 B♭3 with C5, again C7. Beat 4 is F3 A3 C4 with C5, F major. Correct: "C dominant seventh, then F major". [code]
- **Root cause:** `ChordFinder.labels` tries the left hand first and uses it if it spells a full chord (`Theory.swift:322–323`). The left-hand triplet E♭–G♭–C or E–G–B♭ is a diminished triad, so the melody note that completes the seventh chord is never looked at.
- **Scope:** general, for any song where the accompaniment spells a triad and the melody adds the seventh.
- **Fix:** when both hands together spell a seventh chord that contains the left-hand chord, use both hands.

### H6. Bar 57: "E diminished", ii°. Severity: **medium**. Follows from H5 and the carry rule.
- **Notes:** beat 1 D3 F3 A3 with B♭4 (B♭ major seventh, or D minor with B♭). Beat 2 E3 G3 B♭3 with B♭4 (E diminished). Beat 3 C♯3 E3 G3 with A4 (A7). Beat 4 D3 F3 A3 with A4 (D minor). [code][verified against source]
- **Correct:** at least "B♭ major seventh, then E diminished, then A dominant seventh, then D minor", or no chord name.
- **Root cause:** no label in bar 57 (four different chords, none filling a half bar exactly), so the wrong "E diminished" from bar 56 is carried.

### H7. Bar 26: "G minor", iv. Severity: **medium**. Partly a simplification choice.
- **Notes:** left hand E3 G3 A3, melody E5. No B♭, no D. [code] Beethoven has bass C♯ under this figure, which the simplification leaves out. [verified against source]
- **Correct:** the notes are not G minor. With the C♯ left out, they read as A minor seventh without its fifth, or as part of the dominant. Showing no chord is better than G minor.
- **Root cause:** E G A is not matched (it is not a triad the finder knows), and G minor is carried from bar 25 (`HarmonyHints.swift:122`). The pattern "Bars 25–28: Gm → Dm → A" hides bar 26 too. Bar 25's tip "Next: D minor" skips it.
- **Fix:** do not carry a chord into a bar whose notes contradict it. Optionally restore C♯3 in the builder if the owner wants the dominant sound.

### H8. Roman numeral and role describe different chords. Severity: **medium**. General.
- **Bar 15:** "C minor, then C major", numeral "VII", role "Borrowed from outside D minor." VII is C major. The role is for C minor. [code]
- **Bar 21:** "A♭ major, then C♯ diminished", numeral "vii°", role "Borrowed". vii° is the second chord.
- **Bar 50:** "E♭ major, then C♯ diminished", numeral "vii°", role "Borrowed". Same.
- **Bar 55:** "D major, then G minor", numeral "iv", role "Borrowed". iv is G minor, the second chord.
- **Root cause:** `HarmonyHints.swift:171` builds the numeral from every chord in the bar that has one, while `:177` takes the role from the first chord only. A borrowed first chord has no numeral, so the numeral shown belongs to the later chord.
- **Fix:** give the numeral for the same chord as the role, or show one numeral per named chord ("–, then vii°").

### H9. The C minor passage (bars 13–16) is called "Borrowed from outside D minor", with no numerals. Severity: **low**. General limitation.
- **App shows:** bars 13, 14 and 16 "Borrowed from outside D minor." Bar 13–16 pattern "Cm → Dm7♭5 → Cm → G → Cm → C → Fm". [code]
- **Correct:** the music moves to C minor for a while. Numerals in C minor would help: Cm is i, G is V, Fm is iv.
- **Root cause:** `localKey` (`HarmonyHints.swift:204–212`) follows a new key only one sharp or flat away. C minor is two flats from D minor. [code]
- **Fix:** allow two accidentals away, or say "The music moves to C minor" without numerals.

### H10. Chords in inversion are named without the bass. Severity: **low**. General. [judgement]
- **Bar 2:** "D minor seventh", i7. Bass C3 under D F A, so Dm7/C. **Bar 6:** "A dominant seventh", bass C♯3, so A7/C♯. **Bar 61:** bass C♯3, A7/C♯. **Bar 43:** "C♯ diminished", bass C♯, fine.
- The chord names printed above the music can show the bass (`ChordSpec.harmonyLabel` sets a bass when inverted), but the strip uses `ChordSpec.title`, which never does (`Theory.swift:125`).
- **Fix:** use the symbol with its bass in the strip when the chord is inverted, for example "D minor seventh (C in the bass)".

### H11. "Next:" tips are worked out from labels, so wrong labels make wrong tips, and the wording assumes block chords. Severity: **medium**. General.
- Bar 3: "Next: D minor. No notes are shared, so the whole hand moves." The next bar is A7 (H1).
- Bar 25: "Next: D minor." Bar 26 comes first (H7).
- Bars 31–34: "Next: A dominant seventh." Bars 32 and 34 are already dominant harmony (H2, H3).
- Bars 62–69: no "Next:" tip at all. [code]
- Wording: "Keep D, F, A; only the other note moves" and "the whole hand moves" describe a hand playing a block chord. Here the hands play broken-chord triplets, and the bass often holds one note, so "the whole hand moves" is often untrue. [judgement]
- **Root cause:** `nextChord` (`HarmonyHints.swift:219`) walks the labelled or carried chords. `commonToneTip` (`:235–241`) words every change as a hand moving between chords.
- **Fix:** fix the labels first. Reword for broken chords, for example "Next: A7. D, F and A stay; C♯ is new."

**Labels checked and fine:** bars 1, 3 (B♭, then E♭), 5, 6, 7, 8, 9, 10, 13, 14, 16, 17, 18, 22, 23, 24, 25, 28, 29, 30, 31, 33, 35–42, 44–46, 48, 49, 51–54, 58–62, 64, 66–69. [code][judgement]
Small omissions, low: bar 12 shows only "D♭ major" and leaves out the second half (D F A♭ G, G half-diminished seventh). Bar 19 shows only "C major" and leaves out the second half, C E♭ F♯ (a diminished chord spelled with F♯ instead of G♭, which `identify` rejects on spelling, `Theory.swift`, spelling check). Bar 22 leaves out the last beat, D F♯ A.

---

## 4. Could be better

1. **Bar 26 bass.** Putting back C♯3 (Beethoven's bass) would make the bar clearly dominant and fix the label's cause. It is a simplification choice, so it is the owner's call.
2. **Bars 62 and 64 arpeggios.** Four or five right-hand move cues in one bar are technically right but a lot to read at speed. One cue such as "Right hand: climb the D minor arpeggio, thumb moving up" would be kinder. [judgement]
3. **Start position, left hand.** "little finger (5) on G" names a key that is not played for two bars. Naming only the thumb, or the first note, would be clearer.
4. **Pattern lines** use short symbols (Dm7, Cdim) while the titles use words ("D minor seventh"). Fine, but the pattern repeats wrong labels (bars 1–4 end in E♭).
5. **Full-sentence move cues** name only the thumb (`HandCueSentences.swift:79`), while the short cues also name the second finger. When the thumb rests on a key it does not play (F1, F2), the full sentence gives no played key to check against.

## 5. Questions for the owner at the piano

1. In bar 11, does the left hand stay in one place through the E♭–G♭–C triplets? If yes, the three move cues there are wrong, as this audit finds.
2. In bar 6, does the right hand play A4 with 5, then 1 (end of bar 5), then 5 again, without crossing? If yes, "5 crosses over the thumb" is the wrong description.
3. In bars 4, 32, 34, 63 and 65, does the hint strip show "E♭ major" or "D minor" while you play? The audit read these from the app's hint code, not from the screen.
4. Do you use "Short" or "Full sentences" hand hints? The full sentences leave out the second finger, which matters where the thumb rests on a key it does not play.

---

## Fix size

Mostly logic changes in PianoCore, not the builder script:
- `ChordFinder` (`Theory.swift`): allow a missing chord tone or an added ninth, and prefer both hands when together they make a seventh chord. Medium change.
- `HarmonyHints`: stop carrying a previous chord into a bar whose notes contradict it, handle half-bar labels, and align numerals with roles. Small to medium.
- `HandGuide.steadyThumb` and `HandPlaces`: stop false moves from a drifting resting thumb, and stop calling a repeated key a crossover. Medium.
- Wording fixes in `HandPlaces` and `HandCueSentences`. Small.

No rewrite is needed. The song data and builder need no change unless the owner wants C♯ back in bar 26.
