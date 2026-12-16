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

SONG_IDS = [SWAN_LAKE, GNOSSIENNE, HABANERA]

VIVACE = "tools/sources/vivace/"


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


INTENT = {
    SWAN_LAKE: {"melody": "right"},
    GNOSSIENNE: {"melody": "right", "touch": "legato"},
    HABANERA: {"melody": "right"},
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
            "Both hands are copied note for note from the easy piano sheet, in its keys and rhythm.",
            "The sheet changes from D minor to D major at measure 20. The app keeps one key signature (D minor) "
            "throughout and writes the major section's F sharps and C sharps as accidentals: the notes are the same.",
            "The sheet's dynamics and its tempo words (Allegretto quasi Andantino) are not shown. The tempo is the "
            "sheet's, quarter note = 135. Draft fingering was added for the app; the sheet prints none.",
        ],
    ),
}
