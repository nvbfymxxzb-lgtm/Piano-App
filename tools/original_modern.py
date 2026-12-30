"""Original piano pieces that feel like today's pop, rock-ballad and film music.

Written for this app. None of them quotes an existing song's melody, riff, words or title.
Each song page says the piece is an original in the style of a genre, not of a named band.

A bar may end with "; 5212": finger numbers for its single notes in order, where the automatic draft was awkward or a
pattern should be fingered the same way each time. No teacher has checked them.

A piece is written as sections (way in, verse, chorus, bridge, ending) and a form that puts them in order, so a
section that comes back has the same notes. Each bar is (chord, right hand, left hand). The chord is what the bar is
meant to be ("Bb", or "Gsus4 G" for a change half way); the pedal follows it, and ModernSongsTests holds the chord
names the app prints to it. Every bar starts with an explicit duration, so bars can be moved about safely.

Call add(song) from build_songs.py. INTENT and PROVENANCE are merged in by that script.
"""
from fractions import Fraction

from original_rock import CHECKS, RIGHTS, _bars_of, _tokens

# The pieces that are in the app: all six. To switch one off, take its id out here and out of `ready` in ModernSongsTests
# (docs/SONGS.md, "Original pieces", says what else to undo).
READY = {"letters-on-the-stairs", "ashes-in-the-orchard", "every-window-singing", "ten-thousand-torches",
         "snow-on-the-observatory", "corner-shop-sunshine"}

INTENT = {}
PROVENANCE = {}
# The finger numbers written below: {song id: {hand: {index of the single-note attack: finger}}}.
FINGER_OVERRIDES = {}

LENGTH = {"4/4": Fraction(1), "3/4": Fraction(3, 4), "6/8": Fraction(3, 4)}


def _about(genre, detail):
    return (f"An original piece in the style of {genre}. {detail} "
            "It does not copy an existing song.")


def _provenance(genre, changes):
    return {
        "melodySource": (f"Original composition written for this app, in the style of {genre}. "
                         "It does not quote or paraphrase any existing song, riff or title."),
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": changes + [
            "Suggested finger numbers are an unchecked draft. Chords have none.",
        ],
        "checks": dict(CHECKS),
        "signedOffBy": None,
        "signedOffOn": None,
    }


def _written(spec):
    return [bar for name in spec["form"] for bar in spec["sections"][name]]


def _hands(spec):
    """The piece's bars in playing order, as (chord, right hand, left hand), without the finger numbers."""
    return [(chord, rh.split(";")[0].strip(), lh.split(";")[0].strip()) for chord, rh, lh in _written(spec)]


def _fingers(spec, column):
    """{index of the single-note attack: finger} for one hand. A tied-over note is not struck again."""
    out, index, tied = {}, 0, False
    for i, bar in enumerate(_written(spec)):
        text, _, digits = bar[column].partition(";")
        single = 0
        for token in _tokens(text):
            single += token[0] not in "[r" and not tied
            tied = token.endswith("~")
        digits = digits.strip()
        assert len(digits) in (0, single), f"{spec['id']} m{i + 1}: {len(digits)} fingers for {single} notes"
        out.update({index + n: int(d) for n, d in enumerate(digits)})
        index += single
    return out


def _phrases(spec):
    """Phrases of four bars that never run over the end of a section; a two-bar way in is a phrase of its own."""
    out, start = [], 0
    for name in spec["form"]:
        n = len(spec["sections"][name])
        for i in range(0, n, 4):
            out.append([start + i, start + min(i + 4, n) - 1])
        start += n
    return out


def chord_changes(spec):
    """Where the harmony changes, as [bar, numerator, denominator] with the place in whole notes, for the pedal."""
    out, half = [], LENGTH[spec["time"]] / 2
    for i, (chord, _, _) in enumerate(_hands(spec)):
        out.append([i, 0, 1])
        if " " in chord:
            out.append([i, half.numerator, half.denominator])
    return out


def add(song):
    """Append every piece that is switched on. `song` is build_songs.song."""
    for spec in PIECES:
        if spec["id"] not in READY:
            continue
        bars = _hands(spec)
        song(spec["id"], spec["level"], spec["title"], "Original",
             _about(spec["genre"], spec["about"]), spec["skills"], spec["key"], spec["time"], spec["tempo"],
             " | ".join(b[1] for b in bars), " | ".join(b[2] for b in bars), minor=spec.get("minor", False),
             rights=RIGHTS, phrases=_phrases(spec), pedal=chord_changes(spec) if spec.get("pedal") else None)
        FINGER_OVERRIDES[spec["id"]] = {"rh": _fingers(spec, 1), "lh": _fingers(spec, 2)}
        INTENT[spec["id"]] = spec["intent"]
        PROVENANCE[spec["id"]] = _provenance(spec["genre"], spec["changes"])


