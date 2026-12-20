# App-wide audit of hand cues, finger numbers and hint-strip labels

**Scope.** Every song in the app plus the lesson patterns that carry their own notation. Read-only: nothing in the repo was changed, and nothing was committed, pushed or opened.

**Version.** `/workspace/piano-audit/repo`, branch `main`, commit `00f1a51` ("STATUS: Simplified Moonlight Sonata merged (#110)"). `git fetch` run; local main equals `origin/main`.

**Scanned.** 61 songs and 10 lesson-inline patterns from lessons P5.4 and P5.5 (71 items). The other lessons point at songs already in the list.

**How.** The same harness as the Moonlight audit: the app's PianoCore code was built and run on each item, and it wrote out the notes with their finger numbers, the chord labels (`ChordFinder`), the hint strip (`HarmonyHints.make`), the hand places and cues (`HandPlaces`, with announced flags), and the drawn-hand shapes. Detectors then flagged candidates, and each candidate was checked against the notes in its bar. Only checked items are counted. This is not a screen check on a device, and no teacher or real piano was used.

**Counting.** One finding = one bar (one hand, where a hand applies). Repeated bars with the same fault are counted separately.

**Total: 224 findings.** Song-specific (printed fingerings in song data): 65. General rules in the hint and cue code: 159.

## 1. Root causes

| # | Root cause | Class | Where in code | Songs | Bars (findings) |
|---|---|---|---|---|---|
| A | Chord name carried from the previous bar onto a bar it does not fit | general | HarmonyHints.swift:116–122 (carry); labels missing because Theory.swift:292 needs exactly 3–4 pitch classes | 14 | 57 |
| B | Only the second half of a bar is named, so the first chord is dropped | general | Theory.swift:330–337 (half-bar labels) + HarmonyHints.swift:169 (titles from labels that start in the bar) | 4 | 9 |
| C | Chord named from the left hand alone, ignoring a right-hand chord tone | general | Theory.swift:322–323 (left hand tried first) | 7 | 43 |
| D | Same key replayed with a finger 3 or more away (incl. 5 then 1) | song-specific | printed finger numbers in the song JSON | 9 | 43 |
| E | "Crosses over the thumb" when the same key is replayed | general | HandPlaces.swift:383 (`near` allows distance 0) and :386 | 4 | 19 |
| F | Move cue while the hand stays put (drawn thumb drifts, or a finger changes on one key) | general | HandPlaces.swift:356 (place thumb from drawn hand), HandGuide.swift:718–728 (steadyThumb keeps only drifts ≤ 1.01) | 6 | 23 |
| G | Chord fingering wider than the practical span; drawn hand leaves a note out | song-specific | printed finger numbers in the song JSON (span table FingeringRules.swift:43–52) | 7 | 22 |
| H | Cue names a finger that differs from the printed finger number | general | HandPlaces.swift:354–375 (finger and key named for the place), HandCueSentences | 3 | 4 |
| I | Roman numeral names the second chord while the role describes the first | general | HarmonyHints.swift:171 (numerals from all chords) vs :177 (role from first chord) | 1 | 4 |
| | **Total** | | | | **224** |

Worst songs first:

| Song | Findings | By cause |
|---|---|---|
| Habanera (Carmen) | 43 | A:8, C:5, D:15, E:10, F:5 |
| The Easy Winners | 39 | A:8, B:2, C:18, D:4, E:3, G:4 |
| Simplified Moonlight Sonata | 31 | A:7, B:2, C:4, D:8, E:5, F:1, I:4 |
| Für Elise (complete) | 18 | D:6, F:12 |
| The Entertainer | 14 | A:12, G:2 |
| Dust and Diesel | 12 | C:12 |
| Arabesque | 7 | A:4, D:3 |
| Solace | 7 | D:1, G:4, H:2 |
| Clair de Lune | 6 | D:1, G:5 |
| Old French Song | 6 | A:4, C:1, F:1 |
| Boogie bass on C, F, G, C (lesson P5) | 4 | B:4 |
| Morning Prayer | 4 | G:3, H:1 |
| Rooftop Strut | 4 | A:1, D:3 |
| Träumerei | 4 | G:3, H:1 |
| March of the Wooden Soldiers | 3 | A:3 |
| Moonlight Sonata (opening) | 3 | A:3 |
| Prelude in E minor (opening) | 3 | A:2, B:1 |
| Rondo alla Turca (Turkish March) | 3 | D:2, E:1 |
| Cypress Porch Shuffle | 2 | C:2 |
| Für Elise (theme) | 2 | F:2 |
| Steel Horizon | 2 | A:2 |
| The Swan (Le Cygne) | 2 | F:2 |
| Cold Iron Signal | 1 | A:1 |
| Glückes genug | 1 | G:1 |
| Late Bus Swing | 1 | C:1 |
| Penny Rag | 1 | A:1 |
| Tidewater Lantern | 1 | A:1 |

