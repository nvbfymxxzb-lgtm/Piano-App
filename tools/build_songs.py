#!/usr/bin/env python3
"""Writes the bundled song files. Edit the songs here, then run this script.

Notation: see PianoCore/Sources/MusicModel/TinyNotation.swift.
The songs defined below are public-domain compositions or traditional tunes, arranged for this app.
Original pieces are registered from their own modules just before the files are written
(tools/original_rock.py, original_jazz.py, original_jazz_chords.py, original_modern.py), so another batch of songs can be added alongside them.
None of them has been checked by a teacher: review state is "draft".
"""
import json, os

OUT = os.path.join(os.path.dirname(__file__), "..", "PianoCore", "Sources", "Curriculum", "Content", "songs")
RIGHTS_TRAD = "Traditional tune, public domain. Arrangement written for this app."
SONGS = []

def song(id, level, title, composer, about, skills, key, time, tempo, rh, lh, minor=False, pickup=False, rh2=None, lh2=None,
         rights=RIGHTS_TRAD, anchor=None, hint_level=None, phrases=None, pedal_each_measure=False, pedal=None, tempos=None):
    src = dict(title=title, composer=composer, keyFifths=key, minor=minor, time=time, tempo=tempo, pickup=pickup,
               rh=" ".join(rh.split()), lh=" ".join(lh.split()))
    if tempos: src["tempos"] = [list(t) for t in tempos]   # speed changes: (measure index, quarter notes a minute)
    if rh2: src["rh2"] = " ".join(rh2.split())
    if lh2: src["lh2"] = " ".join(lh2.split())
    d = dict(id=id, level=level, about=about, skillIds=skills, reviewState="draft", rights=rights, source=src)
    if anchor: d["levelAnchor"] = anchor
    # The level the finger draft, hand lines and hard parts are made for, when a moved level must change none of them.
    if hint_level: d["hintLevel"] = hint_level
    if phrases: d["phrases"] = phrases
    if pedal_each_measure:
        # The harmony changes on every downbeat: a pedal change belongs there. A pickup has no change of its own.
        count = len([m for m in src["rh"].split("|") if m.strip()])
        d["chordChanges"] = [[m, 0, 1] for m in range(1 if pickup else 0, count)]
    if pedal:
        # Pedal changes named one by one, for a harmony that does not change bar by bar: (measure index, onset numerator,
        # onset denominator), the onset in whole notes, and a fourth value for anything but "clearAndRepedal".
        d["chordChanges"] = [list(p[:3]) for p in pedal]
        if any(len(p) > 3 for p in pedal):
            d["pedalTasks"] = [p[3] if len(p) > 3 else "clearAndRepedal" for p in pedal]
    SONGS.append(d)

C, G7, F = "[C3 E3 G3]", "[B2 D3 G3]", "[C3 F3 A3]"

song("ode-to-joy", 1, "Ode to Joy", "Ludwig van Beethoven, arr.",
     "The melody stays under five fingers while the left hand holds three-note chords. A good first piece for changing chords smoothly: C in root position and G with B at the bottom.",
     ["p.blockChords", "p.inversions", "m.roman"], 0, "4/4", 100,
     """E4:q E4 F4 G4 | G4 F4 E4 D4 | C4 C4 D4 E4 | E4:q. D4:e D4:h |
        E4:q E4 F4 G4 | G4 F4 E4 D4 | C4 C4 D4 E4 | D4:q. C4:e C4:h |
        D4:q D4 E4 C4 | D4 E4:e F4 E4:q C4 | D4 E4:e F4 E4:q D4 | C4 D4 G3:h |
        E4:q E4 F4 G4 | G4 F4 E4 D4 | C4 C4 D4 E4 | D4:q. C4:e C4:h""",
     f"""{C}:w | {G7}:w | {C}:w | {C}:h {G7}:h |
         {C}:w | {G7}:w | {C}:w | {G7}:h {C}:h |
         {G7}:h {C}:h | {G7}:h {C}:h | {G7}:h {C}:h | {C}:h {G7}:h |
         {C}:w | {G7}:w | {C}:w | {G7}:h {C}:h""",
     rights="Melody by Beethoven (died 1827), public domain. Arrangement written for this app.")

song("when-the-saints", 1, "When the Saints Go Marching In", "Traditional, arr.",
     "Three chords, C, F and G, played close together so the left hand barely moves. The tune starts before the first full bar (a pickup).",
     ["p.blockChords", "p.inversions", "m.roman", "m.rhythm"], 0, "4/4", 112,
     """C4:q E4 F4 | G4:w | r:q C4 E4 F4 | G4:w | r:q C4 E4 F4 | G4:h E4 | C4:h E4 | D4:w |
        r:q E4 E4 D4 | C4:h. C4:q | E4:h G4 | G4:h F4~ | F4:h E4:q F4 | G4:h E4 | C4:h D4 | C4:w""",
     f"""r:h. | {C}:w | {C}:w | {C}:w | {C}:w | {C}:w | {C}:w | {G7}:w |
         {G7}:w | {C}:w | {C}:w | {F}:w | {F}:w | {C}:w | {C}:h {G7}:h | {C}:w""",
     pickup=True)

song("amazing-grace", 1, "Amazing Grace", "Traditional, arr.",
     "A slow tune in three-time with open fifths in the left hand. Listen for the long notes and count them fully.",
     ["p.legato", "m.rhythm", "m.majorKeys"], 1, "3/4", 84,
     """D4:q | G4:h B4:e G4 | B4:h A4:q | G4:h E4:q | D4:h D4:q | G4:h B4:e G4 | B4:h A4:q | D5:h.~ | D5:h B4:q |
        D5:q. B4:e D5 B4 | G4:h D4:q | E4:q. G4:e G4 E4 | D4:h D4:q | G4:h B4:e G4 | B4:h A4:q | G4:h.~ | G4:h""",
     """r:q | [G2 D3]:h. | [G2 D3]:h. | [C3 G3]:h. | [G2 D3]:h. | [G2 D3]:h. | [G2 D3]:h. | [D3 A3]:h. | [D3 A3]:h. |
        [G2 D3]:h. | [G2 D3]:h. | [C3 G3]:h. | [G2 D3]:h. | [G2 D3]:h. | [G2 D3]:h [D3 A3]:q | [G2 D3]:h.~ | [G2 D3]:h""",
     pickup=True)

song("canon-in-d", 2, "Canon in D (theme)", "Johann Pachelbel, arr.",
     "Eight chords that repeat while the melody changes above them. The left hand walks the bass in half notes; the last section moves the right hand in quarters.",
     ["m.roman", "m.majorKeys", "p.handIndependence"], 2, "4/4", 72,
     """F#5:h E5 | D5:h C#5 | B4:h A4 | B4:h C#5 |
        D5:h C#5 | B4:h A4 | G4:h F#4 | G4:h E4 |
        F#5:q D5 E5 C#5 | D5 B4 C#5 A4 | B4 G4 A4 F#4 | G4 B4 A4 C#5 | D5:w""",
     """D3:h A2 | B2:h F#2 | G2:h D3 | G2:h A2 |
        D3:h A2 | B2:h F#2 | G2:h D3 | G2:h A2 |
        D3:h A2 | B2:h F#2 | G2:h D3 | G2:h A2 | [D3 A3]:w""",
     rights="Composition by Pachelbel (died 1706), public domain. Simplified arrangement written for this app.")