def validate():
    """Bar lengths, length of the piece, range, stretches, leaps, and hands that never meet or cross.
    Notes outside the chord are allowed: these tunes lean on them.
    Every piece is checked, switched on or not."""
    problems = [f"READY names no piece: {sid}" for sid in sorted(READY - {spec["id"] for spec in PIECES})]
    for spec in PIECES:
        for column in (1, 2):
            _fingers(spec, column)  # stops when a bar has too many or too few finger numbers
        sid, length, bars = spec["id"], LENGTH[spec["time"]], _hands(spec)
        if not 32 <= len(bars) <= 48:
            problems.append(f"{sid}: {len(bars)} bars")
        sounding = {}
        for hand, column in (("rh", 1), ("lh", 2)):
            now, notes, prev = Fraction(0), [], None
            for i, bar in enumerate(bars):
                if ":" not in _tokens(bar[column])[0]:
                    problems.append(f"{sid} m{i + 1} {hand}: starts without a duration")
                (events, total), = _bars_of(bar[column])
                if total != length:
                    problems.append(f"{sid} m{i + 1} {hand}: lasts {total}, wants {length}")
                for start, dur, pitches in events:
                    if not pitches:
                        continue
                    if max(pitches) - min(pitches) > 12:
                        problems.append(f"{sid} m{i + 1} {hand}: stretch over an octave")
                    if not 40 <= min(pitches) <= max(pitches) <= 83:
                        problems.append(f"{sid} m{i + 1} {hand}: out of range")
                    # The hand has time to travel after a rest or a long note; otherwise it moves an octave at most.
                    if prev is not None and hand == "rh" and now + start - prev[1] < Fraction(1, 4) and prev[2] < Fraction(3, 8):
                        jump = max(max(pitches) - max(prev[0]), min(prev[0]) - min(pitches))
                        if jump > 9:
                            problems.append(f"{sid} m{i + 1} {hand}: jump of {jump}")
                    prev = (pitches, now + start + dur, dur)
                    notes.append((now + start, now + start + dur, pitches, i))
                if hand == "lh" and i and min(events[0][2]) and abs(min(events[0][2]) - low) > 12:
                    problems.append(f"{sid} m{i + 1} lh: the bass moves {abs(min(events[0][2]) - low)}")
                low = min(events[0][2]) if hand == "lh" else None
                now += length
            sounding[hand] = notes
        for a, b, high, i in sounding["rh"]:
            for c, d, low, _ in sounding["lh"]:
                if c < b and a < d and min(high) - max(low) < 2:
                    problems.append(f"{sid} m{i + 1}: the hands meet ({min(high)} over {max(low)})")
    return problems


# --- left-hand patterns -----------------------------------------------------------

def _four(a, b, c, d, fingers="5212"):
    """Four quarters."""
    return f"{a}:q {b} {c} {d} ; {fingers}"


def _twice(a, b, c, d, fingers="5212"):
    """A four-note broken chord in eighths, played twice."""
    return f"{a}:e {b} {c} {d} {a} {b} {c} {d} ; {fingers * 2}"


def _eight(notes, fingers):
    first, *rest = notes.split()
    return " ".join([first + ":e"] + rest) + " ; " + fingers


def _roll(a, b, c, d, fingers="5313"):
    """6/8, the light one: up through three notes, then the middle one held."""
    return f"{a}:e {b} {c} {d}:q. ; {fingers}"


def _wave(root, fifth, octave, third):
    """6/8, the full one: up to the top and back down through the third."""
    return f"{root}:e {fifth} {octave} {fifth} {third} {fifth} ; 521242"


def _wave_home(root, fifth, octave, third):
    """The same, ending on its lowest note, so the hand is free to move up to the next chord."""
    return f"{root}:e {fifth} {octave} {fifth} {third} {root} ; 521245"


def _stomp(root, top):
    """Low, low, high: 1, the last half of 2, and 3."""
    return f"{root}:q. {root}:e {top}:h ; 55"


def _big_stomp(root, fifth, top):
    """The same with the fifth added to the first note, for the chorus."""
    return f"[{root} {fifth}]:q. {root}:e {top}:h ; 5"


def _march(root, top):
    """The stomp on every beat, for the last chorus."""
    return f"{root}:q {top} {root} {top} ; 55"


def _chug(chord, root, lead=None):
    """A power chord, then the low note twice; two of those to a bar. `lead`: the fifth in place of the last low note,
    where the next chord is only a step away, so the little finger need not slide."""
    return f"{chord}:q {root}:e {root} {chord}:q {root}:e {lead or root} ; 555{2 if lead else 5}"


def _three_three_two(chord, root, lead=None):
    """Eighths with the chord on the 1st, 4th and 7th. `lead` as in _chug."""
    return f"{chord}:e {root} {root} {chord} {root} {root} {chord} {lead or root} ; 5555{2 if lead else 5}"


def _cell_home(root, second, third, fifth):
    """The cell ending on its lowest note, where the next bar's hand place begins on the note the cell would end on."""
    return f"{root}:e {fifth} {second} {fifth} {third} {root} ; 514135"


def _cell(root, second, third, fifth, fingers="514131"):
    """3/4: the small pattern that never stops. The fifth keeps coming back between root, second and third."""
    return f"{root}:e {fifth} {second} {fifth} {third} {fifth} ; {fingers}"


def _bounce(root, third, fifth):
    return f"{root}:q. {fifth}:e {third}:q {fifth} ; 5131"


def _bounce_home(root, third, fifth):
    """The bounce ending on its lowest note, before a chord just above it."""
    return f"{root}:q. {third}:e {fifth}:q {root} ; 5315"


def _off_beat(root, pair):
    """The low note on each beat, the pair between the beats."""
    return f"{root}:e {pair} {root} {pair} {root} {pair} {root} {pair} ; 5555"


