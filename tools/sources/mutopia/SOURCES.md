# Sources of the converted scores

These MIDI files come from the Mutopia Project (https://www.mutopiaproject.org), which publishes typeset public-domain
sheet music. Each MIDI file is rendered from the engraved score, so its notes and timing are the printed ones.
The first seven were fetched on November 30, 2026, and the same day compared with the live Mutopia downloads: they
matched byte for byte. The last four (Mutopia ids 372, 203, 75 and 79) are the files linked from each piece's
`piece-info.cgi?id=<id>` page, downloaded unchanged on December 2, 2026. Each LilyPond header says `Public Domain` (for
the last four, in the field named in brackets in the table; their listing pages' Copyright line says Public Domain too).
For the Turkish March, the header is inside the source zip, and the listing page `piece-info.cgi?id=108` says Public
Domain. `tools/midi_to_musicxml.py` turns them into the MusicXML the app plays; `tools/build_songs.py` runs it and then
adds an unchecked draft fingering.

| File | Piece | Edition it reproduces | Mutopia typesetter | License field in the source |
|---|---|---|---|---|
| `the-entertainer.mid` | Scott Joplin, The Entertainer (c. 1902) | Original edition (1902) | Chris Sawer | Public Domain |
| `clair-de-lune.mid` | Claude Debussy, Suite bergamasque: Clair de Lune (L. 75, 1905) | E. Fromont (1905), plate E. 1404 F., IMSLP #02907 | Keith OHara | Public Domain |
| `rondo-alla-turca.mid` | Mozart, Piano Sonata No. 11 (K. 331), third movement, Rondo alla Turca | An IMSLP source | Rune Zedeler and Chris Sawer | Public Domain (listing) |
| `traumerei.mid` | Schumann, Träumerei, Kinderszenen Op. 15 No. 7 | "Leichte Stucke" (1900) | Ying-Chun Liu | Public Domain |
| `march-of-the-wooden-soldiers.mid` | Tchaikovsky, March of the Wooden Soldiers, Album for the Young Op. 39 No. 5 | Schirmer (1904) | Anonymous | Public Domain |
| `old-french-song.mid` | Tchaikovsky, Old French Song, Op. 39 No. 16 | Schirmer (1904) | David McNamara | Public Domain |
| `morning-prayer.mid` | Tchaikovsky, Morning Prayer, Op. 39 No. 1 | Schirmer (1904) | Rem Zolotykh | Public Domain |
| `gluckes-genug.mid` | Schumann, Glückes genug, Kinderszenen Op. 15 No. 5 (Mutopia id 372) | "Leichte Stucke, 1900" | Ying-Chun Liu | Public Domain (`copyright`) |
| `arabesque.mid` | Burgmüller, l'Arabesque, 25 Etudes faciles Op. 100 No. 2 (Mutopia id 203) | "Collection Litolff, 19th Century" | Bas Wassink | Public Domain (`copyright`) |
| `minuet-in-g.mid` | Menuet in G, BWV Anh. 114, "attributed to Christian Petzold" (Mutopia id 75; listed under J. S. Bach) | Bach-Gesellschaft | Allen Garvin | Public Domain (`license`) |
| `musette-in-d.mid` | Musette, BWV Anh. 126 (Mutopia id 79; listed under J. S. Bach) | Bach-Gesellschaft | Allen Garvin | Public Domain (`copyright`) |
| `fur-elise.mid` | Beethoven, Bagatelle in A minor "Für Elise", WoO 59 (Mutopia id 931) | Breitkopf & Härtel, 1888 | Stelios Samelis | Public Domain (`license`) |
| `maple-leaf-rag.mid` | Scott Joplin, Maple Leaf Rag (1899) (Mutopia id 23) | Reproduction of original edition (1899) | Chris Sawer | Public Domain (`copyright`) |
| `the-easy-winners.mid` | Scott Joplin, The Easy Winners (1901) (Mutopia id 352) | Reproduction of original edition | Tom Harke | Public Domain (`copyright`) |
| `solace.mid` | Scott Joplin, Solace, A Mexican Serenade (1909) (Mutopia id 482) | Original manuscript (1909) | Magnus Lewis-Smith | Public Domain (`license`) |

Source pages (on https://www.mutopiaproject.org/ftp/):
- `JoplinS/entertainer/`
- `DebussyC/L75/debussy_Ste_Bergamesq_Clair/`
- `MozartWA/KV331/KV331_3_RondoAllaTurca/` (the listing page, `piece-info.cgi?id=108`, says Public Domain; the source files are zipped, so the licence line was read from the listing)
- `SchumannR/O15/SchumannOp15No07/`
- `TchaikovskyPI/O39/05MarchOfTheWoodenSoldiers/`, `.../16OldFrenchSong/`, `.../01MorningPrayer/`
- `SchumannR/O15/SchumannOp15No05/` (file `SchumannOp15No05.mid`)
- `BurgmullerJFF/O100/25EF-02/` (file `25EF-02.mid`)
- `BachJS/BWVAnh114/anna-magdalena-04/` (file `anna-magdalena-04.mid`)
- `BachJS/BWVAnh126/anna-magdalena-22/` (file `anna-magdalena-22.mid`)
- `BeethovenLv/WoO59/fur_Elise_WoO59/` (file `fur_Elise_WoO59.mid`, saved as `fur-elise.mid`; downloaded unchanged on December 6, 2026, after the owner checked the piece page `piece-info.cgi?id=931`)
- `JoplinS/maple/` (file `maple.mid`), `JoplinS/winners/` (file `winners.mid`), `JoplinS/solace/` (file `solace.mid`): downloaded unchanged on December 9, 2026, and saved as `maple-leaf-rag.mid`, `the-easy-winners.mid` and `solace.mid`. The LilyPond headers (`maple.ly`, `winners.ly`, and `header.ly` in `solace-lys.zip`) and the Joplin listing say Public Domain.

## What the conversion keeps and does not keep

Kept: every note's pitch, start and length; the time signature, key signature and tempo.
Rebuilt by the converter: barlines, rests, ties across barlines, voices, chords, and note spelling (from the key signature).
Not kept: repeat signs (the pieces are played out in full), phrasing, dynamics, articulation, pedal marks and ornaments.
Grace notes are left out (the Turkish March has 172 of them); the note before a grace note gets its printed length back.
A file with more than a few tempo events (Träumerei imitates a free tempo) gets the one tempo that lasts longest. The Turkish
March's file has only a default tempo, so it is set to 100. Pickups (Träumerei, Old French Song) are given to the converter.
The MIDI files of l'Arabesque, the Minuet in G and the Musette do not play the repeats: each section is played once. The
Arabesque file also plays both endings of each repeat one after the other, so the first endings (its measures 10 and 27)
are left out (`skip` in `build_songs.py`). Glückes genug's file (LilyPond 2.6) plays its two grace notes at full length
and the Minuet's one grace note is a little long, so those are named in `build_songs.py` (`grace_ticks`) and left out too.
The Musette's second half ends on A, and its measure 8 ends on D with a fermata in both hands, the usual shape of a da capo
ending, though the edition prints no da capo sign. The app writes measures 1–8 out again after the second half
(`da_capo` in `build_songs.py`), so the piece has 28 measures and ends on D.
Für Elise's file also plays both endings of each repeat one after the other. The opening section's first ending is a
quarter note that completes the measure the pickup began, so it is taken out by time (`cut` in `build_songs.py`); the
second section's first ending is a whole measure and is skipped. Each section is played once. Its three grace notes are
left out.
A musician or a printed edition should still check the result: see each song's provenance record.

## Not converted

Mozart's Sonata Facile, K. 545, first movement: the Mutopia edition is licensed Creative Commons Attribution-ShareAlike 3.0,
not Public Domain, which would put conditions on the app. Not used.

In the Hall of the Mountain King (Grieg, Op. 46 No. 4) is available from Mutopia, but the MIDI file Mutopia publishes
shortens staccato notes and moves grace notes (it is rendered with LilyPond's `articulate` step), so it does not match
the printed rhythm. It needs the notes read from the LilyPond source instead.

## Reference scores (read by eye, not converted)

`toccata-and-fugue-bwv565.pdf`: J. S. Bach, Toccata and Fugue in D minor, BWV 565, for organ (two manual staves and a pedal staff), 11 pages, A4. Mutopia reference `Mutopia-2011/09/11-1780`, typeset with LilyPond by Anonymous. The page says "Public Domain" and "This sheet music has been placed in the public domain by the typesetter". The owner downloaded it on 17 December 2026 from `www.mutopiaproject.org/ftp/BachJS/BWV565/ToccataFugue/ToccataFugue-a4.pdf` and sent it to the coordinator chat. It is the source for the simplified Toccata in D minor. The new-songs chat downloaded the same file the same day (byte for byte the same) with the piece's LilyPond source and MIDI, from the same folder (`ToccataFugue.ly`, `ToccataFugue.mid`, linked from `piece-info.cgi?id=1780`), kept unchanged as `toccata-and-fugue-bwv565.ly` and `.mid`. The LilyPond header says source "Bach-Gesellschaft Ausgabe, 1867" and copyright "Public Domain". Not run through the converter: the app's "Toccata in D minor (opening)" (`tools/new_classics.py`) is an easy arrangement of measures 1–3, with every pitch and length read from the MIDI and checked against page 1 of the PDF. The MIDI does not play the ornaments marked on the opening A's. Check picture and note list: `docs/song-checks/bach-toccata-d-minor.png` and `.md`.

## Credited, not kept here

Pachelbel, *Canon per 3 Violini e Basso*, Mutopia reference `Mutopia-2015/09/02-2047`, typeset by Michael Fischer v. Mollard, 2015, licensed Creative Commons Attribution 4.0 International (https://creativecommons.org/licenses/by/4.0/). Page: https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=2047. The app's longer "Canon in D" (`tools/new_classics.py`) is an arrangement of it, with changes. The licence asks for credit, which is in the song's rights line and provenance; the edition's files are not in this repository. They were downloaded on 24 December 2026, the notes were read from the LilyPond source and compared with the MIDI by a program (automated): `docs/song-checks/canon-in-d-long.md`.
