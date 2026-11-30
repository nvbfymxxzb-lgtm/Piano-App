# Wishlist

Items the owner has asked for, with the decisions made so far. Nothing here is built unless marked done.

## 0. Hand-position guide (priority)

**Status:** Light level built, awaiting cloud build and a teacher check of the drafted fingerings. Full level (keyboard band) not started.

**Built so far:**
- Setting: Hand guide, Off or Light, default Light (Settings → Practice).
- Light: suggested finger numbers on the music, and a "Move your hand" line before a note that needs the hand to move. A thumb passing under for a neighbouring key doesn't count as a move.
- Off: the app's own fingering is hidden for bundled songs. Imported files keep the fingering they came with.
- Fingerings for the 11 bundled songs are drafted automatically by `tools/draft_fingerings.py` (single notes only; chords have none). They are suggestions, not teacher-checked.
- Welcome screen wording changed: the app now says it can suggest fingering and point out hand moves, but never judges the hands.

**What was asked:** the same kind of help the app gives for keys, but for hands: where to place each hand, whether to shift, and which finger to use, so the learner doesn't develop bad habits. It should be unobtrusive.

**What the app can and can't do:** it can't see the hands, so it can't know which finger was used or where the hand really is. It can know the notes, their order and their pitch span, and a score can carry a suggested fingering. So the guide is advice from the score, and the app only checks that the keys were within reach, not which finger struck them.

**Proposed design:**
- **Finger numbers above the notes** (already supported by the data model and the score display). Shown only when the piece has fingering.
- **Shift markers** on the score, only just before a note that falls outside the current five-key position: a small arrow and "move your hand". They disappear once passed.
- **Hand-span band** on the keyboard picture: a dashed outline of the five keys the hand should cover for the next notes. The dashed shape means the cue isn't colour-only.
- **Three levels**, tied to the existing help setting: Off, Light (finger numbers and shift markers), Full (adds the keyboard band).
- **Wording:** descriptive, never judging the learner's body: "Suggested finger 3", not "wrong finger".
- **After a run:** at most one informational line, such as "measure 5 needs a stretch wider than a five-key span", based on pitches only.

**Needed to build it:**
- Suggested fingerings for the 11 bundled songs, drafted and then checked by a teacher. Today only one song has any fingering data.
- Changing the welcome screen, which says the app "never comments on your posture or fingering". This feature shows suggested fingerings and never comments on the learner's hands, so that line needs rewording.

**Size:** medium. Splits into four steps: show existing fingerings and shift markers, add the level setting, add the keyboard band, add the post-run line. Fingering content is a separate, teacher-checked step.

**Decided:** default Light; draft fingerings now, teacher check later; welcome wording reworded.

## 1. Recognizable music across genres (rock, metal, jazz, pop)

**Status:** seven pieces added (Tchaikovsky's Morning Prayer, Old French Song and March of the Wooden Soldiers; Schumann's Träumerei; Joplin's The Entertainer; Mozart's Rondo alla Turca; Debussy's Clair de Lune). In the Hall of the Mountain King is blocked.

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

**Status:** proposed, not started.

**What was asked:** a sense of the owner's taste. Metallica, Queen, Nirvana, Dream Theater, Led Zeppelin and the Beatles were named as examples. These songs can't be included.

**Idea:** original piano pieces written from scratch, with a driving rock or metal feel and riff-style left-hand patterns. They'd be free to use and copy no existing song.

**Open:** how many pieces, and at what levels. Each would start as a draft and need a teacher check.