# ---------------------------------------------------------------------------------
# 1. Pop ballad, C major. The verse leans on D and E close to middle C; the chorus answers itself a third lower
# over a bass that walks down F, E, D, while C stays on top of the left hand.
# ---------------------------------------------------------------------------------
_BALLAD = {
    "in": [
        ("F", "C5:q. D5:e E5:h ; 234", _four("F3", "C4", "A3", "C4", "5131")),
        ("Gsus4", "D5:q. C5:e D5:h ; 323", "G2:h D3 ; 51"),
    ],
    "verse": [
        ("C", "r:e G4 A4 G4 D4:q. E4:e ; 34313", "C3:q E3 G3:h ; 531"),
        ("F", "D4:q. C4:e C4:q r ; 211", _four("F2", "C3", "A2", "F2", "5135")),
        ("C", "r:e G4 A4 G4 E4:q. D4:e ; 45432", "C3:q E3 G3:h ; 531"),
        ("F", "C4:h r ; 1", _four("F2", "C3", "A2", "F2", "5135")),
        ("Am", "r:e G4 A4 G4 D4:q. E4:e ; 34313", "A2:q C3 E3:h ; 531"),
        ("G/B", "D4:q E4 G4:h ; 124", _four("B2", "D3", "G3", "D3", "5313")),
        ("F", "A4:q. G4:e E4:q D4 ; 5421", "F2:q C3 A2:h ; 513"),
        ("Gsus4 G", "C4:h B3:q r ; 21", "[G2 D3]:w"),
    ],
    "chorus": [
        ("F", "C5:q. D5:e E5:h ; 234", _four("F3", "C4", "A3", "C4", "5131")),
        ("C/E", "D5:q. C5:e G4:h ; 321", _four("E3", "C4", "G3", "C4", "5131")),
        ("Dm7", "A4:q. B4:e C5:h ; 234", _four("D3", "A3", "F3", "C4", "5231")),
        ("Am", "B4:q. A4:e E4:q r ; 321", _four("A2", "E3", "C3", "E3", "5131")),
        ("F", "C5:q. D5:e E5:h ; 123", _four("F3", "C4", "A3", "C4", "5131")),
        ("C/E", "D5:q. E5:e G5:h ; 235", _four("E3", "C4", "G3", "C4", "5131")),
        ("Dm7", "F5:q E5 D5 C5 ; 4312", _four("D3", "A3", "F3", "C4", "5231")),
        ("Gsus4 G", "C5:h B4:q r ; 21", _four("G2", "D3", "B2", "D3", "5131")),
    ],
    "bridge": [
        ("Am", "r:e A4 A4 G4 A4:q. C5:e ; 22124", "[A2 E3]:q [A2 E3] [A2 E3] [A2 E3]"),
        ("Em", "B4:h r ; 3", "[E3 B3]:q [E3 B3] [E3 B3] [E3 B3]"),
        ("F", "r:e A4 A4 G4 A4:q. C5:e ; 22124", "[F3 C4]:q [F3 C4] [F3 C4] [F3 C4]"),
        ("G", "D5:h. r:q ; 5", "[G2 D3]:q [G2 D3] [G2 D3] [G2 D3]"),
    ],
    "last": [
        ("F", "C5:q. D5:e [C5 E5]:h ; 23", _twice("F3", "A3", "C4", "A3", "5313")),
        ("C/E", "D5:q. C5:e G4:h ; 321", _twice("E3", "G3", "C4", "G3", "5313")),
        ("Dm7", "A4:q. B4:e C5:h ; 234", _twice("D3", "F3", "A3", "C4", "5321")),
        ("Am", "B4:q. A4:e E4:q r ; 321", _twice("A2", "E3", "C3", "E3", "5131")),
        ("F", "C5:q. D5:e [C5 E5]:h ; 12", _twice("F3", "A3", "C4", "A3", "5313")),
        ("C/E", "D5:q. E5:e [C5 G5]:h ; 23", _twice("E3", "G3", "C4", "G3", "5313")),
        ("Dm7", "F5:q E5 D5 C5 ; 4312", _twice("D3", "F3", "A3", "C4", "5321")),
        ("Gsus4 G", "C5:h B4:q r ; 21", _twice("G2", "D3", "G3", "D3")),
    ],
    "out": [
        ("C", "r:e G4 A4 G4 D4:q. E4:e ; 34313", "C3:q E3 G3:h ; 531"),
        ("F", "D4:q. C4:e C4:q r ; 211", _four("F2", "C3", "A2", "F2", "5135")),
        ("F", "A4:q. G4:e E4:q D4 ; 5432", "F2:q C3 A2:h ; 513"),
        ("C", "C4:w ; 1", "[C3 E3 G3]:w"),
    ],
}