FB, CB, BB = "F3:q A3 C4 A3", "E3:q G3 C4 G3", "F3:q Bb3 D4 Bb3"
song("auld-lang-syne", 2, "Auld Lang Syne", "Traditional, arr.",
     "The left hand plays broken chords in steady quarters under a dotted-rhythm tune. Keep the left hand quieter than the melody.",
     ["p.brokenChords", "p.dynamics", "m.rhythm", "m.roman"], -1, "4/4", 88,
     """C4:q | F4:q. F4:e F4:q A4 | G4:q. F4:e G4:q A4 | F4:q. F4:e A4:q C5 | D5:h. D5:q |
        C5:q. A4:e A4:q F4 | G4:q. F4:e G4:q A4 | F4:q. D4:e D4:q C4 | F4:h. D5:q |
        C5:q. A4:e A4:q F4 | G4:q. F4:e G4:q D5 | C5:q. A4:e A4:q C5 | D5:h. D5:q |
        C5:q. A4:e A4:q F4 | G4:q. F4:e G4:q A4 | F4:q. D4:e D4:q C4 | F4:h.""",
     f"""r:q | {FB} | {CB} | {FB} | {BB} | {FB} | {CB} | F3:q Bb3 E3 C4 | F3:q A3 C4:h |
         {FB} | {CB} | {FB} | {BB} | {FB} | {CB} | F3:q Bb3 E3 C4 | [F3 A3 C4]:h.""",
     pickup=True)

WC, WG, WF = "C3:q [E3 G3] [E3 G3]", "B2:q [F3 G3] [F3 G3]", "C3:q [F3 A3] [F3 A3]"
song("brahms-lullaby", 3, "Lullaby (Wiegenlied)", "Johannes Brahms, arr.",
     "A waltz pattern in the left hand: one low note, then two soft chords. The left hand has to jump while the right hand sings.",
     ["p.handIndependence", "p.dynamics", "p.legato", "m.rhythm"], 0, "3/4", 80,
     """E4:e E4 | G4:q. E4:e E4:q | G4:h E4:e G4 | C5:q. B4:e A4:q | A4:q G4 D4:e E4 | F4:q D4 D4:e E4 | F4:h D4:e F4 | B4:q A4 G4 | B4:q C5 C4:e C4 |
        C5:h A4:e F4 | G4:h E4:e C4 | F4:q G4 A4 | G4:h C4:e C4 | C5:h A4:e F4 | G4:h E4:e C4 | F4:q. E4:e D4:q | C4:h""",
     f"""r:q | {WC} | {WC} | {WC} | {WG} | {WG} | {WG} | {WG} | {WC} |
         {WF} | {WC} | {WG} | {WC} | {WF} | {WC} | {WG} | [C3 E3 G3]:h""",
     pickup=True, rights="Melody by Brahms (died 1897), public domain. Transposed and arranged for this app.", pedal_each_measure=True)

song("greensleeves", 3, "Greensleeves", "Traditional (16th century), arr.",
     "A minor-key tune in six-eight time, with the long–short–long lilt that this meter is known for. Watch for the G sharp and F sharp.",
     ["m.compoundMeter", "m.minorKeys", "p.legato"], 0, "6/8", 90,
     """A4:e | C5:q D5:e E5:e. F5:s E5:e | D5:q B4:e G4:e. A4:s B4:e | C5:q A4:e A4:e. G#4:s A4:e | B4:q G#4:e E4:q A4:e |
        C5:q D5:e E5:e. F5:s E5:e | D5:q B4:e G4:e. A4:s B4:e | C5:e. B4:s A4:e G#4:e. F#4:s G#4:e | A4:q. A4:q. |
        G5:q. G5:e. F#5:s E5:e | D5:q B4:e G4:e. A4:s B4:e | C5:q A4:e A4:e. G#4:s A4:e | B4:q G#4:e E4:q. |
        G5:q. G5:e. F#5:s E5:e | D5:q B4:e G4:e. A4:s B4:e | C5:e. B4:s A4:e G#4:e. F#4:s G#4:e | A4:q. A4:q""",
     """r:e | [A2 E3]:h. | [G2 D3]:h. | [F2 C3]:h. | [E2 B2]:h. |
        [A2 E3]:h. | [G2 D3]:h. | [A2 E3]:q. [E2 B2]:q. | [A2 E3]:q. [A2 E3]:q. |
        [C3 G3]:h. | [G2 D3]:h. | [F2 C3]:h. | [E2 B2]:h. |
        [C3 G3]:h. | [G2 D3]:h. | [A2 E3]:q. [E2 B2]:q. | [A2 E3]:q. [A2 E3]:q""",
     minor=True, pickup=True)

song("minuet-in-g", 3, "Minuet in G (first half)", "Christian Petzold (from the Anna Magdalena Notebook)",
     "Two independent lines: the left hand has its own tune rather than chords. Play the quarter notes lightly detached and the eighths smoothly.",
     ["p.handIndependence", "p.scales", "m.majorKeys"], 1, "3/4", 108,
     """D5:q G4:e A4 B4 C5 | D5:q G4 G4 | E5:q C5:e D5 E5 F#5 | G5:q G4 G4 | C5:q D5:e C5 B4 A4 | B4:q C5:e B4 A4 G4 | F#4:q G4:e A4 B4 G4 | A4:h. |
        D5:q G4:e A4 B4 C5 | D5:q G4 G4 | E5:q C5:e D5 E5 F#5 | G5:q G4 G4 | C5:q D5:e C5 B4 A4 | B4:q C5:e B4 A4 G4 | A4:q B4:e A4 G4 F#4 | G4:h.""",
     """[G3 B3 D4]:h A3:q | B3:h. | C4:h. | B3:h. | A3:h. | G3:h. | D4:q B3 G3 | D4:q D3:e C4 B3 A3 |
        B3:h A3:q | G3:q B3 G3 | C4:h. | B3:q C4:e B3 A3 G3 | A3:h F#3:q | G3:h B3:q | C4:q D4 D3 | G3:h G2:q""",
     rights=("Composition by Petzold (died 1733), public domain. Written out from memory for this app; on 16 December 2026 an automated "
             "comparison with the app's Minuet in G (complete), converted from the Bach-Gesellschaft edition (Mutopia id 75), found "
             "the same notes except bar 8 of the right hand, now set as that edition has it (one A, a dotted half note). "
             "Not yet checked by a musician against a printed edition."),
     anchor="Commonly set at early grades in graded piano syllabuses (to verify)")

def prelude_bar(n1, n2, a, b, c):
    rh = f"r:e {a}:s {b} {c} {a} {b} {c} r:e {a}:s {b} {c} {a} {b} {c}"
    lh = f"{n1}:s {n2} r:e r:q {n1}:s {n2} r:e r:q"
    return rh, lh
bars = [("C4","E4","G4","C5","E5"), ("C4","D4","A4","D5","F5"), ("B3","D4","G4","D5","F5"), ("C4","E4","G4","C5","E5"),
        ("C4","E4","A4","E5","A5"), ("C4","D4","F#4","A4","D5"), ("B3","D4","G4","D5","G5"), ("B3","C4","E4","G4","C5"),
        ("A3","C4","E4","G4","C5"), ("D3","A3","D4","F#4","C5"), ("G3","B3","D4","G4","B4")]
pr = [prelude_bar(*b) for b in bars]
song("prelude-in-c", 4, "Prelude in C (opening)", "Johann Sebastian Bach, BWV 846, simplified",
     "One broken chord per bar, shared between the hands: the left hand plays the first two notes and the right hand answers with three. The aim is a perfectly even stream of notes.",
     ["p.brokenChords", "p.legato", "m.seventhChords", "m.roman"], 0, "4/4", 60,
     " | ".join(p[0] for p in pr) + " | [E4 G4 C5]:w", " | ".join(p[1] for p in pr) + " | [C3 G3]:w",
     rights="Composition by J. S. Bach (died 1750), public domain. Bars 1–11 with the held notes simplified and a closing chord added for this app.",
     pedal_each_measure=True)

