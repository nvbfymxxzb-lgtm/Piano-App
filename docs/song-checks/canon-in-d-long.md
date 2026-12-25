# Canon in D (the long version): the notes taken from the edition

The app's song `pachelbel-canon-in-d`. The short *Canon in D (theme)*, `canon-in-d`, is another song and is unchanged.

Source of record: Mutopia Project piece 2047 (Mutopia-2015/09/02-2047), Johann Pachelbel, *Canon per 3 Violini e Basso*, typeset by Michael Fischer v. Mollard, 2015, licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=2047

The files are not in this repository, because their licence has conditions, so the picture `canon-in-d-long.png` shows only the app's music.

**How it was read (automated).** A program read the notes from the edition's LilyPond source (`violin_common.ily` and the three violin files) and compared them with the edition's own MIDI files. All three violins match in every note. The only difference in length is two ties, which the MIDI plays as one long note each. A second program compared the app's song with that reading: the right hand is the same in every statement, and the lowest left-hand notes are the cello's.

Middle C is C4. w = whole, h = half, q = quarter, e = eighth, s = sixteenth, 32 = 32nd, and a dot after the letter means dotted; the length counts for every note before it back to the last semicolon. Notes in square brackets are struck together.

Every length is doubled: one edition bar is two app bars. The violins enter two bars apart, all with the same tune. "Statement n" is the first violin's bars 2n+1 and 2n+2.