# ---------------------------------------------------------------------------------
# 2. Slow rock ballad in 6/8, G major. The verse bass walks down a whole octave, G to A; the chorus drops
# to the low G and rolls through every eighth.
# ---------------------------------------------------------------------------------
_SIX = {
    "in": [
        ("G", "r:h.", _roll("G3", "B3", "D4", "B3")),
        ("D/F#", "r:h.", _roll("F#3", "A3", "D4", "A3")),
        ("C/E", "E5:q D5:e G4:q. ; 541", _roll("E3", "G3", "C4", "G3")),
        ("D", "A4:h. ; 3", _roll("D3", "F#3", "A3", "D3", "5315")),
    ],
    "verse": [
        ("G", "G4:e G4 A4 B4:q. ; 2234", _roll("G3", "B3", "D4", "B3")),
        ("D/F#", "A4:e A4 G4 E4:q r:e ; 3321", _roll("F#3", "A3", "D4", "A3")),
        ("C/E", "G4:e G4 A4 B4:q. ; 2234", _roll("E3", "G3", "C4", "G3")),
        ("G/D", "A4:q G4:e G4:q r:e ; 322", _roll("D3", "G3", "B3", "G3", "5212")),
        ("C", "G4:e G4 A4 C5:q. ; 2235", _roll("C3", "E3", "G3", "E3")),
        ("G/B", "B4:e A4 G4 D4:q r:e ; 4321", _roll("B2", "D3", "G3", "D3")),
        ("Am7", "E4:e G4 A4 G4:q E4:e ; 23432", _roll("A2", "E3", "G3", "E3", "5212")),
        ("Dsus4 D", "G4:q. F#4:q r:e ; 32", "D3:e G3 A3 F#3:q. ; 5213"),
    ],
    "chorus": [
        ("G", "B4:q. D5 ; 24", _wave_home("G2", "D3", "G3", "B2")),
        ("D", "E5:q D5:e A4:q. ; 542", _wave("D3", "A3", "D4", "F#3")),
        ("Em7", "B4:q. D5:q B4:e ; 131", _wave("E3", "B3", "D4", "G3")),
        ("C", "G5:q E5:e D5:q r:e ; 532", _wave("C3", "G3", "C4", "E3")),
        ("G", "B4:q. D5 ; 24", _wave_home("G2", "D3", "G3", "B2")),
        ("D", "E5:q D5:e A4:q. ; 542", _wave("D3", "A3", "D4", "F#3")),
        ("C", "G4:q A4:e B4:q C5:e ; 1234", _wave("C3", "G3", "C4", "E3")),
        ("Dsus4 D", "D5:h. ; 5", "D3:e G3 A3 D3 F#3 A3 ; 521531"),
    ],
    "bridge": [
        ("Em", "G4:q. G4:q A4:e ; 112", "[E2 B2]:q. [E2 B2]"),
        ("Bm", "B4:h. ; 3", "[B2 F#3]:q. [B2 F#3]"),
        ("C", "C5:q. C5:q D5:e ; 112", "[C3 G3]:q. [C3 G3]"),
        ("D", "E5:q. D5:q r:e ; 32", "[D3 A3]:e [D3 A3] [D3 A3] [D3 A3] [D3 A3] [D3 A3]"),
    ],
    "last": [
        ("G", "[G4 B4]:q. [G4 D5]", _wave_home("G2", "D3", "G3", "B2")),
        ("D", "E5:q D5:e A4:q. ; 542", _wave("D3", "A3", "D4", "F#3")),
        ("Em7", "[G4 B4]:q. [G4 D5]:q B4:e ; 3", _wave("E3", "B3", "D4", "G3")),
        ("C", "[C5 G5]:q E5:e D5:q r:e ; 32", _wave("C3", "G3", "C4", "E3")),
        ("G", "[G4 B4]:q. [G4 D5]", _wave_home("G2", "D3", "G3", "B2")),
        ("D", "E5:q D5:e A4:q. ; 542", _wave("D3", "A3", "D4", "F#3")),
        ("C", "G4:q A4:e B4:q C5:e ; 1234", _wave("C3", "G3", "C4", "E3")),
        ("Dsus4 D", "[A4 D5]:h.", "D3:e G3 A3 D3 F#3 A3 ; 521531"),
    ],
    "out": [
        ("G", "G4:e G4 A4 B4:q. ; 2234", _roll("G3", "B3", "D4", "B3")),
        ("D/F#", "A4:e A4 G4 E4:q r:e ; 3321", _roll("F#3", "A3", "D4", "A3")),
        ("C/E", "A4:q G4:e E4:q. ; 431", _roll("E3", "G3", "C4", "G3")),
        ("G", "[D4 G4 B4]:h.", "[G2 D3]:h."),
    ],
}

# ---------------------------------------------------------------------------------
# 3. Arena anthem, D major. The hook is one bar: two even notes, then a short one that snaps to a long one.
# ---------------------------------------------------------------------------------
_HOOK = "E5:q D5 A4:e B4:q. ; 5412"
_BIG_HOOK = "[A4 E5]:q D5 A4:e B4:q. ; 412"
# The B minor bar ends on the D in the middle of its chord, so the hand is free for A, a step below, after it.
_VERSE_END = [
    ("Bm", "r:e F#4 F#4 G4 A4:q F#4 ; 33453", "B2:q. B2:e [B2 D3 F#3]:q. D3:e ; 553"),
    ("A", "E4:h. r:q ; 2", _stomp("A2", "[C#3 E3]")),
    ("G", "r:e D4 D4 E4 F#4:q G4 ; 11234", _stomp("G2", "[B2 D3]")),
    ("A", "A4:h. r:q ; 5", _stomp("A2", "[C#3 E3]")),
]
_ANTHEM = {
    "in": [
        ("D", "r:w", _stomp("D3", "[F#3 A3]")),
        ("D", "r:w", _stomp("D3", "[F#3 A3]")),
        ("D", _HOOK, _stomp("D3", "[F#3 A3]")),
        ("G", "A4:h. r:q ; 1", _stomp("G2", "[B2 D3]")),
    ],
    "verse": [
        ("D", "r:e F#4 F#4 G4 A4:q F#4 ; 33453", _stomp("D3", "[F#3 A3]")),
        ("D", "E4:h. r:q ; 2", _stomp("D3", "[F#3 A3]")),
        ("G", "r:e G4 G4 A4 B4:q G4 ; 33453", _stomp("G2", "[B2 D3]")),
        ("D", "A4:h. r:q ; 4", _stomp("D3", "[F#3 A3]")),
        *_VERSE_END,
    ],
    "half verse": _VERSE_END,
    "chorus": [
        ("D", _HOOK, _big_stomp("D3", "A3", "[F#3 A3]")),
        ("A", "C#5:h. r:q ; 3", _big_stomp("A2", "E3", "[C#3 E3]")),
        ("Bm", _HOOK, _big_stomp("B2", "F#3", "[B2 D3 F#3]")),
        ("G", "A4:h. r:q ; 1", _big_stomp("G2", "D3", "[B2 D3]")),
        ("D", _HOOK, _big_stomp("D3", "A3", "[F#3 A3]")),
        ("A", "C#5:q. D5:e E5:h ; 345", _big_stomp("A2", "E3", "[C#3 E3]")),
        ("G", "D5:q. D5:e A5:h ; 115", _big_stomp("G2", "D3", "[B2 D3]")),
        ("A", "G5:q F#5 E5:h ; 432", _big_stomp("A2", "E3", "[C#3 E3]")),
    ],
    "bridge": [
        ("Em", "B4:h G4 ; 21", "[E3 B3]:w"),
        ("Bm", "A4:h F#4 ; 42", "[B2 F#3]:w"),
        ("G", "G4:q A4 B4:h ; 123", "[G2 D3]:h [G2 D3]"),
        ("Asus4 A", "D5:h C#5 ; 43", "[A2 E3]:q [A2 E3] [A2 E3] [A2 E3]"),
    ],
    "last": [
        ("D", _BIG_HOOK, _march("D3", "[F#3 A3]")),
        ("A", "[A4 C#5]:h. r:q", _march("A2", "[C#3 E3]")),
        ("Bm", _BIG_HOOK, _march("B2", "[B2 D3 F#3]")),
        ("G", "A4:h. r:q ; 1", _march("G2", "[B2 D3]")),
        ("D", _BIG_HOOK, _march("D3", "[F#3 A3]")),
        ("A", "C#5:q. [A4 D5]:e [A4 E5]:h ; 3", _march("A2", "[C#3 E3]")),
        ("G", "D5:q. D5:e [D5 A5]:h ; 11", _march("G2", "[B2 D3]")),
        ("A", "G5:q [C#5 F#5] [C#5 E5]:h ; 5", _march("A2", "[C#3 E3]")),
    ],
    "out": [
        ("D", _HOOK, _stomp("D3", "[F#3 A3]")),
        ("G", "A4:h. r:q ; 1", _stomp("G2", "[B2 D3]")),
        ("G", _HOOK, _stomp("G2", "[B2 D3]")),
        ("D", "[F#4 A4 D5]:w", "[D3 A3]:w"),
    ],
}