GY_G = ("G2:h.", "r:q [B3 D4 F#4]:h"); GY_D = ("D2:h.", "r:q [A3 C#4 F#4]:h")
gy = [GY_G, GY_D] * 6
song("gymnopedie-1", 4, "Gymnopédie No. 1 (opening)", "Erik Satie",
     "The left hand leaps from a low bass note to a chord in every bar, so use the pedal to join them: change it on each bass note. The melody floats slowly on top.",
     ["p.pedal", "p.handIndependence", "p.dynamics", "m.seventhChords"], 2, "3/4", 72,
     "r:h. | r:h. | r:h. | r:h. | r:q F#5:q A5 | G5:q F#5 C#5 | B4:q C#5 D5 | A4:h. | F#4:h.~ | F#4:h.~ | F#4:h.~ | F#4:h.",
     " | ".join(g[0] for g in gy), lh2=" | ".join(g[1] for g in gy),
     rights="Composition by Satie (died 1925), public domain in most countries: check your own. First 12 bars written out from memory for this app.",
     pedal_each_measure=True)

song("fur-elise", 4, "Für Elise (theme)", "Ludwig van Beethoven",
     "Fast alternating notes in the right hand and broken chords that pass from the left hand up into the right. Learn the hand-over between left and right slowly.",
     ["p.brokenChords", "p.handIndependence", "m.minorKeys", "p.pedal"], 0, "3/8", 60,
     """E5:s D#5 | E5:s D#5 E5 B4 D5 C5 | A4:e r:s C4:s E4 A4 | B4:e r:s E4:s G#4 B4 | C5:e r:s E4:s E5 D#5 |
        E5:s D#5 E5 B4 D5 C5 | A4:e r:s C4:s E4 A4 | B4:e r:s E4:s C5 B4 | A4:q""",
     """r:e | r:q. | A2:s E3 A3 r:s r:e | E2:s E3 G#3 r:s r:e | A2:s E3 A3 r:s r:e |
        r:q. | A2:s E3 A3 r:s r:e | E2:s E3 G#3 r:s r:e | A2:s E3 A3:e""",
     minor=True, pickup=True,
     rights=("Composition by Beethoven (died 1827), public domain. Opening theme written out from memory for this app; on 16 December "
             "2026 an automated comparison with the app's Für Elise (complete), converted from the Breitkopf & Härtel edition of 1888 "
             "(Mutopia id 931), found the same notes, apart from the length of the last note, which ends the excerpt. Not yet checked by "
             "a musician against a printed edition."),
     anchor="The app's own measure, not an exam list (a shortened piece is on none): it measures 52.5, below Arabesque (61.9), which is level 4.")

# Review T9: what each arrangement intends, where the notes alone cannot say. Draft judgements for a teacher to review;
# a field left out is unknown, and unknown intent is never graded or corrected.
INTENT = {
    "amazing-grace": {
        "melody": "right",
        "touch": "legato"
    },
    "auld-lang-syne": {
        "melody": "right"
    },
    "brahms-lullaby": {
        "melody": "right",
        "touch": "legato"
    },
    "canon-in-d": {
        "melody": "right",
        "touch": "legato"
    },
    "fur-elise": {
        "melody": "right"
    },
    "greensleeves": {
        "melody": "right",
        "touch": "legato"
    },
    "gymnopedie-1": {
        "melody": "right",
        "touch": "legato"
    },
    "minuet-in-g": {
        "touch": "mixed"
    },
    "ode-to-joy": {
        "melody": "right",
        "touch": "legato"
    },
    "prelude-in-c": {
        "melody": "none"
    },
    "when-the-saints": {
        "melody": "right"
    }
}

