# Toccata in D minor (opening): the notes taken from the edition

Source of record: `tools/sources/mutopia/toccata-and-fugue-bwv565.pdf` (Mutopia piece 1780, typeset from the Bach-Gesellschaft Ausgabe, Band 15, 1867), page 1, measures 1–3; the pitches and lengths were read from the same piece's `toccata-and-fugue-bwv565.mid` and checked against that page. Middle C is C4. Key signature D minor (one flat). Edition lengths: 64 = 64th note, 32 = 32nd, 16 = sixteenth, 8 = eighth, q = quarter.

The app writes every length four times longer (64th → sixteenth, 32nd → eighth, sixteenth → quarter, eighth → half, quarter → whole), so one edition beat is one app measure. Left out: the short-trill sign (Pralltriller; LilyPond `\prall`, a wavy line with no stroke) and fermata on each opening A, because the app cannot grade ornaments; the fermatas over the rests, and the arpeggio sign before the chord. Where the edition doubles a line in octaves, the app keeps one note per hand (named below).

| Edition | App measures | Edition notes | App right hand | App left hand |
|---|---|---|---|---|
| m.1, beats 1–2 | 1–2 | Manual, upper staff, in octaves: A5+A4 8 (short trill, fermata), 32 rest, G F E D 64 (both octaves), C♯ 32, D 16, 16 rest, 8 rest (fermata) | A4 half, eighth rest, G4 F4 E4 D4 sixteenths, C♯4 eighth \| D4 quarter, rests (the lower octave line; the A5 line left out) | rests |
| m.1, beats 3–4 | 3–4 | Upper staff A4 8 (short trill, fermata), 32 rest, E4 F4 C♯4 32, D4 16, rests; lower staff the same an octave down (A3, E3 F3 C♯3, D3) | A4 half, eighth rest, E4 F4 C♯4 eighths \| D4 quarter, rests | A3 half, eighth rest, E3 F3 C♯3 eighths \| D3 quarter, rests |
| m.2, beats 1–2 | 5–6 | Lower staff, in octaves: A3+A2 8 (short trill, fermata), 32 rest, G F E D 64, C♯ 32, D 16, rests | rests | A2 half, eighth rest, G2 F2 E2 D2 sixteenths, C♯2 eighth \| D2 quarter, rests (the bottom line; the A3 line left out) |
| m.2, beat 3 | 7 | Manual rest; pedal D2 half note, tied over the bar line (to m.3 beat 1) | rest | D2 whole (kept sounding with the sustain pedal to app measure 9) |
| m.2, beat 4, and m.3, beat 1 | 8–9 | Arpeggiated chord, quarter tied to quarter: upper staff B♭3 C♯4 E4; lower staff C♯3 E3 G3 (the G held a sixteenth longer); pedal D2 still held | B♭3 C♯4 E4 whole, tied to a whole | C♯3 E3 whole, tied to a whole; G3 (second voice) whole, tied to a whole, tied on |
| m.3, beat 2 | 10 | Upper staff D4 q over A3 q; lower staff D3 q, with G3 (tied) to the 16th, then E3 16, F♯3 8 | A3 + D4 whole | D3 whole; second voice G3 (tied) quarter, E3 quarter, F♯3 half |
| m.3, beats 3–4 | — | Rests, then C♯4 and C♯3 16 leading into the Prestissimo (m.4) | left out | left out |

The pedal staff's D2 (edition m.2 beat 3 to m.3 beat 1) is the only pedal note in these bars.