# ---------------------------------------------------------------------------------
# 4. Dark, heavy ballad, E minor. The same eight-bar tune twice: over quiet broken chords, then over power chords.
# ---------------------------------------------------------------------------------
_DARK_TUNE = ["B4:q. A4:e F#4:q G4 ; 5423", "E4:h. r:q ; 1", "C5:q. B4:e G4:q A4 ; 5423", "F#4:h. r:q ; 1",
              "B4:q. A4:e F#4:q G4 ; 5423", "D5:h. r:q ; 4", "E5:q. D5:e B4:q C5 ; 5423", "B4:q. A4:e F#4:q r ; 212"]
_DARK_CHORDS = ["Em", "C", "Am", "B7", "Em", "G", "C", "B7"]
_DARK_QUIET = [_eight("E2 B2 E3 F#3 B3 F#3 E3 F#3", "52121212"), _eight("C3 G3 B3 G3 E3 G3 B3 G3", "52124212"),
               _eight("A2 E3 A3 B3 C4 B3 A3 E3", "52132312"), _eight("B2 F#3 A3 F#3 D#3 F#3 A3 F#3", "52124212"),
               _eight("E2 B2 E3 F#3 B3 F#3 E3 F#3", "52121212"), _eight("G2 D3 G3 A3 B3 A3 G3 D3", "52121212"),
               _eight("C3 G3 B3 G3 E3 G3 C4 G3", "52124212"), _eight("B2 F#3 A3 F#3 D#3 F#3 A3 F#3", "52124212")]
_PE, _PC, _PA, _PB, _PG, _PD = (_chug("[E2 B2 E3]", "E2"), _chug("[C3 G3]", "C3"), _chug("[A2 E3 A3]", "A2"),
                                _chug("[B2 F#3 B3]", "B2"), _chug("[G2 D3 G3]", "G2"), _chug("[D3 A3 D4]", "D3"))
# The same, leading by the fifth into a chord a step away.
_PC_ON, _PA_ON, _PB_ON, _PG_ON = (_chug("[C3 G3]", "C3", "G3"), _chug("[A2 E3 A3]", "A2", "E3"),
                                  _chug("[B2 F#3 B3]", "B2", "F#3"), _chug("[G2 D3 G3]", "G2", "D3"))
