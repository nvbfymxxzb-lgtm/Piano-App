# Finger numbers, checked

Every place that shows a finger number (the music, the key, the drawn hand, the hint sentences and the hint strip) now shows the same one, in every song and warm-up, for both hand sizes, both hands and each hand alone. An automated comparison, 24 December 2026. The fingerings are drafts that no teacher has checked.

Run it again: `cd PianoCore && swift run pianotool finger-numbers [song-id] [-v]`. `FingerNumbersAgreeTests` fails if a difference comes back or a new note has no number. How the one number is chosen: [FINGERING.md](../../FINGERING.md), "One finger number everywhere".

## Before and after

Average hand, both hands, 26,299 notes. The 75 and 82 are the notes this page used to list. Bars are numbered as printed (the old list counted a pickup as bar 1, so Träumerei's were one higher).

| Piece | Music and key differ | No number | Number in one place only | Hint differs |
|---|---:|---:|---:|---:|
| Clair de Lune | 23 → 0 | 39 → 1 | 25 → 0 | 18 → 0 |
| The Entertainer | 17 → 0 | 0 | 0 | 0 |
| The Easy Winners | 17 → 0 | 4 → 0 | 4 → 0 | 0 |
| Solace | 14 → 0 | 12 → 0 | 22 → 0 | 9 → 0 |
| Träumerei | 2 → 0 | 5 → 3 | 2 → 0 | 0 |
| Maple Leaf Rag | 2 → 0 | 0 | 0 | 0 |
| Rondo alla Turca | 0 | 20 → 0 | 0 | 1 → 0 |
| Morning Prayer | 0 | 2 → 0 | 0 | 3 → 0 |
| Old French Song | 0 | 0 | 6 → 0 | 2 → 0 |
| Toccata in D minor | 0 | 0 | 2 → 0 | 1 → 0 |
| March of the Wooden Soldiers | 0 | 0 | 0 | 11 → 0 |
| Glückes genug | 0 | 0 | 0 | 3 → 0 |
| Warm-ups before Mountain King, Swan Lake, Uneven Ground and Clair de Lune | 0 | 0 | 120 → 0 | 0 |
| **All** | **75 → 0** | **82 → 4** | **181 → 0** | **48 → 0** |

Twelve lines of the hint strip also named another finger; now none do.

With the smaller hand, 85 differed and 82 had no number: now 0 and the same 4. Passages started part way, easier versions, the hard parts' drills, lesson patterns and sight reading show the whole piece's numbers. Passages nearly did before: of 1,810 practice passages (average hand), two in Clair de Lune put another finger on one key than the whole piece does.

## Causes

| Cause | Fix |
|---|---|
| The drawn hand chose chord fingers of its own, from the notes around it, while the music chose them for the chord alone | One table (`ChordFingers.suggested`) for every place |
| A line's written fingers left no way to play the notes struck with it, or asked for a finger still holding a key in the hand's other voice | The generator fingers all the voices of a hand together |
| A chord wider than a hand holds got no finger at all | Fingered as rolled, or only the outer keys as 1 and 5 |
| A note struck while a tie holds the rest of its chord was treated as a chord and lost its number | It is a note of the line and gets a finger |
| The warm-up scales in B minor and D flat major had no standard fingering in the app | The guide's table, already held by `tools/test_scale_runs.py` |
| The music library drew two voices' numbers one voice after the other, not in the order of the notes (5 stacks before; dozens with the new numbers) | The page orders each stack by key; the music display test checks every stack it draws, 7,442 with the pages that show chord names |
| A hint named the key beside a thumb tucked under the hand | The hint, the "1" on the keyboard and the picture use one thumb key |

## Notes with no number

Four, each a question for a teacher (`docs/TEACHER-AUDIT.md`, question 11). The learner sees the key's letter.

| Piece | Bar | Hand | Note | Reason |
|---|---:|---|---|---|
| Träumerei | 6 | Right | A4, in G4 A4 A5 | An octave between fingers 2 and 5. Thumb on two keys, or G in the left hand |
| Träumerei | 22 | Right | G4 and D5, in F4 G4 D5 A5 | A tenth with two keys inside: rolled, or shared with the left hand |
| Clair de Lune | 17 | Left | E♭2, in E♭1 E♭2 B♭2 | An octave and a fifth: a jump, with the pedal down |

## Ten changed spots to check at a piano

| Piece, bar | Hand | Notes | Before | Now | Why |
|---|---|---|---|---|---|
| Morning Prayer 17 | Left | Repeated G2 under a held E♭3 | 3, with 2 on E♭3 | 5, with 2 on E♭3 | A sixth between fingers 3 and 2 is out of reach |
| Morning Prayer 12 | Right | F♯4 C♯5 F♯5 | – – 4 | 1 3 5 | The two lower keys had no number, and an octave takes 1 and 5 |
| The Entertainer 37, second chord | Right | A4 E5 A5 | 1 2 5 on the music, 3 on the key | 1 3 5 | The same fingers as the chords before and after it |
| Solace 18, first chord | Right | D♯5 A5 C6 D♯6 | 1 2 3 5 on the music, 3 and 4 on the keys | 1 2 4 5 | The usual seventh-chord hand; no wide gap between 2 and 3 |
| Solace 43, first beat | Right | G4 B4 E5, then D5 E5 | – – 3, then 2 3 | 1 2 5, then 4 5 | The thumb and 2 hold G and B while 5 4 5 play above |
| Solace 90 | Right | C5 B4 A4 under a held E5 | 5 4 3 | 4 3 2 | Finger 5 is still holding the E |
| Rondo alla Turca 98 | Right | C♯5 E5 A5 C♯6 | – – – 2 | 1 2 4 5 | A chord over the octave: 2 cannot be its top note |
| The Easy Winners 100 | Right | F5 under D♭6, then B♭5 A♭5 F5 | 3, then 3 2 1 | 2, then 4 3 2 | The thumb is free for the B4 under the A♭ |
| Clair de Lune 10 | Right | E♭5 F5 E♭5 over G♭4 and B♭4 | 3 4 3, – – below | 4 5 4, 1 2 below | Fingers 1 and 2 hold the lower keys |
| Träumerei 3 | Left | B♭3 A3 G3 over a held C3 | 1 3 1, 5 on C3 | 1 2 3, 5 on C3 | Every key of the line is in reach of the 5 that holds C3, and the thumb plays once |

Before and now, drawn from the app's own pictures and numbers (illustrations, not simulator pictures):

| Solace, bar 43 | Turkish March, bar 103 | Morning Prayer, bar 20 |
|---|---|---|
| ![Solace bar 43 before and now](finger-numbers/solace-43.jpg) | ![Turkish March bar 103 before and now](finger-numbers/turkish-march-103.jpg) | ![Morning Prayer bar 20 before and now](finger-numbers/morning-prayer-20.jpg) |

## What it cost and what is left

- **Drawn hands:** 125,322 of 128,352 checked layouts show a hand, against 125,432 before: 544 lost and 434 gained. Lost where a line's new fingers make a shape no picture was drawn for (most in Clair de Lune, Träumerei, Solace and Morning Prayer); the numbers show as coloured labels there, as before for such shapes. Drawing those shapes would bring them back.
- **Hand moves:** 6,395 over all songs and warm-ups, against 6,582 before. More in the March of the Wooden Soldiers (103 to 112, from where the resting thumb is said to be; its numbers did not change) and Rondo alla Turca (297 to 298). Fewer or the same everywhere else.
- **iPad mini held sideways:** the line with bar 67 of The Easy Winners is 1 point too tall at the smallest size, and the lines with bars 51 and 67 up to 18 points with chord names on, from the two numbers added there. It filled the window exactly before.
- **Held keys:** pairs of keys one hand has down together, as written, with numbers it cannot have there (too wide, crossed, or one finger on both) fell from 555 to 167 in the numbers written on the lines, and 165 of those are only too wide, mostly a bass the pedal holds. With the app's chord fingers counted too, from 1,473 to 961: the app fingers a chord without looking at a key held in the other voice. `HeldKeysTests` fails if a song gets more (`docs/TEACHER-AUDIT.md`, question 9).
- **Imported files** show their own numbers on the page and the app's suggestions on the keyboard, on purpose.