# Review T13: where an arrangement comes from and what a musician has checked. Leave referenceEdition, measureMap and
# signedOffBy as None until a musician has actually checked the piece against an edition.
PROVENANCE = {
    "amazing-grace": {
        "melodySource": "Traditional hymn tune, usually called \"New Britain\". Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app, not taken from a published arrangement.",
            "In G major, three-four time, starting with a one-note pickup.",
            "Left hand holds open fifths, one per bar."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "ode-to-joy": {
        "melodySource": "Theme from the finale of Beethoven's Symphony No. 9 (1824). Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app, not taken from a published arrangement.",
            "Transposed from D major, the key of the symphony's theme, to C major.",
            "Right hand plays the melody between G below middle C and the G above; left hand holds three-note chords: C, and G with B at the bottom."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "when-the-saints": {
        "melodySource": "Traditional American song. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app, not taken from a published arrangement.",
            "In C major, starting with a three-note pickup.",
            "Left hand holds C, F (with C at the bottom) and G (with B at the bottom), so it barely moves."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "auld-lang-syne": {
        "melodySource": "Traditional Scottish tune. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app; no printed source is recorded for its melody, and it has not been compared with one.",
            "In F major, four-four time, with a one-note pickup.",
            "Left hand plays broken chords in quarter notes, ending on an F major chord."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "brahms-lullaby": {
        "melodySource": "Brahms's Wiegenlied (Lullaby), Op. 49 No. 4. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app; no printed source is recorded for its melody, and it has not been compared with one.",
            "In C major, three-four time, with a two-note pickup.",
            "Left hand plays a waltz pattern: a low note, then two soft chords."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "canon-in-d": {
        "melodySource": "Pachelbel's Canon in D: its repeating bass and a theme above it. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "A simplified arrangement written for this app; no printed source is recorded, and it has not been compared with one.",
            "In D major, four-four time.",
            "Left hand plays the eight-note bass in half notes; the right hand a theme in half notes, then quarter notes, ending on D."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "fur-elise": {
        "melodySource": "The opening theme of Beethoven's Bagatelle in A minor, WoO 59, \"Für Elise\". Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written out for this app from memory, not from a printed edition.",
            "The opening theme only: the pickup and eight bars, ending on A.",
            "On 16 December 2026 an automated comparison with the app's Für Elise (complete), converted from the Breitkopf & Härtel edition of 1888 (Mutopia id 931), found the same notes apart from the length of the last note."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "greensleeves": {
        "melodySource": "Traditional English tune (16th century). Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app; no printed source is recorded for its melody, and it has not been compared with one.",
            "In A minor, six-eight time, with a one-note pickup.",
            "Left hand holds open fifths, one or two per bar."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "gymnopedie-1": {
        "melodySource": "Satie's Gymnopédie No. 1 (1888): its first 12 bars. Satie died in 1925: public domain in most countries, check your own.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written out for this app from memory, not from a printed edition, and not yet compared with one.",
            "Four bars of the left hand alone, then the melody's first phrase.",
            "Left hand: a low bass note, then a chord, in every bar, on G and D in turn."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "minuet-in-g": {
        "melodySource": "Minuet in G major, BWV Anh. 114, from the 1725 Notebook for Anna Magdalena Bach, now attributed to Christian Petzold: its first half. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written out for this app from memory, not from a printed edition.",
            "The first half only: 16 bars, played once, without its repeat.",
            "Bar 8 of the right hand set as the Bach-Gesellschaft edition in the app's Minuet in G (complete, Mutopia id 75) has it, one A as a dotted half note (16 December 2026, after an automated comparison that found the other notes the same)."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    },
    "prelude-in-c": {
        "melodySource": "Bach's Prelude in C major, BWV 846, from The Well-Tempered Clavier, Book 1: its first 11 bars. Public domain.",
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": [
            "Written for this app; no printed source is recorded, and it has not been compared with one.",
            "Each bar is one broken chord shared between the hands, with the held notes simplified.",
            "A closing C major chord added."
        ],
        "checks": {
            "pitches": "pending",
            "rhythm": "pending",
            "bass": "pending",
            "accidentals": "pending",
            "repeats": "pending",
            "ties": "pending",
            "phrases": "pending",
            "physicalSpans": "pending"
        },
        "signedOffBy": None,
        "signedOffOn": None
    }
}

import beginner_classics
beginner_classics.register(song)
INTENT.update(beginner_classics.INTENT)
PROVENANCE.update(beginner_classics.PROVENANCE)
import new_classics
new_classics.register(song)
INTENT.update(new_classics.INTENT)
PROVENANCE.update(new_classics.PROVENANCE)

# Songs converted from a published public-domain score's MIDI file (see tools/sources/mutopia/SOURCES.md). The MusicXML
# is written to Content/scores and the song's own JSON points at it. Unlike the songs above, there is no compact notation.
import midi_to_musicxml

SCORES_OUT = os.path.join(OUT, "..", "scores")
CONVERTED = [
    dict(id="the-entertainer", midi="the-entertainer.mid", title="The Entertainer", composer="Scott Joplin", level=6,
         about="Joplin's best-known rag: a steady left hand of bass notes and chords under a syncopated right hand that "
               "lands between the beats. Take it slowly, with the left hand steady, and let the right hand's off-beat "
               "notes ride above it.",
         skills=["p.handIndependence", "m.rhythm", "p.legato"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Scott Joplin (c. 1902), public domain. Notes taken from the Mutopia Project's typeset edition "
                "(Chris Sawer, public domain), which reproduces the original 1902 edition.",
         source="Scott Joplin, The Entertainer, original edition (1902), as typeset by the Mutopia Project (Chris Sawer, public domain).",
         edition="Mutopia Project typeset edition (Chris Sawer), a reproduction of the original 1902 edition",
         measure_map="Repeats are played out in full, so the bars run on (152 in all) and do not match the printed edition's numbers.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition (C sharp for D flat, for example).",
                  "Repeat signs are written out in full. Phrasing, dynamics, articulation, ornaments and pedal marks are not included."]),
    dict(id="clair-de-lune", midi="clair-de-lune.mid", title="Clair de Lune", composer="Claude Debussy", level=6,
         # Right hand, bar 48: the slow tune over the rocking chord takes the little finger each time, as the same figure
         # does in bar 47. Left hand, bar 52: A4 C5 E flat 5 F5 A5 is 4 3 2 1 2 over the held F4, one crossing instead of two.
         # Bar 8: E flat 3 is struck with G flat 3, so it takes that chord's finger. Bar 29: D flat 2, A flat 2 is 5 4, not
         # 4 5. Bar 67: E3 A flat 3 B3 E4 G flat 4 A flat 4 is 2 1 2 1 2 1; the draft climbed E4 G flat 4 with 2 3 after
         # the thumb.
         finger_overrides={(1, "1"): {77: 5, 78: 5, 79: 5}, (2, "5"): {13: 5, 14: 4},
                           (2, "6"): {2: 0, 134: 4, 135: 3, 136: 2, 137: 1, 138: 2, 187: 2, 188: 1, 189: 2, 190: 1, 191: 2}},
         about="The third movement of Debussy's Suite bergamasque: a slow, quiet piece in nine-eight time, with a melody "
               "floating over broken chords. The hardest parts are the changing rhythms between the hands and keeping the "
               "sound soft and even.",
         skills=["p.handIndependence", "p.pedal", "p.dynamics", "m.compoundMeter"],
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Claude Debussy (1905, he died in 1918), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Keith OHara, public domain), which reproduces E. Fromont (1905).",
         source="Claude Debussy, Suite bergamasque, Clair de Lune (L. 75), E. Fromont (1905), as typeset by the Mutopia Project (Keith OHara, public domain).",
         edition="Mutopia Project typeset edition (Keith OHara) of E. Fromont (1905), plate E. 1404 F.",
         measure_map="The bars follow the printed edition's order, with no repeats.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, articulation and pedal marks are not included. The piece is meant to be played with the pedal and shaped dynamics: these are for a teacher to add."]),
    dict(id="morning-prayer", midi="morning-prayer.mid", title="Morning Prayer", composer="Pyotr Ilyich Tchaikovsky", level=3,
         # The left hand's line D C B B flat A over the repeated low G, held by finger 5 (bars 20 to 22): 1 2 1 2 3, the
         # thumb passing under once, and the last G on 5 again. Five notes in a row have only four fingers there, and the
         # draft ended with the thumb on the A beside the little finger.
         finger_overrides={(2, "5"): {22: 2, 23: 1, 24: 2, 25: 3, 26: 5}},
         about="The first piece of Tchaikovsky's Album for the Young (Op. 39): a quiet, slow hymn-like piece in three-four time. "
               "Chords move in both hands, so listen for the tune on top and keep the lower notes softer.",
         skills=["p.legato", "p.dynamics", "p.blockChords"],
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Pyotr Ilyich Tchaikovsky (1878, he died in 1893), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Rem Zolotykh, public domain), which reproduces Schirmer (1904).",
         source="Tchaikovsky, Morning Prayer, Album for the Young Op. 39 No. 1, Schirmer (1904), as typeset by the Mutopia Project (Rem Zolotykh, public domain).",
         edition="Mutopia Project typeset edition (Rem Zolotykh) of Schirmer (1904)",
         measure_map="The bars follow the converted file. Repeats, if any, are played out in full.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, articulation and pedal marks are not included."]),
    dict(id="old-french-song", midi="old-french-song.mid", title="Old French Song", composer="Pyotr Ilyich Tchaikovsky", level=4, pickup=12,
         about="A gentle tune in G minor from Tchaikovsky's Album for the Young (Op. 39), over a steady left hand. It starts with a "
               "short pickup note before the first full bar. Let each phrase sing and breathe.",
         skills=["p.legato", "m.minorKeys", "p.dynamics"],
         # Bars 18 and 19, left hand: 5 2 1 2, as bar 17 has; bar 19 has its very notes. The draft had 4 on the low G
         # and on the low C, and then 5 on the higher G.
         finger_overrides={(2, "5"): {33: 5, 34: 2, 35: 1, 36: 2, 37: 5, 38: 2, 39: 1, 40: 2}},
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Pyotr Ilyich Tchaikovsky (1878, he died in 1893), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (David McNamara, public domain), which reproduces Schirmer (1904).",
         source="Tchaikovsky, Old French Song, Album for the Young Op. 39 No. 16, Schirmer (1904), as typeset by the Mutopia Project (David McNamara, public domain).",
         edition="Mutopia Project typeset edition (David McNamara) of Schirmer (1904)",
         measure_map="The first bar is the one-note pickup (numbered 0); the rest follow the converted file.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, articulation and pedal marks are not included."]),
    dict(id="march-of-the-wooden-soldiers", midi="march-of-the-wooden-soldiers.mid", title="March of the Wooden Soldiers",
         composer="Pyotr Ilyich Tchaikovsky", level=4,
         about="A brisk toy-soldier march in D major from Tchaikovsky's Album for the Young (Op. 39). Keep the beat steady and the "
               "short notes crisp; the left hand marches underneath while the right hand plays the tune.",
         skills=["p.handIndependence", "m.rhythm", "p.dynamics"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Pyotr Ilyich Tchaikovsky (1878, he died in 1893), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (maintainer listed as Anonymous, public domain), which reproduces Schirmer (1904).",
         source="Tchaikovsky, March of the Wooden Soldiers, Album for the Young Op. 39 No. 5, Schirmer (1904), as typeset by the Mutopia Project (public domain).",
         edition="Mutopia Project typeset edition of Schirmer (1904)",
         measure_map="The bars follow the converted file. Repeats, if any, are played out in full.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, articulation (including the short, detached notes of a march) and pedal marks are not included."]),
    dict(id="traumerei", midi="traumerei.mid", title="Träumerei", composer="Robert Schumann", level=5, pickup=24,
         # Right hand, by hand. Bars 3, 19 and 23: the thumb holds E4 while G4 A4 B flat 4 D5 climb over it as 2 3 4 5; the
         # C4 (D4 in bar 23) after it takes its chord's finger, the thumb again. Bars 6 and 7: the thumb still holds A4 (a
         # note with no number, so the draft does not know) under G5 F5 E5 F5 A5 D5, 4 3 2 3 5 2. Then G4 C5 E4 are struck
         # under the held E5, down to an octave below it: 1 4 1 under 5; the F4 after the next chord takes its own chord's
         # finger. Bars 13 and 14: A4 B flat 4 D5 F5 B flat 5 is 1 2 3 4 5, no thumb under.
         # Left hand, bar 7: F3 then G3 under the held C4 is 3 2, not one finger for both (they are in two voices).
         finger_overrides={(1, "1"): {12: 2, 13: 3, 14: 4, 26: 4, 27: 3, 28: 2, 29: 3, 31: 2, 32: 5, 51: 1, 52: 2, 53: 3, 54: 4,
                                      73: 2, 74: 3, 75: 4, 90: 5, 91: 2, 92: 3, 93: 4},
                           (1, "2"): {1: 1, 2: 0, 4: 4, 5: 1, 6: 0, 15: 5, 28: 1, 29: 0, 30: 1, 31: 0},
                           (2, "6"): {7: 2}},
         about="\"Dreaming\", from Schumann's Scenes from Childhood (Kinderszenen, Op. 15 No. 7): a slow, flowing melody in F major over "
               "moving inner voices. It starts with a one-beat pickup. Shape each phrase with a gentle rise and fall.",
         skills=["p.legato", "p.dynamics", "p.handIndependence"],
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Robert Schumann (1838, he died in 1856), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Ying-Chun Liu, public domain), from the edition \"Leichte Stucke\" (1900).",
         source="Schumann, Träumerei, Kinderszenen Op. 15 No. 7, from \"Leichte Stucke\" (1900), as typeset by the Mutopia Project (Ying-Chun Liu, public domain).",
         edition="Mutopia Project typeset edition (Ying-Chun Liu) of \"Leichte Stucke\" (1900)",
         measure_map="The first bar is the one-beat pickup (numbered 0); the rest follow the printed edition's order.",
         changes=["Notes, timing, key and time signature are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The MIDI file imitates a free, expressive tempo with many small changes. The app uses one tempo, the one that lasts longest (56 beats a minute).",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, the fermatas and pedal marks are not included."]),
    dict(id="rondo-alla-turca", midi="rondo-alla-turca.mid", title="Rondo alla Turca (Turkish March)", composer="Wolfgang Amadeus Mozart",
         # Right hand, bars 14 and 78: B4 stays down while E4 is struck under it, so the thumb has to be free for the E
         # (the app's chord fingers give G sharp 4 and B4 3 and 5).
         finger_overrides={(1, "1"): {41: 2, 42: 0, 307: 2, 308: 0}, (1, "2"): {2: 0, 3: 1, 6: 0, 7: 1}},
         level=6, tempo=100,
         about="Mozart's Turkish March, the last movement of his Piano Sonata No. 11 (K. 331): a lively march in A minor and A major "
               "with running sixteenth notes. Learn it in small pieces, slowly, and let the left hand's marching chords stay steady.",
         skills=["p.handIndependence", "m.rhythm", "m.minorKeys"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Wolfgang Amadeus Mozart (1783, he died in 1791), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Rune Zedeler and Chris Sawer, public domain), which comes from an IMSLP source.",
         source="Mozart, Piano Sonata No. 11 in A (K. 331), third movement, Rondo alla Turca, from an IMSLP source, as typeset by the Mutopia Project (Rune Zedeler and Chris Sawer, public domain).",
         edition="Mutopia Project typeset edition (Rune Zedeler and Chris Sawer), from an IMSLP source",
         measure_map="Repeats are played out in full, so the bars run on (128 in all) and may not match the printed edition's numbers.",
         changes=["Notes, timing, key and time signature are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The grace notes (the small ornamental notes before many main notes) are left out. The main notes are graded at their printed lengths.",
                  "The MIDI file carries only a default tempo, so the tempo is set to 100 beats a minute, a moderate Allegretto for learning.",
                  "Accidentals are spelled by the key signature. Phrasing, dynamics, articulation and pedal marks are not included."]),
    # Added 2 December 2026, from the owner's verified list (docs/archive/NOTES-2026-12-02.md). Mutopia ids 372, 203, 75 and 79.
    dict(id="gluckes-genug", midi="gluckes-genug.mid", title="Glückes genug", composer="Robert Schumann", level=6, pickup=12,
         # Right hand, bar 19: G4 A4 A sharp 4 D5 over the held E4 is 2 3 4 5, no finger crossing another.
         finger_overrides={(1, "1"): {70: 3, 71: 4}},
         # The two grace notes (a low A before measures 5 and 13 in the left hand) are played at full length by this file.
         grace_ticks={2: [3214, 9358]},
         about="\"Happy Enough\", from Schumann's Scenes from Childhood (Kinderszenen, Op. 15 No. 5): a cheerful piece in D major "
               "in two-four time. The right hand plays the tune and a soft sixteenth-note accompaniment at the same time, and the "
               "left hand answers the tune in the bass. It starts with a one-eighth pickup.",
         skills=["p.handIndependence", "p.legato", "p.dynamics"],
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Robert Schumann (1838, he died in 1856), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Ying-Chun Liu, public domain), from the edition \"Leichte Stucke\" (1900).",
         source="Schumann, Glückes genug, Kinderszenen Op. 15 No. 5, from \"Leichte Stucke\" (1900), as typeset by the Mutopia Project (Ying-Chun Liu, public domain, Mutopia id 372).",
         edition="Mutopia Project typeset edition (Ying-Chun Liu) of \"Leichte Stucke\" (1900), Mutopia id 372",
         measure_map="The first bar is the one-eighth pickup (numbered 0); the rest follow the printed edition's order, with no repeats.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The two grace notes (a low A in the left hand before bars 5 and 13) are left out.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics, the ritardandos and pedal marks are not included."]),
    dict(id="burgmuller-arabesque", midi="arabesque.mid", title="Arabesque", composer="Friedrich Burgmüller", level=4, skip=[10, 27],
         anchor="The app's own estimate, set beside Minuet in G (complete), which RCM also has at Level 3. RCM Piano Syllabus 2022: "
                "Level 3, as a study (p. 31). LCME Piano Syllabus 2026: Grade 2 (p. 20). Not level 3 here: its measured "
                "difficulty (61.9) is above every level 3 piece in the app, because of the quick runs in each hand.",
         about="\"L'Arabesque\", the second of Burgmüller's 25 Easy Studies (Op. 100 No. 2): a quick study in A minor in two-four "
               "time. Short runs of sixteenth notes come first in the right hand over light chords, then in the left hand under "
               "long notes. Learn each run slowly, a hand at a time, and keep the chords short.",
         skills=["p.handIndependence", "m.minorKeys", "m.rhythm"],
         intent=dict(melody="right", touch="mixed", dynamics="shaped"),
         rights="Composition by Friedrich Burgmüller (he died in 1874), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Bas Wassink, public domain), from the Collection Litolff (19th century).",
         source="Burgmüller, L'Arabesque, 25 Etudes faciles Op. 100 No. 2, Collection Litolff (19th century), as typeset by the Mutopia Project (Bas Wassink, public domain, Mutopia id 203).",
         edition="Mutopia Project typeset edition (Bas Wassink) of the Collection Litolff (19th century), Mutopia id 203",
         measure_map="Each section is played once, with its second ending. The first endings (bars 10 and 27 in the Mutopia "
                     "edition) are left out, so its bars 11–26 are numbered 10–25 here, and its bars 28–33 are 26–31.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The MIDI file does not play the repeats: it plays each section once and then both endings one after the other. "
                  "The app leaves the first endings out, so each section is played once and goes straight on through its second ending.",
                  "Accidentals are spelled by the key signature. Phrasing, dynamics, staccato dots, accents and the fermatas are not included."]),
    dict(id="minuet-in-g-complete", midi="minuet-in-g.mid", title="Minuet in G (complete)", composer="Christian Petzold", level=4,
         # The one grace note (B before measure 8) is a little longer than the converter's length rule in this file.
         grace_ticks={1: [8020]},
         # Bar 15, right hand, and the note after it: 5 4 3 2, then 3, as in the first-half version of this piece, so that
         # nobody has to learn the bar twice and the thumb stays off the F sharp. The draft had 4 3 2 1, then 2.
         finger_overrides={(1, "1"): {59: 5, 60: 4, 61: 3, 62: 2, 63: 3}},
         about="The whole Minuet in G from the Anna Magdalena Bach Notebook (BWV Anh. 114), both halves, as printed in the "
               "Bach-Gesellschaft edition. Two independent lines: the left hand has its own tune rather than chords. The second "
               "half moves to D major and back. If you know the first-half starter version, this is the full piece.",
         skills=["p.handIndependence", "p.scales", "m.majorKeys"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition attributed to Christian Petzold (he died in 1733), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Allen Garvin, public domain), from the Bach-Gesellschaft edition.",
         source="Minuet in G, BWV Anh. 114, from the Anna Magdalena Bach Notebook (1725), attributed to Christian Petzold, from the "
                "Bach-Gesellschaft edition, as typeset by the Mutopia Project (Allen Garvin, public domain, Mutopia id 75). Mutopia "
                "lists it under J. S. Bach.",
         edition="Mutopia Project typeset edition (Allen Garvin) of the Bach-Gesellschaft edition, Mutopia id 75",
         measure_map="Each half is played once: the MIDI file does not play the repeats, so the 32 bars follow the printed edition's numbers.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The repeats are not played: each half is played once.",
                  "The grace note before bar 8 and the ornament signs are left out.",
                  "Accidentals are spelled by the key signature. Phrasing and articulation are not included."]),
    dict(id="musette-in-d", midi="musette-in-d.mid", title="Musette in D",
         composer="Anna Magdalena Bach Notebook, attributed to J. S. Bach", level=4, da_capo=(1, 8),
         anchor="The app's own estimate, set beside Minuet in G (complete), from the same notebook and on the same RCM list. RCM "
                "Piano Syllabus 2022: Level 3 (p. 30). LCME Piano Syllabus 2026: Grade 2 (p. 20). Not level 3 here: its "
                "measured difficulty (50.6) is above every level 3 piece in the app, because of the leaps and quick notes.",
         about="A musette from the Anna Magdalena Bach Notebook (BWV Anh. 126): a lively dance in D major in two-four time. A "
               "musette imitates a bagpipe, so the left hand keeps leaping between a low note and the same note an octave "
               "higher for much of the piece, while the right hand plays a bright tune. Keep the octave leaps light and even.",
         skills=["p.handIndependence", "m.majorKeys", "m.rhythm"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition from the Anna Magdalena Bach Notebook (18th century), public domain. Notes taken from the Mutopia "
                "Project's typeset edition (Allen Garvin, public domain), from the Bach-Gesellschaft edition.",
         source="Musette in D, BWV Anh. 126, from the Anna Magdalena Bach Notebook, from the Bach-Gesellschaft edition, as typeset by "
                "the Mutopia Project (Allen Garvin, public domain, Mutopia id 79). Mutopia lists it under J. S. Bach.",
         edition="Mutopia Project typeset edition (Allen Garvin) of the Bach-Gesellschaft edition, Mutopia id 79",
         measure_map="Bars 1-20 follow the printed edition's numbers, each half played once. Bars 21-28 repeat the opening "
                     "(bars 1-8) as a written-out da capo, and the piece ends there, where bar 8 has its fermata.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The repeats are not played: each half is played once.",
                  "The edition's second half ends on an A. Its bar 8 ends on D with a fermata in both hands, the usual shape of a "
                  "da capo ending, so the app plays the opening eight bars again after the second half and ends on D. The edition "
                  "prints no da capo sign: a musician should confirm this.",
                  "Accidentals are spelled by the key signature. Phrasing, articulation and the fermata are not included."]),
]
# Added 6 December 2026: the owner checked Mutopia id 931 (its page says Public Domain).
CONVERTED.append(
    dict(id="fur-elise-complete", midi="fur-elise.mid", title="Für Elise (complete)", composer="Ludwig van Beethoven", level=6,
         hint_level=5,   # the hand lines stay as they were at level 5 (the owner: leave Für Elise as it is)
         anchor="The app's own estimate, set among the other long pieces of level 6. RCM Piano Syllabus 2022: Level 7 (p. 60), "
                "four levels above Musette in D and Arabesque. LCME Piano Syllabus 2026: Grade 6 (p. 51). The theme alone "
                "is easier; the middle part and the stormy section are what put the whole piece here.",
         pickup=12,
         # The file plays each repeat's two endings one after the other. The first ending of the opening section is a
         # quarter note that completes the measure the pickup began, so it is cut out by time (units: a quarter is 24);
         # the first ending of the second section is a whole measure and is skipped.
         cut=[(264, 24)], skip=[23],
         about="Beethoven's Bagatelle in A minor (WoO 59), the whole piece: the famous theme, a brighter middle part in F major "
               "with quick runs, the theme again, a stormy section over a repeated low A, and the theme once more to end. "
               "Learn it a section at a time. If you know the theme, the short \"Für Elise (theme)\" is the same opening.",
         skills=["p.handIndependence", "p.pedal", "m.minorKeys", "p.brokenChords"],
         intent=dict(melody="right", touch="legato", dynamics="shaped"),
         rights="Composition by Ludwig van Beethoven (he died in 1827), public domain. Notes taken from the Mutopia Project's "
                "typeset edition (Stelios Samelis, public domain), from Breitkopf & Härtel (1888).",
         source="Beethoven, Bagatelle in A minor \"Für Elise\", WoO 59, Breitkopf & Härtel (1888), as typeset by the Mutopia Project "
                "(Stelios Samelis, public domain, Mutopia id 931).",
         edition="Mutopia Project typeset edition (Stelios Samelis) of Breitkopf & Härtel (1888), Mutopia id 931",
         measure_map="The first bar is the pickup (numbered 0). Each repeated section is played once, going straight on "
                     "through its second ending, so the bars run on (104 in all) and do not match the printed numbers "
                     "after bar 8.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "The repeats are not played: each section is played once, through its second ending.",
                  "The three grace notes (two before the F major section, one in its second bar) are left out.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Phrasing, dynamics and pedal marks are not included. The edition marks the pedal in the opening theme."]))