_DARK = {
    "in": [
        ("Em", "r:w", _DARK_QUIET[0]),
        ("C", "r:w", _DARK_QUIET[1]),
    ],
    "verse": list(zip(_DARK_CHORDS, _DARK_TUNE, _DARK_QUIET)),
    "heavy verse": list(zip(_DARK_CHORDS, _DARK_TUNE, [_PE, _PC, _PA_ON, _PB, _PE, _PG, _PC_ON, _PB_ON])),
    "chorus": [
        ("C", "G5:h F#5:q E5:e D5~ ; 5432", _twice("C3", "G3", "C4", "G3")),
        ("G", "D5:h. r:q", _twice("G2", "D3", "G3", "D3")),
        ("D", "F#5:h E5:q D5:e B4~ ; 5431", _twice("D3", "A3", "D4", "A3")),
        ("Em", "B4:h. r:q", _eight("E2 B2 E3 B2 E2 B2 E3 G3", "52125212")),
        ("C", "G5:h F#5:q E5:e D5~ ; 5432", _twice("C3", "G3", "C4", "G3")),
        ("G", "D5:h B4:q r ; 1", _twice("G2", "D3", "G3", "D3")),
        ("Am", "C5:q E5 A5:h ; 235", _twice("A2", "E3", "A3", "E3")),
        ("Bsus4 B", "F#5:h D#5:q F#5 ; 535", _eight("B2 E3 F#3 E3 B2 D#3 F#3 D#3", "52125313")),
    ],
    "bridge": [
        ("Am", "[A4 C5]:q. [A4 C5] [G4 B4]:q", _three_three_two("[A2 E3]", "A2")),
        ("Em", "[G4 B4]:h. r:q", _three_three_two("[E2 B2]", "E2", "B2")),
        ("F", "[A4 C5]:q. [A4 C5] [A4 D5]:q", _three_three_two("[F2 C3]", "F2")),
        ("B", "[B4 D#5]:h. r:q", _three_three_two("[B2 F#3]", "B2", "F#3")),
    ],
    "last": [
        ("C", "[E5 G5]:h F#5:q E5:e D5~ ; 432", _PC),
        ("G", "D5:h. r:q", _PG),
        ("D", "[D5 F#5]:h E5:q D5:e B4~ ; 431", _PD),
        ("Em", "B4:h. r:q", _PE),
        ("C", "[E5 G5]:h F#5:q E5:e D5~ ; 432", _PC),
        ("G", "D5:h B4:q r ; 1", _PG_ON),
        ("Am", "C5:q E5 [E5 A5]:h ; 23", _PA_ON),
        ("Bsus4 B", "[B4 F#5]:h [B4 D#5]", "[B2 E3]:q B2:e B2 [B2 F#3]:q B2:e B2 ; 5555"),
    ],
    "out": [
        ("Em", _DARK_TUNE[0], _DARK_QUIET[0]),
        ("C", _DARK_TUNE[1], _DARK_QUIET[1]),
        ("Am", _DARK_TUNE[2], _DARK_QUIET[2]),
        ("Em", "E4:w ; 1", "[E2 B2 E3]:w"),
    ],
}

# ---------------------------------------------------------------------------------
# 5. Film piece, D minor, 3/4. The left hand's six-note cell never stops. Each long note of the tune starts one step
# above the chord and settles. On A minor and G minor the cell uses the fourth instead of the second, so that B natural
# is not heard before the surprise and nothing rubs against the repeated thirds. The surprise is G major, with a B natural on top, at the end of the big section.
# ---------------------------------------------------------------------------------
_C_DM, _C_BB, _C_F, _C_C, _C_AM, _C_GM, _C_G = (
    _cell("D3", "E3", "F3", "A3"), _cell("Bb2", "C3", "D3", "F3"), _cell("F3", "G3", "A3", "C4"),
    _cell("C3", "D3", "E3", "G3"), _cell("A2", "D3", "C3", "E3", "512131"), _cell("G2", "C3", "Bb2", "D3", "512131"),
    _cell("G2", "A2", "B2", "D3"))
_C_BB_HOME, _C_G_HOME = _cell_home("Bb2", "C3", "D3", "F3"), _cell_home("G2", "A2", "B2", "D3")
_FILM = {
    "in": [("Dm", "r:h.", _C_DM), ("Dm", "r:h.", _C_DM)],
    "theme": [
        ("Dm", "E5:h. ; 5", _C_DM), ("Dm", "D5:h A4:q ; 41", _C_DM), ("Bb", "C5:h. ; 5", _C_BB), ("Bb", "Bb4:h F4:q ; 41", _C_BB_HOME),
        ("F", "G4:h. ; 2", _C_F), ("F", "A4:h C5:q ; 13", _C_F), ("C", "D5:h. ; 4", _C_C), ("C", "C5:h r:q ; 3", _C_C),
    ],
    "rise": [
        ("Bb", "D5:q E5 F5 ; 123", _C_BB), ("C", "G5:h. ; 4", _C_C), ("Dm", "A5:h F5:q ; 53", _C_DM), ("Am", "E5:h. ; 2", _C_AM),
        ("Bb", "D5:q E5 F5 ; 123", _C_BB), ("C", "G5:h D5:q ; 41", _C_C), ("G", "B5:h. ; 5", _C_G), ("G", "A5:h D5:q ; 41", _C_G_HOME),
    ],
    "bridge": [
        ("Gm", "[G4 Bb4]:q [G4 Bb4] [G4 Bb4]", _C_GM), ("Am", "[A4 C5]:q [A4 C5] [A4 C5]", _C_AM),
        ("Bb", "[Bb4 D5]:q [Bb4 D5] [Bb4 D5]", _C_BB), ("C", "[C5 E5]:q [C5 E5] [C5 E5]", _C_C),
    ],
    "last": [
        ("Bb", "D5:q E5 F5 ; 123", _C_BB), ("C", "[E5 G5]:h.", _C_C), ("Dm", "[D5 A5]:h F5:q ; 3", _C_DM), ("Am", "[C5 E5]:h.", _C_AM),
        ("Bb", "D5:q E5 F5 ; 123", _C_BB), ("C", "[D5 G5]:h D5:q ; 2", _C_C), ("G", "[D5 B5]:h.", _C_G), ("G", "A5:h D5:q ; 41", _C_G_HOME),
    ],
    "out": [
        ("Dm", "E5:h. ; 5", _C_DM), ("Dm", "D5:h A4:q ; 41", _C_DM), ("Bb", "C5:h. ; 5", _C_BB), ("Bb", "Bb4:h F4:q ; 41", _C_BB_HOME),
        ("F", "A4:h. ; 5", _C_F), ("C", "G4:h. ; 4", _C_C), ("Dm", "E4:h. ; 2", _C_DM), ("Dm", "D4:h. ; 1", "[D3 A3]:h."),
    ],
}

