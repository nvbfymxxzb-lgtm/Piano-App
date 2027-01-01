"""Public-domain pieces the owner asked for (December 2026), each copied from a named edition.

Each piece is copied or arranged bar by bar from the edition named beside it, kept in tools/sources/ (see SOURCES.md
there; the Canon in D's edition is credited but not kept). Nothing here is written from memory: do not change these
notes without that edition in front of you. Grace notes are left out, because the app cannot grade them, and repeated
sections are played once. Registered from tools/build_songs.py, like tools/beginner_classics.py.
Every finger number is a draft made by tools/draft_fingerings.py.
"""
import re

SWAN_LAKE = "tchaikovsky-swan-lake-theme"
GNOSSIENNE = "satie-gnossienne-1"
HABANERA = "bizet-habanera"
THE_SWAN = "saint-saens-the-swan"
MOONLIGHT = "beethoven-moonlight-sonata"

SONG_IDS = [SWAN_LAKE, GNOSSIENNE, HABANERA, THE_SWAN, MOONLIGHT]

IMSLP = "tools/sources/imslp/"

VIVACE = "tools/sources/vivace/"

PIANOMI = "tools/sources/pianomi/"


def register(song):
    # Swan Lake (Main Theme), easy piano, B minor, quarter = 100: tools/sources/vivace/swan-lake-main-theme-easy-piano.pdf,
    # printed measures 1-27 (pages 1-3). The five empty measures after measure 27 are left out.
    b_arp, e_arp, end_arp = "B3:e D4 F#4 D4 B3 D4 F#4 D4", "B3:e D4 F#4 D4 B3 E4 G4 E4", "B3:e D4 F#4 D4 G3 B3 F#3 A#3"
    rise = "A3:e C#4 E4 C#4 G3 C#4 E4 C#4 | F#3 A3 C#4 A3 F#3 A3 C#4 A3 | E3 G3 B3 G3 E3 G3 B3 G3"
    turn = "C#3:e F3 G#3 F3 F#3 A#3 C#4 A#3"
    song(
        SWAN_LAKE, 3, "Swan Lake (main theme)", "Pyotr Ilyich Tchaikovsky, easy piano",
        "The swans' theme from the ballet, in B minor. The left hand rocks in even eighth notes all the way through; "
        "learn it alone first, then add the long, singing tune. The middle climbs to a loud high C sharp, then the "
        "theme comes back quietly.",
        ["m.minorKeys", "p.brokenChords", "p.handIndependence", "p.dynamics"], 2, "4/4", 100,
        """r:w | r:w | F#5:h B4:e C#5 D5 E5 | F#5:q. D5:e F#5:q. D5:e | F#5:q. B4:e D5 B4 F#4 D5 | B4:h r:e E5 D5 C#5 |
           F#5:h B4:e C#5 D5 E5 | F#5:q. D5:e F#5:q. D5:e | F#5:q. B4:e D5 B4 F#4 D5 | B4:q r:q r:q B4:q |
           C#5:q D5 E5 F#5:e G5 | A5:q. G5:e F#5:q G5:e A5 | B5:q. A5:e G5:q A5:e B5 | C#6:q. B5:e F#5 D5 C#5 B4 |
           C#5:q D5 E5 F#5:e G5 | A5:q. G5:e F#5:q G5:e A5 | B5:q. A5:e G5:q A5:e B5 | C6:q. G5:e E5:q G5:e C6 |
           C#6:q. G#5:e C#6:q. F#5:e | F#5:h B4:e C#5 D5 E5 | F#5:q. D5:e F#5:q. D5:e | F#5:q. B4:e D5 B4 F#4 D5 |
           B4:h r:e E5 D5 C#5 | F#5:h B4:e C#5 D5 E5 | F#5:q. D5:e F#5:q. D5:e | F#5:q. B4:e D5 B4 F#4 D5 | B4:h r:h""",
        f"""{b_arp} | {b_arp} | {e_arp} | {b_arp} | {end_arp} | {e_arp} |
            {e_arp} | {b_arp} | {end_arp} | B3:e D4 F#4 D4 B3:q r:q |
            {rise} | {turn} |
            {rise} | C3:e E3 G3 E3 C3 E3 G3 E3 |
            {turn} | {e_arp} | {b_arp} | {end_arp} |
            {e_arp} | {e_arp} | {b_arp} | {end_arp} | B3:e D4 F#4 D4 B3:h""",
        minor=True,
        rights="Melody by Tchaikovsky (Swan Lake, 1877), public domain. This easy piano arrangement was shared on MuseScore "
               "by willdsc under CC0 1.0 (via PDMX) and printed by vivace-music.org.",
        phrases=[[0, 5], [6, 9], [10, 13], [14, 18], [19, 22], [23, 26]],
    )

    # Gnossienne No. 1, easy piano, transposed to A minor, quarter = 85: tools/sources/vivace/gnossienne-no-1-easy-piano.pdf,
    # printed measures 1-31 (pages 1-2). Each repeated section (1-9, 10-13, 14-19, 20-23) is played once.
    tune = "r:q E5:e G5 F#5:q E5"
    second = "D5:h B4 | D5:h B4 | B4:q A4:h.~ | A4:w"
    a, e, d, a2 = "A3:q [C4 E4]:h [C4 E4]:q", "E3:q [G3 B3]:h [G3 B3]:q", "D3:q [F3 A3]:h [F3 A3]:q", "A2:q [E3 A3]:h [E3 A3]:q"
    song(
        GNOSSIENNE, 3, "Gnossienne No. 1", "Erik Satie, easy piano",
        "Slow and free: Satie's score has no bar lines, so here each bar is one bass note and its chord. The left "
        "hand plays a low note, then the same two-note chord twice; the right hand plays the melody alone. Keep it "
        "quiet and even, and let the long notes hang.",
        ["m.minorKeys", "p.handIndependence", "p.legato"], 0, "4/4", 85,
        f"""{tune} | D#5:h D#5 | {tune} | A5:h A5 | {tune} | D#5:h B4 | B4:q B4:h. | B4:q A4:h.~ | A4:w |
            {second} |
            r:e E5 F#5 G#5 A5 B5 D#6 B5 | A5:q A5:h. | A5:h G#5 | E5:h D#5 | B4:q A4:h.~ | A4:w |
            {second} |
            {tune} | D#5:w | {tune} | A5:w |
            {second}""",
        " | ".join([a] * 6 + [e, a, a] + [d, d, a2, a2] + [a] * 6 + [d, d, a2, a2] + [a2] * 4 + [d, d])
        + " | A2:q [E3 A3]:h.~ | [E3 A3]:w",
        minor=True,
        rights="Composition by Satie (1890, first published 1893), public domain. This easy piano arrangement in A minor was "
               "shared on MuseScore by Didier RAZON under CC0 1.0 (via PDMX) and printed by vivace-music.org.",
        phrases=[[0, 8], [9, 12], [13, 18], [19, 22], [23, 26], [27, 30]],
    )

    # Habanera (Carmen), easy piano, quarter = 135: tools/sources/vivace/habanera-easy-piano.pdf, printed measures 1-60
    # (pages 1-2), all of it. D minor to measure 19, D major from measure 20; the app keeps one key signature (D minor)
    # and writes the major section's F sharps and C sharps as accidentals.
    def bass(x, y):
        return f"D2:q r:e {x}:e {y}:q {x}:q"
    af, bg, ag = bass("A2", "F3"), bass("Bb2", "G3"), bass("A2", "G3")
    af_, bg_ = bass("A2", "F#3"), bass("B2", "G3")
    rh = """r:w | r:w | r:w | r:h D5:q C#5 | C5:e C5:q C5:e B4:q Bb4 |
            A4:q. A4:e G#4:q G4 | F4:e G4 E4 F4 G4:q F4 | E4:q r:q D5:q C#5 | C5:e C5:q C5:e B4:q Bb4 | A4:q. A4:e G4:q F4 |
            E4:e F4 D4 E4 F4:q E4 | [A3 D4]:h D4:q C#5 | C5:e C5:q C5:e B4:q Bb4 | A4:q. A4:e G#4:q G4 | F4:e G4 E4 F4 G4:q F4 |
            E4:q r:q D5:q C#5 | C5:e C5:q C5:e B4:q Bb4 | A4:q. A4:e G4:q F4 | E4:e F4 D4 E4 F4:q E4 | D4:q r:q D4:q C#5 |
            C5:e C5:q C5:e B4:q Bb4 | A4:q r:e A4:e G#4:q G4 | F#4:e G4 E4 F#4 G4:q F#4 | E4:q r:q D5:q C#5 | C5:e C5:q C5:e B4:q A#4 |
            A4:q r:e A4:e G5:q F#5 | E5:e F#5 D5 E5 F#5:q E5 | D5:q r:e A4:e D4:q E4 | F#4:q. A4:e F#4:q E4 | D4:q. E4:e F#4:q G4 |
            A4:e A4 A4 A4 B4:q A4 | G4:q r:e B4:e E4:q F#4 | G4:q. B4:e G4:q F#4 | E4:q. F#4:e G4:q A4 | B4:e B4 B4 B4 C#5:q B4 |
            A4:q r:e A5:e D5:q E5 | F#5:q r:e A4:e F#4:q E4 | D4:q. E4:e F#4:q G4 | A4:e A4 A4 A4 D5:q C#5 | G4:q r:e B4:e E5:q F#5 |
            G5:q r:e B4:e G4:q F#4 | E4:q. F#4:e G4:q A4 | C#5:e B4:q A4:e G4 F#4:q E4:e | D4:q r:e A4:e D5:q E5 | F#5:q r:e A5:e F#5:q E5 |
            D5:q r:e E5:e F#5:q G5 | A5:e A5 A5 A5 B5:q A5 | G5:q r:e B4:e E5:q F#5 | G5:q r:e B5:e G5:q F#5 | E5:q r:e F#5:e G5:q A5 |
            B4:e B4 B4 B4 C#5:q B4 | A4:q r:e A4:e D5:q E5 | F#5:q r:e A4:e F#4:q E4 | D4:q. E4:e F#4:q G4 | A4:e A4 A4 A4 D5:q C#5 |
            G4:q r:e B4:e E5:q F#5 | G5:q r:e B4:e G4:q F#4 | E4:q. F#4:e G4:q A4 | C#5:e B4 G#4 A4 F#5:q. E5:e | D5:q r:e A5:e D5:h"""
    lh = ([af] * 7 + [bg] * 3 + [ag] + [af] * 4 + [bg] * 3 + [ag]            # measures 1-19, D minor
          + [af_] * 4 + [bg_] * 3 + [ag] + [af_] * 3 + [af_] + [bg_] * 3   # measures 20-34
          + ["D2:q r:e C#3:e A3:q A2"] + [af_] * 4 + [bg_] * 2                # measures 35-41
          + [bg_, "D2:q r:q r:h"] + [af_] * 4 + [bg_] * 3                     # measures 42-50
          + [ag] + [af_] * 4 + [bg_] * 3 + ["D2:h. r:q", "D3:q r:e A2:e D2:h"])  # measures 51-60
    song(
        HABANERA, 4, "Habanera (Carmen)", "Georges Bizet, easy piano",
        "Carmen's song from the opera. The left hand keeps the habanera rhythm all the way through: a low D, a short "
        "rest, then three notes; play it alone until it swings. The tune slides down by half steps in D minor, then "
        "turns bright in D major for the refrain.",
        ["m.minorKeys", "m.majorKeys", "m.rhythm", "p.handIndependence"], -1, "4/4", 135,
        rh, " | ".join(lh),
        minor=True,
        rights="Composition by Bizet (Carmen, 1875), public domain. Easy arrangement by Vivace Music (vivace-music.org), "
               "simplified from James Brigham's CC0 1.0 MuseScore score; used on the owner's confirmation (16 December "
               "2026) that it is public domain.",
        phrases=[[0, 3], [4, 11], [12, 18], [19, 26], [27, 34], [35, 42], [43, 50], [51, 59]],
    )

    # The Swan (Le Cygne), Saint-Saens: the cello melody of the Durand & Schoenewerk edition [1887], plate D.S. 3767
    # (tools/sources/imslp/IMSLP526291-le-cygne-durand-1887.pdf, score pages 1-3 = PDF pages 7-9), edition measures
    # 1-5 and 18-27: the introduction, the first phrase, then the last statement of the theme to the end. The cello
    # line (tenor clef) is played an octave higher by the right hand. The left hand takes the first three notes of
    # each half-measure of the piano's broken chords, as quarter notes. An easy sheet the owner had ChatGPT make
    # was checked against this edition first; most of it did not match (see the provenance), so this replaces it.
    def lh(a, b, c, d, e, f):
        return f"{a}:q {b} {c} {d} {e} {f}"
    song(
        THE_SWAN, 3, "The Swan (Le Cygne)", "Camille Saint-Saëns, easy piano",
        "The cello's famous slow song from The Carnival of the Animals, in G major. The right hand sings the long "
        "melody; the left hand rocks gently in even quarter notes underneath. Let every long note sound for its full "
        "count, and keep the left hand very soft.",
        ["p.legato", "p.handIndependence", "m.majorKeys", "m.compoundMeter"], 1, "6/4", 60,
        """r:w r:h | G5:q F#5 B4 E5 D5 G4 | A4:h~ A4:e B4 C5:h r:q | E4:h F#4:e G4 A4 B4 C5 D5 E5 F#5 |
           B5:h.~ B5:e r:e r:q r:q |
           G5:q F#5 B4 E5 D5 G4 | A4:h~ A4:e B4 C5:h r:q | E4:h F#4:e G4 A4 B4 C5 D5 E5 F#5 | B5:w. |
           B5:q A5 E5 G5 F#5 C5 | E5:q D5 G4 A4 B4 G4 | B4:h. C5:q D5 B4 | E5:h. E5:q F#5 D5 | G5:w.~ |
           G5:h.~ G5:e r:e r:q r:q""",
        " | ".join([
            lh("G2", "D3", "G3", "G2", "D3", "G3"), lh("G2", "D3", "G3", "G2", "D3", "G3"),
            lh("G2", "E3", "A3", "G2", "E3", "A3"), lh("G2", "E3", "A3", "G2", "D3", "A3"),
            lh("G2", "D3", "G3", "G2", "D3", "G3"),
            lh("G2", "D3", "G3", "G2", "D3", "G3"), lh("G2", "E3", "A3", "G2", "E3", "A3"),
            lh("G2", "E3", "A3", "G2", "D3", "A3"), lh("G2", "D3", "G3", "E2", "B2", "G#3"),
            lh("A2", "E3", "A3", "A2", "F#3", "A3"), "B2:q D3 G3 [E2 C3]:h.", "D3:e G3 B3 G3 D4 B3 r:h.",
            "[D2 D3]:q r:q r:q r:h.", "[G2 D3]:w.~", "[G2 D3]:h.~ [G2 D3]:e r:e r:q r:q",
        ]),
        rights="Composition by Saint-Saëns (Le Cygne, published 1887), public domain. Easy arrangement made for this app "
               "from the Durand & Schoenewerk edition (1887).",
        phrases=[[0, 4], [5, 8], [9, 12], [13, 14]],
    )

    # Moonlight Sonata, first movement (Piano Sonata No. 14 in C sharp minor, Op. 27 No. 2, Adagio sostenuto), from
    # tools/sources/pianomi/moonlight-sonata-1st-movement.pdf (Timbo101's CC0 transcription, printed by pianomi.app):
    # edition measures 1-9 (the four-bar opening and the melody's first phrase), then 58-60 (the closing cadence
    # back to the home key) and the last chord, measure 69. Transposed from C sharp minor to A minor (every note a
    # major third lower) for ease. Measures 1-4: the right hand plays the edition's triplet broken chords an octave
    # higher, the left hand the bass octaves. From measure 5 the left hand takes over the triplets at the printed
    # pitch and the right hand plays the melody an octave higher; the bass octaves are left out there.
    def trip(*chords):
        return " ".join(f"{a}:et {b} {c}" for a, b, c in chords)
    am, am_lo = ("E3", "A3", "C4"), ("C3", "E3", "A3")
    song(
        MOONLIGHT, 4, "Moonlight Sonata (opening)", "Ludwig van Beethoven, easy piano",
        "The famous slow opening, moved to A minor so there are few black keys. Even three-note broken chords "
        "(triplets) flow all the way through: the right hand plays them in the first four bars over deep bass "
        "octaves, then the left hand takes them over while the right hand sings the quiet tune. Keep the triplets "
        "soft and even, and fit the short note before each long one just after the last triplet note.",
        ["p.brokenChords", "p.handIndependence", "m.minorKeys", "m.rhythm"], 0, "2/2", 54,
        " | ".join([
            trip(("E4", "A4", "C5"), ("E4", "A4", "C5"), ("E4", "A4", "C5"), ("E4", "A4", "C5")),
            trip(("E4", "A4", "C5"), ("E4", "A4", "C5"), ("E4", "A4", "C5"), ("E4", "A4", "C5")),
            trip(("F4", "A4", "C5"), ("F4", "A4", "C5"), ("F4", "Bb4", "D5"), ("F4", "Bb4", "D5")),
            trip(("E4", "G#4", "D5"), ("E4", "A4", "C5"), ("E4", "A4", "B4"), ("D4", "G#4", "B4")),
            "r:h r:q E5:e. E5:s", "E5:h. E5:e. E5:s", "E5:h F5:h", "E5:h D5:q G5:q", "C5:q r:q r:h",
            "D5:h E5:q F5:q", "E5:h E5:h", "A4:q r:q r:h", "[C4 E4 A4]:w",
        ]),
        " | ".join([
            "[A1 A2]:w", "[G1 G2]:w", "[F1 F2]:h [D1 D2]:h", "[E1 E2]:h [E1 E2]:h",
            trip(am_lo, am, am, am),
            trip(("E3", "B3", "D4"), ("E3", "B3", "D4"), ("E3", "B3", "D4"), ("E3", "B3", "D4")),
            trip(am, am, ("F3", "A3", "D4"), ("F3", "A3", "D4")),
            trip(("E3", "G3", "C4"), ("E3", "G3", "C4"), ("F3", "G3", "B3"), ("F3", "G3", "B3")),
            trip(("E3", "G3", "C4"), ("E3", "G3", "C4"), ("E3", "G3", "C4"), ("E3", "G3", "C4")),
            trip(("D3", "A3", "B3"), ("D3", "A3", "B3"), ("E3", "A3", "B3"), ("F3", "A3", "B3")),
            trip(am, am, ("D3", "G#3", "B3"), ("D3", "G#3", "B3")),
            trip(am_lo, am, am, am),
            "[A1 E2 A2]:w",
        ]),
        minor=True,
        rights="Composition by Beethoven (Op. 27 No. 2, published 1802), public domain. Easy arrangement made for this "
               "app from Timbo101's CC0 1.0 transcription (printed by pianomi.app), transposed to A minor.",
        phrases=[[0, 3], [4, 8], [9, 12]],
    )