# Added 9 December 2026 (owner: "more ragtime"): three Joplin rags, Mutopia ids 23, 352 and 482. Each piece page and
# LilyPond header says Public Domain (tools/sources/mutopia/SOURCES.md).
CONVERTED.extend([
    dict(id="maple-leaf-rag", midi="maple-leaf-rag.mid", title="Maple Leaf Rag", composer="Scott Joplin", level=6,
         # Left hand, bars 7, 23 and 71: the A flat that is held under the thumb's octave takes 5, not 3.
         finger_overrides={(2, "5"): {0: 5, 8: 5, 16: 5}},
         about="Joplin's first great hit and the model for a generation of rags: four sixteen-bar tunes over a marching left hand that jumps from a low bass note to a chord in the middle of the keyboard. Learn the left hand's jumps on their own first, slowly, until they land without looking; then add the right hand's syncopations on top.",
         skills=["p.handIndependence", "m.rhythm", "p.blockChords"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Scott Joplin (1899, he died in 1917), public domain. Notes taken from the Mutopia Project's typeset "
                "edition (Chris Sawer, public domain, Mutopia id 23), which reproduces the original edition.",
         source="Scott Joplin, Maple Leaf Rag, original edition (1899), as typeset by the Mutopia Project (Chris Sawer, public domain, Mutopia id 23).",
         edition="Mutopia Project typeset edition (Chris Sawer) of the original edition, Mutopia id 23",
         measure_map="Repeats are played out in full, so the bars run on (144 in all) and do not match the printed edition's numbers.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Repeat signs are written out in full. Phrasing, dynamics, articulation and pedal marks are not included."]),
    dict(id="the-easy-winners", midi="the-easy-winners.mid", title="The Easy Winners", composer="Scott Joplin", level=6,
         # The opening run down and back up the A flat major scale (right hand, notes 10-14 of its single notes): the
         # standard scale fingering, Bb 4, Ab 3, G 2, Ab 3, Bb 4, as tools/test_scale_runs.py requires. The draft put
         # the thumb on the low G. Bar 8, under the held C5 and E flat 5: the same run as in bars 24 and 72, fingered as there.
         finger_overrides={(1, "1"): {9: 4, 10: 3, 11: 2, 12: 3, 13: 4}, (1, "2"): {0: 1, 1: 2, 2: 1, 3: 2, 4: 3, 5: 1}},
         about='"A Rag Time Two Step": a sunny rag with a cheerful, bouncing tune. The edition\'s tempo is relaxed, as Joplin asked for in his rags: never play ragtime fast. Keep the left hand\'s bass-chord pattern even and let the tune lean on the notes that fall between the beats.',
         skills=["p.handIndependence", "m.rhythm", "p.blockChords"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Scott Joplin (1901, he died in 1917), public domain. Notes taken from the Mutopia Project's typeset "
                "edition (Tom Harke, public domain, Mutopia id 352), which reproduces the original edition.",
         source="Scott Joplin, The Easy Winners, original edition (1901), as typeset by the Mutopia Project (Tom Harke, public domain, Mutopia id 352).",
         edition="Mutopia Project typeset edition (Tom Harke) of the original edition, Mutopia id 352",
         measure_map="Repeats are played out in full, so the bars run on (152 in all) and do not match the printed edition's numbers.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Repeat signs are written out in full. Phrasing, dynamics, articulation and pedal marks are not included."]),
    dict(id="solace", midi="solace.mid", title="Solace", composer="Scott Joplin", level=6,
         # Right hand, bars 85, 89, 93 and their returns in 101, 105 and 109: the little finger holds F4 (left to the
         # app's chord fingers, A3 F4 as 1 5) while 1 2 3 1 climb A3 B flat 3 B3 C4 under it, then A4 on 2. The line of F4
         # and A4 alone has no room for 5 on the F, since nothing in it says the hand moves.
         # Left hand, bars 44 to 47 and 60 to 63: the bass under the thumb's octave is 5 on G2, then 4 with 3 on F3 (by the
         # draft's own rules cheaper than what its search ended with). Bars 132 and 148: F3 C3 F2 under the held A3 is 2 4 5.
         # Bars 117, 118, 122, 125, 126 and their returns from 133: G2 on 4, not 3, under the thumb's octave (bars 121 and 137
         # climb F sharp 2 to G2, where 4 would cross under).
         finger_overrides={(1, "1"): {229: 0, 230: 2, 235: 0, 236: 2, 243: 0, 244: 2, 254: 0, 255: 2, 260: 0, 261: 2, 268: 0, 269: 2},
                           (1, "2"): {9: 1, 14: 3, 15: 1, 16: 1, 24: 1, 31: 1, 36: 3, 37: 1, 38: 1, 46: 1},
                           (2, "5"): {113: 5, 114: 5, 115: 4, 117: 4, 118: 4, 142: 5, 143: 5, 144: 4, 146: 4, 147: 4,
                                      311: 3, 312: 4, 314: 4, 322: 4, 328: 4, 330: 4,
                                      339: 3, 340: 4, 342: 4, 350: 4, 356: 4, 358: 4},
                           (2, "6"): {31: 3, 33: 3, 45: 3, 47: 3, 140: 4, 164: 4}},
         about='"A Mexican Serenade": a slow, tender rag with a habanera lilt in the left hand (a long note, a short one, then two even ones). It is the gentlest of these rags, so a good one to start with. Let the melody sing over the left hand and do not rush.',
         skills=["p.handIndependence", "m.rhythm", "p.blockChords"],
         intent=dict(melody="right", touch="mixed"),
         rights="Composition by Scott Joplin (1909, he died in 1917), public domain. Notes taken from the Mutopia Project's typeset "
                "edition (Magnus Lewis-Smith, public domain, Mutopia id 482), which reproduces the original manuscript.",
         source="Scott Joplin, Solace, original manuscript (1909), as typeset by the Mutopia Project (Magnus Lewis-Smith, public domain, Mutopia id 482).",
         edition="Mutopia Project typeset edition (Magnus Lewis-Smith) of the original manuscript, Mutopia id 482",
         measure_map="Repeats are played out in full, so the bars run on (148 in all) and do not match the printed edition's numbers.",
         changes=["Notes, timing, key, time signature and tempo are read from the Mutopia edition's MIDI file; the converter checks every note against it.",
                  "Accidentals are spelled by the key signature, so a few may be spelled differently from the printed edition.",
                  "Repeat signs are written out in full. Phrasing, dynamics, articulation and pedal marks are not included."]),
])
os.makedirs(SCORES_OUT, exist_ok=True)
for f in os.listdir(SCORES_OUT):
    if f.endswith(".musicxml"): os.remove(os.path.join(SCORES_OUT, f))