# ---------------------------------------------------------------------------------
# 6. Upbeat pop, F major. The verse tune skips over beat 3; in the chorus the left hand puts its chords between the beats.
# ---------------------------------------------------------------------------------
_TURN = "r:q A4:e C5 D5:q C5 ; 1343"
_TURN_UP = "r:q A4:e C5 D5:q F5 ; 1235"
_POP_VERSE_END = [
    ("F", "A4:q G4:e F4:q G4:e D4:q ; 54341", _bounce_home("F2", "A2", "C3")),
    ("Dm", "F4:q. G4:e A4:q r ; 234", _bounce("D3", "F3", "A3")),
    ("Bb", "Bb4:q A4:e G4:q F4:e D4:q ; 54321", _bounce("Bb2", "D3", "F3")),
    ("C", "G4:h. r:q ; 3", _bounce("C3", "E3", "G3")),
]
_POP = {
    "in": [
        ("F", _TURN, _bounce_home("F2", "A2", "C3")), ("Dm", "A4:h r ; 1", _bounce("D3", "F3", "A3")),
        ("Bb", _TURN, _bounce("Bb2", "D3", "F3")), ("C", "G4:h r ; 1", _bounce("C3", "E3", "G3")),
    ],
    "verse": [
        ("F", "A4:q G4:e F4:q G4:e D4:q ; 54341", _bounce_home("F2", "A2", "C3")),
        ("Dm", "F4:h r ; 3", _bounce("D3", "F3", "A3")),
        ("Bb", "Bb4:q G4:e F4:q G4:e A4:q ; 54345", _bounce("Bb2", "D3", "F3")),
        ("C", "G4:h r ; 4", _bounce("C3", "E3", "G3")),
        *_POP_VERSE_END,
    ],
    "half verse": _POP_VERSE_END,
    "chorus": [
        ("Bb", "D5:e D5:q C5:e D5:q F5 ; 33235", _off_beat("Bb2", "[D3 F3]")),
        ("C", "E5:q. D5:e C5:h ; 432", _off_beat("C3", "[E3 G3]")),
        ("Am", "C5:e C5:q A4:e C5:q E5 ; 22124", _off_beat("A2", "[C3 E3]")),
        ("Dm", "D5:q. C5:e A4:q r ; 321", _off_beat("D3", "[F3 A3]")),
        ("Bb", "D5:e D5:q C5:e D5:q F5 ; 22124", _off_beat("Bb2", "[D3 F3]")),
        ("C", "G5:q. E5:e C5:q r:e C5 ; 5311", _off_beat("C3", "[E3 G3]")),
        ("F", "A5:q. G5:e F5:h ; 543", _off_beat("F3", "[A3 C4]")),
        ("F", _TURN_UP, "F3:e [A3 C4] F3 [A3 C4] F3:q r ; 555"),
    ],
    "bridge": [
        ("Gm", "Bb4:q. C5:e D5:h ; 234", "[G2 D3]:h [G2 D3]"),
        ("Dm", "A4:h. r:q ; 1", "[D3 A3]:h [D3 A3]"),
        ("Bb", "D5:q. E5:e F5:h ; 123", "[Bb2 F3]:h [Bb2 F3]"),
        ("C", "G5:h. r:q ; 4", "[C3 G3]:q [C3 G3] [C3 G3] [C3 G3]"),
    ],
    "last": [
        ("Bb", "D5:e D5:q C5:e D5:q [Bb4 F5] ; 2212", _off_beat("Bb2", "[D3 F3]")),
        ("C", "E5:q. D5:e C5:h ; 432", _off_beat("C3", "[E3 G3]")),
        ("Am", "C5:e C5:q A4:e C5:q [A4 E5] ; 2212", _off_beat("A2", "[C3 E3]")),
        ("Dm", "D5:q. C5:e A4:q r ; 321", _off_beat("D3", "[F3 A3]")),
        ("Bb", "D5:e D5:q C5:e D5:q [Bb4 F5] ; 2212", _off_beat("Bb2", "[D3 F3]")),
        ("C", "[C5 G5]:q. E5:e C5:q r:e C5 ; 311", _off_beat("C3", "[E3 G3]")),
        ("F", "[C5 A5]:q. G5:e F5:h ; 43", _off_beat("F3", "[A3 C4]")),
        ("F", _TURN_UP, "F3:e [A3 C4] F3 [A3 C4] F3:q r ; 555"),
    ],
    "out": [
        ("Bb", _TURN, _bounce("Bb2", "D3", "F3")), ("C", "G4:h r ; 1", _bounce("C3", "E3", "G3")),
        ("F", "A4:q G4:e F4:q G4:e D4:q ; 54341", _bounce_home("F2", "A2", "C3")), ("F", "F4:q r [A4 C5 F5] r ; 3", "F2:q r [F2 C3] r ; 5"),
    ],
}


