# Sources of the converted scores

These MIDI files come from the Mutopia Project (https://www.mutopiaproject.org), which publishes typeset public-domain
sheet music. Each MIDI file is rendered from the engraved score, so its notes and timing are the printed ones.
They were fetched on November 30, 2026. The same day, the files in this folder were compared with the live Mutopia
downloads and matched byte for byte. Each LilyPond header says `Public Domain` (for the Turkish March, the header is
inside the source zip, and the listing page `piece-info.cgi?id=108` says Public Domain). `tools/midi_to_musicxml.py`
turns them into the MusicXML the app plays; `tools/build_songs.py` runs it and then adds an unchecked draft fingering.

| File | Piece | Edition it reproduces | Mutopia typesetter | License field in the source |
|---|---|---|---|---|
| `the-entertainer.mid` | Scott Joplin, The Entertainer (c. 1902) | Original edition (1902) | Chris Sawer | Public Domain |
| `clair-de-lune.mid` | Claude Debussy, Suite bergamasque: Clair de Lune (L. 75, 1905) | E. Fromont (1905), plate E. 1404 F., IMSLP #02907 | Keith OHara | Public Domain |
| `rondo-alla-turca.mid` | Mozart, Piano Sonata No. 11 (K. 331), third movement, Rondo alla Turca | An IMSLP source | Rune Zedeler and Chris Sawer | Public Domain (listing) |
| `traumerei.mid` | Schumann, Träumerei, Kinderszenen Op. 15 No. 7 | "Leichte Stucke" (1900) | Ying-Chun Liu | Public Domain |
| `march-of-the-wooden-soldiers.mid` | Tchaikovsky, March of the Wooden Soldiers, Album for the Young Op. 39 No. 5 | Schirmer (1904) | Anonymous | Public Domain |
| `old-french-song.mid` | Tchaikovsky, Old French Song, Op. 39 No. 16 | Schirmer (1904) | David McNamara | Public Domain |
| `morning-prayer.mid` | Tchaikovsky, Morning Prayer, Op. 39 No. 1 | Schirmer (1904) | Rem Zolotykh | Public Domain |

Source pages (on https://www.mutopiaproject.org/ftp/):
- `JoplinS/entertainer/`
- `DebussyC/L75/debussy_Ste_Bergamesq_Clair/`
- `MozartWA/KV331/KV331_3_RondoAllaTurca/` (the listing page, `piece-info.cgi?id=108`, says Public Domain; the source files are zipped, so the licence line was read from the listing)
- `SchumannR/O15/SchumannOp15No07/`
- `TchaikovskyPI/O39/05MarchOfTheWoodenSoldiers/`, `.../16OldFrenchSong/`, `.../01MorningPrayer/`

## What the conversion keeps and does not keep

Kept: every note's pitch, start and length; the time signature, key signature and tempo.
Rebuilt by the converter: barlines, rests, ties across barlines, voices, chords, and note spelling (from the key signature).
Not kept: repeat signs (the pieces are played out in full), phrasing, dynamics, articulation, pedal marks and ornaments.
Grace notes are left out (the Turkish March has 172 of them); the note before a grace note gets its printed length back.
A file with more than a few tempo events (Träumerei imitates a free tempo) gets the one tempo that lasts longest. The Turkish
March's file has only a default tempo, so it is set to 100. Pickups (Träumerei, Old French Song) are given to the converter.
A musician or a printed edition should still check the result: see each song's provenance record.

## Not converted

Mozart's Sonata Facile, K. 545, first movement: the Mutopia edition is licensed Creative Commons Attribution-ShareAlike 3.0,
not Public Domain, which would put conditions on the app. Not used.

In the Hall of the Mountain King (Grieg, Op. 46 No. 4) is available from Mutopia, but the MIDI file Mutopia publishes
shortens staccato notes and moves grace notes (it is rendered with LilyPond's `articulate` step), so it does not match
the printed rhythm. It needs the notes read from the LilyPond source instead.
