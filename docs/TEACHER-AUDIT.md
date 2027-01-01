# Teacher-style review of the fingerings and the advice

**This is not a sign-off.** No piano teacher has sat with these pieces. The review was done automatically, following the checks a teacher would use for an adult advanced beginner: five-finger positions, thumb turns, finger substitutions, stretches, where the hand has to move, and whether the words in the lessons match what the hand is being asked to do. Nothing in the app was marked checked. No song shows a checked badge. Every piece is still a draft.

Finger 1 means the thumb. In the right hand the thumb is the lowest of the five fingers. In the left hand the thumb is the highest.

**6 December 2026:** the finger numbers are now worked out from a published fingering model (Parncutt et al. 1997) with rules for each level. Every hand-made correction was removed, so every number below comes from the rules alone. `docs/FINGERING.md` has the rules, the sources, the tests and what differs from the owner's research guide. The song notes below were checked against the new numbers.

The draft fingering gives no fingers for chords. Since 9 December the music shows chord fingers on every chord the score leaves unfingered, the same ones the drawn hand (Hand guide, Full) and the hint box use, from the same span table as the single notes (`docs/FINGERING.md`). C major is 1 3 5 in the right hand and 5 3 1 in the left. The first inversion is 1 2 5 and 5 3 1, the second 1 3 5 and 5 2 1. The drawn hand shows those fingers fainter, because the score doesn't give them. "Move your hand" still follows only the draft's finger numbers on single notes.

## Which hand plays each note

An automated check (`HandAuditTests`) looks at every song, every moment: no hand strikes more than five keys at once, no hand strikes keys more than a tenth plus a step apart at once, and the right hand is never below the left. All songs pass except three places, which are written that way in the typeset editions and were left as they are:

- **Clair de Lune, bar 17:** the left hand strikes E♭1, E♭2 and B♭2 together (an octave and a fifth). Open: probably rolled, or the B♭ taken by the right hand. A teacher should say which.
- **Clair de Lune, bars 26 and 64–67:** the hands overlap.
- **Träumerei:** the right hand's F3 is below the left hand's A3 in bars 1, 5, 9, 17, 21 (and A♯3 under D4 in bar 13). That is how the edition's staves split the inner voice.

Held notes are not part of the hard rule. Bass notes held under the pedal (Clair de Lune, Gymnopédie) and a few right-hand spots in The Entertainer (bars 86, 94, 102, 110, counted with the repeats written out) are wider than a hand only if the held note is still pressed with a finger. With the pedal down, the hand is free to move.

The Gymnopédie opening was reported as "four spread notes in the right hand". The data is right: the bass and the three-note chords are both left hand. The screen made it look wrong, because every expected key had the same blue dot and the drawn hand stayed on the bass. Now each dot has its hand's colour and letter, and the drawn left hand moves up to the chord.

## What changed for every song

The program that suggests finger numbers was preferring a different finger on every repeated note, and it was happy to slide the whole hand sideways for a single step. That is a bad habit for this library. It now:

- keeps the same finger when a note is repeated, unless a later note makes a change worth it
- tries to stay in one five-key place
- uses the next finger for a step, instead of skipping two fingers
- still allows a normal thumb-under, and a real leap

"Move your hand" now appears on the note *before* the move, and again when the new note arrives. In Wait for me, that is while you are still on the previous note. In time, it is during the previous note, so there is a moment to move. A one-key reach inside a broken chord is not called a move. A thumb passing under to the next key is not called a move either. The dashed box still follows the finger number exactly: right-hand thumb on the low end of the box, left-hand thumb on the high end. A test checks that for every fingered note of every song.

The lesson on scales no longer calls a thumb-under "moving your hand". The practice screen uses those words only for picking the hand up and putting it down in a new place. F major now says the thumb stays off B♭, not that it cannot play a black key. B♭ major left hand is described as starting on finger 3 and ending the octave on finger 2, which is the fingering the scale page now shows. The legato lesson now also explains staccato: a small gap, made by releasing sooner, not by hitting harder, and it points at the Minuet in G.

Left-hand B♭, E♭ and A♭ major scales used to end the octave on finger 3. The usual manual ends those on finger 2, so the same finger is not asked to start the scale and finish it. That is corrected. C, G, D, A, E, B and F were already the usual fingerings, in both hands.