PIECES = [
    dict(id="letters-on-the-stairs", level=2, title="Letters on the Stairs", key=0, time="4/4", tempo=70,
         genre="a pop ballad", pedal=True,
         about="A quiet verse near the middle of the keyboard, then a chorus that climbs and answers itself step by step on the way "
               "down. Learn the chorus first (bars 11 to 18): three notes up, three notes down, over a left hand whose top note stays on C.",
         skills=["p.legato", "p.brokenChords", "p.dynamics", "m.majorKeys"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["42 bars in C major: a two-bar way in, verse, chorus, the same verse, a four-bar bridge, a fuller last chorus and an ending.",
                  "The left hand has half and quarter notes in the verse, quarters in the chorus and eighths in the last chorus, inside an octave.",
                  "In the last chorus the right hand adds a second note to the long notes.",
                  "The pedal changes with the chords."],
         sections=_BALLAD, form=["in", "verse", "chorus", "verse", "bridge", "last", "out"]),
    dict(id="every-window-singing", level=3, title="Every Window Singing", key=1, time="6/8", tempo=84,
         genre="a slow rock ballad", pedal=True,
         about="Two slow beats to a bar, three eighth notes to a beat. The left hand rolls all the way through, and the chorus is long notes "
               "that a whole crowd could sing. Start with the left hand of the verse: its lowest notes walk down the scale from G.",
         skills=["m.compoundMeter", "p.brokenChords", "p.legato", "p.handIndependence"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["44 bars in G major, in 6/8: a four-bar way in, verse, chorus, the same verse, a four-bar bridge, a fuller last chorus and an ending.",
                  "The left hand plays broken chords inside an octave: three notes and a held one in the verse, all six eighths in the chorus.",
                  "In the last chorus the right hand adds a second note to the long notes.",
                  "The pedal changes with the chords."],
         sections=_SIX, form=["in", "verse", "chorus", "verse", "bridge", "last", "out"]),
    dict(id="ten-thousand-torches", level=3, title="Ten Thousand Torches", key=2, time="4/4", tempo=96,
         genre="an arena anthem",
         about="A slow stomp in the left hand (low, low, high) and a one-bar hook that keeps coming back: two even notes, a short one, then a "
               "long one. Get the stomp steady first, then learn the hook in bar 3. In the last chorus the left hand marches on every beat.",
         skills=["m.rhythm", "p.handIndependence", "p.blockChords", "m.majorKeys"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["48 bars in D major: a four-bar way in, verse, chorus, half a verse, chorus, a quiet four-bar bridge, a big last chorus and an ending.",
                  "The left hand stomps on 1, the last half of 2, and 3: single notes in the verse, two-note chords in the chorus, every beat in the last chorus.",
                  "In the last chorus the right hand plays the hook in two-note chords."],
         sections=_ANTHEM, form=["in", "verse", "chorus", "half verse", "chorus", "bridge", "last", "out"]),
    dict(id="ashes-in-the-orchard", level=4, title="Ashes in the Orchard", key=1, minor=True, time="4/4", tempo=76,
         genre="a dark, heavy ballad", pedal=False,
         about="It begins with quiet broken chords. The same tune comes back at bar 19 over heavy power chords. Learn the tune alone first: "
               "you need it twice. Then the broken chords, with the wrist loose, and last the power chords.",
         skills=["m.minorKeys", "p.brokenChords", "p.handIndependence", "p.dynamics", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["42 bars in E minor: a two-bar way in, quiet verse, chorus, the same verse tune over power chords, a four-bar bridge, a heavy last chorus and a quiet ending.",
                  "The left hand has broken chords in eighths, some wider than an octave from first note to last, then power chords with repeated low notes.",
                  "In the chorus the tune comes in an eighth before the bar line, tied over.",
                  "The bridge has an F major chord, which is outside the key."],
         sections=_DARK, form=["in", "verse", "chorus", "heavy verse", "bridge", "last", "out"]),
    dict(id="snow-on-the-observatory", level=3, title="Snow on the Observatory", key=-1, minor=True, time="3/4", tempo=104,
         genre="film music", pedal=True,
         about="A small left-hand pattern that never stops, with long notes above it. It grows, opens out on a bright chord you do not expect "
               "(bars 17 and 37), and falls away. Learn the pattern until your hand plays it by itself, then lay the long notes on top.",
         skills=["p.handIndependence", "p.legato", "p.dynamics", "m.minorKeys"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["46 bars in D minor, in 3/4: a two-bar way in, a theme, a rising part, the theme again, a four-bar bridge, the rising part fuller, and an ending that dies away.",
                  "The left hand plays one six-note pattern inside five keys; its place changes, and before a big move it ends on its lowest note. The last bar holds two notes.",
                  "The surprise is a G major chord with B natural in the tune.",
                  "The pedal changes with every bar."],
         sections=_FILM, form=["in", "theme", "rise", "theme", "bridge", "last", "out"]),
    dict(id="corner-shop-sunshine", level=3, title="Corner Shop Sunshine", key=-1, time="4/4", tempo=110,
         genre="upbeat pop",
         about="A bouncing bass and an easy tune that skips past the third beat. In the chorus the left hand plays its chords between the beats. "
               "Clap the tune's rhythm first, then practise the chorus left hand slowly: low note, chord, low note, chord.",
         skills=["m.rhythm", "p.handIndependence", "p.blockChords", "m.majorKeys"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["48 bars in F major: a four-bar way in, verse, chorus, half a verse, chorus, a four-bar bridge, a fuller last chorus and an ending.",
                  "The left hand bounces through the three notes of each chord in the verse; in the chorus it plays the low note on each beat and two notes above it between the beats.",
                  "In the last chorus the right hand adds a second note on some beats.",
                  "Mended before it went into the app (29 December 2026): the tune in bar 7 begins on B flat, not A, which rubbed against the low B flat alone."],
         sections=_POP, form=["in", "verse", "chorus", "half verse", "chorus", "bridge", "last", "out"]),
]


if __name__ == "__main__":
    found = validate()
    if found:
        print("\n".join(found))
        raise SystemExit(1)
    print(f"{len(PIECES)} pieces ok, {len(READY)} of them in the app")