# Finger numbers that replace the draft for single notes, as in tools/build_songs.py's FINGER_OVERRIDES:
# {song id: {hand: {index among that hand's single-note attacks: finger}}}.
# The Swan, bars 4 and 8: the rising G major scale (E4 up to F#5) takes the standard scale fingering, thumb on G and C
# (tools/test_scale_runs.py); the draft generator had the thumb on E and A.
_SCALE = {0: 3, 1: 4, 2: 1, 3: 2, 4: 3, 5: 1, 6: 2, 7: 3, 8: 4}
# Moonlight Sonata, bar 4: the last right-hand triplet, D4-G#4-B4, takes 1-3-5 (the draft had 1-2-3, which puts
# 2 and 3 a minor third apart on G# and B); attacks 45-47 (bars 1-3 hold 36 single notes, then six in bar 4).
FINGER_OVERRIDES = {
    THE_SWAN: {"rh": {start + i: f for start in (9, 28) for i, f in _SCALE.items()}},
    MOONLIGHT: {"rh": {45: 1, 46: 3, 47: 5}},
}

INTENT = {
    SWAN_LAKE: {"melody": "right"},
    GNOSSIENNE: {"melody": "right", "touch": "legato"},
    HABANERA: {"melody": "right"},
    THE_SWAN: {"melody": "right", "touch": "legato"},
    MOONLIGHT: {"melody": "right", "touch": "legato"},
}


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
    SWAN_LAKE: provenance(
        "Pyotr Ilyich Tchaikovsky, Swan Lake, Op. 20 (1875–77, first published 1877): the main theme. Public domain.",
        "Swan Lake (Main Theme), easy piano, B minor: an arrangement shared on MuseScore by willdsc under CC0 1.0 (via the "
        "PDMX collection), as printed by vivace-music.org (3 pages), downloaded by the owner on 16 December 2026. "
        f"Kept in this repository: {VIVACE}swan-lake-main-theme-easy-piano.pdf",
        "App bars 1–27 follow the sheet's bars 1–27. The five empty bars after bar 27 are left out.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Both hands are copied note for note from the easy piano sheet, in its key of B minor and its rhythm.",
            "The sheet's dynamics and slurs are not shown. The tempo is the sheet's, quarter note = 100.",
            "Draft fingering was added for the app; the sheet prints none.",
        ],
    ),
    GNOSSIENNE: provenance(
        "Erik Satie, Gnossienne No. 1 (1890, first published 1893). Public domain.",
        "Gnossienne No. 1, easy piano, transposed to A minor: an arrangement shared on MuseScore by Didier RAZON under "
        "CC0 1.0 (via the PDMX collection), as printed by vivace-music.org (2 pages), downloaded by the owner on "
        f"16 December 2026. Kept in this repository: {VIVACE}gnossienne-no-1-easy-piano.pdf",
        "App bars 1–31 follow the sheet's bars 1–31. Each repeated section (bars 1–9, 10–13, 14–19 and "
        "20–23) is played once.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Both hands are copied note for note from the easy piano sheet, in its key of A minor (Satie wrote it in "
            "F minor) and its rhythm.",
            "The grace notes are left out: the app cannot grade them.",
            "The repeat signs are not followed: each section is played once.",
            "The tempo is the sheet's, quarter note = 85. Draft fingering was added for the app; the sheet prints none.",
        ],
    ),
    HABANERA: provenance(
        "Georges Bizet, Carmen (1875), Act I, the Habanera (\"L'amour est un oiseau rebelle\"). Public domain.",
        "Habanera (Carmen), easy piano: the Vivace Music easy arrangement, simplified from James Brigham's CC0 1.0 "
        "MuseScore score (via PDMX), used on the owner's confirmation (16 December 2026) that it is public domain; "
        "printed by vivace-music.org (2 pages), downloaded by the owner on 16 December 2026. "
        f"Kept in this repository: {VIVACE}habanera-easy-piano.pdf",
        "App bars 1–60 follow the sheet's bars 1–60, all of it.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Both hands are copied note for note from the easy piano sheet, in its keys and rhythm.",
            "The sheet changes from D minor to D major at bar 20. The app keeps one key signature (D minor) "
            "throughout and writes the major section's F sharps and C sharps as accidentals: the notes are the same.",
            "The sheet's dynamics and its tempo words (Allegretto quasi Andantino) are not shown. The tempo is the "
            "sheet's, quarter note = 135. Draft fingering was added for the app; the sheet prints none.",
        ],
    ),
    THE_SWAN: provenance(
        "Camille Saint-Saëns, Le Cygne (The Swan), No. 13 of Le Carnaval des animaux (1886; published separately for "
        "cello and piano in 1887). Public domain.",
        "Durand & Schoenewerk, Paris [1887], plate D.S. 3767, cello and piano: IMSLP #526291 (BnF scan), downloaded by "
        f"the owner on 16 December 2026. Kept in this repository: {IMSLP}IMSLP526291-le-cygne-durand-1887.pdf (score pages "
        "1–3 are PDF pages 7–9).",
        "App bars 1–5 follow edition bars 1–5; app bars 6–15 follow edition bars 18–27 (the last "
        "statement of the theme, to the final G). Edition bars 6–17 and the closing rest bar 28 are left out.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Easy arrangement AI-assisted, made for this app at the owner's request, checked and corrected against the "
            "Durand & Schoenewerk edition (1887) by the new-songs chat.",
            "The owner's AI-made easy sheet (in C major, 16 bars) was checked first. Its bars 2–5 matched the "
            "edition's 2–5 a fourth higher; its bars 6–9 repeated 2–5 where the edition modulates, and its bars "
            "10–14 are not in the edition. So the arrangement was rewritten from the edition rather than corrected "
            "note by note.",
            "The right hand plays the cello melody exactly as printed, in the edition's key of G major and its rhythm, an "
            "octave higher (the cello part is in tenor clef).",
            "The left hand plays, as quarter notes, the first three notes of each half-bar of the edition's "
            "broken-chord accompaniment; in bars 23–25 the edition's own left-hand notes, simplified. In the last two "
            "bars the left hand holds a G chord in place of the edition's high broken chords.",
            "The piano's right-hand sixteenth notes are left out. The edition gives no metronome mark (Adagio); the app "
            "uses quarter note = 60. Draft fingering was added for the app.",
        ],
    ),
    MOONLIGHT: provenance(
        "Ludwig van Beethoven, Piano Sonata No. 14 in C sharp minor, Op. 27 No. 2 (\"Sonata quasi una fantasia\", "
        "published 1802), first movement, Adagio sostenuto. Public domain.",
        "Moonlight Sonata (1st movement), the complete movement in C sharp minor as Beethoven wrote it (not simplified): "
        "a MuseScore transcription by Timbo101, dedicated to the public domain (CC0 1.0), \"checked and corrected by "
        "Pianomi\", as printed by pianomi.app (5 pages), downloaded by the owner on 17 December 2026. Kept in this "
        f"repository: {PIANOMI}moonlight-sonata-1st-movement.pdf (bars 1–9 on page 1, bars 58–60 on page 4, bar 69 on page 5).",
        "App bars 1–9 follow edition bars 1–9 (the four-bar opening and the melody's first phrase); app "
        "bars 10–12 follow edition bars 58–60 (the closing cadence back to the home key); app bar 13 is the "
        "edition's last chord, bar 69. Edition bars 10–57 and 61–68 are left out.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 17 December 2026); "
            "the owner has not compared it yet.",
            "Easy arrangement made for this app at the owner's request (17 December 2026) by the new-songs chat; every "
            "note checked against the pianomi.app transcription. It is a modern transcription, not a historical edition.",
            "Transposed from C sharp minor (four sharps) to A minor (no sharps or flats) for ease: every note a major "
            "third lower.",
            "Bars 1–4: the right hand plays the edition's triplet broken chords an octave higher; the left hand "
            "plays the edition's bass octaves.",
            "Bars 5–12: the left hand plays the edition's triplet broken chords at the printed pitch, and the right "
            "hand plays the melody an octave higher, in the edition's rhythm (the dotted eighth and sixteenth kept). "
            "The bass octaves are left out there. In bars 5 and 12 the first triplet starts lower, as in the edition "
            "(E3-G#3-C#4 there, C3-E3-A3 in the app). In bar 9 the triplet's top note, which the edition shares "
            "with the melody, is played by the left hand.",
            "Bar 13: the edition's last chord, the right hand's notes an octave higher.",
            "In bar 12 the left hand's coda figure (the dotted rhythm on the low G sharp) is left out.",
            "The edition's dynamics (sempre pp), pedal marks and fermata are not shown. The tempo is the edition's, "
            "quarter note = 54, alla breve. Draft fingering was added for the app; the edition prints none.",
        ],
    ),
}