## 2. Findings by song

Columns: bar, cause, hand, exact label or cue, why it is wrong, class.

### Habanera (Carmen) (43)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 5 | D | R | C/1 → C/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 5 | E | R | Right hand: 4 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 6 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 6 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 9 | D | R | C/1 → C/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 9 | E | R | Right hand: 4 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 10 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 10 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 11 | A | – | "G minor" | bar has D, E, F, A, G over bass D = D minor with E, F neighbours; no B♭ | general |
| 14 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 14 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 17 | D | R | C/1 → C/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 17 | E | R | Right hand: 4 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 18 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 18 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 19 | A | – | "G minor" | bar has D, E, F, A, G over bass D = D minor with E, F neighbours; no B♭ | general |
| 20 | C | – | "D major" | right hand C♯ = D major 7 | general |
| 22 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 22 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 24 | F | L | "Move left hand 3 white keys to the left: thumb (1) on D, 3 on B" | D/5 B/3 G/1 is one position; the cue repeats a place the hand is already in | general |
| 25 | D | R | C/1 → C/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 25 | E | R | Right hand: 4 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 27 | A | – | "G major" | bar has D, E, F♯, A, G = D major with E neighbour; no B | general |
| 31 | C | – | "D major" | right hand B = B minor 7 / D6 | general |
| 31 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 32 | F | L | "Move left hand 3 white keys to the left: thumb (1) on D, 3 on B" | D/5 B/3 G/1 is one position; the cue repeats a place the hand is already in | general |
| 35 | A | – | "G major" | bar has D, B, C♯, A = A7 / D; no G | general |
| 35 | D | R | B/5 → B/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 39 | C | – | "D major" | right hand C♯ = D major 7 | general |
| 39 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 40 | F | L | "Move left hand 3 white keys to the left: thumb (1) on D, 3 on B" | D/5 B/3 G/1 is one position; the cue repeats a place the hand is already in | general |
| 43 | A | – | "G major" | bar has D with A, B, C♯, E, F♯, G = D / A7 line; label is bar 42's | general |
| 47 | C | – | "D major" | right hand B = B minor 7 / D6 | general |
| 47 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 47 | D | R | A/1 → A/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 47 | E | R | Right hand: 4 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 48 | F | L | "Move left hand 3 white keys to the left: thumb (1) on D, 3 on B" | D/5 B/3 G/1 is one position; the cue repeats a place the hand is already in | general |
| 51 | A | – | "G major" | bar has D, B, C♯, A = A7 / D; no G | general |
| 55 | C | – | "D major" | right hand C♯ = D major 7 | general |
| 55 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 56 | F | L | "Move left hand 3 white keys to the left: thumb (1) on D, 3 on B" | D/5 B/3 G/1 is one position; the cue repeats a place the hand is already in | general |
| 59 | A | – | "G major" | bar has D, C♯, B, G♯, A, F♯, E; chromatic line, not G major | general |
| 60 | A | – | "G major" | bar has only D and A | general |

