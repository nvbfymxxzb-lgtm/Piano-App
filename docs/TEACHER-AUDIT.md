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

## New beginner arrangements

- **Of Foreign Lands and Peoples:** Check whether the right-hand fingering makes the jump from B to G comfortable and sets up the dotted descent.
- **In the Hall of the Mountain King:** Check the right-hand fingering through the chromatic notes and the move up to B and A. Check whether the bass works as single notes. Block chords get the app's suggested chord fingers (above). Start any chord review with the left hand of *Ode to Joy*.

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
6. Clair de Lune bar 17: a rolled chord, or the B♭ in the right hand?
7. Hand size: the span table is for an average adult man's hand. Settings now offers "Smaller" (0.9 times the stretches) for chord fingers. Is 0.9 right, and should a smaller hand also get different printed finger numbers?

Until a person who teaches piano goes through these at a keyboard, they stay drafts.