# ---------------------------------------------------------------------------------------------------------------------
# Bach, Toccata in D minor, BWV 565: the opening (added 17 December 2026, branch claude/new-song-bach-toccata). Its own
# block, so other songs can be added to this file without touching it.
#
# Copied from Mutopia piece 1780 (typeset from the Bach-Gesellschaft Ausgabe, Band 15, 1867), edition measures 1-3:
# tools/sources/mutopia/toccata-and-fugue-bwv565.pdf (page 1), .ly and .mid; every pitch and length below was read from
# that MIDI and checked against the printed page. The app's shortest note is a sixteenth, so every note value is written
# four times longer (the edition's 64th notes become sixteenths, its eighth notes half notes): one beat of the edition
# is one app measure, and the rhythm keeps its exact proportions. Edition measure 1 = app measures 1-4, 2 = 5-8,
# 3 (beats 1-2) = 9-10. The edition's octaves are thinned to one note per hand: the first falling figure (manual, both
# octaves) is the right hand's lower line (A4), the second keeps the edition's own split (right hand A4 line, left hand A3
# line), the third (left hand, both octaves) the left hand's bottom line. The pedal's low D is the left hand's in
# measure 7; under the chord it keeps sounding with the sustain pedal (one hand cannot hold D2 and the chord).
TOCCATA = "bach-toccata-d-minor"
SONG_IDS.append(TOCCATA)
MUTOPIA = "tools/sources/mutopia/"

_register_before_toccata = register


def register(song):
    _register_before_toccata(song)
    song(
        TOCCATA, 3, "Toccata in D minor (opening)", "Johann Sebastian Bach, BWV 565, simplified",
        "The famous start of Bach's organ Toccata. A long A, then a fast fall to D, three times: "
        "first the right hand, then both hands an octave apart, then the left hand, lower still. Then a low D, and a dark chord "
        "that turns to D major. Press the sustain pedal on the low D and keep it down to the end, so the D sounds "
        "under the chord. Hold each long A for its full count.",
        ["m.minorKeys", "p.handIndependence", "p.pedal", "m.seventhChords"], -1, "4/4", 72,
        """A4:h r:e G4:s F4 E4 D4 C#4:e | D4:q r:q r:h |
           A4:h r:e E4:e F4 C#4 | D4:q r:q r:h |
           r:w | r:w |
           r:w | [Bb3 C#4 E4]:w~ | [Bb3 C#4 E4]:w | [A3 D4]:w""",
        """r:w | r:w |
           A3:h r:e E3:e F3 C#3 | D3:q r:q r:h |
           A2:h r:e G2:s F2 E2 D2 C#2:e | D2:q r:q r:h |
           D2:w | [C#3 E3]:w~ | [C#3 E3]:w | D3:w""",
        lh2="- | - | - | - | - | - | - | G3:w~ | G3:w~ | G3:q E3 F#3:h",
        minor=True,
        rights="Composition by J. S. Bach (died 1750), public domain. Easy arrangement made for this app from the "
               "Bach-Gesellschaft edition (1867) as typeset by the Mutopia Project (piece 1780, public domain).",
        phrases=[[0, 1], [2, 3], [4, 5], [6, 9]],
    )


# Index = position among that hand's single-note attacks. Right hand, bar 3 (A4, then E4 F4 C#4 D4): the draft had the
# thumb on A4 and again on E4, then 5 on the F beside it; here 5 on A4, then the hand C#4-2 D4-3 E4-4 F4-5 (no thumb on
# the black key, levels 1-3). Left hand, bar 10: the draft put the thumb on D3 while the thumb holds G3 in the second
# voice; D3 takes 5.
FINGER_OVERRIDES[TOCCATA] = {
    "rh": {7: 5, 8: 4, 9: 5, 10: 2, 11: 3},
    "lh": {13: 5},
}

INTENT[TOCCATA] = {}

PROVENANCE[TOCCATA] = provenance(
    "Johann Sebastian Bach, Toccata and Fugue in D minor, BWV 565, for organ: the Toccata's opening (Adagio). "
    "Public domain.",
    "Bach-Gesellschaft Ausgabe, Band 15 (ed. Wilhelm Rust; Leipzig: Breitkopf & Härtel, 1867), pages 267–275, as "
    "typeset by the Mutopia Project: piece 1780 (Mutopia-2011/09/11-1780, typesetter Anonymous, LilyPond header "
    "source \"Bach-Gesellschaft Ausgabe, 1867\", copyright \"Public Domain\"), downloaded 17 December 2026 by the owner (the PDF) and the new-songs chat. Kept in "
    f"this repository: {MUTOPIA}toccata-and-fugue-bwv565.pdf (bars 1–3 are on page 1), with its .ly and .mid. The "
    "Bach-Gesellschaft scan itself is IMSLP #01335; it was not downloaded (IMSLP asks a person to confirm each "
    "download), so the Mutopia typesetting is the edition of record.",
    "App bars 1–10 follow edition bars 1–3 (to beat 2 of bar 3), with every note value four times "
    "longer: one edition beat is one app bar. Edition bar 1 = app bars 1–4, bar 2 = app bars "
    "5–8, bar 3, beats 1–2 = app bars 9–10. The rest of bar 3 (two beats of rest and the sixteenth note "
    "that leads into the Prestissimo) and everything after it are left out, the Fugue included.",
    [
        "Compared with the source by the coordinator chat (automated, on the owner's request, 17 December 2026); "
        "the owner has not compared it yet.",
        "Easy arrangement AI-assisted, made for this app at the owner's request by the new-songs chat; every pitch "
        "and length was read from the Mutopia MIDI and checked against Mutopia's printed page 1.",
        "Note values are written four times longer than the edition's (64th notes become sixteenths), because the "
        "app's shortest note is a sixteenth; the rhythm keeps its proportions. The tempo, quarter note = 72 in the "
        "app's longer values, is the app's choice for learning (the edition says Adagio, then Prestissimo from "
        "bar 4, and gives no metronome mark).",
        "The organ's octaves are thinned to one note per hand. App bars 1–2 (the first figure, both octaves in "
        "the manual): the right hand plays the lower line, from A4; the A5 line is left out, so the hand stays in "
        "one place for the first two figures. Bars 3–4: as the "
        "edition splits them, the right hand plays the A4 line and the left hand the A3 line. Bars 5–6 (the "
        "third figure, both octaves in the left hand): the left hand plays the bottom line, from A2; the A3 line is "
        "left out.",
        "The edition (Mutopia's typesetting) marks a short-trill sign (Pralltriller), under a fermata, on each "
        "opening A; it is left out because the app cannot grade ornaments, so each A is played once and held. The fermatas are not shown; the rests after each figure "
        "give the pause.",
        "The pedal's low D (D2) is played by the left hand in app bar 7. In the edition it sounds on under the "
        "chord until app bar 9; on the piano one hand cannot hold it and the chord, so the app writes it once "
        "and the player keeps it sounding with the sustain pedal (the description says so).",
        "The chord (edition bar 2, beat 4) is arpeggiated in the edition; the app plays it as one block chord: "
        "right hand B♭3 C♯4 E4, left hand C♯3 E3 G3, exactly the edition's notes. Its resolution in app bar 10 is "
        "as printed: right hand A3 and D4; left hand D3, with the held G3 moving to E3 and F♯3 above it (a second "
        "voice).",
        "Draft fingering was added for the app; the edition prints none.",
        "The Fugue is not included: it fills most of the edition's 143 bars with four-voice counterpoint, far "
        "beyond this song's level, and cannot be thinned to a learner's two hands without rewriting it.",
    ],
)