import draft_fingerings
for spec in CONVERTED:
    xml_path = os.path.join(SCORES_OUT, spec["id"] + ".musicxml")
    text, staves, measures = midi_to_musicxml.convert(
        os.path.join(os.path.dirname(__file__), "sources", "mutopia", spec["midi"]), spec["title"], spec["composer"],
        pickup=spec.get("pickup"), tempo=spec.get("tempo"), skip=spec.get("skip"), grace_ticks=spec.get("grace_ticks"),
        da_capo=spec.get("da_capo"), cut=spec.get("cut"))
    text = draft_fingerings.annotate_musicxml(text, spec["level"], spec.get("finger_overrides"))
    midi_to_musicxml.check(text, staves)
    with open(xml_path, "w", encoding="utf-8") as f: f.write(text)
    checks = {k: "pending" for k in ["pitches", "rhythm", "bass", "accidentals", "repeats", "ties", "phrases", "physicalSpans"]}
    changes = spec["changes"] + [
        "Suggested finger numbers are an unchecked draft made by a program. They are not the printed edition's fingering, and no musician has checked them."
    ]
    SONGS.append(dict(id=spec["id"], level=spec["level"], **({"levelAnchor": spec["anchor"]} if "anchor" in spec else {}),
                      **({"hintLevel": spec["hint_level"]} if "hint_level" in spec else {}),
                      about=spec["about"], skillIds=spec["skills"], reviewState="draft",
                      rights=spec["rights"], intent=spec["intent"],
                      provenance=dict(melodySource=spec["source"], referenceEdition=spec["edition"], measureMap=spec["measure_map"],
                                      arrangementChanges=changes, checks=checks, signedOffBy=None, signedOffOn=None),
                      scoreFile=spec["id"] + ".musicxml"))