### The Easy Winners (39)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 12 | A | – | "E♭ major seventh" | bar has E♭, G, D♭, C, B♭; no D, so not E♭maj7 | general |
| 19 | A | – | "A♭ major" | bar has E♭, G, A, B♭, D♭, C; no A♭, and A natural | general |
| 28 | A | – | "E♭ major seventh" | bar has E♭, G, D♭, C, B♭; no D, so not E♭maj7 | general |
| 35 | A | – | "A♭ major" | bar has E♭, G, A, B♭, D♭, C; no A♭, and A natural | general |
| 49 | D | R | B/5 → B/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 51 | D | R | C/1 → C/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 51 | E | R | Right hand: 5 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 65 | D | R | B/5 → B/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 67 | D | R | C/1 → C/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 67 | E | R | Right hand: 5 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 76 | A | – | "E♭ major seventh" | bar has E♭, G, D♭, C, B♭; no D, so not E♭maj7 | general |
| 83 | A | – | "A♭ major" | bar has E♭, G, A, B♭, D♭, C; no A♭, and A natural | general |
| 85 | A | – | "A♭ major" | bar has A♭, D♭, E♭ = A♭ minor triad; no C | general |
| 85 | E | R | Right hand: 2 crosses over the thumb to D♭ | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 87 | A | – | "D♭ major" | bar has A♭, C, G♭, E♭, B♭ = A♭ minor; no D♭ or F | general |
| 90 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 92 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 94 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 96 | B | – | "D♭ major" | first half A♭, C, E♭ = A♭; D, B, F follow; only D♭ named | general |
| 98 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 100 | G | R | F/3 D♭/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 102 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 106 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 108 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 110 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 112 | B | – | "D♭ major" | first half A♭, C, E♭ = A♭; D, B, F follow; only D♭ named | general |
| 114 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 116 | G | R | F/3 D♭/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 118 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 123 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 127 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 131 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 132 | G | R | F/3 D♭/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 134 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 139 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 143 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 147 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |
| 148 | G | R | F/3 D♭/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 150 | C | – | "D♭ major" | B♭ with D♭ F A♭ = B♭ minor 7 / D♭6 | general |

### Simplified Moonlight Sonata (31)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 4 | A | – | "E♭ major" (borrowed) | bar has A, C♯, E, G, D, F = A7; E♭ is bar 3's second chord | general |
| 5 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 5 | D | L | D/1 → D/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 6 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 6 | D | R | A/1 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 6 | E | R | Right hand: 5 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 7 | E | R | Right hand: 2 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 11 | C | – | "C diminished" | both hands: A♭, C, E♭, G♭ = A♭ diminished 7; named from left hand C E♭ G♭ | general |
| 11 | F | L | "Move left hand 3 white keys to the left/right" (3 announced, more unannounced) | left hand repeats E♭/4 G♭/2 C/1 in one position; drawn thumb drifts G↔C | general |
| 13 | E | R | Right hand: 2 crosses over the thumb to G | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 15 | I | – | "C minor, then C major" with numeral "VII" | VII is C major, the second chord; role says "Borrowed", about the first | general |
| 19 | D | R | C/2 → C/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 20 | B | – | "G minor" | first half is C, D, F♯ = D7; only the second half (G minor) is named | general |
| 21 | I | – | "A♭ major, then C♯ diminished" with numeral "vii°" | vii° is the second chord | general |
| 24 | C | – | "F♯ diminished" | melody D over F♯ A C = D7; named from left hand | general |
| 26 | A | – | "G minor" | bar has E, G, A (no B♭ or D); carries bar 25's G minor | general |
| 32 | A | – | "D minor" | bar has A, C♯, E, G, B♭ = A7 with B♭ neighbour; no D or F | general |
| 34 | A | – | "D minor" | bar has A, B, D, F, G♯; G♯ is not in D minor, and the bar reads as G♯ diminished 7 / B half-diminished; carries bar 33 | general |
| 40 | B | – | "B♭ major" | first half is A, C♯, G, B♭ = A7; only B♭ is named | general |
| 43 | C | – | "C♯ diminished" | melody A over C♯ E G = A7; named from left hand | general |
| 43 | D | R | A/5 → A/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 44 | E | R | Right hand: 2 crosses over the thumb to A | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 47 | C | – | "E diminished" | melody C over E G B♭ = C7; named from left hand | general |
| 50 | I | – | "E♭ major, then C♯ diminished" with numeral "vii°" | vii° is the second chord | general |
| 55 | I | – | "D major, then G minor" with numeral "iv" | iv is G minor, the second chord | general |
| 56 | D | R | C/1 → C/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 56 | E | R | Right hand: 4 crosses over the thumb to C | the same key is replayed with another finger; nothing crosses over the thumb | general |
| 57 | A | – | "E diminished" | bar has D, F, A, B♭, E, G, C♯; several chords, none is E diminished throughout; carries bar 56 | general |
| 59 | D | R | A/2 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 63 | A | – | "D minor" | bar has A, C♯, E, G, B♭ = A7 with B♭ neighbour; no D or F | general |
| 65 | A | – | "D minor" | bar has A, C♯, E, G, B♭ = A7 with B♭ neighbour; no D or F | general |