# ---------------------------------------------------------------------------------------------------------------------
# Simplified Moonlight Sonata (added 19 December 2026, branch claude/new-song-simplified-moonlight). Its own block, so other
# songs can be added to this file without touching it. A separate song from the Moonlight opening above.
#
# Copied note for note from the owner's own arrangement, tools/sources/own-arrangements/simplified-moonlight-sonata.pdf
# (70 measures, 9 pages, D minor, 4/4, quarter = 58; made by the owner with ChatGPT, no copyright claimed; see SOURCES.md
# there). Every note, rest, accidental and length was read from the PDF's own drawing data and checked bar by bar against
# the page at 300 dpi. Triplets are written :et, as in the Moonlight opening. The bars are listed one per line so a single
# bar can be found and changed; each bar states its first duration. Because an AI made the arrangement, it was also
# compared bar by bar with Beethoven's text (tools/sources/pianomi/, one semitone higher in D minor); the differences are
# listed in docs/song-checks/simplified-moonlight-sonata.md and wait for the owner's decision.
MOONLIGHT_SIMPLIFIED = "beethoven-moonlight-sonata-simplified"
SONG_IDS.append(MOONLIGHT_SIMPLIFIED)
OWN = "tools/sources/own-arrangements/"

# One string per app measure. Where a measure says "fixed", the owner's PDF prints something else (shown in
# brackets) and the app follows Beethoven instead: see the provenance and docs/song-checks/simplified-moonlight-sonata.md.
_MS_RH = [
    "A3:et D4 F4 A3 D4 F4 A3 D4 F4 A3 D4 F4",  # 1
    "A3:et D4 F4 A3 D4 F4 A3 D4 F4 A3 D4 F4",  # 2
    "Bb3:et D4 F4 Bb3 D4 F4 Bb3 Eb4 G4 Bb3 Eb4 G4",  # 3
    "A3:et C#4 G4 A3 D4 F4 A3 D4 E4 G3 C#4 E4",  # 4
    "A3:et D4 F4 A3 D4 F4 r:q A4:et r A4",  # 5
    "A4:q r r A4:et r A4",  # 6
    "A4:q r Bb4 r",  # 7
    "A4:q r G4 C5",  # 8, fixed (printed bar 8: [G4 A4]; Beethoven A4 only)
    "F4:q r r r",  # 9
    "r:q r r Ab4:et r Ab4",  # 10
    "Ab4:q r r Ab4:et r Ab4",  # 11
    "Ab4:q r r G4:et r G4",  # 12
    "G4:q r Ab4 F4",  # 13
    "G4:q r G4 r",  # 14
    "r:h r:q C5:q",  # 15, fixed (printed bars 15-16: an invented tune over two bars, made one bar as in Beethoven)
    "Db5:h. B4:q",  # 16, fixed (printed bar 17: C#5)
    "C5:h. C5:q",  # 17
    "Db5:h. B4:q",  # 18, fixed (printed bar 19: C#5)
    "C5:h C5",  # 19
    "C5:h Bb4",  # 20
    "Ab4:h G4",  # 21
    "D4:h D4:q D4",  # 22
    "G4:q r r D5:et r D5",  # 23
    "D5:h. D5:et r D5",  # 24
    "D5:h C#5:q D5",  # 25
    "E5:h. E5:q",  # 26
    "F5:h E5:q D5",  # 27
    "C#5:q A4 Bb4 G4",  # 28, fixed (printed bar 29: A3)
    "r:q A4 Bb4 G4",  # 29, fixed (printed bar 30: A3)
    "r:q D5 F5 D5",  # 30
    "r:q D4 F4 D4",  # 31
    "E4:et Bb4 G4 C#4 Bb4 E4 C#4 G4 E4 Bb4 G4 C#5",  # 32
    "F4:et D4 A3 F4 D4 A3 F4 D5 A4 F5 D5 A4",  # 33
    "D4:et G#4 F4 B4 G#4 D4 B4 F4 D4 G#4 B4 F4",  # 34, fixed (printed bar 35: Ab4)
    "G4:et C#5 Bb4 E5 C#5 G5 E5 C#5 G5 E5 C#5 G5",  # 35
    "C#5:et G5 Bb4 E5 G5 C#5 E5 Bb4 C#5 G4 Bb4 E4",  # 36
    "G4:et C#4 E4 Bb4 C#4 G4 Bb4 E4 G4 D4 G4 Bb4",  # 37
    "C#4:et G4 A4 Bb4 A4 G4 E4 G4 Bb4 D4 G4 Bb4",  # 38
    "C#4:et G4 A4 Bb4 A4 G4 Eb4 G4 Bb4 D4 G4 Bb4",  # 39
    "C#4:et G4 A4 Bb4 A4 G4 D4 F4 Bb3 D4 F4 Bb3",  # 40, fixed (printed bar 41: A3; Beethoven Bb major)
    "E4:et Bb4 D4 E4 Bb4 D4 E4 A3 C#4 E4 G4 C#4",  # 41
    "F4:et A3 D4 A3 D4 F4 A3 D4 F4 A3 D4 F4",  # 42
    "A4:h. A4:et r A4",  # 43, fixed (printed bar 44: A3)
    "A4:h Bb4",  # 44, fixed (printed bar 45: A3)
    "A4:h G4:q C5",  # 45, fixed (printed bar 46: A3)
    "F4:q r r C5:et r C5",  # 46
    "C5:h. C5:et r C5",  # 47
    "C5:h C#5:q D5",  # 48
    "E5:h F5",  # 49
    "Eb5:h C#5",  # 50
    "D5:h. D5:q",  # 51
    "Eb5:h. C#5:q",  # 52
    "D5:h. D5:q",  # 53
    "Eb5:h. C#5:q",  # 54
    "D5:h D5",  # 55
    "C5:h. C5:q",  # 56
    "Bb4:q Bb4 A4 A4",  # 57, fixed (printed bar 58: A3)
    "G4:h A4:q Bb4",  # 58, fixed (printed bar 59: A3)
    "A4:h A4",  # 59, fixed (printed bar 60: A3)
    "A3:et D4 F4 A3 D4 F4 A3 D4 F4 A3 D4 F4",  # 60
    "A3:et E4 G4 A3 E4 G4 A3 E4 G4 A3 E4 G4",  # 61
    "A3:et F4 D4 A4 F4 D5 A4 F5 D5 A5 F5 D5",  # 62
    "C#5:et E5 Bb4 C#5 G4 Bb4 E4 G4 Bb4 Bb4 A4 G4",  # 63
    "A3:et F4 D4 A4 F4 D5 A4 F5 D5 A5 F5 D5",  # 64
    "C#5:et E5 Bb4 C#5 G4 Bb4 E4 G4 Bb4 Bb4 A4 G4",  # 65
    "F4:et A3 D4 F4 D4 A3 D4 F4 A3 A3 F4 D4",  # 66
    "r:et D4 F4 A4 F4 D4 r:h",  # 67, fixed (printed bar 68: whole rest; Beethoven's broken chord)
    "r:h D4",  # 68
    "F4:w",  # 69
]
_MS_LH = [
    "D3:w",  # 1
    "C3:w",  # 2
    "Bb2:h G2",  # 3
    "A2:w",  # 4
    "D3:h D3:et F3 A3 D3 F3 A3",  # 5
    "C#3:et E3 A3 C#3 E3 A3 C#3 E3 G3 C#3 E3 A3",  # 6
    "D3:et F3 A3 D3 F3 A3 D3 G3 Bb3 D3 G3 Bb3",  # 7
    "C3:et F3 A3 C3 F3 A3 C3 E3 Bb3 C3 E3 Bb3",  # 8, fixed (printed bar 8: C E G; Beethoven C7)
    "F3:et A3 C4 F3 A3 C4 F3 A3 C4 F3 A3 C4",  # 9, fixed (printed bar 9: F3 A2 C4)
    "F3:et Ab3 C4 F3 Ab3 C4 F3 Ab3 C4 F3 Ab3 C4",  # 10
    "Eb3:et Gb3 C4 Eb3 Gb3 C4 Eb3 Gb3 C4 Eb3 Gb3 C4",  # 11
    "Db3:et F3 Ab3 Db3 F3 Ab3 D3 F3 Ab3 D3 F3 G3",  # 12
    "C3:et Eb3 G3 C3 Eb3 G3 C3 D3 F3 Ab2 C3 F3",  # 13
    "G2:et C3 Eb3 G2 C3 Eb3 G2 B2 D3 G2 B2 D3",  # 14
    "C3:et Eb3 G3 C3 Eb3 G3 C3 E3 G3 C3 E3 G3",  # 15, fixed (printed bars 15-16: G2 C3 Eb3, G2 C3 G2, then C E G)
    "C3:et F3 Ab3 C3 F3 Ab3 C3 F3 Ab3 C3 F3 Ab3",  # 16
    "C3:et E3 G3 C3 E3 G3 C3 E3 G3 C3 E3 G3",  # 17
    "C3:et F3 Ab3 C3 F3 Ab3 C3 F3 Ab3 C3 F3 Ab3",  # 18
    "C3:et E3 G3 C3 E3 G3 C3 Eb3 F#3 C3 Eb3 F#3",  # 19, fixed (printed bar 20: Gb3)
    "C3:et D3 F#3 C3 D3 F#3 Bb2 D3 G3 Bb2 D3 G3",  # 20, fixed (printed bar 21: F3; Beethoven D7 over F#)
    "C3:et Eb3 Ab3 C3 Eb3 Ab3 C#3 E3 G3 C#3 E3 G3",  # 21, fixed (printed bar 22: C3 C#3 G3; Beethoven C# diminished)
    "D3:et G3 Bb2 D3 G3 Bb2 D3 G3 A3 D3 F#3 A3",  # 22, fixed (printed bar 23: Gb3)
    "G2:et Bb2 D3 Bb2 D3 G3 D3 G3 Bb3 D3 G3 Bb3",  # 23
    "F#3:et A3 C4 F#3 A3 C4 F#3 A3 C4 F#3 A3 C4",  # 24, fixed (printed bar 25: Gb3)
    "D3:et G3 Bb3 D3 G3 Bb3 C#3 G3 Bb3 D3 G3 Bb3",  # 25
    "E3:et G3 A3 E3 G3 A3 E3 G3 A3 E3 G3 A3",  # 26
    "D3:et F3 A3 D3 F3 A3 E3 G3 Bb2 D3 F3 B3",  # 27, fixed (printed bar 28: D3 Gb3 A3; Beethoven G# diminished seventh)
    "A2:et C#3 E3 A2 C#3 E3 A2 C#3 E3 A2 C#3 E3",  # 28
    "A2:et C#3 E3 A2 C#3 E3 A2 C#3 E3 A2 C#3 E3",  # 29
    "A2:et F3 D3 A2 F3 D3 A2 F3 D3 A2 F3 D3",  # 30
    "A2:et F3 D3 A2 F3 D3 A2 F3 D3 A2 F3 D3",  # 31
    "A2:w",  # 32
    "A2:w",  # 33
    "A2:w",  # 34
    "A2:w",  # 35
    "A2:w",  # 36
    "A2:w",  # 37
    "A2:w",  # 38
    "A2:w",  # 39
    "A2:h Bb2",  # 40
    "G2:h A2",  # 41
    "D3:w",  # 42
    "C#3:et E3 G3 C#3 E3 G3 C#3 E3 G3 C#3 E3 G3",  # 43
    "D3:et F3 A3 D3 F3 A3 D3 G3 Bb3 D3 G3 Bb3",  # 44
    "C3:et F3 A3 C3 F3 A3 C3 E3 Bb3 C3 E3 Bb3",  # 45, fixed (printed bar 46: C E G; Beethoven C7)
    "F3:et A3 C4 F3 A3 C4 F3 A3 C4 F3 A3 C4",  # 46
    "E3:et G3 Bb3 E3 G3 Bb3 E3 G3 Bb3 E3 G3 Bb3",  # 47
    "F3:et A3 C4 F3 A3 C4 E3 C#3 G3 D3 F3 A3",  # 48
    "C#3:et E3 G3 C#3 E3 G3 D3 F3 A3 D3 F3 A3",  # 49
    "Eb3:et G3 Bb3 Eb3 G3 Bb3 C#3 E3 G3 C#3 E3 G3",  # 50
    "D3:et F3 A3 D3 F3 A3 D3 F#3 A3 D3 F#3 A3",  # 51, fixed (printed bar 52: Gb3)
    "D3:et G3 Bb3 D3 G3 Bb3 D3 G3 Bb3 D3 G3 Bb3",  # 52
    "D3:et F#3 A3 D3 F#3 A3 D3 F#3 A3 D3 F#3 A3",  # 53, fixed (printed bar 54: Gb3)
    "D3:et G3 Bb3 D3 G3 Bb3 D3 G3 Bb3 D3 G3 Bb3",  # 54
    "D3:et F#3 A3 D3 F#3 A3 D3 G3 Bb3 D3 G3 Bb3",  # 55, fixed (printed bar 56: Gb3)
    "E3:et G3 Bb3 E3 G3 Bb3 E3 G3 Bb3 F3 A3 C4",  # 56
    "D3:et F3 A3 E3 G3 Bb3 C#3 E3 G3 D3 F3 A3",  # 57
    "Bb2:et D3 E3 Bb2 D3 E3 A2 D3 E3 G3 D3 E3",  # 58
    "A2:et D3 F3 A2 D3 F3 C#3 E3 G3 C#3 E3 G3",  # 59
    "D3:w",  # 60
    "C#3:w",  # 61
    "A2:w",  # 62
    "A2:w",  # 63
    "A2:w",  # 64
    "A2:w",  # 65
    "D3:w",  # 66
    "D3:et F3 A2 F3 D3 A2 A2 D3 F3 A2 F3 A2",  # 67
    "D2:h D3",  # 68
    "D2:w",  # 69
]

