"""Short beginner arrangements transcribed from the linked public-domain editions."""

SCHUMANN = "schumann-foreign-lands"
GRIEG = "grieg-mountain-king"
CHOPIN = "chopin-prelude-e-minor"
MARS = "holst-mars"
HATIKVAH = "hatikvah"


def register(song):
    song(
        SCHUMANN, 2, "Of Foreign Lands and Peoples (theme)", "Robert Schumann, arr.",
        "The opening of Scenes from Childhood. Learn the right-hand melody first, then add the slow bass notes. "
        "Count the short sixteenth note as part of the dotted rhythm.",
        ["m.rhythm", "p.legato", "p.handIndependence"], 1, "2/4", 72,
        """B4:q G5 | F#5:e. E5:s D5:q | B4:q G5 | F#5:e. E5:s D5:q |
           B4:q G5 | E5:e. D5:s C5:q | A4:q D5 | B4:h""",
        """G3:h | C#3:h | D3:h | F#3:h | G3:h | B2:h | C3:q E3 | G3:h""",
        rights="Robert Schumann, Kinderszenen Op. 15 No. 1 (1838), public domain. Simplified for this app.",
        phrases=[[0, 3], [4, 7]],
    )
    opening = "B4:e C#5 D5 E5 F#5 D5 F#5:q | E#5:e C#5 E#5:q E5:e C5 E5:q"
    response = "B4:e C#5 D5 E5 F#5 D5 F#5 B5 | A5:e F#5 D5 F#5 A5:h"
    bass = "B3:w | F#3:h E3 | B3:w | D3:w"
    song(
        GRIEG, 3, "In the Hall of the Mountain King (theme)", "Edvard Grieg, arr.",
        "The quiet opening tune from Peer Gynt. Learn the right-hand rhythm first, then add the held bass notes. "
        "Keep the short notes light and the pulse steady.",
        ["m.rhythm", "m.minorKeys", "p.handIndependence"], 2, "4/4", 78,
        f"{opening} | {response} | {opening} | {response} | B4:w",
        f"{bass} | {bass} | B3:w",
        minor=True,
        rights="Edvard Grieg, Peer Gynt Suite I Op. 46 No. 4, public domain. Simplified for this app.",
        phrases=[[0, 3], [4, 8]],
    )
    song(
        CHOPIN, 3, "Prelude in E minor (opening)", "Frédéric Chopin, arr.",
        "Play the long right-hand melody over quiet, held chords. Listen for the notes that change by a single "
        "semitone in the left hand. Learn the closing run slowly before playing both hands.",
        ["p.blockChords", "p.legato", "m.minorKeys", "m.rhythm"], 1, "2/2", 56,
        """B3:e. B4:s | B4:h. C5:q | B4:h. C5:q | B4:h. C5:q | B4:h. Bb4:q |
           A4:h. B4:q | A4:h. B4:q | A4:h. B4:e. A4:s | A4:h. G#4:q~ |
           G#4:q A4:e B4 D5 C5 E4 A4 | F#4:h. A4:q | F#4:h. A4:q |
           G4:e F#4 C4 B3 D#4 F#4 D5:et C5 B4 | E4:w""",
        """r:q | [G3 B3 E4]:w | [F#3 A3 E4]:h [F#3 A3 Eb4] |
           [F3 A3 Eb4]:h [F3 A3 D4]:q [F3 G#3 D4] |
           [E3 G#3 D4]:h [E3 G3 D4]:q [E3 G3 C#4] |
           [E3 G3 C4]:h [E3 F#3 C4] | [E3 F#3 C4]:h [D#3 F#3 C4] |
           [D3 F#3 C4]:w | [D3 F3 C4]:h [D3 F3 B3] |
           [C3 E3 B3]:q [C3 E3 A3]:h. |
           [B2 E3 A3]:q [B2 D#3 A3] [C3 E3 A3]:h |
           [B2 D#3 A3]:h [C3 E3 A3] | [B2 D#3 A3]:q r:q r:h | [E3 G3 B3]:w""",
        minor=True, pickup=True,
        rights="Frédéric Chopin, Prelude in E minor Op. 28 No. 4, public domain. Simplified for this app.",
        phrases=[[0, 4], [5, 9], [10, 13]],
    )
    mars_rhythm = "G2:et G2 G2 G2:q G2 G2:e G2 G2:q"
    song(
        MARS, 3, "Mars, the Bringer of War (opening)", "Gustav Holst, arr.",
        "Count five beats per measure. The left hand starts each measure with three even notes on beat one, "
        "then keeps the march going. Practise that rhythm alone before adding the long right-hand notes.",
        ["p.handIndependence", "p.dynamics", "m.rhythm"], 0, "5/4", 76,
        """r:w r:q | r:w r:q | G3:h.~ G3:h~ | G3:h. D4:h |
           Eb4:h.~ Eb4:h~ | Eb4:h. r:h | r:w r:q | G3:h.~ G3:h~ |
           G3:h. D4:h | Db4:h. Ab4:h | D4:h. D4:h |
           Db4:h. Ab4:h | G4:h. D5:h | Db5:h.~ Db5:h~ | Db5:h.~ Db5:h~ | Db5:q r:w""",
        " | ".join([mars_rhythm] * 16),
        rights="Gustav Holst, The Planets Op. 32, Mars, the Bringer of War (1921 score), public domain. "
               "Piano reduction written for this app.",
        phrases=[[0, 3], [4, 6], [7, 10], [11, 15]],
    )
    # Melody copied bar by bar from the voice part of "Hatikvoh", arr. A. R. Zagler, in "Zion Songs" (S. Schenker,
    # New York, 1910), printed pages 2-3 (PDF pages 3-4 of the University of Wisconsin scan). Verse then chorus,
    # 16 measures, in the edition's key of D minor. Do not change these notes without that page in front of you.
    song(
        HATIKVAH, 2, "Hatikvah", "Melody as printed in Zion Songs (1910), arr.",
        "The Hope: a verse and its chorus in D minor, from a songbook printed in New York in 1910. The left hand "
        "plays slow bass notes. Count the dotted eighth and sixteenth evenly, and let the chorus rise to the high D.",
        ["m.minorKeys", "m.rhythm", "p.handIndependence"], -1, "4/4", 76,
        """D4:e E4 F4 G4 A4:q A4:e. A4:s | Bb4:e A4 Bb4 D5 A4:h | G4:q G4:e. G4:s F4:q F4 | E4:e D4 E4 F4 D4:q. A3:e |
           D4:e E4 F4 G4 A4:q A4:e. A4:s | Bb4:e A4 Bb4 D5 A4:h | G4:q G4:e. G4:s F4:q F4 | E4:e D4 E4 F4 D4:h |
           D4:q D5 D5 D5 | C5:e D5 C5 Bb4 A4:h | D4:q D5 D5 D5 | C5:e D5 C5 Bb4 A4:h |
           G4:q G4:e. G4:s F4:q F4:e. F4:s | G4:e A4 Bb4 C5 A4:e. G4:s F4:q | G4:q G4 F4 F4 | E4:e D4 E4 F4 D4:h""",
        """D3:w | G2:h D3:h | C3:h F3:h | A2:h D3:h |
           D3:w | G2:h D3:h | C3:h F3:h | A2:h D3:h |
           D3:w | C3:h F3:h | D3:w | C3:h F3:h |
           C3:h F3:h | C3:h F3:h | C3:h F3:h | A2:h D3:h""",
        minor=True,
        rights="Hatikvah, words by N. H. Imber (died 1909), melody as printed in \"Zion Songs\" (S. Schenker, New York, 1910), "
               "public domain. Left hand written for this app.",
        phrases=[[0, 3], [4, 7], [8, 11], [12, 15]],
    )


