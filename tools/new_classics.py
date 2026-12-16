"""Five public-domain pieces the owner asked for (December 2026), each from a named printed edition.

The right hand plays the composer's melody as the edition prints it (grace notes left out); the left hand is a simpler
accompaniment written for this app from the edition's harmony. Nothing here is written from memory: each piece names
the edition and pages it was copied from. Do not change these notes without that page in front of you.
Registered from tools/build_songs.py, like tools/beginner_classics.py. Every arrangement and finger number is a draft.
"""
GNOSSIENNE = "satie-gnossienne-1"

SONG_IDS = [GNOSSIENNE]


def register(song):
    # Satie, Gnossienne No. 1, from the Rouart, Lerolle & Cie. edition (Paris, 1913), as typeset by Mutopia (piece 2035,
    # from the Salabert reprint of that edition). Satie printed no bar lines; the measures follow the bass, one whole
    # note each, as in the Mutopia typesetting. Edition measures 1-9 (the first theme) and 19-26 (the second theme,
    # twice); the first theme's repeat (measures 10-18) is left out.
    theme_one = """r:q C5:e Eb5 D5:q C5 | B4:h B4 | r:q C5:e Eb5 D5:q C5 | F5:h F5 | r:q C5:e Eb5 D5:q C5 |
                   B4:h G4 | G4:q G4:h~ G4:e r:e | G4:q F4~ F4:h~ | F4:w"""
    theme_two = "Bb4:h G4 | Bb4:h G4 | G4:q F4~ F4:h~ | F4:w"
    f_bar, c_bar, bb_bar = "F3:q [Ab3 C4]:h [Ab3 C4]:q", "C3:q [Eb3 G3]:h [Eb3 G3]:q", "Bb2:q [Db3 F3]:h [Db3 F3]:q"
    song(
        GNOSSIENNE, 3, "Gnossienne No. 1 (opening)", "Erik Satie, arr.",
        "Slow and free, with no bar lines in Satie's score: here each measure is one bass note and its chord. The right "
        "hand plays only the melody; the left hand plays a low note, then the same two-note chord twice. Keep it quiet "
        "and even, and let the long notes hang.",
        ["m.minorKeys", "p.handIndependence", "p.legato"], -4, "4/4", 60,
        f"{theme_one} | {theme_two} | {theme_two}",
        " | ".join([f_bar] * 6 + [c_bar, f_bar, f_bar] + ([bb_bar, bb_bar, f_bar, f_bar] * 2)),
        minor=True,
        rights="Erik Satie (died 1925), Gnossienne No. 1, first published 1893; this follows the Rouart, Lerolle & Cie. "
               "edition (Paris, 1913), public domain. Left hand simplified for this app.",
        phrases=[[0, 3], [4, 8], [9, 12], [13, 16]],
    )


INTENT = {GNOSSIENNE: {"melody": "right", "touch": "legato"}}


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
    GNOSSIENNE: provenance(
        "Erik Satie, Gnossienne No. 1 (1890, first published 1893). Public domain.",
        "Rouart, Lerolle & Cie. (Paris, 1913), plates R.L. 9884-9886, as typeset by the Mutopia Project, piece 2035 "
        "(from the Salabert reprint, Paris, 1913): https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=2035",
        "App measures 1–9 follow edition measures 1–9 (the first theme); app measures 10–17 follow edition measures "
        "19–26 (the second theme, twice). Satie printed no bar lines: the measures are the Mutopia typesetting's, one "
        "bass note each. The repeat of the first theme (edition measures 10–18) is left out.",
        [
            "The right hand plays Satie's melody as printed, without its grace notes and without the two-note chords "
            "under it.",
            "The left hand keeps the printed bass note and chord of each measure, moved close together: the bass note "
            "on beat 1, then the chord's other two notes on beats 2 and 4, so the hand no longer leaps.",
            "A steady practice tempo and draft fingering were added for the app.",
        ],
    ),
}
