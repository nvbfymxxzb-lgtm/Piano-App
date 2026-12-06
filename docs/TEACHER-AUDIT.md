# Teacher-style review of the fingerings and the advice

**This is not a sign-off.** No piano teacher has sat with these pieces. The review was done automatically, following the checks a teacher would use for an adult advanced beginner: five-finger positions, thumb turns, finger substitutions, stretches, where the hand has to move, and whether the words in the lessons match what the hand is being asked to do. Nothing in the app was marked checked. No song shows a checked badge. Every piece is still a draft.

Finger 1 means the thumb. In the right hand the thumb is the lowest of the five fingers. In the left hand the thumb is the highest.

Chords still have no finger numbers in the music. The drawn hand (Hand guide, Full) now places an unfingered chord with a simple rule, so the hand moves to the chord instead of staying where the last numbered note was: two notes use 1–2, 1–3, 1–4 or 1–5 by width, three notes 1–2–3 or 1–3–5, four notes 1–2–3–4 or 1–2–3–5, mirrored for the left hand. Those finger numbers are drawn fainter, because the music doesn't give them. "Move your hand" still follows only notes with a finger number.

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

"Move your hand" now appears on the note *before* the move, and again when the new note arrives. In Wait for me, that is while you are still on the previous note. In time, it is during the previous note, so there is a moment to move. A one-key reach inside a broken chord is not called a move. A thumb passing under to the next key is not called a move either. The dashed box still follows the finger number exactly: right-hand thumb on the low end of the box, left-hand thumb on the high end. A test checks that for every fingered note of all 33 songs.

The lesson on scales no longer calls a thumb-under "moving your hand". The practice screen uses those words only for picking the hand up and putting it down in a new place. F major now says the thumb stays off B♭, not that it cannot play a black key. B♭ major left hand is described as starting on finger 3 and ending the octave on finger 2, which is the fingering the scale page now shows. The legato lesson now also explains staccato: a small gap, made by releasing sooner, not by hitting harder, and it points at the Minuet in G.

Left-hand B♭, E♭ and A♭ major scales used to end the octave on finger 3. The usual manual ends those on finger 2, so the same finger is not asked to start the scale and finish it. That is corrected. C, G, D, A, E, B and F were already the usual fingerings, in both hands.

## New beginner arrangements

- **Of Foreign Lands and Peoples:** Check whether the right-hand fingering makes the jump from B to G comfortable and sets up the dotted descent.
- **In the Hall of the Mountain King:** Check the right-hand fingering through the chromatic notes and the move up to B and A. Check whether the bass works as single notes. The guide has no fingering for block chords in the older arrangements, so start any chord review with the left hand of *Ode to Joy*.

## Each song

### Ode to Joy

Checked both hands. The left hand is chords, so it has no fingers. The right hand is the usual five-finger position with the thumb on C: 3 3 4 5, 5 4 3 2, 1 1 2 3, and the same again. Repeated notes keep one finger. The only real move is the leap down to G below middle C, on a long note, which is a sensible place. The hand comes back to finger 3 on E. The dashed box for the main tune is C to G.

### When the Saints Go Marching In

Right hand stays in one place for the whole tune: thumb on C, E with 3, F with 4, G with 5. No "Move your hand". Left hand is chords.

### Hineh Ma Tov

The song page says the tune stays under five fingers. It now does. Thumb on D for every D, G with 4, F with 3, E with 2. No move is announced. Left hand is chords.

### Amazing Grace

Right hand uses one shape for the first two phrases: D with the thumb, G with 3, B with 5, A with 4, E with 2. The second phrase used to put a different finger on A. It now matches the first. The high D is finger 5, and that is a real move onto a long note. Left hand is open fifths, unfingered.

Open: the step from A (finger 4) up to the high D (finger 5) is a fourth for two neighbouring fingers. An adult hand can do it. Another choice is to play that A with 5 as well and hop the pinky up to D.

### Hevenu Shalom Aleichem

The tune itself leaps (A up to D, F, A). The opening sits with the thumb on A and the top A on 5. Later leaps are announced as moves. Left hand is chords. Fourteen move points is a lot for level 1, because the melody jumps. Nothing looked impossible. Worth a person's ear on whether some of those leaps should share a finger instead of changing place.