# Suggested fingering for single notes, drafted by draft_fingerings.py for a musician to check. Overrides replace the
# draft for one note: {song id: {hand key: {note index among the single-note attacks: finger}}}.
# These are the places a teacher would change the draft. See docs/TEACHER-AUDIT.md.
# Converted scores are fingered in the loop above, on the MusicXML itself.
FINGER_OVERRIDES = {
    # First Spark, left hand: the lone G and F sit in the same place as the C-G fifth (fingers 5 and 1), so G keeps
    # the thumb and F takes finger 2. The draft gave G finger 2 and F finger 3, a needless move every other bar.
    "first-spark": {"lh": {0: 1, 1: 1, 2: 2, 3: 1, 4: 1, 5: 2, 6: 1, 7: 1, 8: 1}},
    # Greensleeves, bars 1 to 2, right hand: E5 D5 take 4 3, as in bars 5 to 6, so that B4 G4 have 2 1 without a jump.
    # The draft had 3 2, and then finger 2 again on B4.
    "greensleeves": {"rh": {5: 4, 6: 3}},
    # Rooftop Strut, bars 6 and 12, left hand: E3 A2 C#3 take 1 5 3, as the same notes do in bars 5 and 11, and as the
    # figure does in every other bar. The draft had 4 3 1, so that finger 3 had to reach out past 4 for the low A.
    "rooftop-strut": {"lh": {39: 1, 40: 5, 41: 3, 81: 1, 82: 5, 83: 3}},
    # Lamplight Waltz, bar 13, left hand: 5 on the low B flat as on every other low note, since the chord over it now has
    # 3 2 1 (tools/original_jazz.py). The draft had 4.
    "lamplight-waltz": {"lh": {12: 5}},
}
FINGER_OVERRIDES.update(new_classics.FINGER_OVERRIDES)