## Notes held in one voice while another voice plays

Added 11 December 2026, automated. Where a converted piece has two voices on one staff, the draft fingers each voice on its own. Notes the two voices strike *together* already lose their printed fingers (`docs/FINGERING.md`, 9 December). Notes that one voice *holds* while the other voice strikes were not checked until then. A script compared them: in the places below, the held note and the new note have fingers that cannot both be down at once (the same finger, or fingers in the wrong order for the hand). Counted again on 24 December 2026, after the draft learned to finger the voices of a hand together (`docs/FINGERING.md`, "Held keys"):

| Piece | Bars (of) | Right hand | Left hand |
|---|---|---|---|
| Clair de Lune | 72 | 34 → 8 | 48 → 18 |
| Glückes genug | 25 | 25 → 24 | 2 → 0 |
| Gymnopédie No. 1 | 12 | 0 | 12 → 12 |
| Maple Leaf Rag | 144 | 0 | 3 → 0 |
| Minuet in G (complete) | 32 | 0 | 3 → 0 |
| Morning Prayer | 24 | 6 → 0 | 2 → 0 |
| Old French Song | 33 | 1 → 0 | 6 → 0 |
| Solace | 148 | 17 → 2 | 98 → 47 |
| The Easy Winners | 152 | 22 → 12 | 0 |
| The Entertainer | 152 | 10 → 8 | 2 → 2 |
| Träumerei | 25 | 20 → 15 | 14 → 9 |