_register_before_moonlight_simplified = register


def register(song):
    _register_before_moonlight_simplified(song)
    song(
        MOONLIGHT_SIMPLIFIED, 5, "Simplified Moonlight Sonata", "Ludwig van Beethoven, simplified",
        "The whole first movement of the Moonlight Sonata, simplified and moved to D minor. Soft three-note broken "
        "chords (triplets) flow from the first bar to the last, first in the right hand, then mostly in the left "
        "hand under the slow tune. Learn the left-hand triplets alone until they are even and quiet, then add the "
        "tune on top. The middle climbs through wide broken chords in the right hand over a long low A.",
        ["p.brokenChords", "p.handIndependence", "m.minorKeys", "m.rhythm"], -1, "4/4", 58,
        " | ".join(_MS_RH), " | ".join(_MS_LH),
        minor=True,
        rights="Composition by Beethoven (Op. 27 No. 2, published 1802), public domain. Simplified arrangement in D minor "
               "made by the owner with an AI tool (ChatGPT), with wrong notes corrected from Beethoven's text; the owner "
               "claims no copyright on it.",
        phrases=[[0, 3], [4, 8], [9, 13], [14, 21], [22, 26], [27, 30], [31, 41], [42, 49], [50, 58], [59, 65], [66, 68]],
    )


FINGER_OVERRIDES[MOONLIGHT_SIMPLIFIED] = {}

INTENT[MOONLIGHT_SIMPLIFIED] = {"melody": "right", "touch": "legato"}

PROVENANCE[MOONLIGHT_SIMPLIFIED] = provenance(
    "Ludwig van Beethoven, Piano Sonata No. 14 in C sharp minor, Op. 27 No. 2 (\"Sonata quasi una fantasia\", "
    "published 1802), first movement, Adagio sostenuto. Public domain.",
    "\"Moonlight Sonata — Simplified piano arrangement — I. Adagio sostenuto — D minor\": the owner's own arrangement, "
    "made with ChatGPT (70 bars, 9 pages, quarter note = 58; no copyright claimed; received 19 December 2026). Kept in "
    f"this repository: {OWN}simplified-moonlight-sonata.pdf. Compared with Beethoven's text as transcribed by Timbo101 "
    f"(CC0 1.0, printed by pianomi.app): {PIANOMI}moonlight-sonata-1st-movement.pdf.",
    "App bars 1–69 are Beethoven's bars 1–69. Against the arrangement's 70 bars: app bars 1–14 are "
    "its bars 1–14, app bar 15 replaces its bars 15–16, and app bars 16–69 are its bars 17–70.",
    [
        "Compared with the source by the coordinator chat (automated, on the owner's request, 2026-12-20); the owner has "
        "not compared it yet.",
        "Copied from the owner's arrangement, in its key (D minor), meter (4/4) and tempo (quarter note = 58); every "
        "note checked against the PDF at 300 dpi.",
        "The arrangement is AI-made, not a checked edition, so it was compared bar by bar with Beethoven's text (one "
        "semitone higher in D minor). Where it differed by more than simplification, the app follows Beethoven: the owner "
        "left the choice to this chat (20 December 2026: \"proceed as you see best\"). Fixed (arrangement bar "
        "numbers): 8, the melody's A4 alone (printed with G4 under it); 15–16, an invented tune over two bars made one "
        "bar as Beethoven's 15 (C minor, then C major triplets, C5 on beat 4), so the song has 69 bars, not 70; "
        "21, F#3 for F3 (D7 over F#); 22, C#3 E3 G3 on beats 3–4 (printed C3 C#3 G3); 28, D3 F3 B3 on beat 4 (printed "
        "D major, D3 Gb3 A3); A4 for the printed A3 in 29, 30, 44–46, 58–60; 41, Bb3 for A3 (Bb major); 68, the right "
        "hand's broken D minor chord on beats 1–2 (printed a whole rest); C7 (Bb3) for C E G in 8 and 46; 9, F3 A3 C4 "
        "(printed F3 A2 C4).",
        "Respelled, same sound: F#3 for Gb3 (20, 23, 25, 52, 54, 56), Db5 for C#5 (17, 19), G#4 for Ab4 (35).",
        "Kept as printed although Beethoven differs a little: the added F4 on beat 4 of 13; no A4 pickup on beat 4 of 43 "
        "(it would cost the right hand's triplet there); the single F4 in the last bar (Beethoven: F3 A3 D4).",
        "The arrangement's simplifications, kept: Beethoven's dotted eighth and sixteenth is written as a triplet eighth, "
        "a triplet eighth rest and a triplet eighth; long melody notes are shortened to quarter notes with rests; the bass "
        "octaves are single notes; the triplets pass between the hands.",
        "The arrangement prints no dynamics, pedal marks or fermatas. Draft fingering was added for the app.",
    ],
)


# ---------------------------------------------------------------------------------------------------------------------
# Canon in D, the long version (added December 2026, branch claude/canon-rhapsody). Its own block. The short theme in
# tools/build_songs.py ("canon-in-d") stays: it is the first step.
#
# Read from Mutopia piece 2047 (violin_common.ily and violoncello.ily), whose licence is CC BY 4.0: the files are not in
# this repository, and the credit is in the rights line and the provenance. Every length is doubled, so one edition
# measure is two here and the eight bass notes fill four. "Statement n" is the first violin's edition measures 2n+1 and
# 2n+2. The right hand keeps the violin's notes, octave and rhythm; the left hand's bass keeps the cello's octave.
CANON = "pachelbel-canon-in-d"
SONG_IDS.append(CANON)

_CANON_BASS = "D3:h A2 | B2:h F#2 | G2:h D2 | G2:h A2"
_CANON_FIFTHS = "[D3 A3]:h [A2 E3] | [B2 F#3]:h [F#2 C#3] | [G2 D3]:h [D2 A2] | [G2 D3]:h [A2 E3]"
_CANON_QUARTERS = "D3:q A3 A2 E3 | B2:q F#3 F#2 C#3 | G2:q D3 D2 A2 | G2:q D3 A2 E3"
_CANON_FLOWING = ("D3:e A3 D4 A3 A2 E3 A3 E3 | B2:e F#3 B3 F#3 F#2 C#3 F#3 C#3 | "
                  "G2:e D3 G3 D3 D2 A2 D3 A2 | G2:e D3 G3 D3 A2 E3 A3 E3")
