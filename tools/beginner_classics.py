"""Short beginner arrangements transcribed from the linked public-domain editions."""

SCHUMANN = "schumann-foreign-lands"
GRIEG = "grieg-mountain-king"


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


INTENT = {song_id: {"melody": "right"} for song_id in (SCHUMANN, GRIEG)}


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
}