| App bar | What | Edition bar | Edition, violin | Edition, cello | App right hand | App left hand |
|---|---|---|---|---|---|---|
| 1 | the bass alone | bar 1, beats 1–2 | rests | D3, A2 q | rest w | D3, A2 h |
| 2 | the bass alone | bar 1, beats 3–4 | rests | B2, F♯2 q | rest w | B2, F♯2 h |
| 3 | the bass alone | bar 2, beats 1–2 | rests | G2, D2 q | rest w | G2, D2 h |
| 4 | the bass alone | bar 2, beats 3–4 | rests | G2, A2 q | rest w | G2, A2 h |
| 5 | statement 1 | bar 3, beats 1–2 | F♯5, E5 q | D3, A2 q | F♯5, E5 h | D3, A2 h |
| 6 | statement 1 | bar 3, beats 3–4 | D5, C♯5 q | B2, F♯2 q | D5, C♯5 h | B2, F♯2 h |
| 7 | statement 1 | bar 4, beats 1–2 | B4, A4 q | G2, D2 q | B4, A4 h | G2, D2 h |
| 8 | statement 1 | bar 4, beats 3–4 | B4, C♯5 q | G2, A2 q | B4, C♯5 h | G2, A2 h |
| 9 | statements 1 and 2 | bar 5, beats 1–2 | second violin: F♯5, E5 q; first violin: D5, C♯5 q | D3, A2 q | [D5 F♯5], [C♯5 E5] h | D3, A2 h |
| 10 | statements 1 and 2 | bar 5, beats 3–4 | second violin: D5, C♯5 q; first violin: B4, A4 q | B2, F♯2 q | [B4 D5], [A4 C♯5] h | B2, F♯2 h |
| 11 | statements 1 and 2 | bar 6, beats 1–2 | second violin: B4, A4 q; first violin: G4, F♯4 q | G2, D2 q | [G4 B4], [F♯4 A4] h | G2, D2 h |
| 12 | statements 1 and 2 | bar 6, beats 3–4 | second violin: B4, C♯5 q; first violin: G4, E4 q | G2, A2 q | [G4 B4], [E4 C♯5] h | G2, A2 h |
| 13 | statement 3 | bar 7, beats 1–2 | D4, F♯4, A4, G4 e | D3, A2 q | D4, F♯4, A4, G4 q | D3, A3, A2, E3 q |
| 14 | statement 3 | bar 7, beats 3–4 | F♯4, D4, F♯4, E4 e | B2, F♯2 q | F♯4, D4, F♯4, E4 q | B2, F♯3, F♯2, C♯3 q |
| 15 | statement 3 | bar 8, beats 1–2 | D4, B3, D4, A4 e | G2, D2 q | D4, B3, D4, A4 q | G2, D3, D2, A2 q |
| 16 | statement 3 | bar 8, beats 3–4 | G4, B4, A4, G4 e | G2, A2 q | G4, B4, A4, G4 q | G2, D3, A2, E3 q |
| 17 | statement 4 | bar 9, beats 1–2 | F♯4, D4, E4, C♯5 e | D3, A2 q | F♯4, D4, E4, C♯5 q | D3, A3, A2, E3 q |
| 18 | statement 4 | bar 9, beats 3–4 | D5, F♯5, A5, A4 e | B2, F♯2 q | D5, F♯5, A5, A4 q | B2, F♯3, F♯2, C♯3 q |
| 19 | statement 4 | bar 10, beats 1–2 | B4, G4, A4, F♯4 e | G2, D2 q | B4, G4, A4, F♯4 q | G2, D3, D2, A2 q |
| 20 | statement 4 | bar 10, beats 3–4 | D4, D5 e; D5 e.; C♯5 s | G2, A2 q | D4, D5 q; D5 q.; C♯5 e | G2, D3, A2, E3 q |
| 21 | statement 5 | bar 11, beats 1–2 | D5, C♯5, D5, D4, C♯4, A4, E4, F♯4 s | D3, A2 q | D5, C♯5, D5, D4, C♯4, A4, E4, F♯4 e | [D3 A3], [A2 E3] h |
| 22 | statement 5 | bar 11, beats 3–4 | D4, D5, C♯5, B4, C♯5, F♯5, A5, B5 s | B2, F♯2 q | D4, D5, C♯5, B4, C♯5, F♯5, A5, B5 e | [B2 F♯3], [F♯2 C♯3] h |
| 23 | statement 5 | bar 12, beats 1–2 | G5, F♯5, E5, G5, F♯5, E5, D5, C♯5 s | G2, D2 q | G5, F♯5, E5, G5, F♯5, E5, D5, C♯5 e | [G2 D3], [D2 A2] h |
| 24 | statement 5 | bar 12, beats 3–4 | B4, A4, G4, F♯4, E4, G4, F♯4, E4 s | G2, A2 q | B4, A4, G4, F♯4, E4, G4, F♯4, E4 e | [G2 D3], [A2 E3] h |
| 25 | statement 6 | bar 13, beats 1–2 | D4, E4, F♯4, G4, A4, E4, A4, G4 s | D3, A2 q | D4, E4, F♯4, G4, A4, E4, A4, G4 e | [D3 A3], [A2 E3] h |
| 26 | statement 6 | bar 13, beats 3–4 | F♯4, B4, A4, G4, A4, G4, F♯4, E4 s | B2, F♯2 q | F♯4, B4, A4, G4, A4, G4, F♯4, E4 e | [B2 F♯3], [F♯2 C♯3] h |
| 27 | statement 6 | bar 14, beats 1–2 | D4, B3, B4, C♯5, D5, C♯5, B4, A4 s | G2, D2 q | D4, B3, B4, C♯5, D5, C♯5, B4, A4 e | [G2 D3], [D2 A2] h |
| 28 | statement 6 | bar 14, beats 3–4 | G4, F♯4, E4, B4, A4, B4, A4, G4 s | G2, A2 q | G4, F♯4, E4, B4, A4, B4, A4, G4 e | [G2 D3], [A2 E3] h |
| 29 | statement 7 | bar 15, beats 1–2 | F♯4, F♯5 e; E5 q | D3, A2 q | F♯4, F♯5 q; E5 h | D3, A3, D4, A3, A2, E3, A3, E3 e |
| 30 | statement 7 | bar 15, beats 3–4 | rest, D5 e; F♯5 q | B2, F♯2 q | rest, D5 q; F♯5 h | B2, F♯3, B3, F♯3, F♯2, C♯3, F♯3, C♯3 e |
| 31 | statement 7 | bar 16, beats 1–2 | B5, A5 q | G2, D2 q | B5, A5 h | G2, D3, G3, D3, D2, A2, D3, A2 e |
| 32 | statement 7 | bar 16, beats 3–4 | B5, C♯6 q | G2, A2 q | B5, C♯6 h | G2, D3, G3, D3, A2, E3, A3, E3 e |
| 33 | statement 8 | bar 17, beats 1–2 | D6, D5 e; C♯5 q | D3, A2 q | D6, D5 q; C♯5 h | D3, A3, D4, A3, A2, E3, A3, E3 e |
| 34 | statement 8 | bar 17, beats 3–4 | rest, B4 e; D5 q | B2, F♯2 q | rest, B4 q; D5 h | B2, F♯3, B3, F♯3, F♯2, C♯3, F♯3, C♯3 e |
| 35 | statement 8 | bar 18, beats 1–2 | D5 q.; D5 e | G2, D2 q | D5 h.; D5 q | G2, D3, G3, D3, D2, A2, D3, A2 e |
| 36 | statement 8 | bar 18, beats 3–4 | D5, G5, E5, A5 e | G2, A2 q | D5, G5, E5, A5 q | G2, D3, G3, D3, A2, E3, A3, E3 e |
| 37 | statement 9 | bar 19, beats 1–2 | A5 s; F♯5, G5 32; A5 s; F♯5, G5, A5, A4, B4, C♯5, D5, E5, F♯5, G5 32 | D3, A2 q | A5 e; F♯5, G5 s; A5 e; F♯5, G5, A5, A4, B4, C♯5, D5, E5, F♯5, G5 s | [D3 A3], [A2 E3] h |
| 38 | statement 9 | bar 19, beats 3–4 | F♯5 s; D5, E5 32; F♯5 s; F♯4, G4, A4, B4, A4, G4, A4, F♯4, G4, A4 32 | B2, F♯2 q | F♯5 e; D5, E5 s; F♯5 e; F♯4, G4, A4, B4, A4, G4, A4, F♯4, G4, A4 s | [B2 F♯3], [F♯2 C♯3] h |
| 39 | statement 9 | bar 20, beats 1–2 | G4 s; B4, A4 32; G4 s; F♯4, E4, F♯4, E4, D4, E4, F♯4, G4, A4, B4 32 | G2, D2 q | G4 e; B4, A4 s; G4 e; F♯4, E4, F♯4, E4, D4, E4, F♯4, G4, A4, B4 s | [G2 D3], [D2 A2] h |
| 40 | statement 9 | bar 20, beats 3–4 | G4 s; B4, A4 32; B4 s; C♯5, D5, A4, B4, C♯5, D5, E5, F♯5, G5, A5 32 | G2, A2 q | G4 e; B4, A4 s; B4 e; C♯5, D5, A4, B4, C♯5, D5, E5, F♯5, G5, A5 s | [G2 D3], [A2 E3] h |
| 41 | statements 1 and 2 | bar 5, beats 1–2 | second violin: F♯5, E5 q; first violin: D5, C♯5 q | D3, A2 q | [D5 F♯5], [C♯5 E5] h | D3, A2 h |
| 42 | statements 1 and 2 | bar 5, beats 3–4 | second violin: D5, C♯5 q; first violin: B4, A4 q | B2, F♯2 q | [B4 D5], [A4 C♯5] h | B2, F♯2 h |
| 43 | statements 1 and 2 | bar 6, beats 1–2 | second violin: B4, A4 q; first violin: G4, F♯4 q | G2, D2 q | [G4 B4], [F♯4 A4] h | G2, D2 h |
| 44 | statements 1 and 2 | bar 6, beats 3–4 | second violin: B4, C♯5 q; first violin: G4, E4 q | G2, A2 q | [G4 B4], [E4 C♯5] h | G2, A2 h |
| 45 | last chord, added | none | none | none | F♯4 A4 D5 w | D2 A2 D3 w |

## Left out, added or changed

- **Left out:** the second and third violins everywhere except app bars 9–12 and 41–44; the first violin after statement 9 (edition bars 21 to the end).
- **Added:** the fifths, octaves and flowing eighth notes above the bass in the left hand (app bars 13–40), the return of statements 1 and 2 (41–44) and the last chord (45). These left-hand notes are not in the edition.
- **Changed:** nothing in the violins' notes, octave or rhythm, apart from the doubled lengths.

## Doubtful spots

None: the source is a typeset file, and its MIDI agrees with it.