_CANON_TWO_VIOLINS = "[D5 F#5]:h [C#5 E5] | [B4 D5]:h [A4 C#5] | [G4 B4]:h [F#4 A4] | [G4 B4]:h [E4 C#5]"
# (right hand, left hand), four measures each: the sections in order.
_CANON_SECTIONS = [
    ("r:w | r:w | r:w | r:w", _CANON_BASS),                                                      # 1-4 the bass alone
    ("F#5:h E5 | D5:h C#5 | B4:h A4 | B4:h C#5", _CANON_BASS),                                   # 5-8 statement 1
    (_CANON_TWO_VIOLINS, _CANON_BASS),                                                           # 9-12 statements 1 and 2
    ("D4:q F#4 A4 G4 | F#4:q D4 F#4 E4 | D4:q B3 D4 A4 | G4:q B4 A4 G4", _CANON_QUARTERS),       # 13-16 statement 3
    ("F#4:q D4 E4 C#5 | D5:q F#5 A5 A4 | B4:q G4 A4 F#4 | D4:q D5 D5:q. C#5:e", _CANON_QUARTERS),  # 17-20 statement 4
    ("D5:e C#5 D5 D4 C#4 A4 E4 F#4 | D4:e D5 C#5 B4 C#5 F#5 A5 B5 | "
     "G5:e F#5 E5 G5 F#5 E5 D5 C#5 | B4:e A4 G4 F#4 E4 G4 F#4 E4", _CANON_FIFTHS),               # 21-24 statement 5
    ("D4:e E4 F#4 G4 A4 E4 A4 G4 | F#4:e B4 A4 G4 A4 G4 F#4 E4 | "
     "D4:e B3 B4 C#5 D5 C#5 B4 A4 | G4:e F#4 E4 B4 A4 B4 A4 G4", _CANON_FIFTHS),                 # 25-28 statement 6
    ("F#4:q F#5 E5:h | r:q D5 F#5:h | B5:h A5 | B5:h C#6", _CANON_FLOWING),                      # 29-32 statement 7
    ("D6:q D5 C#5:h | r:q B4 D5:h | D5:h. D5:q | D5:q G5 E5 A5", _CANON_FLOWING),                # 33-36 statement 8
    ("A5:e F#5:s G5 A5:e F#5:s G5 A5:s A4 B4 C#5 D5 E5 F#5 G5 | "
     "F#5:e D5:s E5 F#5:e F#4:s G4 A4:s B4 A4 G4 A4 F#4 G4 A4 | "
     "G4:e B4:s A4 G4:e F#4:s E4 F#4:s E4 D4 E4 F#4 G4 A4 B4 | "
     "G4:e B4:s A4 B4:e C#5:s D5 A4:s B4 C#5 D5 E5 F#5 G5 A5", _CANON_FIFTHS),                   # 37-40 statement 9
    (_CANON_TWO_VIOLINS, _CANON_BASS),                                                           # 41-44 statements 1 and 2
]

_register_before_canon = register


def register(song):
    _register_before_canon(song)
    song(
        CANON, 4, "Canon in D", "Johann Pachelbel, easy piano",
        "The famous canon, in a version that keeps the violins' own tunes. The same eight bass notes come round again "
        "and again while the right hand gets busier: long notes, two violins together, quarters, eighths, wide leaps, "
        "then the quick rolling tune everybody waits for, and a quiet close. Learn the eight bass notes by heart first: "
        "they never change. Each tune is four bars long, so take them one at a time.",
        ["p.handIndependence", "p.brokenChords", "p.scales", "m.majorKeys"], 2, "4/4", 72,
        " | ".join([rh for rh, _ in _CANON_SECTIONS] + ["[F#4 A4 D5]:w"]),
        " | ".join([lh for _, lh in _CANON_SECTIONS] + ["[D2 A2 D3]:w"]),
        rights="Composition by Pachelbel (died 1706), public domain. Easy arrangement made for this app, adapted from Mutopia "
               "Project piece 2047, typeset by Michael Fischer v. Mollard (2015), licensed CC BY 4.0 "
               "(https://creativecommons.org/licenses/by/4.0/). Changes were made: lengths doubled, parts left out, "
               "left hand added.",
        phrases=[[4 * i, 4 * i + 3] for i in range(10)] + [[40, 44]],
        pedal=[(m, half, 2) for m in range(44) for half in (0, 1)] + [(44, 0, 1)],
    )


def _bar_fingers(voice, bars):
    """Finger numbers given bar by bar, as FINGER_OVERRIDES wants them (by position among the voice's single-note
    attacks). `bars` maps app bar numbers (from 1) to one finger for each single note struck in that bar."""
    found, index, held = {}, 0, False
    for number, bar in enumerate(voice.split("|"), 1):
        struck = []
        for token in re.findall(r"\[[^\]]*\]\S*|\S+", bar):
            if token != "-" and token[0] not in "r[":
                if not held:
                    struck.append(index)
                    index += 1
            held = token.endswith("~")
        if number in bars:
            wanted = [int(f) for f in bars[number].split()]
            assert len(wanted) == len(struck), f"bar {number}: {len(struck)} single notes, {len(wanted)} fingers"
            found.update(zip(struck, wanted))
    return found


# Canon in D. Left hand: the same fingers each time a pattern comes back: 5 1 for each root and fifth in quarters (2 on
# the black C#3, and 2 on the first D3, where the hand hops up from 2 on A2), 5 2 1 2 in the flowing eighths, and the
# eight bass notes at the end as at the start (the draft started each differently from the way it repeated it). Right
# hand: bars 15 to 17 had 2 and 3 a fifth apart (D4 A4) and 2 on both E4 and C#5;
# bar 17 ends with 4 on C#5, so that the thumb passes onto D5 in bar 18 as in the D major scale (5 before); bars 26 to 27 had 3 crossing 2
# (F#4 E4) and 4 over 5 (B4 C#5); bar 29 takes the octave with 1 and 5. The scale runs in bars 23, 24 and 40 take the
# standard D major fingering (tools/test_scale_runs.py).
FINGER_OVERRIDES[CANON] = {
    "rh": _bar_fingers(" | ".join(rh for rh, _ in _CANON_SECTIONS),
                       {15: "2 1 2 5", 16: "3 5 4 3", 17: "2 1 2 4", 23: "4 3 2 4 3 2 1 4",
                        24: "3 2 1 3 2 4 3 2", 26: "2 5 4 3 4 3 2 1", 27: "2 1 3 4 5 4 3 2", 29: "1 5 4",
                        40: "1 3 2 3 4 5 2 3 4 1 2 3 1 2"}),
    "lh": _bar_fingers(" | ".join(lh for _, lh in _CANON_SECTIONS), {
        **{bar: "5 1 5 2" if bar in (14, 18) else "5 1 5 1" for bar in range(13, 21)}, 13: "2 1 5 1",
        **{bar: "5 2 1 2 5 2 1 2" for bar in range(29, 37)},
        41: "1 2", 42: "1 3", 43: "2 5", 44: "3 2",
    }),
}

INTENT[CANON] = {"melody": "right"}

PROVENANCE[CANON] = provenance(
    "Johann Pachelbel, Canon per 3 Violini e Basso (Canon in D). Public domain.",
    "Mutopia Project piece 2047 (Mutopia-2015/09/02-2047), \"Canon per 3 Violini e Basso\", typeset by Michael Fischer "
    "v. Mollard, 2015, licensed Creative Commons Attribution 4.0 International "
    "(https://creativecommons.org/licenses/by/4.0/). https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=2047 "
    "This song is an arrangement of that edition, with changes. Its files are not kept in this repository.",
    "One edition bar is two app bars (every length is doubled). \"Statement n\" is the first violin's edition bars 2n+1 "
    "and 2n+2. App bars 1–4: the bass alone (edition bars 1–2). 5–8: statement 1 (bars 3–4). 9–12: statements 1 and 2 "
    "together (bars 5–6, first and second violins). 13–40: statements 3 to 9 (bars 7–20), four app bars each. 41–44: as "
    "9–12. 45: a last D chord, added.",
    [
        "Compared with the source by the coordinator chat (automated, on the owner's request, 24 December 2026); the owner "
        "has not compared it yet.",
        "Easy arrangement AI-assisted, made for this app at the owner's request. The edition's notes were read from its "
        "LilyPond source by a program and matched its MIDI file in every note of all three violins (automated).",
        "The right hand keeps the violins' notes, octave and rhythm in every statement it plays (checked by a "
        "program); each length is doubled, and the tempo is quarter note = 72.",
        "In bars 9–12 and 41–44 the right hand plays two violins at once: statement 1 (the second violin's part there) on "
        "top and statement 2 (the first violin's) below it.",
        "Everywhere else the second and third violins are left out, and so is everything after the first violin's statement 9 "
        "(edition bars 21 to the end). Statements 1 and 2 come back as a close, and the last chord is added.",
        "The bass notes are the cello's, at its octave. The fifths, octaves and flowing eighth notes above them in the "
        "left hand are added for this arrangement; they are not in the edition.",
        "The pedal marks and the draft fingering were added for the app; the edition prints none.",
    ],
)


# Rhapsody in Blue, highlights (added December 2026, branch claude/rhapsody-highlights-songs), in two versions with the
# same tunes, in place of the eight-bar love theme (id gershwin-rhapsody-love-theme; its saved progress: see
# RetiredSongTests). George Gershwin's piano solo edition, New York, 1927, plate S-109, IMSLP #04305
# (tools/sources/imslp/IMSLP04305-rhapsody-in-blue-piano-solo-1927.pdf). Everything is in C major. Bar by bar beside the
# edition: docs/song-checks/rhapsody-in-blue.md. Each bar: right hand, the line under its long notes, left hand.
# Fingers written here are set by hand: 5 holds the long note over 3 2 1 (1 and 5 hold the octave round 4 3 2 in the fuller
# version), a repeated key keeps its finger, and the run in bar 1 takes the C major scale's (tools/test_scale_runs.py).
RHAPSODY_EASIER = "gershwin-rhapsody-highlights-easier"
RHAPSODY_FULLER = "gershwin-rhapsody-highlights-fuller"
SONG_IDS += [RHAPSODY_EASIER, RHAPSODY_FULLER]