### Für Elise (complete) (18)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 3 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 7 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 12 | D | L | E/1 → E/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 13 | D | R | E/5 → E/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 17 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 21 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 40 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 44 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 49 | D | L | E/1 → E/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 50 | D | R | E/5 → E/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 54 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 58 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 84 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 88 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 93 | D | L | E/1 → E/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 94 | D | R | E/5 → E/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 98 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then same E with 2, then G♯/1; finger change on E, hand stays | general |
| 102 | F | L | "Move left hand to the right: thumb (1) on G♯, 2 on E" | same E, finger 5 then 2 | general |

### The Entertainer (14)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 91 | A | – | "D minor seventh" | bar has E, A♭, B, D, C; no F or A | general |
| 98 | A | – | "G minor" | bar has A, C, F, E, D, D♭, A♭, B; not G minor | general |
| 99 | G | R | B♭/3 G/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 107 | A | – | "D minor seventh" | bar has E, A♭, B, D, C; no F or A | general |
| 114 | A | – | "G minor" | bar has A, C, F, E, D, D♭, A♭, B; not G minor | general |
| 115 | G | R | B♭/3 G/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 121 | A | – | "C major" | bar has F, D, A, C♯, E = D minor / A7 area; no C | general |
| 125 | A | – | "C major" | bar has G, B, D, F, A♯, C♯; no C or E | general |
| 129 | A | – | "C major" | bar has F, D, A, C♯, E = D minor / A7 area; no C | general |
| 133 | A | – | "C major" | bar has F, A, G♯, D, G, E, C; mixed, not C major as a bar | general |
| 137 | A | – | "C major" | bar has F, D, A, C♯, E = D minor / A7 area; no C | general |
| 141 | A | – | "C major" | bar has G, B, D, F, A♯, C♯; no C or E | general |
| 145 | A | – | "C major" | bar has F, D, A, C♯, E = D minor / A7 area; no C | general |
| 149 | A | – | "C major" | bar has F, A, G♯, D, G, E, C; mixed, not C major as a bar | general |

### Dust and Diesel (12)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 1 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 2 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 3 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 4 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 5 | C | – | "F major" | right hand adds E♭ = F7 (blues) | general |
| 6 | C | – | "F major" | right hand adds E♭ = F7 (blues) | general |
| 7 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 8 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 9 | C | – | "G major" | right hand adds F = G7 (blues) | general |
| 10 | C | – | "F major" | right hand adds E♭ = F7 (blues) | general |
| 11 | C | – | "C major" | right hand adds B♭ = C7 (blues) | general |
| 12 | C | – | "G major" | right hand adds F = G7 (blues) | general |

### Arabesque (7)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 6 | D | R | A/5 → A/1 (previous bar ends A/5) | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 10 | A | – | "G dominant seventh" | bar has only C and E = C major | general |
| 16 | A | – | "A major" | bar has D, E, F, G, A; no C♯ | general |
| 17 | A | – | "A major" | bar has F, D, E, C, B, D♯, A; chromatic, not A major | general |
| 18 | A | – | "A major" | bar has E, G♯, D, C, B; not A major | general |
| 22 | D | R | A/5 → A/1 (previous bar ends A/5) | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 28 | D | R | A/5 → A/1 (previous bar ends A/5) | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |

### Solace (7)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 4 | D | L | E/5 → E/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 128 | G | R | C/4 A/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 131 | G | L | C/4 C/2 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 131 | H | L | "Left hand: thumb (1) passes under to C" | C is printed 4 and 2, not thumb | general |
| 144 | G | R | C/4 A/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 147 | G | L | C/4 C/2 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 147 | H | L | "Left hand: thumb (1) passes under to C" | C is printed 4 and 2, not thumb | general |

### Clair de Lune (6)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 27 | G | R | E/3 D♭/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 31 | G | R | A♭/4 F/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 39 | G | R | C♯/4 C♯/5 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 40 | G | R | E/3 C♯/4 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 47 | G | R | C/3 B♭/4 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 48 | D | R | E♭/5 → E♭/1 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |

### Old French Song (6)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 7 | A | – | "E♭ major seventh" | bar has G♭, C, A, D, G; no E♭ or B♭ | general |
| 15 | A | – | "E♭ major seventh" | bar has G♭, C, A, D, G; no E♭ or B♭ | general |
| 18 | C | – | "C minor" | right hand B♭ = C minor 7 | general |
| 20 | A | – | "C minor" | bar has D, A, C, G♭; no E♭ or G | general |
| 24 | A | – | "G minor" | bar has D, G♭, A; no G or B♭ | general |
| 24 | F | L | "Move left hand 2 white keys to the left: thumb (1) on E, 2 on D" | D/2 follows D/2 in the same position; drawn thumb drifts | general |

### Boogie bass on C, F, G, C (lesson P5) (4)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 1 | B | – | "A minor seventh" (vi7) | lesson title says boogie on C; bar is C, E, G, A, B♭ = C7 (with 6th); only C E G A is named | general |
| 2 | B | – | "D minor seventh" (ii7) | bar is F, A, C, D, E♭ = F7; only part named | general |
| 3 | B | – | "E minor seventh" (iii7) | bar is G, B, D, E, F = G7; only part named | general |
| 4 | B | – | "A minor seventh" (vi7) | lesson title says boogie on C; bar is C, E, G, A, B♭ = C7 (with 6th); only C E G A is named | general |

### Morning Prayer (4)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 7 | G | R | G/3 E/5 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 17 | G | L | G/3 D♯/2 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 19 | G | L | G/3 D♯/2 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 20 | H | L | "Move left hand 2 white keys to the left: thumb (1) on B, 3 on G" | the note it starts on is printed C/2 | general |

### Rooftop Strut (4)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 5 | D | L | A/2 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 11 | D | L | A/2 → A/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 15 | D | L | B/2 → B/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 16 | A | – | "B dominant seventh" | bar has E, G, D = E minor; no B | general |

### Träumerei (4)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 2 | G | R | F/3 F/5 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 10 | H | L | "Move left hand 4 white keys to the right: thumb (1) on D, 5 on the D below" | cue names finger 3 for the start note, printed G♭/4 | general |
| 11 | G | R | D/2 B♭/3 | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |
| 18 | G | R | F/4 F/5 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |

### March of the Wooden Soldiers (3)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 15 | A | – | "D major" | bar has E, C♯, B, D, A, G♯ = C♯ minor / E; no F♯ | general |
| 16 | A | – | "D major" | bar has only A | general |
| 24 | A | – | "F♯ minor" | bar has E, G♯, D, C♯, B; no F♯ or A | general |

### Moonlight Sonata (opening) (3)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 4 | A | – | "B♭ major" | bar has E, G♯, B, D, A, C = E7; carries bar 3 | general |
| 6 | A | – | "A minor" | bar has E, B, D = E minor; carries bar 5 | general |
| 10 | A | – | "C major" | bar has D, A, B, E, F; no C or G | general |

### Prelude in E minor (opening) (3)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 3 | A | – | "E minor" | label on bar 2 itself is E minor but bar 2 is F♯, A, C, E (F♯ half-diminished); bar 3 has F, A, D♯ = diminished; carries it | general |
| 4 | A | – | "E minor" | bar has E, G♯, D, then G, C♯, B♭ = diminished sevenths; carries bar 2 | general |
| 10 | B | – | "A minor" | first half is C, E, B = C major; only A minor is named | general |

### Rondo alla Turca (Turkish March) (3)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 43 | D | R | E/2 → E/5 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 47 | D | R | E/1 → E/4 | same key replayed with a finger 3+ away; printed fingering in the song file | song-specific |
| 47 | E | R | Right hand: 4 crosses over the thumb to E | the same key is replayed with another finger; nothing crosses over the thumb | general |

### Cypress Porch Shuffle (2)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 12 | C | – | "A major" | right hand G = A7 | general |
| 15 | C | – | "A major" | right hand G = A7 | general |

### Für Elise (theme) (2)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 3 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then E/2; hand stays | general |
| 7 | F | L | "Move left hand to the right: thumb (1) on G♯, 5 on A" | E/5 then E/2; hand stays | general |