INTENT = {song_id: {"melody": "right"} for song_id in (SCHUMANN, GRIEG, CHOPIN, HATIKVAH)}
INTENT[MARS] = {"melody": "right", "dynamics": "shaped"}


def provenance(source, edition, measure_map, changes):
    return dict(
        melodySource=source,
        referenceEdition=edition,
        measureMap=measure_map,
        arrangementChanges=changes,
        checks={key: "pending" for key in (
            "pitches", "rhythm", "bass", "accidentals", "repeats", "ties", "phrases", "physicalSpans"
        )},
        signedOffBy=None,
        signedOffOn=None,
    )


PROVENANCE = {
    SCHUMANN: provenance(
        "Schumann, Kinderszenen Op. 15 No. 1, Von fremden Ländern und Menschen.",
        "Leichte Stucke (1900), Mutopia public-domain edition by Ying-Chun Liu. "
        "https://www.mutopiaproject.org/ftp/SchumannR/O15/SchumannOp15No01/",
        "App measures 1–8 follow edition measures 1–8.",
        [
            "The right hand keeps the written opening melody and its dotted rhythms.",
            "The accompaniment is reduced to slow single bass notes. The last bass arrives on G to close the excerpt.",
            "The app uses a steady practice tempo and draft fingering.",
        ],
    ),
    GRIEG: provenance(
        "Grieg, Peer Gynt Suite I Op. 46 No. 4, In the Hall of the Mountain King. Grieg's piano arrangement.",
        "The University Society (1918), Mutopia public-domain edition by Coyau. "
        "https://www.mutopiaproject.org/ftp/GriegE/O46/Dans_l_antre_du_roi_de_la_montagne/",
        "App measures 1–8 map to edition measures 2–9. App measure 9 is an added ending.",
        [
            "The opening octave and fermata are omitted. The melody is moved into the right-hand register.",
            "The right hand follows the written rhythms. The final octave is reduced to its upper note.",
            "Single bass notes, a closing tonic, a steady practice tempo and draft fingering were added for the app.",
        ],
    ),
    CHOPIN: provenance(
        "Chopin, Prelude in E minor, Op. 28 No. 4.",
        "Peters, Herrmann Scholtz (1900b), Mutopia public-domain edition by Roland Goretzki. "
        "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=921",
        "App measures 0–12 map to the edition's pickup and first 12 measures. Measure 13 is an added ending.",
        [
            "The melody keeps the printed rhythm and pitches, with the grace note in measure 11 omitted.",
            "Sustained left-hand chords retain the written harmonies and their changes in place of repeated eighth notes.",
            "A closing E-minor chord, a steady practice tempo and draft fingering were added for the app.",
        ],
    ),
    MARS: provenance(
        "Holst, The Planets, Op. 32, I. Mars, the Bringer of War.",
        "Goodwin & Tabb (1921), University of Toronto scan, printed pages 1–3. "
        "https://archive.org/details/planets00hols/page/n10/mode/2up",
        "App measures 1–16 follow the opening 16 measures of the orchestral score.",
        [
            "A single low G plays the written five-beat timpani and string rhythm at a steady practice tempo.",
            "The right hand plays one line from the bassoons, bass oboe and oboes, moved by octaves to fit the piano.",
            "The orchestra's remaining voices are omitted. Finger numbers are drafts.",
        ],
    ),
    HATIKVAH: provenance(
        "Hatikvah (The Hope), words by Naftali Herz Imber; melody as printed in \"Hatikvoh\", arr. A. R. Zagler, "
        "in \"Zion Songs: Popular Hebrew National Songs\" (S. Schenker, 66 Canal St., New York, 1910), public domain in the US "
        "(published before 1931).",
        "Zion Songs (S. Schenker, 1910), printed pages 2–3, the voice part, verse 1 and chorus; scan by the University of "
        "Wisconsin Digital Collections (PDF pages 3–4). https://asset.library.wisc.edu/1711.dl/QSM274QW3DD278L/E/file-07b6d.pdf "
        "(record: https://digital.library.wisc.edu/1711.dl/GHDQ4FUNPVYX586)",
        "App measures 1–16 follow the voice part's verse (edition measures 5–12, after the four-measure piano introduction) "
        "and chorus (edition measures 13–20).",
        [
            "The right hand plays the printed voice part, verse 1 and chorus, in the edition's key of D minor and rhythm.",
            "The piano introduction, the second verse and its repeat of the chorus are left out.",
            "The left hand is a simple bass written for this app, not Zagler's accompaniment.",
            "A steady practice tempo and draft fingering were added for the app.",
        ],
    ),
}