_HIGHLIGHTS = {
    1: ("G3:et/2 A3:st/3 G3/2 A3/3 G3/2 A3/3 G3/2 A3/3 B3/4 C4/1 D4/2 E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 D5/2 E5/3 F5/1 G5/2 A5/3 B5/4", "-",
        "r:w"),
    2: ("C6:h/5 Bb5:et/4 Ab5/3 Bb5/4 Ab5/3 Bb5/4 Ab5/3", "-",
        "C3:q [G3 C4 E4] [F3 B3 D#4]:h"),
    3: ("G5:e/2 F5/1 E5/3 Eb5~/2 Eb5 F5/3 F#5/4 G5~/5", "-",
        "[E3 Bb3 D4]:q [E3 Bb3 Db4] [F3 A3 C4] [F3 Ab3 C4]"),
    4: ("G5:e E5/4 C5:s/2 B4/1 Bb4:e~/3 Bb4 Ab4/2 G4:s/1 F4/3 E4/2 D4/1", "-",
        "[E3 G3 C4]:q Ab2:e/5 [Gb3 C4]:q G2:e/5 [F3 B3]:q"),
    5: ("r:e C6/3 C6/3 C6/3 C6/3 Bb5/2 Bb5/2 Bb5/2", "-",
        "[C3 C4]:q [C4 E4] G2 [Bb3 D4]"),
    6: ("Bb5:e/2 C6/1 C6/1 C6/1 C6/1 D#6/3 D#6/3 D#6/3", "-",
        "C3:q [C4 E4] G2 [B3 D#4]"),
    7: ("D#6:e/3 E6/4 C6/2 A5/1 Bb5/4 A5/3 G5/2 D#5/1", "-",
        "C3:q [C4 E4] G2 [Bb3 D4]:e [B3 D#4]"),
    8: ("E5:e/2 G5/4 E5/2 C5~/1 C5:h", "-",
        "C3:h/5 Bb3:et/1 Ab3/2 Bb3/1 Ab3/2 Bb3/1 Ab3/2"),
    9: ("r:e C6/3 C6/3 C6/3 C6/3 Bb5/2 Bb5/2 Bb5/2", "-",
        "C3:q [C4 E4] G2 [Bb3 D4]"),
    10: ("Bb5:e/2 C6/1 C6/1 C6/1 C6/1 D#6/3 D#6/3 D#6/3", "-",
        "C3:q [C4 E4] G2 [B3 D#4]"),
    11: ("D#6:e/3 E6/4 C6/2 A5/1 Bb5/4 A5/3 G5/2 D#5/1", "-",
        "C3:q [C4 E4] G2 [Bb3 D4]:e [B3 D#4]"),
    12: ("E5:e/2 G5/4 E5/2 C5~/1 C5 C6/5 C6/5 C6/5", "-",
        "C3:q. C3:e~ C3 Bb2 A2 G2"),
    13: ("G4:e/2 A4/3 C5/5 C5~/5 C5 G4/2 A4/3 G4/2", "-",
        "[E3 G3 C4]:e r [E3 G3 C4] r [E3 G3 C4] r [E3 G3 C4] r"),
    14: ("Bb4:h/5 A4:e/4 G4:q./3", "-",
        "[E3 Bb3 C#4]:e r [E3 Bb3 C#4] r [E3 Bb3 C#4] r [E3 Bb3 C#4] r"),
    15: ("F4:qt/2 E4/1 F4/3 D4:h~/2", "-",
        "[F3 Ab3 C4]:e r [F3 Ab3 C4] r [D3 G3 B3] r [D3 G3 B3] r"),
    16: ("D4:e E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 D5/2", "-",
        "[F3 G3 B3]:e r r:q r:h"),
    17: ("E5:q F5 G5 G4~", "-",
        "C2:q [F3 D4] [G3 E4] [C3 E3]"),
    18: ("G4:q A4/2 B4/3 C5/4", "-",
        "E2:q [A2 C3 E3] [B2 E3 G3] [C3 E3 G3]"),
    19: ("D5:w~/5", "B4:e/3 Bb4/2 A4:q/1 B4/3 Bb4/2",
        "D2:q [C3 F#3] [C3 F#3] [C3 F#3]"),
    20: ("D5:w", "A4:e/1 B4/3 Bb4:q/2 A4/1 B4/3",
        "D2:q [C3 F#3] [C3 F#3] [C3 F#3]"),
    21: ("D#5:w~/5", "Bb4:e/2 A4/1 B4:q/3 Bb4/2 A4/1",
        "G2:q [F3 B3] [F3 B3] [F3 B3]"),
    22: ("D#5:w", "B4:e/3 Bb4/2 A4:q/1 B4/3 Bb4/2",
        "G2:q [F3 B3] [F3 B3] [F3 B3]"),
    23: ("E5:w~/5", "A4:e/1 B4/3 Bb4:q/2 A4/1 B4/3",
        "C2:q [C3 E3 G3] [C3 E3 G3] [C3 E3 G3]"),
    24: ("E5:w", "Bb4:e/2 A4/1 B4:q/3 Bb4/2 A4/1",
        "C2:q [C3 E3 G3] [C3 E3 G3] [C3 E3 G3]"),
    25: ("r:e C6/3 C6/3 C6/3 C6/3 Bb5/2 Bb5/2 Bb5/2", "-",
        "C3:q [C4 E4] G2 [Bb3 D4]"),
    26: ("Bb5:e/2 C6/1 C6/1 C6/1 C6/1 Eb6/3 Eb6/3 Eb6/3", "-",
        "C3:q [C4 E4] G2 [Ab3 C4]"),
    27: ("Eb6:e/3 E6/4 C6/2 A5/1 Bb5/4 A5/3 G5/2 Eb5/1", "-",
        "C3:q [E3 C4]:e [C3 A3] [C3 Bb3] [C3 A3] [C3 G3] [Ab2 Eb3]"),
    28: ("E5:e/2 G5/4 E5/2 C5~/1 C5 r G5:et/3 A5/4 B5/5", "-",
        "E3:e G3 E3 C3~ C3 r F3:et E3 D3"),
    29: ("[E5 G5 C6]:h Bb5:et Ab5 Bb5 Ab5 Bb5 Ab5", "-",
        "[C2 C3]:q [E3 G3 C4] G2 [F3 B3]"),
    30: ("G5:e/2 F5/1 E5/3 Eb5~/2 Eb5 F5/3 F#5/4 G5~/5", "-",
        "C3:e D3 E3 F3~ F3 [F3 C4] [Eb3 C4] [E3 C4]~"),
    31: ("G5:e E5/3 C5/1 Bb4~/3 Bb4 Ab4/2 [B3 D4 G4]:q", "-",
        "[E3 C4]:e [C3 G3] G2:q [F3 B3] [G2 G3]"),
    32: ("r:s G5/1 A5/2 G5/1 Bb5:e/3 Bb5/3 r:s G5/1 A5/2 G5/1 Bb5/3 C6/4 Bb5/3 A5/2", "-",
        "[C3 G3 C4]:w"),
    33: ("[E6 G6]:q [C4 E4] [C5 E5] [E6 G6]", "-",
        "[C4 G4]:q [C2 C3] [C3 G3] [C4 G4]"),
    34: ("[G6 C7]:e r r:q r:h", "-",
        "[C2 C3]:e r r:q r:h"),
}
# The fuller version: the bars that differ.
_FULLER = {
    2: ("C6:h/5 Bb5:et/4 Ab5/3 Bb5/4 Ab5/3 Bb5/4 Ab5/3", "-",
        "[C2 C3]:q [G3 C4 E4] [F3 B3 D#4]:h"),
    4: ("G5:e E5/4 C5:s/2 B4/1 Bb4:e~/3 Bb4 Ab4/2 G4:s/1 F4/4 E4/3 D4/2", "-",
        "[E3 G3 C4]:q Ab2:e/5 [Gb3 C4]:q G2:e/5 G3:s/1 F3/2 E3/3 D3/4"),
    5: ("C4:e [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [Bb4 D5 F5 Bb5] [Bb4 D5 F5 Bb5] [Bb4 D5 F5 Bb5]", "-",
        "[C2 C3]:q [G3 C4 E4] [G1 G2] [F3 Bb3 D4]"),
    6: ("[Bb4 D5 F5 Bb5]:e [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [D#5 F#5 B5 D#6] [D#5 F#5 B5 D#6] [D#5 F#5 B5 D#6]", "-",
        "[C2 C3]:q [G3 C4 E4] [G1 G2] [F#3 B3 D#4]"),
    7: ("[D#5 F#5 B5 D#6]:e [E5 G5 C6 E6] [C5 E5 G5 C6] [A4 C5 E5 A5] [Bb4 D5 F5 Bb5] [A4 C5 E5 A5] [G4 Bb4 D5 G5] [D#4 F#4 B4 D#5]", "-",
        "[C2 C3]:q [G3 C4 E4] [G1 G2] [F3 Bb3 D4]"),
    8: ("[E4 G4 C5 E5]:e [G4 C5 E5 G5] [E4 G4 C5 E5] [E4 G4 C5]~ [E4 G4 C5]:qt [Bb3 Bb4]:et r [Bb3 Bb4] r", "-",
        "[C3 C4]:h [Bb2 Bb3]:et [Ab2 Ab3] r [Ab2 Ab3] r [Ab2 Ab3]"),
    9: ("r:e [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [Bb4 D5 F5 Bb5] [Bb4 D5 F5 Bb5] [Bb4 D5 F5 Bb5]", "-",
        "[C3 G3]:q [G3 C4 E4] [G1 G2] [F3 Bb3 D4]"),
    10: ("[Bb4 D5 F5 Bb5]:e [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [C5 E5 G5 C6] [D#5 F#5 B5 D#6] [D#5 F#5 B5 D#6] [D#5 F#5 B5 D#6]", "-",
        "[C2 C3]:q [G3 C4 E4] [G1 G2] [F#3 B3 D#4]"),
    11: ("[D#5 F#5 B5 D#6]:e [E5 G5 C6 E6] [C5 E5 G5 C6] [A4 C5 E5 A5] [Bb4 D5 F5 Bb5] [A4 C5 E5 A5] [G4 Bb4 D5 G5] [D#4 F#4 B4 D#5]", "-",
        "[C2 C3]:q [G3 C4 E4] [G1 G2] [F3 Bb3 D4]"),
    12: ("[E4 G4 C5 E5]:e [G4 C5 E5 G5] [E4 G4 C5 E5] [E4 G4 C5]~ [E4 G4 C5] [E5 G5 C6] [E5 G5 C6] [E5 G5 C6]", "-",
        "[C3 C4]:q. [C3 C4]:e~ [C3 C4] [Bb2 Bb3] [A2 A3] [G2 G3]"),
    14: ("Bb4:h/5 A4:e/4 G4:q./3", "-",
        "[E3 G3 Bb3 C#4]:e r [E3 G3 Bb3 C#4]:e r [E3 G3 Bb3 C#4]:e r [E3 G3 Bb3 C#4]:e r"),
    15: ("F4:qt/2 E4/1 F4/3 D4:h~/2", "-",
        "[D3 F3 Ab3 C4]:e r [D3 F3 Ab3 C4] r [D3 G3 B3] r [D3 G3 B3] r"),
    16: ("D4:e E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 D5/2", "-",
        "[F3 G3 B3]:e r r:q r:h"),
    17: ("[E4 G4 C5 E5]:q [F4 G4 D5 F5] [G4 C5 E5 G5] [G3 C4 E4 G4]~", "-",
        "[C2 C3]:q [F3 G3 D4] [C3 E3 G3] [G2 C3 E3]"),
    18: ("[G3 C4 E4 G4]:q [A3 C4 E4 A4] [B3 E4 G4 B4] [C4 E4 G4 C5]", "-",
        "[E2 E3]:q [C3 E3 G3] [B2 E3 G3] [C3 E3 G3]"),
    19: ("[D4/1 D5/5]:w~", "B4:e/4 Bb4/3 A4:q/2 B4/4 Bb4/3",
        "[D2 D3]:q [F#3 C4] [F#3 C4] [F#3 C4]"),
    20: ("[D4/1 D5/5]:w", "A4:e/2 B4/4 Bb4:q/3 A4/2 B4/4",
        "[D2 D3]:q [F#3 C4] [F#3 C4] [F#3 C4]"),
    21: ("[D#4/1 D#5/5]:w~", "Bb4:e/3 A4/2 B4:q/4 Bb4/3 A4/2",
        "[G1 G2]:q [F3 B3] [F3 B3] [F3 B3]"),
    22: ("[D#4/1 D#5/5]:w", "B4:e/4 Bb4/3 A4:q/2 B4/4 Bb4/3",
        "[G1 G2]:q [F3 B3] [F3 B3] [F3 B3]"),
    23: ("E5:w~/5", "A4:e/1 B4/3 Bb4:q/2 A4/1 B4/3",
        "[C2 C3]:q [E3 G3 C4] [E3 G3 C4] [E3 G3 C4]"),
    24: ("E5:w", "Bb4:e/2 A4/1 B4:q/3 Bb4/2 A4/1",
        "[C2 C3]:q [E3 G3 C4] [E3 G3 C4] [E3 G3 C4]"),
    25: ("r:e [C5 C6] [C5 E5 G5 C6] [C5 C6] [C5 C6] [Bb4 Bb5] [Bb4 D5 F5 Bb5] [Bb4 Bb5]", "-",
        "[C2 C3]:q [E3 G3 C4 E4] [G1 G2] [F3 Bb3 D4 F4]"),
    26: ("[Bb4 D5 F5 Bb5]:e [C5 C6] [C5 E5 G5 C6] [C5 C6] [C5 C6] [Eb5 Eb6] [Eb5 Ab5 C6 Eb6] [Eb5 Eb6]", "-",
        "[C2 C3]:q [E3 G3 C4 E4] [G1 G2] [Eb3 Ab3 C4 Eb4]"),
    27: ("[Eb5 Eb6]:e [E5 E6] [C5 E5 G5 C6] [A4 C5 E5 A5] [Bb4 C5 E5 Bb5] [A4 C5 E5 A5] [G4 C5 E5 G5] [Eb4 Ab4 C5 Eb5]", "-",
        "[C2 C3]:q [C3 E3 G3 C4]:e [A2 C3 E3 A3] [Bb2 C3 E3 Bb3] [A2 C3 E3 A3] [G2 C3 E3 G3] [Eb2 Ab2 C3 Eb3]"),
    28: ("[E4 G4 C5 E5]:e [G4 C5 E5 G5] [E4 G4 C5 E5] [C4 E4 G4 C5]~ [C4 E4 G4 C5] r [G4 B4 D5 G5]:et [A4 C5 F5 A5] [B4 D5 F5 B5]", "-",
        "[E2 G2 C3 E3]:e [G2 C3 E3 G3] [E2 G2 C3 E3] [C2 E2 G2 C3]~ [C2 E2 G2 C3] r [F2 F3]:et [E2 E3] [D2 D3]"),
    29: ("[C5 E5 G5 C6]:h [Bb4 D5 F5 Bb5]:et [Ab4 D5 F5 Ab5] [Bb4 D5 F5 Bb5] [Ab4 D5 F5 Ab5] [Bb4 D5 F5 Bb5] [Ab4 D5 F5 Ab5]", "-",
        "[C2 C3]:q [E3 G3 C4] G2:et [F3 B3] [F3 B3] [F3 B3] [F3 B3] [F3 B3]"),
    30: ("[G4 C5 E5 G5]:e [F4 B4 D5 F5] [E4 G4 C5 E5] [Eb4 A4 C5 Eb5]~ [Eb4 A4 C5 Eb5] [F4 A4 C5 F5] [F#4 Ab4 C5 F#5] [G4 C5 E5 G5]~", "-",
        "[C2 C3]:e [D2 D3] [E2 E3] [F2 F3]~ [F2 F3] [F3 A3 C4] [Eb3 Ab3 C4] [E3 G3 C4]~"),
    31: ("[G4 C5 E5 G5]:e [E4 G4 C5 E5] [C4 E4 G4 C5] [Bb3 F4 Bb4]~ [Bb3 F4 Bb4] [Ab3 D4 F4 Ab4] [G3 D4 F4 G4]:q", "-",
        "[E3 G3 C4]:e [C3 E3 G3] [G2 G3]:q [F3 B3] [G2 D3 G3]"),
    32: ("r:s [G4 G5] [A4 A5] [G4 G5] [Bb4 Bb5]:e [Bb4 Bb5] r:s [G4 G5] [A4 A5] [G4 G5] [Bb4 Bb5] [C5 C6] [Bb4 Bb5] [A4 A5]", "-",
        "[C2 C3]:e [G3 C4 E4]:q.~ [G3 C4 E4]:h"),
    33: ("[G5 C6 E6 G6]:q [G3 C4 E4] [E4 G4 C5 E5] [G5 C6 E6 G6]", "-",
        "[G3 C4 E4 G4]:q [C2 G2 C3] [C3 G3 C4] [C4 E4 G4]"),
    34: ("[C6 E6 G6 C7]:e r r:q r:h", "-",
        "[C2 G2 C3]:e r r:q r:h"),
}



