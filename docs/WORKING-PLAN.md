# Working plan

A running list for the owner. Nothing here has been checked by a piano teacher, and nothing has been tried on the Roland FRP-1.

## Done

- The app teaches from 18 public-domain pieces: 11 starter arrangements written for this app, and seven converted from Mutopia Project scores (The Entertainer, Clair de Lune, Rondo alla Turca, Träumerei, Morning Prayer, Old French Song, March of the Wooden Soldiers). The converter checks every note against the published MIDI. Grace notes are left out. The Turkish March's tempo is set to 100 because the MIDI file only has a default. Träumerei uses the one tempo that lasts longest.
- Seven original pieces in the style of rock and metal, written for this app so they copy no existing song, riff or title. Each song page says it is an original in the style of a genre, not of a named band. They live in `tools/original_rock.py`. No teacher has checked them. Levels below are the author's, next to the app's own estimate (the two may differ by one).

| Piece | Level | Style | What the hands do |
|---|---|---|---|
| Piston Row | 2 (estimate 2) | palm-muted rock | repeated eighths on a walking bass, melody on top |
| Ember Hymn | 2 (estimate 2) | rock power ballad | slow broken chords, a long melody |
| Gravel Road | 2 (estimate 2) | driving rock | power-chord fifths, a short melody |
| Foundation Fire | 3 (estimate 3) | heavy rock | pedal-tone riff, root under a moving third or fifth |
| Dust and Diesel | 4 (estimate 3) | blues-rock | 12/8 shuffle, flat sevenths in the melody |
| Iron Hooves | 5 (estimate 4) | metal | gallop (long-short-short) on one note at a time |
| Uneven Ground | 6 (estimate 5) | progressive rock | 7/8 riff, sixteenths in the second half |
- Each of those seven Mutopia editions is Public Domain. Creative Commons Share-Alike editions are skipped (Mozart's K. 545 was not used). In the Hall of the Mountain King is parked: Mutopia's MIDI for it does not match the printed rhythm.
- Hand guide, Light: suggested finger numbers, and a "Move your hand" line before a shift. Default is Light.
- Hand guide, Full: a dashed outline on the keyboard of the five keys each hand covers. It is advice from the fingering, not a check of the learner's hands. The practice screen says so.
- Draft fingerings for the hand-written songs and for the seven converted scores. Single notes only. Chords have none. All of them are unchecked drafts, and the converted ones are not the printed edition's fingering.

## In progress

- The cloud build is the next check: core tests, the iPad simulator build, and screenshots. The original rock pieces are part of that check. The Full hand-guide outline still needs a look on that build.

## Still to do

1. **More easy-to-medium public-domain pieces**, the same way as the seven already converted (Mutopia MIDI, note-for-note check, Public Domain only):
   - more of Tchaikovsky's Album for the Young
   - more of Schumann's Kinderszenen
   - more Joplin rags
   - Grieg (Troldtog and others whose MIDI matches the printed rhythm)
   - Debussy's Arabesques
2. **In the Hall of the Mountain King** is parked. It needs the notes read from the LilyPond source, not from Mutopia's articulated MIDI. See `docs/WISHLIST.md`.
3. **Original riff-style pieces** are in the app. See the table above. A musician's check is still to do.
4. **A musician's check** of the fingerings, the song intentions, and the arrangements. Until then, nothing is marked checked.
5. **On the real iPad and piano:** pull this branch, run from Xcode, and say if a long score (The Entertainer, Clair de Lune, the Turkish March) is slow to draw. Then work through `docs/PIANO-SESSION.md` with the FRP-1.

## Levels of the converted pieces

Set by comparing the app's difficulty score with the songs already in the library. Not a syllabus grade.

| Piece | Level |
|---|---|
| Morning Prayer | 3 |
| Old French Song | 4 |
| March of the Wooden Soldiers | 4 |
| Träumerei | 5 |
| Clair de Lune | 6 |
| The Entertainer | 6 |
| Rondo alla Turca | 6 |
