# Working plan

A running list for the owner. Nothing here has been checked by a piano teacher, and nothing has been tried on the Roland FRP-1.

## Done

- The app teaches from 26 public-domain pieces: 19 starter arrangements written for this app, and seven converted from Mutopia Project scores (The Entertainer, Clair de Lune, Rondo alla Turca, Träumerei, Morning Prayer, Old French Song, March of the Wooden Soldiers). The converter checks every note against the published MIDI. Grace notes are left out. The Turkish March's tempo is set to 100 because the MIDI file only has a default. Träumerei uses the one tempo that lasts longest.
- Eight of the starter arrangements are Jewish songs for an advanced beginner (levels 1–4). The tunes are traditional, or were published before 1931. The piano parts were written for this app from those melodies. They are drafts. See the table below.
- Each of those seven Mutopia editions is Public Domain. Creative Commons Share-Alike editions are skipped (Mozart's K. 545 was not used). In the Hall of the Mountain King is parked: Mutopia's MIDI for it does not match the printed rhythm.
- Hand guide, Light: suggested finger numbers, and a "Move your hand" line before a shift. Default is Light.
- Hand guide, Full: a dashed outline on the keyboard of the five keys each hand covers. It is advice from the fingering, not a check of the learner's hands. The practice screen says so.
- Draft fingerings for the hand-written songs and for the seven converted scores. Single notes only. Chords have none. All of them are unchecked drafts, and the converted ones are not the printed edition's fingering.
- Go back in the music. While a run is going, tap a measure you have already reached and play continues from the start of that bar. In time, you get a count-in first. Wait for me moves the blue notes back and waits. Tapping further ahead does nothing, so a slip of the finger can't skip ahead. A tap outside the highlighted step does nothing. A bar played twice goes back to the last time it started, not the first. A run you jumped back in is practice only: it is not graded, it does not complete the step, and it does not count as a clean play-through. Play it straight through when you want it to count. Before Start, a tap still sets a loop. Not tried on the iPad or the piano yet.

## In progress

- The cloud build: core tests, the iPad simulator build, and screenshots. The Jewish songs are in the library; that build is the check that the app still compiles with them.

## Still to do

1. **More easy-to-medium public-domain pieces**, the same way as the seven already converted (Mutopia MIDI, note-for-note check, Public Domain only):
   - more of Tchaikovsky's Album for the Young
   - more of Schumann's Kinderszenen
   - more Joplin rags
   - Grieg (Troldtog and others whose MIDI matches the printed rhythm)
   - Debussy's Arabesques
2. **In the Hall of the Mountain King** is parked. It needs the notes read from the LilyPond source, not from Mutopia's articulated MIDI. See `docs/WISHLIST.md`.
3. **Original riff-style pieces** (rock and metal feel), written from scratch so they copy no existing song. Not started.
4. **A musician's check** of the fingerings, the song intentions, and the arrangements. Until then, nothing is marked checked.
5. **On the real iPad and piano:** pull this branch, run from Xcode, and say if a long score (The Entertainer, Clair de Lune, the Turkish March) is slow to draw. Then work through `docs/PIANO-SESSION.md` with the FRP-1.

## Jewish songs

Written in `tools/songs_jewish.py`, so another repertoire pass can edit `tools/build_songs.py` without rewriting them. Each song page names the source. Levels follow the app's difficulty score (kept within one step of it). They are not a syllabus grade.

| Song | Level | Why it is public domain in the US |
|---|---|---|
| Hineh Ma Tov | 1 | Traditional round on Psalm 133. Hymnaries mark the tune public domain. Composer unknown. |
| Hevenu Shalom Aleichem | 1 | Hasidic folk tune, composer unknown. Hymnaries mark it public domain. |
| Eliyahu HaNavi | 2 | Ashkenazi folk tune. A related form is in the Braunschweig hymnbook (1835); Idelsohn printed it in 1929. |
| Ma'oz Tzur | 2 | German folk melody known among Jews by about 1450. The poem is medieval. |
| Adon Olam | 3 | The old setting Eliezer Gerovitsch printed in 1897 as an "old tune." He died in 1914. |
| Hatikvah | 3 | Folk tune: La Mantovana (about 1600) and the Moldavian song Carul cu boi, adapted in 1888. The same family is in Smetana's Moldau (1874). Words by Imber, who died in 1909. |
| Shalom Aleichem | 3 | Israel Goldfarb, published 1918 in *Friday Evening Melodies*. Public domain in the US. A country that uses the author's life plus 70 years may still protect it: Samuel E. Goldfarb, who published it with him, died in 1978. |
| Hava Nagila | 4 | Sadigura Hasidic niggun, collected about 1915 and printed by 1922. Idelsohn died in 1938. |

Left out, on purpose:

- **Dayenu.** The words are ancient. The familiar tune has no established source. The Milken Archive says it has not been found in a European collection and is likely American, and the date is unknown, so it might still be under copyright.
- **Oseh Shalom.** The popular setting is Nurit Hirsch's, from 1969, which is copyrighted. No older melody was clear enough to arrange.
- **Erev Shel Shoshanim.** Yosef Hadar's song, copyrighted.
- **Jerusalem of Gold.** Naomi Shemer, 1967, copyrighted.

Not checked: a musician has not compared these notes with a printed source. Shalom Aleichem should be checked against *Friday Evening Melodies* (1918). Adon Olam's second strain is the familiar continuation of that old tune, drafted from memory. Nothing here has been tried on the piano.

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