### Eliyahu HaNavi

Mostly one position, thumb on D. The first time through, F is finger 2 and A is finger 4 (a small hand). The second time, F is 3 and A is 5 (a normal five-finger span). Both are comfortable. Open: use one of those two shapes both times, so the repeated tune feels the same. Left hand is chords.

### Ma'oz Tzur

The draft had put finger 4 on the low C and the thumb on the G above it, which turns the hand over. It is now a five-finger position: thumb on C, G with 5, the high C with 5 (the pinky hops), then F E D C as 4 3 2 1. The answering phrase puts the thumb on D for the upper notes (E F E D C as 3 4 3 2 1). The second strain sits with the thumb on G. Left hand is chords.

Open: some editions hop to the high C with the thumb instead of the pinky. The pinky hop keeps the lower notes in the same place, which is easier to remember. Either is fine.

### Adon Olam

Right hand only (left hand is chords). The opening keeps a finger on the repeated G and uses the next finger for the G♯ beside it, which is the right idea for that chromatic step. The second strain sits higher and the hand moves. Thirteen move points is more than this level needs if a person re-fingers the second strain as two stable places instead of a chain of small shifts. Not changed, because the "right" two places depend on which octave the player finds comfortable. The low opening and the high strain are both in the arrangement on purpose.

### Hatikvah

Right hand is mostly stepwise and only asks for two moves. The left hand is single bass notes, fingered, and it does change place when the bass jumps (A down to D, and so on). Those jumps are the notes. Open: a few of the left-hand jumps put the thumb on a lower note after the pinky has been on a higher one. That is a real change of place, not a stretch you hold. A person should confirm the bass feels like a shift and not a twist.

### Hava Nagila

Right hand opens with the thumb on E and walks up to E with 5, which is one position for the scale-like bars. Three moves in the whole tune. Left hand is mostly one note at a time and stays close (thumb or second finger on A, pinky on the low D). Comfortable for level 4.

### Shalom Aleichem

The tune uses D♯ and F♯, so the thumb does land on a black key in a couple of bars. That costs more in the drafter, and it still happened. An adult can play it. Open: whether to retake those spots so the thumb stays on a white key (D or F) and a longer finger takes the black key. Not changed, because either fingering is a fair choice in this key and the surrounding notes decide it.

### Canon in D (theme)

Right hand descends 5 4 3 2 1 and the thumb turns, which is a normal scale fingering. Four moves, on the bigger leaps (up to the high F♯, and similar). Left hand walks the bass in half notes. The leap from G up to D uses the thumb on the upper note, which is correct for the left hand. Open: the step B down to A is finger 1 then finger 2, a small cross. Playing both with the thumb is the other choice. Left as the cross, because it is a slow half note and the hand can do it.

### Auld Lang Syne

Right hand is a dotted tune over a wide span, so it changes place about ten times, usually at the leaps. Left hand broken chords are fingered note by note. The shapes are playable (fifth-finger or thumb on the bass note, the chord tones under 3, 2 and 1). Not compared with a published arrangement, because this piano part was written for the app.

### Brahms Lullaby

Right hand has to move, which matches the song page: the left hand jumps and the tune sings. The left-hand bass notes (the single notes, not the chords) stay in one area, thumb or second finger, and do not announce a move. The chords above them have no fingers. Pedal is marked once per bar, which matches the lesson.

### Greensleeves

Right hand opening is a five-finger shape on A: 1 2 3 4 5, then it steps down. Later the tune goes up to G, and those spots are moves. Two of them are a fairly wide reach for fingers 1 and 4. An adult hand can play them. Open: finger the high G with 5 and move the thumb, instead of stretching 1 to 4. Left hand is chords.

### Minuet in G

The opening right hand is the standard fingering printed in student editions of this minuet: D with 5, then G A B C D as 1 2 3 4 5. The same fingering comes back for the repeat. The left hand is a real tune, not chords. It walks 4 3 2 3 4 5 as the line rises and falls, and the octave at the end is pinky on the low G and thumb on the G above. That matches "two independent lines".

