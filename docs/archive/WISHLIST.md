# Wishlist

Items the owner has asked for, with the decisions made so far. Nothing here is built unless marked done.

## 0. Hand-position guide (priority)

**Status:** Light and Full are built. Fingerings, including those for the converted pieces, are unchecked drafts. A musician has not reviewed them. Not tried on the Roland.

**Built so far:**
- Setting: Hand guide, Off, Light or Full, default Light (Settings → Practice).
- Light: suggested finger numbers on the music, and a "Move your hand" line before a note that needs the hand to move. A thumb passing under for a neighbouring key doesn't count as a move.
- Full: a dashed outline on the keyboard picture of the five keys each hand covers. It follows the suggested fingering, including when the thumb passes under, and it is labelled RH or LH. A line under the keyboard says it is a suggestion from the music, not a check of your hands.
- Off: the app's own fingering is hidden for bundled songs. Imported files keep the fingering they came with.
- Fingerings for the 11 hand-written songs and the seven converted scores are drafted by `tools/draft_fingerings.py` (single notes only; chords have none). They are suggestions, not musician-checked. The converted ones are not taken from the printed edition.
- Welcome screen wording says the app can suggest fingering, point out hand moves and draw the five-key outline, but never judges the hands.

**What was asked:** the same kind of help the app gives for keys, but for hands: where to place each hand, whether to shift, and which finger to use, so the learner doesn't develop bad habits. It should be unobtrusive.

**What the app can and can't do:** it can't see the hands, so it can't know which finger was used or where the hand really is. It can know the notes, their order and their pitch span, and a score can carry a suggested fingering. So the guide is advice from the score. It checks which keys were played. It never checks which finger played them.

**Proposed design:**
- **Finger numbers above the notes** (already supported by the data model and the score display). Shown only when the piece has fingering.
- **Shift markers** on the score, only just before a note that falls outside the current five-key position: a small arrow and "move your hand". They disappear once passed.
- **Hand-span band** on the keyboard picture: a dashed outline of the five keys the hand should cover for the next notes. The dashed shape means the cue isn't colour-only.
- **Three levels**, tied to the existing help setting: Off, Light (finger numbers and shift markers), Full (adds the keyboard band).
- **Wording:** descriptive, never judging the learner's body: "Suggested finger 3", not "wrong finger".
- **After a run:** at most one informational line, such as "measure 5 needs a stretch wider than a five-key span", based on pitches only.

**Still open:**
- A musician's check of the drafted fingerings. Until then they stay drafts.
- The post-run line ("measure 5 needs a stretch wider than a five-key span") is not built.

**Size:** the first three steps are built (finger numbers and shift cues, the level setting, the keyboard outline). Fingering content still needs a musician's check. The post-run line is not built.

**Decided:** default Light; draft fingerings now, teacher check later; welcome wording reworded.

## 1. Recognizable music across genres (rock, metal, jazz, pop)

**Status:** seven pieces added (Tchaikovsky's Morning Prayer, Old French Song and March of the Wooden Soldiers; Schumann's Träumerei; Joplin's The Entertainer; Mozart's Rondo alla Turca; Debussy's Clair de Lune). Each Mutopia edition used is Public Domain; the MIDI files match the live Mutopia downloads. In the Hall of the Mountain King is blocked. Original riff-style pieces are in item 2.

**What was asked:** songs people know, such as classic rock, metal, jazz and popular music, that attract people who like those styles.

**Constraint:** most rock, metal, jazz and pop songs are under copyright. The app can't include their notation or arrangements without a publisher's license, and no one should write a copyrighted song out from memory.

**Decided:** public-domain repertoire first. Proposed first batch:
- Scott Joplin, "The Entertainer" (1902), level 2–3
- Scott Joplin, "Maple Leaf Rag" (1899), level 2–3
- W. C. Handy, "St. Louis Blues" (1914), level 3
- Edvard Grieg, "In the Hall of the Mountain King" (1875), level 3–4, popular with metal fans
- Claude Debussy, "Clair de Lune" (1905), level 4–5

**Done:** the owner allowed imslp.org and mutopiaproject.org. Scores are converted from Mutopia's published MIDI by `tools/midi_to_musicxml.py`, with every note checked against the MIDI, and drawn and played by the app. See `tools/sources/mutopia/SOURCES.md` and the README.

**Blocked:** In the Hall of the Mountain King. Mutopia's MIDI file for it is rendered with LilyPond's `articulate` step, which shortens staccato notes and moves grace notes, so it doesn't match the printed rhythm. The notes have to come from the LilyPond source, which means either compiling it (the assistant's attempt to run LilyPond was blocked by the permission system, as the file is untrusted code) or writing a reader for it.

**Next candidates on Mutopia (public domain):** Joplin's Pineapple Rag, Elite Syncopations, Something Doing, Wall Street Rag, Magnetic Rag, Eugenia, A Breeze from Alabama and The Strenuous Life; Grieg's Troldtog; Debussy's Arabesques; Schumann's other Kinderszenen (Op. 15) and Tchaikovsky's other Album for the Young pieces. Skip Mozart's K. 545 (the Mutopia edition is Creative Commons Share-Alike, not public domain).

**Before any piece ships:** confirm public-domain status in the owner's country, record the edition in the song's provenance, and get a teacher or printed-edition check.

**Other routes already in the app:** the owner can import MusicXML files of any music they own.

## 2. Original riff-style pieces (rock, metal, blues feel)

**Status:** seven pieces added, all drafts. See the table in `docs/WORKING-PLAN.md`.

**What was asked:** a sense of the owner's taste. Metallica, Queen, Nirvana, Dream Theater, Led Zeppelin and the Beatles were named as examples. These songs can't be included.

**Built:** original piano pieces written from scratch, with a driving rock or metal feel and riff-style left-hand patterns (power-chord fifths, palm-mute eighths, a pedal-tone riff, a gallop), plus a power ballad, a blues-rock shuffle and a progressive piece in 7/8. They copy no existing song. Each song page says the piece is an original in the style of a genre, not of a named band. Levels 2 through 6, leaning easy and medium. Each is a draft until a teacher checks it.