(Träumerei's left hand was first counted as 13.) Nearly all that is left has a chord in it: the app fingers a chord by itself, without looking at a key another voice holds. The numbers written on the lines clash in two places only, bars 2 and 18 of Träumerei (B♭2 rolled over a low F2 that the pedal holds, both on 5).

Many of these are fine at the piano: the note is held by the pedal (Gymnopédie's bass, above), or a player lets the held note go a little early, or changes finger on it silently. Others need a different finger on one of the two notes. A script cannot tell which. Open question 9 below.

24 December 2026: notes struck together in two voices now have numbers again, chosen for the chord and the line at once (`docs/FINGERING.md`, "The single-note generator"), and the voices of a hand mind the keys the others hold. Question 9 has the count by pairs. `HeldKeysTests` fails if a song gets more of them.

## Each song

### Ode to Joy

Checked both hands. The left hand is chords: the drawn hand suggests 5 3 1 for C E G and for B D G. The right hand is the usual five-finger position with the thumb on C: 3 3 4 5, 5 4 3 2, 1 1 2 3, and the same again. Repeated notes keep one finger. The only real move is the leap down to G below middle C, on a long note, which is a sensible place. The hand comes back to finger 3 on E. The dashed box for the main tune is C to G.

### When the Saints Go Marching In

Right hand stays in one place for the whole tune: thumb on C, E with 3, F with 4, G with 5. No "Move your hand". Left hand is chords.

### Amazing Grace

Right hand, first phrase: D with the thumb, G with 3, B with 5, A with 4, E with 2. The second phrase starts on the same notes with G on 2 and B on 4, so that A (finger 2) and the high D (finger 5) fit in the hand. There is no hop and no fourth between fingers 4 and 5 (the old open question). Before the third phrase the thumb hops from G down to D, on a long note. Left hand is open fifths, with suggested fingers 5 1.

The first phrase cannot share those fingers: it dips to E, so it needs the five-finger shape D E G A B (1 2 3 4 5). The last phrase repeats the run-in of the second (G E D, D G B G B A) and keeps its fingers.

### Canon in D (theme)

Right hand descends 5 4 3 2 1 and the thumb turns, which is a normal scale fingering. Four moves, on the bigger leaps (up to the high F♯, and similar). Left hand walks the bass in half notes. The leap from G up to D uses the thumb on the upper note, which is correct for the left hand. The right hand's step B down to A is now 2 then 1, with no cross. The crosses that remain are the usual finger 3 or 2 crossing over the thumb on the way down.

### Auld Lang Syne

Right hand is a dotted tune over a wide span, so it changes place about ten times, usually at the leaps. Left hand broken chords are fingered note by note. The shapes are playable (fifth-finger or thumb on the bass note, the chord tones under 3, 2 and 1). Not compared with a published arrangement, because this piano part was written for the app.

### Brahms Lullaby

Right hand has to move, which matches the song page: the left hand jumps and the tune sings. The left-hand bass notes (the single notes, not the chords) take finger 5, and the chords above them take the other fingers. The chords above them have no fingers. Pedal is marked once per bar, which matches the lesson.

### Greensleeves

Right hand opening is a five-finger shape on A: A C D E F as 1 2 3 4 5, then it steps down. Later the tune goes up to the high G. The G is finger 5, after a move from the thumb on A, instead of the old wide reach between fingers 1 and 4. Left hand is chords.

### Minuet in G

The opening right hand is the standard fingering printed in student editions of this minuet: D with 5, then G A B C D as 1 2 3 4 5. The same fingering comes back for the repeat. The left hand is a real tune, not chords. It walks 3 2 1 2 3 4 as the line rises and falls, and the last two notes are finger 2 on G and finger 5 on the low G. That matches "two independent lines".

The quarter notes are meant to be lightly detached and the eighths smooth. The lesson on legato now says so. The app's touch for this piece is "mixed", and the score has no slur marks, so the app does not grade those joins. Open: whether to mark the quarters staccato in the score so a later check could see the gap. Not done here, because that would change what is graded, not only the advice.

### Prelude in C (opening)

This is a shortened arrangement, not a fingered edition of the WTC prelude. The right hand's three-note groups are the usual broken-chord fingers: 1 3 5, also for G D F. The same group keeps the same fingers each time it repeats. The left hand's pairs are 5–1, 4–2 or 3–1, thumb toward the top note. A one-key difference in the dashed box is not announced as a move, so a 1–3–5 chord does not say "Move your hand" on every note. The box still follows the finger.

### Für Elise (theme)

The right hand is 5 4 5 4 5 on the alternating E and D♯, then B with 2, D with 4, C with 3 and A with the thumb. The thumb stays off D♯. The return of the theme has the same fingers. An earlier version of this file said teaching editions print 2 1 on E and D♯. No source for that was found, and it puts the thumb on the black key. Skoove's tutorial uses 4 3 on E and D♯ with the thumb on A.

The left hand is 5 2 1 on A E A and 5 2 1 on E E G♯. The E to E is an octave between fingers 5 and 2, too wide to hold, so the hand travels. At level 5 the thumb may take G♯.

Open: 4 3 or 5 4 on E and D♯; and 5 3 2 on E E G♯, which keeps the thumb off G♯.

### Gymnopédie No. 1 (opening)

Right-hand melody is short and slow. One move. The left-hand bass notes G and D take finger 5, and the hand moves up to the chord on the second beat. (The draft used to play them with the thumb and finger 3, with the hand stretched out below the bass.) The chords in the upper left hand have no fingers. Pedal once per bass note matches the pedal lesson. Satie editions differ on the exact fingers for the melody. Not replaced with one edition's numbers.

### Morning Prayer, Old French Song, March of the Wooden Soldiers

These are converted from the Mutopia scores (Schirmer 1904 for the Tchaikovsky). Most of Morning Prayer is chords, which stay unfingered, so a lot of the hand shape is not shown. Single notes were given the new draft. Old French Song and the March have more single notes, in both hands, and the draft was regenerated with them.

Not compared bar by bar with a printed fingered edition. Open: a person with the Schirmer album open should look at the single-note lines, especially anywhere the thumb sits on a black key. The pitches were already checked against the edition's MIDI. The fingers were not taken from that edition.

### Träumerei

Converted from the Mutopia score. The draft prefers one finger on a repeated note. Clara Schumann's edition and modern urtext fingerings often change finger on those repeated melody notes, so the hand can creep. That is a real difference of approach, not a wrong note. Open: whether an advanced beginner is better with the simple repeated finger (what is in the app) or with the edition's substitutions. The wide leaps in the left hand are moves, not chords you hold. A few of them are more than an octave. They match the jumps in the piece. A person should confirm none of them ask the hand to twist rather than travel.

### The Entertainer

Converted, with the repeats written out, so bar numbers do not match Joplin's sheet. Single notes are drafted. Chords, which are most of the left hand, have no fingers. Open: Joplin's own print and later teaching editions finger the opening right hand in more than one way. Not copied from either. The syncopation matters more than the finger, as long as the hand is not twisted. Nothing in the draft looked like a finger 5 under the thumb in the opening.

### Rondo alla Turca (Turkish March)

Converted, grace notes left out, tempo set for learning. The running sixteenths are drafted as scale passages with thumb turns, which is the right kind of fingering, but it was not lined up against a particular Mozart edition (Henle, Peters, or the Associated Board). Open: those editions disagree in places, especially where a pattern can start on 1 or on 2. The app's copy is the program's draft. A few spots still put the thumb on a black key or use the same finger for a small leap. Listed as judgement, not changed, because fixing one note in a long run changes the next thumb-under.

### Clair de Lune

Converted. Debussy's own fingerings in the first edition are detailed and often share a figure between the hands. This file does not use those fingerings. The draft is playable as a set of moves and reaches, and it is not a substitute for the Durand fingering. Open, and the important one for this piece: do not learn the finger numbers here as if they were Debussy's. A person with a fingered edition should treat every number in this piece as a suggestion.

### Piston Row

Left hand is the same note eight times. Each bar keeps one finger, and the finger walks with the bass (4 on D, 3 on E, 2 on F♯) so the hand does not have to pick up. Right hand is the tune over that, with moves where the tune jumps. Both hands have finger numbers. This is the pattern the other single-note rock basses follow.

### Ember Hymn

Slow broken chords in the left hand, each note fingered, mostly 5 3 1 with the thumb on the top of the chord. The old spots that repeated a finger across a fourth are gone. The right hand is a long melody and changes place often, which fits a level 2 ballad that still covers more than five keys.

### Gravel Road

Right hand melody over left-hand fifths. The fifths are chords, so they have no fingers and no dashed box. The right hand is drafted, with moves at the jumps. No twist that had to be patched.

### Foundation Fire

Right hand only for fingers (the left hand is a pedal-tone chord pattern). The tune moves, and the moves are announced. Nothing was overridden. Open: it changes place often for level 3. A person might park the hand in two riff positions instead.

### Dust and Diesel

12/8, right-hand tune with the flat seventh, left hand chords. The blues notes put a longer finger on the black keys. The thumb no longer lands on a black key.

### Iron Hooves

Both hands are single notes, so both are fingered. The left hand is the gallop on one note at a time and keeps a finger. The right hand's old fourth between fingers 3 and 4 is gone: the right hand stays within comfortable spans.

### Uneven Ground

Level 6, 7/8. Both hands are fingered riffs and both change place a lot, including same-finger hops of a third. That suits a riff that does not stay in one position. Open: whether any of those hops should be a thumb turn instead. Not guessed.

## Each song, added 11 December 2026

Automated, like the rest of this file: the hand positions, moves and chord fingers come from `pianotool positions <song-id>`, the finger numbers from the songs as the app exports them (`pianotool export-xml`), and the stretch check uses the comfortable spans of the span table (Parncutt et al.'s Table A, `docs/FINGERING.md`). Bar numbers are the app's. Nothing was changed. No teacher has looked at any of this.

The fingers of eleven converted pieces changed on 24 December 2026 (`docs/FINGERING.md` lists them). Their paragraphs below were corrected where they talk of held keys, but not counted again: their counts of moves, thumbs and crossings are from 11 December. `pianotool positions` gives today's.

### Beginner classics

#### Of Foreign Lands and Peoples (theme)

Right hand: B with the thumb and the high G with 5, a minor sixth inside one hand, so the jump from B to G needs no move. The dotted descent F♯ E D B then follows as 4 3 2 1, which sets it up without a change of place. No moves are announced in either hand. Left hand: single long bass notes; one step from D (3) to F♯ (2) in bar 4 is a major third between neighbouring fingers, a little wider than comfortable for a slow line. Open: is that comfortable enough, or should F♯ take the thumb?

#### In the Hall of the Mountain King (theme)

Right hand: the rising line B C♯ D E F♯ is 1 2 3 4 5, the chromatic E♯ takes 4 and the thumb goes on C (a white key). When the line goes on up to the high B, the thumb passes under to D after finger 2 (twice), so the hand reaches B with 5. Two right-hand moves, four in the left. The bass is single notes, held long (B with the thumb, F♯ 2, E 3), which works as single notes. No chords. Open: the thumb-under after C♯ in the second statement, or a move at the bar line instead.

#### Mars, the Bringer of War (opening)

Left hand: one low G, 128 times, all with finger 3, in the five-beat rhythm. Right hand: a short slow line with three moves and one place where finger 3 crosses over the thumb to D♭. Open: the app keeps one finger on a repeated note. For a fast triplet on one key, many teachers change fingers (3 2 1). Which should an advanced beginner learn here?

#### Prelude in E minor (opening)

Right hand: the melody's B and C sit on 4 and 5 throughout, after a pickup B3 to B4 on 1 and 4 (an octave, at the edge of comfortable). Five moves, at the pickup and in bars 9 to 13 where the line climbs. Left hand: only chords, fingered 5 3 1 almost everywhere (one 5 4 1, one 5 2 1). The widest is a major seventh. Open: Chopin's slowly sliding chords are usually played with finger changes for a legato top line; the app's chord fingers do not plan that. A teacher should say whether 5 3 1 on every chord is a fair start.

### Rock originals

#### First Spark

Level 1. Right hand stays in the C five-finger place in bars 1 to 8 and 13 to 16. In bars 9 to 12 the draft shifts the thumb up to D (G with 4, E with 2) and back to C in bar 13. Every note of bars 9 to 12 fits the C place too (G 5, F 4, E 3, D 2). The app does not call a one-key shift a move, so this shift is silent. Left hand: the open fifth C G with 5 1, single G with the thumb and F with 2. Open: at level 1, keep the hand in C for the whole piece?

#### Night Drive

Right hand: an A minor five-finger shape (A C E on 1 3 5), one move and one thumb-under. Left hand: eighth-note fifths (A–E on 4 1, F–C on 5 1, C–G), a new place every bar: 16 moves in 16 bars, each at a bar line. In bar 3 the C takes 2, then 5 in the same pattern. Open: one fixed finger for the lower note of each fifth (5), so the hand learns one shape.

#### Tidewater Lantern

Right hand: a slow melody, two moves, one thumb-under. Left hand: only two-note chords, fifths and octaves on 5 1. Easy for level 2. Nothing to flag.

#### Cold Iron Signal

Right hand: one move, one thumb-under and one finger-2 crossing. One step from F to A between 2 and 3 (a major third) is slightly wide. Left hand: broken triads up and down (5 3 1 3), a new chord every bar: 23 moves, all at chord changes, which is how the riff works. Nothing twisted.

#### Cypress Porch Shuffle

Left hand: shuffle bass, a single bass note on 5 and a two-note chord above it (the hand bounces, every bass note on 5). Seven moves, at chord changes. Right hand: seven moves, one thumb-under; three small same-finger hops (a minor third, bars 12, 14, 15). Open: the same-finger hops of a third could be a finger change instead.

#### Neon Pinwheel Boogie

Left hand: the boogie pattern G–D, G–E, G–F, all on 5 1, no single notes. G to F is a minor seventh for 5 and 1. Right hand: seven moves, a minor third between 4 and 3 in bar 4. Open: on "Smaller" hand size, is the 5–1 seventh too wide to repeat for 12 bars at speed?

#### Rusted Weathervane Blues

Left hand: walking A C E G as 5 4 2 1, a minor seventh in one hand, comfortable. Seven moves. Right hand: two moves, one thumb-under, finger 3 crossing over the thumb once, the blue E♭ on 2. Nothing to flag.

#### Steel Horizon

Right hand: four moves, the thumb on F♯ once (bar 7). Left hand: an eighth-note pattern E B E B D B E B, where the draft gives B both 2 and 5, and E3 both 1 and 2, inside one bar; 38 moves in 16 bars. Steps from C to G between 4 and 2 (bars 2, 6, 14) are a fifth inside the hand. Open: one fixed shape per bar (for example 5 2 1 for E B E) would read more simply. Is the draft's changing fingering needed?

### Ragtime, jazz and funk originals

#### Penny Rag

Left hand: oom-pah. Each bass note on 5, then a two-note chord above it (3 1, 5 2); the hand bounces, eight moves at bass changes. Right hand: two moves, finger 2 crossing over the thumb to F♯ in bar 7. Nothing to flag for level 2.

#### Count of Five

Left hand: the bass note on 5 and a three-note chord on 5 3 1, the hand bouncing in 5/4. Right hand: six moves; one thumb-under to D in bar 3. In bar 11 the line F D B♭ falls in thirds on 4 3 2, wider than neighbouring fingers like. Open: bar 11 on 5 3 1 or 4 2 1 instead?

#### Lamplight Waltz

Left hand: waltz bass, each bass note on 5 and the chord on 3 2 1 (since 1 January 2027; 5 3 1 before). Low note and chord are one seventh chord within an octave, so the hand moves between the bars and not inside them. Right hand: two moves, one thumb-under, one finger-2 crossing to F♯, a major third between 3 and 2 in bar 14. Nothing twisted.

#### Late Bus Swing

Left hand: a walking bass up and down a broken seventh chord, F A C E♭ as 5 3 1 2: finger 2 crosses over the thumb to reach E♭, and the way down starts with 2 on E♭ after 5 on F, a minor seventh between 5 and 2, at the edge of the table's practical span (bars 2, 4, 6, 8). F to E♭ fits under 5 3 2 1 without crossing. Right hand: five moves, one thumb-under. Open: 5 3 2 1 (no crossing, the whole hand open) or the draft's 5 3 1 2?

#### October Steps

Left hand: four-note seventh chords, 5 3 2 1 or 5 4 2 1, widest a major seventh. Right hand: two moves, finger 2 or 3 crossing over the thumb five times, in the falling lines. Open: four-note left-hand chords at level 3, with a major seventh: the table allows it for an average hand, but "Smaller" hand size may not reach.

#### Velvet Hour

Like October Steps: four-note left-hand chords, 5 3 2 1 and 5 4 2 1. Right hand: two moves, one crossing. Two minor thirds between 3 and 4 (bars 5 and 14), wider than those fingers like; one same-finger hop of a minor third (bar 11). Open: bars 5 and 14 on 3 5 instead of 3 4?

#### Rooftop Strut

Right hand: short three-note stabs on 1 2 5 and 1 4 5. Left hand: the funk bass E E, E3, D, B, E, G: the octave from E2 to E3 is a move every bar (21 moves in 16 bars), and the thumb passes under to B after 2 in most bars. Bars 6 and 12 have 1 5 3 at the end since 1 January 2027, as the same notes do in bars 5 and 11 (4 3 1 before, with the thumb on C♯). A finger change on a repeated A and B (2 then 5) in bars 5, 11, 15. Open: the octave every bar as a move, or the octave shape 5–1 held open?

### Converted pieces

#### Minuet in G (complete)

The first half matches the shorter Minuet (above): D with 5, then G A B C D as 1 2 3 4 5. Right hand: eight moves, finger 2 over the thumb to F♯ five times, the thumb on F♯ once (bar 15). Left hand: 19 moves. In bars 25 and 26 the left hand has two voices; since 24 December 2026 the held B and the D over it are 3 and 2, the held C and the E over it 2 and 1 (before, one finger had both).

#### Arabesque

Right hand: the running figure A B C B A on 1 2 3 2 1 and the scale A to E on 1 2 3 4 5, ten moves, finger 3 or 2 crossing over the thumb in bars 17 and 18. Left hand: the broken chord A C E on 5 3 1 and short chords on 5 3 1, 5 2 1 and 3 1; the chromatic G♯ A B on 3 2 1. Two left-hand moves. Nothing twisted.

#### Für Elise (complete)

The left hand of the theme has the same fingers as *Für Elise (theme)* above (5 2 1, the thumb on G♯ in bars 3, 7, 17, 21 and each return). The right hand does not: here E D♯ E D♯ E is 3 2 3 2 3, B the thumb, D 3, C 2, A the thumb. The short version has 5 4 5 4 5, B 2, D 4, C 3. Both keep the thumb off D♯, but a student who learns one and then the other meets two fingerings of the same notes. Also in the complete piece:

- **Bars 77 to 79, the arpeggios:** A C E A C E is 1 2 1 2 3 5, the thumb passing under after finger 2 on a major third. The usual A minor arpeggio is 1 2 3, 1 2 3 5 (`docs/FINGERING.md`, "Arpeggio fingerings"). The app has no arpeggio table for songs.
- **Bars 80 to 82, the chromatic run down:** 2 3 2 1 3 2 1 2 1, 3 2 1 2 3 2 1 3 2. The usual chromatic fingering is 3 on the black keys and 1 on the white keys (2 where two white keys meet). The draft's has finger 3 crossing over 2 going down.
- **The left hand** reaches from B3 down to A2 between 1 and 5 in bars 11, 48 and 92 (a ninth), within the practical span but wider than comfortable.

Open: one fingering for the theme in both versions (open question 3 asks which), and the standard arpeggio and chromatic fingerings for bars 77 to 82?

#### Musette in D

Right hand: A G F♯ E D as 5 4 3 2 1, the usual start. The thumb on C♯ (bar 17) and on G♯ (bar 18) in the chromatic turn. Left hand: the octave-jumping bass. Most octaves are 5 1 or 1 5, but ten are 4–5 or 1–4, and the left hand has 70 moves in 28 bars. Open: one octave frame (5 1) held through the jumping bass, so the hand only moves when the octave changes?

#### Glückes genug

Two voices in the right hand in every bar, the melody imitated under itself. In 24 of the 25 bars a held note of the tune and a chord under it, or the reverse, have fingers that cannot both be down: the app fingers those chords by themselves. In bar 9 the left hand jumps a tenth with finger 5 on both notes (a move). The thumb is on a black key in bars 21 to 23 (right) and 5 and 13 (left). This piece needs a fingered edition or a teacher more than any other. Open question 9.

#### Maple Leaf Rag

Right hand: mostly broken octaves and chords, the octaves on 1 5, so the thumb is on a black key 55 times, nearly all the lower note of an octave, which is normal in rags. 43 moves, three same-finger hops of a fourth (bars 11, 27, 75). Left hand: almost all chords and octaves on 5 1; 27 moves. Open question 10 (the thumb on black keys).

#### The Easy Winners

Right hand: running lines in A♭ that follow the standard A♭ major scale fingering (C on 1, B♭ on 4, bars 2 and 3). The thumb starts on E♭ in bar 1 and lands on a black key 44 times; 130 moves in 152 bars (repeats written out). Several thirds between neighbouring fingers (bars 90 to 102), a sixth between 2 and 5 (bars 41, 57). In 12 bars two right-hand voices collide (table above; 22 before 24 December 2026). Left hand: stride bass on 5, bouncing to chords. Open: the thumb on E♭ at the start of a run, which the app allows from level 4.

#### Solace

Habanera bass. The left hand has two voices: a held bass and an upper line that starts on a single note and goes on in chords. Since 24 December 2026 the bass takes 5 or 4 and the note above it 1 to 3 (D3 5, G3 3 in bar 5); the chords after it, which the app fingers by themselves, still often put 5 on their lowest note while the bass is held. 47 of 148 bars, 98 before (table above). 227 left-hand moves. The right hand has 60 moves; in bar 85 C to A is a major sixth between the thumb and 2. Open: is the bass held by the hand or by the pedal? If by the hand, the chords need other fingers.

## The words in the lessons

Read as advice for someone with no teacher.

- Sitting, bench, shoulders, curved fingers, wrist level with the hand, and stopping if something hurts: sound advice. The app correctly says it cannot see any of this.
- "Play from the weight of the arm" is the right idea. It does not tell you to press with a collapsed wrist.
- Scales: C, G, D, A and E match the usual manuals in both hands. F major right hand 1 2 3 4, 1 2 3 4, left hand the usual 5 4 3 2 1, 3 2 1. B♭ major right hand starts on 2. B major left hand starts on 4. A minor uses the C major fingers. The wording now separates a thumb-under from "Move your hand".
- The left-hand ending of B♭, E♭ and A♭ was wrong (finger 3 on the octave). It is finger 2 now, which is what the usual manual prints, and the way down follows from that.
- Chords under the hand as 1 3 5, and inversions so the hand does not jump: good, and it matches the fact that the app does not grade which finger you used.
- Legato: release as the next key goes down. The measuring description matches the app. Staccato was missing and is there now.
- Balance: louder melody hand, and a negative number means the left hand covered a right-hand tune. The library's tunes are right-hand tunes, or neither hand (the Prelude). Open: the Minuet really has two tunes, and the lesson does not say what to do then. The app does not name a melody hand for that piece, so it will not scold you for balance there.
- Pedal: lift as the new chord sounds, then press again. That matches the Gymnopédie, the Lullaby and the Prelude, which ask for one change on the harmony. The lesson's warning about changing the pedal too early is right.
- Practice advice: short loops, hands separate, slow, stop after a good run, come back tomorrow. Matches the way the songs are stepped.

- New lesson "Choosing fingers" (p2.5): same notes same fingers, five-finger positions, long fingers on black keys, the thumb as pivot, move on the long note, move rather than stretch, the music first. Each rule is tied to a song the student plays. The inversions lesson (p3.2) now gives the left-hand fingers 5 3 1, 5 3 1, 5 2 1.

No lesson tells you to drop the wrist, lock the elbow, or practise through pain.

## Open questions, gathered

1. Clair de Lune, Träumerei, the Turkish March, The Entertainer, and the three Album for the Young pieces: put a printed edition's fingerings in, or keep this simpler draft? The draft is what is in the app. It is not those editions.
2. Repeated notes: one finger (easier, what the app does up to level 3) or a planned substitution (what many editions do in Träumerei and similar pieces)?
3. Für Elise: 4 3 or 5 4 on E and D♯; 5 2 1 or 5 3 2 on E E G♯.
4. Chord fingers: the left-hand first inversion is 5 3 1 in the app and 5 4 1 in the piano.org table; three seventh-chord inversions also differ (`docs/FINGERING.md`). Which should the drawn hand show?
5. Minuet: mark the detached quarters in the score, or leave that as words only?
6. Clair de Lune bar 17: a rolled chord, or the B♭ in the right hand? Until then the middle key, E♭2, has no number (question 11).
7. Hand size: the span table is for an average adult man's hand. Settings now offers "Smaller" (0.9 times the stretches) for chord fingers. Is 0.9 right, and should a smaller hand also get different printed finger numbers?

8. Songs added on 11 December (above): First Spark (keep the C place at level 1), Night Drive and Steel Horizon (one fixed left-hand shape), Mars (change fingers on the repeated G?), Late Bus Swing (5 3 2 1 or the crossing), Für Elise complete (the theme's fingers differ from the short version; standard arpeggio and chromatic fingers), Musette (an octave frame), Minuet complete bars 25–26.
9. Two voices in one hand (the table "Notes held in one voice while another voice plays"): Glückes genug, Solace, Clair de Lune and Träumerei most of all. Which finger should change on each collision, or should those numbers be left off?
    - Counted by pairs, ties joined, as if nothing were let go of (24 December 2026): keys one hand has down together whose numbers are too wide apart, crossed, or one finger on two keys. In the numbers written on the lines there were 555 (194 too wide, 217 crossed, 144 one finger): Clair de Lune 265, Solace 177, The Easy Winners 35, Träumerei 32, Morning Prayer 19, eight or fewer in five others. Now 167 (165 too wide, 2 one finger): Solace 77, Clair de Lune 75, Träumerei 12, Glückes genug 3.
    - With the app's own chord fingers counted too, there were 1,473 and are 961 (483 too wide, 247 crossed, 231 one finger): Clair de Lune 314, Solace 245, Glückes genug 111, The Entertainer 110, Träumerei 85, The Easy Winners 60, Gymnopédie No. 1 36. `HeldKeysTests` holds these; `swift run pianotool finger-numbers -v` lists them.
    - Too wide apart is mostly a bass written longer than a hand can hold it, for the pedal. Crossed and one finger are mostly a chord the app fingers without looking at a key held in the other voice. Should the chord change, or is the key let go?
10. Thumb on black keys at levels 4 to 6 (Maple Leaf Rag, The Easy Winners): fine in octaves, but is it fine at the start of a run?
11. Notes with no finger number (24 December 2026; the learner sees the key's letter alone, and `FingerNumbersAgreeTests` lists them):
    - Träumerei bar 6, right hand, A4 in G4 A4 A5: the thumb on G and A together, or G in the left hand?
    - Träumerei bar 22, right hand, G4 and D5 in F4 G4 D5 A5: a rolled tenth, or F and G in the left hand?
    - Clair de Lune bar 17, left hand, E♭2 in E♭1 E♭2 B♭2: jump up from the low E♭ with the pedal down, and with which fingers?
12. Chords numbered as rolled (Clair de Lune bars 26 and 72, left hand 5 3 2 1; The Easy Winners bars 51 and 67, right hand 1 2 5): roll them, or share a note with the other hand?

Until a person who teaches piano goes through these at a keyboard, they stay drafts.