def _split_fingers(voice):
    """The voice without the fingers written after its single notes ("G5:e/2"), and those fingers as FINGER_OVERRIDES
    wants them: by position among the voice's single-note attacks. Fingers inside a chord stay where they are."""
    plain, fingers, attack, tied = [], {}, 0, False
    for token in re.findall(r"\[[^\]]*\]\S*|\S+", voice):
        if token == "|":                       # a tie goes over the bar line
            plain.append(token)
            continue
        if token[0] in "ABCDEFG":
            token, _, finger = token.partition("/")
            assert not (tied and finger), f"a finger on a note that is only held: {token}"
            if finger:
                fingers[attack] = int(finger)
            if not tied:
                attack += 1
            tied = token.endswith("~")
        else:
            tied = False
        plain.append(token)
    return " ".join(plain), fingers


def _highlights_voices(own):
    """The three voices of a version, plain, and their fingers. `own`: the bars it does not share."""
    bars = [own.get(n, _HIGHLIGHTS[n]) for n in sorted(_HIGHLIGHTS)]
    split = [_split_fingers(" | ".join(bar[i] for bar in bars)) for i in range(3)]
    return [voice for voice, _ in split], {key: f for key, (_, f) in zip(("rh", "rh2", "lh"), split)}


FINGER_OVERRIDES[RHAPSODY_EASIER] = _highlights_voices({})[1]
FINGER_OVERRIDES[RHAPSODY_FULLER] = _highlights_voices(_FULLER)[1]
_register_before_rhapsody = register


def register(song):
    _register_before_rhapsody(song)
    for sid, level, title, about, skills, own in (
        (RHAPSODY_EASIER, 4, "Rhapsody in Blue, highlights (easier)",
         "The best-known tunes of the Rhapsody, one after another: the clarinet's run up and the bluesy opening, the fast "
         "tune with the repeated notes, the low swaggering one, the big love theme, and the grand ending. The tune is mostly "
         "single notes. Each part has its own speed, so learn them as separate little pieces and join them later. In the "
         "love theme your little finger holds the long note while the other fingers play a line below it.",
         ["p.handIndependence", "p.pedal", "p.handPositions", "m.rhythm"], {}),
        (RHAPSODY_FULLER, 5, "Rhapsody in Blue, highlights (fuller)",
         "The same highlights with full chords and octaves, closer to Gershwin's own piano version. This one is hard: fast "
         "four-note chords, octaves and wide leaps in both hands. Learn the easier version first; the tunes are the same. "
         "Take the fast parts slowly and stop when your hand feels tired. In most of the love theme your thumb and little finger "
         "hold an octave while the fingers between them play the moving line.",
         ["p.handIndependence", "p.pedal", "p.handPositions", "p.blockChords"], _FULLER),
    ):
        (rh, rh2, lh), _ = _highlights_voices(own)
        song(
            sid, level, title, "George Gershwin, arr.", about, skills, 0, "4/4", 80,
            rh, lh, rh2=rh2,
            rights="Composition by Gershwin (Rhapsody in Blue, 1924; this piano solo edition 1927), public domain in the US. "
                   "Arrangement made for this app from that edition.",
            phrases=[[0, 3], [4, 7], [8, 11], [12, 15], [16, 19], [20, 23], [24, 27], [28, 30], [31, 33]],
            # The love theme only, where each harmony lasts a bar. The app's pedal cues take one pressed stretch in a song.
            pedal=[(m, 0, 1) for m in range(16, 24)] + [(24, 0, 1, "releaseOnly")],
            tempos=[(4, 144), (16, 116), (24, 132), (27, 80)],
        )


INTENT[RHAPSODY_EASIER] = {"melody": "right"}
INTENT[RHAPSODY_FULLER] = {"melody": "right"}


def _highlights_provenance(own_changes):
    return provenance(
        "George Gershwin, Rhapsody in Blue (1924), in Gershwin's piano solo version. Public domain in the US (published 1924 "
        "and 1927). Not the 1942 orchestration, and no later arrangement.",
        "New World Music Corp. (the page prints \"Copyright MCMXXVII by Harms Inc., N.Y.\"), 1927, plate S-109, piano solo: "
        "IMSLP #04305, downloaded by the owner on 16 December 2026. Kept in this repository: "
        f"{IMSLP}IMSLP04305-rhapsody-in-blue-piano-solo-1927.pdf (PDF pages 1, 9, 15, 19, 28 and 29).",
        "App bars 1–4: the opening, edition bars 1–4 (PDF page 1; the last beat of app bar 4 is the run before the \"ff\" on "
        "page 9). 5–12: the fast tune, eight bars from that \"ff\" (page 9). 13–16: page 15, bars 5–8. 17–24: the slow "
        "theme, Andantino moderato, its bars 23–30 (page 19). 25–28: the Grandioso, the last bar of page 28 and the first three "
        "of page 29. 29–34: the last six bars, from Molto allargando (page 29).",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 25 December 2026); the owner "
            "heard both recordings and approved them, and has not compared the notes yet.",
            "Arrangement AI-assisted, made for this app at the owner's request, read by eye from the scan of the 1927 edition.",
            "Everything is in C major: the opening and the ending are printed in B flat (up a whole step), pages 14 and 15 in G "
            "(up a fourth), the slow theme in E (down a major third), the Grandioso in E flat (down a minor third).",
            "Only the opening's speed, quarter note = 80, is printed. The others were chosen by ear: 144 from bar 5, 116 from "
            "bar 17, 132 from bar 25 and 80 from bar 28. The Grandioso's sixteenth notes are written as eighths.",
            "Bar 1: the trill is seven notes long, then the edition's whole run of 17 notes, in triplet sixteenths. Bar 4: a "
            "turn of four 32nd notes is two sixteenths. Grace notes, slides, the later shake and the fast run in bar 29 are "
            "left out.",
            "Bars 13–16: the tune is an octave higher than the moved print and its chords an octave lower, so the hands do not "
            "cross. The last three notes of bar 28, and bars 29–34, are an octave lower than printed, like the opening.",
            *own_changes,
            "The parts follow one another as in the edition, but most of what lies between them is left out.",
            "The edition's dynamics and accents are not shown. The pedal marks in bars 17–25 and the draft fingering were added "
            "for the app.",
        ],
    )


PROVENANCE[RHAPSODY_EASIER] = _highlights_provenance([
    "The easier version: chords and octaves are thinned, mostly to the tune alone in the right hand and one or two notes in "
    "the left. In bar 8 the left hand plays the close line of the edition's alternating octaves (B flat, A flat) by itself. "
    "In bars 7 and 11 the left hand takes two notes of the edition's last right-hand chord. In bars 17 and 18 the left-hand "
    "chords are the edition's, thinned; in bars 19–24 the left hand repeats its chord in quarters.",
])
PROVENANCE[RHAPSODY_FULLER] = _highlights_provenance([
    "The fuller version keeps the edition's chords and octaves in the fast tunes. In bars 17–24 the left hand repeats its chord "
    "in quarters, where the edition holds the bass and doubles the moving line. In bars 23 and 24 "
    "the long E is a single note, not an octave, so that no hand must stretch a fourth between fingers 4 and 5. "
    "Five bars changed a little after the owner heard this version: the tie into bar 16, the left hand in bars 17 and 18, and "
    "that long E. "
    "In bars 28–34 some chords are thinned.",
])