### Steel Horizon (2)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 6 | A | – | "E minor seventh" | bar has C, G, E, D, B = C major with D neighbour | general |
| 8 | A | – | "D dominant seventh" | bar has E, B, D = E minor; no D7 tones C, F♯, A | general |

### The Swan (Le Cygne) (2)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 4 | F | L | "Move left hand 1 white key to the left: thumb (1) on G, 5 on the G below" | G/5 as in bar 3; drawn thumb moves A→G while thumb does not play | general |
| 8 | F | L | "Move left hand 1 white key to the left: thumb (1) on G, 5 on the G below" | G/5 as in bar 3; drawn thumb moves A→G while thumb does not play | general |

### Cold Iron Signal (1)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 12 | A | – | "C major" | bar has D, F, A, E = D minor; carries bar 11 | general |

### Glückes genug (1)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 20 | G | L | F/5 F/3 (octave) | printed chord fingering is wider than the practical span in FingeringRules table; drawn hand leaves one note out | song-specific |

### Late Bus Swing (1)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 11 | C | – | "F major" | right hand E♭ = F7 | general |

### Penny Rag (1)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 8 | A | – | "D dominant seventh" | bar has G, B, F = G7 (no D) | general |

### Tidewater Lantern (1)

| Bar | Cause | Hand | Label or cue | Why wrong | Class |
|---|---|---|---|---|---|
| 15 | A | – | "G major" | bar has A, E, B, F♯ = B minor / F♯; no G or D | general |
## 3. Notes on the causes

- **A, carried labels (57 bars, 14 songs).** A bar with no label of its own shows the last chord named. Bars go unlabelled when they have 5 or more different notes, or when no single chord fits. Most carried labels that still fit (passing notes over the same harmony) were dropped, for example Simplified Moonlight 36–38, Lamplight Waltz 16, March of the Wooden Soldiers 6, 14 and 38, Old French Song 9 and 25, and Easy Winners 52, 126 and 142. Prelude in E minor bar 2 is counted with bar 3: bar 2 itself is labelled "E minor", but its notes are F♯, A, C and E.
- **B, half-bar labels (9 bars).** Second-half labels that fit the whole bar were dropped (Moonlight 35; Arabesque 11–15; Cold Iron Signal 9, 11 and 13; March of the Wooden Soldiers; Swan Lake 14 and 19; Easy Winners 45, 61 and 68). The lesson boogie bass is labelled from its first half only: C E G A is read as A minor 7, while the B♭ makes it C7, and the lesson title says "on C, F, G".
- **C, left hand only (43 bars).** Kept only where the right-hand note is a chord tone that changes the chord: sevenths in the blues songs, the D♭ bars in Easy Winners, and the diminished chords in Moonlight. Cases where the added note is a melody or passing note were dropped. Two low-confidence cases were left out: Auld Lang Syne 8 and When the Saints 8.
- **D, same key with a big finger change (43 bars, 9 songs).** These are printed fingerings in the song files, so they are song-specific. The 5-then-1 pattern the owner saw is there: Simplified Moonlight 5, 6 and 43 (right hand A/5 → A/1), Habanera 31, 39, 47 and 55 (A/5 → A/1) and 35 (B/5 → B/1), Arabesque 6, 22 and 28 (A/5 at the end of one bar, A/1 at the start of the next), Für Elise complete 13, 50 and 94 (E/5 → E/1), Easy Winners 49 and 65 (B/5 → B/1), and Solace 4 (left hand E/5 → E/1). Many of them set up the next phrase. docs/FINGERING.md allows a planned finger change on a repeated note from level 4, and every song here is level 4 or higher, so these break no rule in that document. They can still look wrong on screen, especially where the app calls them a crossover (cause E).
- **E, same-key crossover (19 cues, 4 songs).** `near` accepts a distance of 0, so a repeated key counts as a step past the thumb.
- **F, move while the hand stays (23 bars, 6 songs).** Places take their thumb from the drawn hand. When the thumb is not playing, the drawn thumb can drift, and each drift becomes a "move" cue. Other detectors for this were noisy (427 back-and-forth hits, mostly real returns such as stride and habanera bass), so only bars checked by hand are counted. Possible further cases, not counted: Rondo alla Turca 53 left hand, Lullaby 9 and 13 left hand, Gnossienne 28 left hand, and Cypress Porch Shuffle 3, 7 and 15 left hand.
- **G, wide chords (22 bars, 7 songs).** Printed chord fingerings wider than the practical span in the FingeringRules table, mostly octaves or ninths on fingers 3–5 or 2–4. In each of these the drawn hand leaves one of the chord notes out. Unfingered chords wider than an octave (Clair de Lune, Rondo alla Turca, Solace) are also drawn with notes missing; these are not counted because they carry no finger numbers.
- **H, cue finger differs from the printed finger (4 bars).**
- **I, Roman numeral (4 bars, Simplified Moonlight only).** The other two-chord bars checked show the first chord's numeral or both numerals.

