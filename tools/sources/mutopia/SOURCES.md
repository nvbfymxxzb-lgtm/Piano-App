# Sources of the converted scores

These MIDI files come from the Mutopia Project (https://www.mutopiaproject.org), which publishes typeset public-domain
sheet music. Each MIDI file is rendered from the engraved score, so its notes and timing are the printed ones.
They were fetched on November 30, 2026. `tools/midi_to_musicxml.py` turns them into the MusicXML the app plays;
`tools/build_songs.py` runs it.

| File | Piece | Edition it reproduces | Mutopia typesetter | License field in the source |
|---|---|---|---|---|
| `the-entertainer.mid` | Scott Joplin, The Entertainer (c. 1902) | Original edition (1902) | Chris Sawer | Public Domain |
| `clair-de-lune.mid` | Claude Debussy, Suite bergamasque: Clair de Lune (L. 75, 1905) | E. Fromont (1905), plate E. 1404 F., IMSLP #02907 | Keith OHara | Public Domain |

Source pages:
- https://www.mutopiaproject.org/ftp/JoplinS/entertainer/
- https://www.mutopiaproject.org/ftp/DebussyC/L75/debussy_Ste_Bergamesq_Clair/

## What the conversion keeps and does not keep

Kept: every note's pitch, start and length; the time signature, key signature and tempo.
Rebuilt by the converter: barlines, rests, ties across barlines, voices, chords, and note spelling (from the key signature).
Not kept: repeat signs (the pieces are played out in full), phrasing, dynamics, articulation, pedal marks and ornaments.
A musician or a printed edition should still check the result: see each song's provenance record.

## Not converted

In the Hall of the Mountain King (Grieg, Op. 46 No. 4) is available from Mutopia, but the MIDI file Mutopia publishes
shortens staccato notes and moves grace notes (it is rendered with LilyPond's `articulate` step), so it does not match
the printed rhythm. It needs the notes read from the LilyPond source instead.