# Original pieces live in their own modules. Each module is one line, so a parallel batch
# (for example more originals in another file) can register beside this one.
import original_rock
original_rock.add(song)
INTENT.update(original_rock.INTENT)
PROVENANCE.update(original_rock.PROVENANCE)
import original_jazz
assert not original_jazz.validate(), original_jazz.validate()
original_jazz.add(song)
INTENT.update(original_jazz.INTENT)
PROVENANCE.update(original_jazz.PROVENANCE)
import original_jazz_chords
assert not original_jazz_chords.validate(), original_jazz_chords.validate()
original_jazz_chords.add(song)
INTENT.update(original_jazz_chords.INTENT)
PROVENANCE.update(original_jazz_chords.PROVENANCE)
FINGER_OVERRIDES.update(original_jazz_chords.FINGER_OVERRIDES)
import original_modern
assert not original_modern.validate(), original_modern.validate()
original_modern.add(song)
INTENT.update(original_modern.INTENT)
PROVENANCE.update(original_modern.PROVENANCE)
FINGER_OVERRIDES.update(original_modern.FINGER_OVERRIDES)

for s in SONGS:
    for key in ("rh", "rh2", "lh", "lh2"):
        if "source" in s and key in s["source"]:
            direction = 1 if key.startswith("rh") else -1
            others = [s["source"][k] for k in (("rh", "rh2") if key.startswith("rh") else ("lh", "lh2"))
                      if k != key and k in s["source"]]
            s["source"][key] = draft_fingerings.draft(s["source"][key], direction, s.get("hintLevel", s["level"]), others)
            overrides = FINGER_OVERRIDES.get(s["id"], {}).get(key)
            if overrides:
                s["source"][key] = draft_fingerings.replace_fingers(s["source"][key], overrides)

# The kind of music, for the song list's style filter: classical, folk (folk tunes and hymns), jazz (ragtime and
# jazz), rock (rock and blues) or pop (pop and film). Every song needs one.
STYLE = {
    "classical": ["brahms-lullaby", "burgmuller-arabesque", "canon-in-d", "chopin-prelude-e-minor", "clair-de-lune",
                  "fur-elise", "fur-elise-complete", "gluckes-genug", "grieg-mountain-king", "gymnopedie-1", "holst-mars",
                  "march-of-the-wooden-soldiers", "minuet-in-g", "minuet-in-g-complete", "morning-prayer", "musette-in-d",
                  "ode-to-joy", "old-french-song", "prelude-in-c", "rondo-alla-turca", "schumann-foreign-lands", "traumerei",
                  *new_classics.SONG_IDS],
    "folk": ["amazing-grace", "auld-lang-syne", "greensleeves", "hatikvah", "when-the-saints"],
    "jazz": ["maple-leaf-rag", "solace", "the-easy-winners", "the-entertainer", "penny-rag", "lamplight-waltz",
             "late-bus-swing", "velvet-hour", "count-of-five", "october-steps", "rooftop-strut",
             *(spec["id"] for spec in original_jazz_chords.PIECES)],
    "rock": ["cold-iron-signal", "cypress-porch-shuffle", "dust-and-diesel", "ember-hymn", "first-spark", "foundation-fire",
             "gravel-road", "iron-hooves", "neon-pinwheel-boogie", "night-drive", "piston-row", "rusted-weathervane-blues",
             "steel-horizon", "tidewater-lantern", "uneven-ground"],
    "pop": sorted(original_modern.READY),
}
STYLE_OF = {song_id: style for style, ids in STYLE.items() for song_id in ids}
assert len(STYLE_OF) == sum(len(ids) for ids in STYLE.values()), "a song is listed under two styles"
missing = sorted(s["id"] for s in SONGS if s["id"] not in STYLE_OF)
assert not missing, f"no style for {missing}: add them to STYLE"
unknown = sorted(set(STYLE_OF) - {s["id"] for s in SONGS})
assert not unknown, f"STYLE names songs that do not exist: {unknown}"

os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith(".json"): os.remove(os.path.join(OUT, f))
for s in SONGS:
    # Keep "source" last, after the review fields.
    source = s.pop("source", None)
    s["style"] = STYLE_OF[s["id"]]
    if s["id"] in INTENT: s["intent"] = INTENT[s["id"]]
    if s["id"] in PROVENANCE: s["provenance"] = PROVENANCE[s["id"]]
    if source is not None: s["source"] = source
    with open(os.path.join(OUT, s["id"] + ".json"), "w") as f:
        json.dump(s, f, indent=2, ensure_ascii=False); f.write("\n")
print(len(SONGS), "songs written")