## 4. Fine everywhere

- No chord-internal finger crossing: no chord has a higher finger on a lower key.
- No chord puts the same finger on two keys at once.
- Chord fingering tips ("… chord X Y Z: fingers …") never contradict printed finger numbers. They only appear on chords with no printed fingering.
- No cue names a key that the hand never plays in the song. The position key named after the thumb ("5 on the A above") is a landmark for the hand position, not a note to play.
- Jump tips ("jump between bass and chord (thumb (1) on …)") name a drawn thumb position that matches the drawn hand.
- Lesson patterns other than the boogie bass (block, broken, waltz, Alberti and stride bass) showed no wrong cues. The stride bass gives many move cues, but they match its jumps between bass and chord.
- 44 of the 71 items had no confirmed finding: Amazing Grace; Auld Lang Syne; Toccata in D minor (opening); Lullaby; Canon in D; Count of Five; Ember Hymn; First Spark; Foundation Fire; Rhapsody in Blue (love theme); Gravel Road; Greensleeves; In the Hall of the Mountain King; Gymnopédie No. 1; Hatikvah; Mars; Iron Hooves; Lamplight Waltz; Maple Leaf Rag; Minuet in G (both); Musette in D; Neon Pinwheel Boogie; Night Drive; October Steps; Ode to Joy; Piston Row; Prelude in C; Rusted Weathervane Blues; Gnossienne No. 1; Of Foreign Lands and Peoples; Swan Lake; Uneven Ground; Velvet Hour; When the Saints; and 9 of the 10 lesson patterns. 27 items show only "Key of …" because fewer than 75% of their bars can be named (Models.swift:220), so label faults cannot show there.

## 5. Fix plan (not applied)

| Step | Change | Size |
|---|---|---|
| 1 | E: in HandPlaces.swift:383, require the keys to differ (`!= 0`) before calling a change a crossover or thumb-under; describe a finger change on the same key as "change finger on X" or say nothing | small |
| 2 | A: when a bar has no label, show no chord name (or "—") instead of the previous chord; or label bars with 5+ notes by their best-fitting chord | small to medium |
| 3 | B: name every chord that starts in the bar, including one found only in the first half | small |
| 4 | C: try both hands together before the left hand alone when the right hand adds a chord tone (sevenths) | small to medium |
| 5 | F: start a new place only when the fingered notes no longer fit the current position, not when the drawn thumb moves | medium |
| 6 | H: name the printed finger of the note the place starts on | small |
| 7 | I: take the role from the chord the numeral names, or show one numeral per chord | small |
| 8 | D and G: review the printed fingerings in the song files (same-key changes, wide chords); optionally show a "change finger" hint instead of leaving the numbers unexplained | data review, per song |

Overall: medium. Steps 1–4, 6 and 7 are small logic changes in four files; step 5 is the only medium change; step 8 is a review of song data.

## 6. Questions for the owner at the piano

1. Same key, 5 then 1 (Moonlight 5–6, Habanera 31, Arabesque 6, Für Elise 13): does the printed change of finger feel intended, or should the same finger be kept?
2. In the blues songs (Dust and Diesel), should the hint say "C7" rather than "C major"?
3. Easy Winners D♭ bars with B♭: is "D♭ major" acceptable, or should it say D♭6 / B♭ minor 7?
4. Wide chords (Clair de Lune 39, Träumerei 2 and 18, Glückes genug 20): are the printed octave fingerings (for example 4 and 5) the ones wanted?
5. When a bar has no chord that fits, is no chord name better than the previous bar's name?