The quarter notes are meant to be lightly detached and the eighths smooth. The lesson on legato now says so. The app's touch for this piece is "mixed", and the score has no slur marks, so the app does not grade those joins. Open: whether to mark the quarters staccato in the score so a later check could see the gap. Not done here, because that would change what is graded, not only the advice.

### Prelude in C (opening)

This is a shortened arrangement, not a fingered edition of the WTC prelude. The right hand's three-note groups are the usual broken-chord fingers: 1 3 5, and 1 4 5 where the notes sit closer (G, D, F). The same group keeps the same fingers each time it repeats. The left hand's pairs are 5–1, 4–2 or 3–1, thumb toward the top note. A one-key difference in the dashed box is not announced as a move, so a 1–3–5 chord does not say "Move your hand" on every note. The box still follows the finger.

### Für Elise (theme)

Checked against the fingering commonly printed in teaching editions of the theme. The right hand is 2 1 on the alternating E and D♯, thumb on B, then 1 3 5 on C E A. The draft had put finger 5 on C, below the thumb, which does not fit the hand. The left hand bass is 5 3 1 on A E A, and 5 3 2 on E E G♯ so the thumb is not on the black key. The old draft had started some of those groups with the thumb on the lowest note.

The fourth from E (finger 2) down to B (thumb) is the usual reach in this passage. It is wide for fingers 1 and 2, and it is still the fingering teachers use.

### Gymnopédie No. 1 (opening)

Right-hand melody is short and slow. One move. The left-hand bass alternates G (thumb) and D (finger 4) in one place, so it does not say "Move your hand". The chords in the upper left hand have no fingers. Pedal once per bass note matches the pedal lesson. Satie editions differ on the exact fingers for the melody. Not replaced with one edition's numbers.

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

Slow broken chords in the left hand, each note fingered, thumb toward the top of the chord. The right hand is a long melody and changes place often, which fits a level 2 ballad that still covers more than five keys. Open: two spots in the left hand repeat a finger across a fourth inside one chord shape. An adult can play them. A roomier choice is 5 3 1 or 5 2 1 for those groups.

### Gravel Road

Right hand melody over left-hand fifths. The fifths are chords, so they have no fingers and no dashed box. The right hand is drafted, with moves at the jumps. No twist that had to be patched.

### Foundation Fire

Right hand only for fingers (the left hand is a pedal-tone chord pattern). The tune moves, and the moves are announced. Nothing was overridden. Open: it changes place often for level 3. A person might park the hand in two riff positions instead.

### Dust and Diesel

12/8, right-hand tune with the flat seventh, left hand chords. The blues notes put a longer finger on the black keys in the opening. One move onto a black key still uses the thumb. Same open question as Shalom Aleichem: leave it, or retake so the thumb stays white. Not a clear error in this style.

### Iron Hooves

Both hands are single notes, so both are fingered. The left hand is the gallop on one note at a time and keeps a finger. The right hand has one mild stretch, a fourth between fingers 3 and 4. An adult hand can do it. Open: give that fourth to fingers 2 and 4 or 1 and 3 if it feels tight.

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

No lesson tells you to drop the wrist, lock the elbow, or practise through pain.

## Open questions, gathered

1. Clair de Lune, Träumerei, the Turkish March, The Entertainer, and the three Album for the Young pieces: put a printed edition's fingerings in, or keep this simpler draft? The draft is what is in the app. It is not those editions.
2. Repeated notes: one finger (easier, what the app does now) or a planned substitution (what many editions do in Träumerei and similar pieces)?
3. Amazing Grace: hop the pinky from A to the high D, or stretch fingers 4 and 5?
4. Eliyahu HaNavi: one five-finger shape for both times through the refrain?
5. Adon Olam and Hevenu Shalom: too many small moves for the level, or honest to the leaps?
6. Shalom Aleichem and Dust and Diesel: thumb on a black key in a few bars, or retake?
7. Minuet: mark the detached quarters in the score, or leave that as words only?
8. Canon in D: thumb on both B and A, or the small cross that is there now?
9. Ember Hymn and Iron Hooves: the mild fourths between neighbouring fingers.
10. Pieces whose left hand is only chords will never show a left-hand box. Adding chord fingers would be a new feature, not a correction. Not done.

Until a person who teaches piano goes through these at a keyboard, they stay drafts.
