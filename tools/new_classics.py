"""Public-domain pieces the owner asked for (December 2026), each copied from a named edition.

Each piece is copied bar by bar from the printed sheet named beside it, which the owner downloaded and which is
kept in tools/sources/vivace/ (see SOURCES.md there). Nothing here is written from memory: do not change these notes
without that sheet in front of you. Grace notes are left out, because the app cannot grade them, and repeated
sections are played once. Registered from tools/build_songs.py, like tools/beginner_classics.py.
Every finger number is a draft made by tools/draft_fingerings.py.
"""
SWAN_LAKE = "tchaikovsky-swan-lake-theme"
GNOSSIENNE = "satie-gnossienne-1"
HABANERA = "bizet-habanera"
THE_SWAN = "saint-saens-the-swan"
RHAPSODY = "gershwin-rhapsody-love-theme"
MOONLIGHT = "beethoven-moonlight-sonata"

SONG_IDS = [SWAN_LAKE, GNOSSIENNE, HABANERA, THE_SWAN, RHAPSODY, MOONLIGHT]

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
        "Slow and free: Satie's score has no bar lines, so here each measure is one bass note and its chord. The left "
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

    # Rhapsody in Blue, the Andantino moderato ("love theme"): George Gershwin's piano solo edition (New World Music
    # Corp., New York, 1927, plate S-109; IMSLP #04305; tools/sources/imslp/IMSLP04305-rhapsody-in-blue-piano-solo-1927.pdf,
    # printed page 20 = PDF page 18), edition measures 1-8, the theme's first phrase, which ends on the home chord.
    # Transposed from E major to C major (down a major third) for ease. The right hand plays the melody: the top notes
    # of the edition's chords, including measures 1 (beat 4) and 2, where the edition gives it to the right hand on the
    # bass staff. The edition's inner chromatic line is left out. The left hand holds the edition's bass notes.
    song(
        RHAPSODY, 2, "Rhapsody in Blue (love theme)", "George Gershwin, easy piano",
        "The slow, singing theme from Rhapsody in Blue, moved to C major so there are few black keys. The melody climbs "
        "step by step, then holds long notes while the left hand changes the harmony underneath. Count all four beats "
        "of every long note.",
        ["p.legato", "m.rhythm", "m.seventhChords"], 0, "4/4", 72,
        "E4:q F4 G4 G3~ | G3:q A3 B3 C4 | D4:w~ | D4:w | D#4:w~ | D#4:w | E4:w~ | E4:w",
        "C2:w | E2:w | [D2 C3]:w~ | [D2 C3]:w | [G2 F3]:w~ | [G2 F3]:w | [C2 G2]:w~ | [C2 G2]:w",
        rights="Composition by Gershwin (Rhapsody in Blue, 1924; this piano solo edition 1927), public domain in the US. "
               "Easy arrangement made for this app from the 1927 edition, transposed to C major.",
        phrases=[[0, 1], [2, 7]],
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
        "(triplets) flow all the way through: the right hand plays them in the first four measures over deep bass "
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
    RHAPSODY: {"melody": "right", "touch": "legato"},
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
        "App measures 1–27 follow the sheet's measures 1–27. The five empty measures after measure 27 are left out.",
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
        "App measures 1–31 follow the sheet's measures 1–31. Each repeated section (measures 1–9, 10–13, 14–19 and "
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
        "App measures 1–60 follow the sheet's measures 1–60, all of it.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Both hands are copied note for note from the easy piano sheet, in its keys and rhythm.",
            "The sheet changes from D minor to D major at measure 20. The app keeps one key signature (D minor) "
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
        "App measures 1–5 follow edition measures 1–5; app measures 6–15 follow edition measures 18–27 (the last "
        "statement of the theme, to the final G). Edition measures 6–17 and the closing rest measure 28 are left out.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); the owner has not compared it yet.",
            "Easy arrangement AI-assisted, made for this app at the owner's request, checked and corrected against the "
            "Durand & Schoenewerk edition (1887) by the new-songs chat.",
            "The owner's AI-made easy sheet (in C major, 16 measures) was checked first. Its measures 2–5 matched the "
            "edition's 2–5 a fourth higher; its measures 6–9 repeated 2–5 where the edition modulates, and its measures "
            "10–14 are not in the edition. So the arrangement was rewritten from the edition rather than corrected "
            "note by note.",
            "The right hand plays the cello melody exactly as printed, in the edition's key of G major and its rhythm, an "
            "octave higher (the cello part is in tenor clef).",
            "The left hand plays, as quarter notes, the first three notes of each half-measure of the edition's "
            "broken-chord accompaniment; in measures 23–25 the edition's own left-hand notes, simplified. In the last two "
            "measures the left hand holds a G chord in place of the edition's high broken chords.",
            "The piano's right-hand sixteenth notes are left out. The edition gives no metronome mark (Adagio); the app "
            "uses quarter note = 60. Draft fingering was added for the app.",
        ],
    ),
    RHAPSODY: provenance(
        "George Gershwin, Rhapsody in Blue (1924), the Andantino moderato theme, in Gershwin's piano solo version. "
        "Public domain in the US (published 1924 and 1927). Not the 1942 orchestration, and no later arrangement.",
        "New World Music Corp., New York (Harms), 1927, plate S-109, piano solo: IMSLP #04305, downloaded by the owner on "
        f"16 December 2026. Kept in this repository: {IMSLP}IMSLP04305-rhapsody-in-blue-piano-solo-1927.pdf (printed "
        "page 20 = PDF page 18).",
        "App measures 1–8 follow edition measures 1–8 of the Andantino moderato (printed page 20, systems 2–3), the "
        "theme's first phrase, ending on the home chord.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 16 December 2026); "
            "the owner has not compared it yet.",
            "Easy arrangement AI-assisted, made for this app at the owner's request, checked and corrected against the "
            "1927 New World Music piano solo edition by the new-songs chat.",
            "Transposed from E major to C major for ease (every note a major third lower).",
            "The owner's AI-made easy sheet was checked first: its measures 1–4 matched the edition (from measure 2 an "
            "octave higher); from measure 5 its long notes did not (D flat and C where the edition has, in C, D sharp "
            "and E). So the arrangement was rewritten from the edition.",
            "The right hand plays the melody, the top notes of the edition's chords, in the edition's rhythm. In "
            "measures 1 (beat 4) and 2 the edition gives the melody to the right hand on the bass staff; the app keeps "
            "it in the right hand, at the printed pitch.",
            "The edition's inner chromatic line under the long notes, and its chords' inner notes, are left out.",
            "The left hand holds the edition's bass notes, simplified: the upper note of each bass octave, and in "
            "measures 3–8 one more note of the edition's left-hand chord.",
            "The edition gives no metronome mark (Andantino moderato); the app uses quarter note = 72. Draft fingering "
            "was added for the app.",
        ],
    ),
    MOONLIGHT: provenance(
        "Ludwig van Beethoven, Piano Sonata No. 14 in C sharp minor, Op. 27 No. 2 (\"Sonata quasi una fantasia\", "
        "published 1802), first movement, Adagio sostenuto. Public domain.",
        "Moonlight Sonata (1st movement), the complete movement in C sharp minor as Beethoven wrote it (not simplified): "
        "a MuseScore transcription by Timbo101, dedicated to the public domain (CC0 1.0), \"checked and corrected by "
        "Pianomi\", as printed by pianomi.app (5 pages), downloaded by the owner on 17 December 2026. Kept in this "
        f"repository: {PIANOMI}moonlight-sonata-1st-movement.pdf (bars 1–9 on page 1, bars 58–60 on page 4, bar 69 on page 5).",
        "App measures 1–9 follow edition measures 1–9 (the four-measure opening and the melody's first phrase); app "
        "measures 10–12 follow edition measures 58–60 (the closing cadence back to the home key); app measure 13 is the "
        "edition's last chord, measure 69. Edition measures 10–57 and 61–68 are left out.",
        [
            "Compared with the source by the coordinator chat (automated, on the owner's request, 17 December 2026); "
            "the owner has not compared it yet.",
            "Easy arrangement made for this app at the owner's request (17 December 2026) by the new-songs chat; every "
            "note checked against the pianomi.app transcription. It is a modern transcription, not a historical edition.",
            "Transposed from C sharp minor (four sharps) to A minor (no sharps or flats) for ease: every note a major "
            "third lower.",
            "Measures 1–4: the right hand plays the edition's triplet broken chords an octave higher; the left hand "
            "plays the edition's bass octaves.",
            "Measures 5–12: the left hand plays the edition's triplet broken chords at the printed pitch, and the right "
            "hand plays the melody an octave higher, in the edition's rhythm (the dotted eighth and sixteenth kept). "
            "The bass octaves are left out there. In measures 5 and 12 the first triplet starts lower, as in the edition "
            "(E3-G#3-C#4 there, C3-E3-A3 in the app). In measure 9 the triplet's top note, which the edition shares "
            "with the melody, is played by the left hand.",
            "Measure 13: the edition's last chord, the right hand's notes an octave higher.",
            "In measure 12 the left hand's coda figure (the dotted rhythm on the low G sharp) is left out.",
            "The edition's dynamics (sempre pp), pedal marks and fermata are not shown. The tempo is the edition's, "
            "quarter note = 54, alla breve. Draft fingering was added for the app; the edition prints none.",
        ],
    ),
}
