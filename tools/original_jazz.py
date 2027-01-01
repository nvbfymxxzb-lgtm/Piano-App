"""Original piano pieces in ragtime and jazz styles (added December 9, 2026; owner: "more ragtime, jazz and original pieces").

Written for this app. None of them quotes an existing song's melody, riff, chord sequence beyond the common stock of
the style (twelve-bar blues, ii-V-I), or title. Each song page says the piece is an original in the style of a genre.
Jazz standards are mostly still in copyright, so the jazz here is original.

Swing is written out: the swing pieces are in twelve-eight, where each beat is a long note and a short one, so the
grader expects exactly what a swing player plays.

Call add(song) from build_songs.py. INTENT and PROVENANCE are merged in by that script.
"""
import re
from fractions import Fraction

import original_rock as _rock

RIGHTS = ("Original composition written for this app. "
          "In the style of a genre only: no existing song, tune or title is copied.")

INTENT = {}
PROVENANCE = {}


def _bars(chunks):
    return " | ".join(chunks)


# ---------------------------------------------------------------------------------
# 1. Penny Rag. An easy rag in C, two-four time. The left hand plays a bass note and then a two-note chord ("oom-pah"),
# the right hand the rag's syncopation: a short note, a long one, a short one, so the long note lands between the beats.
# C, G7, D7 and F.
# ---------------------------------------------------------------------------------
_C, _G7, _D7, _F = "C3:q [E3 G3]", "G2:q [B2 F3]", "D3:q [F#3 C4]", "F2:q [A2 C3]"
_PENNY_LH = _bars([
    _C, _C, _G7, _G7,
    _C, _C, _D7, _G7,
    _C, _C, _F, _F,
    _C, _G7, _C, "[C3 G3]:h",
])
_PENNY_RH = _bars([
    "E4:e G4:q E4:e", "C5:q G4", "D4:e F4:q D4:e", "B4:q G4",
    "E4:e G4:q E4:e", "C5:e D5:q C5:e", "A4:e F#4:q A4:e", "G4:h",
    "E5:e C5:q E5:e", "G4:q C5", "F4:e A4:q F4:e", "C5:q A4",
    "G4:e E4:q G4:e", "D4:e F4:q B4:e", "E4:e G4 C5:q", "C5:h",
])

# ---------------------------------------------------------------------------------
# 2. Lamplight Waltz. A jazz waltz in F: three-four, seventh chords, and the ii-V (G minor 7 to C7) that jazz tunes
# lean on. The left hand plays the root, then the rest of the chord (third, fifth and seventh) held together.
# ---------------------------------------------------------------------------------
_FMAJ7, _DM7, _GM7, _C7 = "F2:q [A2 C3 E3]:h", "D3:q [F3 A3 C4]:h", "G2:q [Bb2 D3 F3]:h", "C3:q [E3 G3 Bb3]:h"
_D7W, _AM7, _BBMAJ7 = "D3:q [F#3 A3 C4]:h", "A2:q [C3 E3 G3]:h", "Bb2:q [D3 F3 A3]:h"
_LAMP_LH = _bars([
    _FMAJ7, _DM7, _GM7, _C7,
    _FMAJ7, _D7W, _GM7, _C7,
    _AM7, _D7W, _GM7, _C7,
    _BBMAJ7, _C7, _FMAJ7, "[F2 A2 E3]:h.",
])
_LAMP_RH = _bars([
    "A4:q C5 E5", "D5:h C5:q", "Bb4:q D5 F5", "E5:h.",
    "F5:q E5 C5", "A4:h F#4:q", "G4:q Bb4 D5", "C5:h.",
    "C5:q E5 G5", "F#5:h D5:q", "F5:q D5 Bb4", "G4:h Bb4:q",
    "A4:q D5 F5", "E5:q D5 Bb4", "A4:h.", "F4:h.",
])

# ---------------------------------------------------------------------------------
# 3. Late Bus Swing. A twelve-bar swing blues in F, in twelve-eight. The left hand walks one note per beat up and down
# each chord (F7, B flat 7, C7); the right hand plays a short swung riff with the blues notes A flat and E flat.
# ---------------------------------------------------------------------------------
_LATE_LH = _bars([
    "F2:q. A2 C3 Eb3", "F2:q. Eb3 C3 A2", "F2:q. A2 C3 Eb3", "F2:q. Eb3 C3 A2",
    "Bb2:q. D3 F3 Ab3", "Bb2:q. Ab3 F3 D3", "F2:q. A2 C3 Eb3", "F2:q. Eb3 C3 A2",
    "C3:q. E3 G3 Bb3", "Bb2:q. D3 F3 Ab3", "F2:q. A2 C3 A2", "F2:q. C3 [F2 A2 Eb3]:h.",
])
_RIFF = "C5:q F5:e Eb5:q C5:e r:h."
_LATE_RH = _bars([
    _RIFF, "Ab4:q A4:e C5:q. r:h.", _RIFF, "F5:q Eb5:e C5:q A4:e Eb5:h.",
    "D5:q F5:e Ab5:q F5:e r:h.", "D5:q C5:e Bb4:q. r:h.", _RIFF, "Ab4:q A4:e F4:q. r:h.",
    "G4:q Bb4:e C5:q E5:e G5:h.", "F5:q D5:e Bb4:q Ab4:e F4:h.", "A4:q C5:e Eb5:q C5:e A4:h.", "r:h. [A4 C5 Eb5 F5]:h.",
])

# ---------------------------------------------------------------------------------
# 4. Velvet Hour. A slow jazz ballad in C with four-note seventh chords in the left hand: C major 7, A minor 7,
# D minor 7, G7, E minor 7, A7 and F major 7. Turn on chord names to see each one named as you play it.
# ---------------------------------------------------------------------------------
_V = {"Cmaj7": "[C3 E3 G3 B3]", "Am7": "[A2 C3 E3 G3]", "Dm7": "[D3 F3 A3 C4]", "G7": "[G2 B2 D3 F3]",
      "Em7": "[E3 G3 B3 D4]", "A7": "[A2 C#3 E3 G3]", "Fmaj7": "[F2 A2 C3 E3]"}


def _whole(name):
    return f"{_V[name]}:w"


def _halves(a, b):
    return f"{_V[a]}:h {_V[b]}"


_VELVET_LH = _bars([
    _whole("Cmaj7"), _whole("Am7"), _whole("Dm7"), _whole("G7"),
    _halves("Em7", "A7"), _halves("Dm7", "G7"), _whole("Cmaj7"), _halves("Dm7", "G7"),
    _whole("Fmaj7"), _halves("Em7", "A7"), _whole("Dm7"), _whole("G7"),
    _halves("Cmaj7", "Am7"), _halves("Dm7", "G7"), _whole("Cmaj7"), _whole("Cmaj7"),
])
_VELVET_RH = _bars([
    "E5:q. D5:e B4:h", "C5:q E5 G5 E5", "F5:q. E5:e D5:q C5", "B4:h. G4:q",
    "G4:q B4 C#5 E5", "F5:q D5 F5:q. E5:e", "E5:w", "D5:q F5 B4 D5",
    "C5:q. E5:e A5:h", "G5:q E5 E5 C#5", "D5:q. F5:e A5:q F5", "D5:h. B4:q",
    "B4:q E5 A4 C5", "D5:q F5 G5 F5", "E5:h. D5:q", "C5:w",
])


# ---------------------------------------------------------------------------------
# 5. Count of Five. Cool jazz in five-four time, D minor, played straight. Five beats in a bar, felt as one-two,
# one-two-three. The left hand plays the root, a chord, a breath, and the chord held. Owner's example of the style:
# Take Five. Its tune, vamp, key and three-plus-two grouping are not used.
# ---------------------------------------------------------------------------------
def _five(root, chord):
    return f"{root}:q {chord}:q r:q {chord}:h"


_DM7_5, _GM7_5, _A7_5, _BB_5 = (_five("D3", "[F3 A3 C4]"), _five("G2", "[Bb2 D3 F3]"), _five("A2", "[C#3 E3 G3]"),
                                _five("Bb2", "[D3 F3 A3]"))
_FIVE_LH = _bars([
    _DM7_5, _DM7_5, _GM7_5, _GM7_5,
    _DM7_5, _DM7_5, _A7_5, _A7_5,
    _BB_5, _BB_5, _GM7_5, _GM7_5,
    _DM7_5, _A7_5, _DM7_5, "D3:q [F3 A3 C4]:w",
])
_FIVE_RH = _bars([
    "A4:q D5 F5:h E5:q", "D5:h. r:h", "Bb4:q D5 G5:h F5:q", "D5:h. r:h",
    "F5:q E5 D5 C5 A4", "C5:h D5:h.", "E5:q C#5 A4:h G4:q", "A4:h. r:h",
    "D5:q F5 A5:h F5:q", "D5:h. r:h", "G5:q F5 D5 Bb4 G4", "A4:h Bb4:h.",
    "A4:q D5 F5:h E5:q", "E5:q G5 E5:h C#5:q", "F5:q E5 D5:h C#5:q", "D5:w r:q",
])

# ---------------------------------------------------------------------------------
# 6. October Steps. A minor-key jazz ballad in E minor over the circle of fifths: A minor 7, D7, G major 7, C major 7,
# F sharp half-diminished, B7, E minor. That chord sequence is common stock, shared by many jazz standards (the owner's
# example: Autumn Leaves); the tune here is new.
# ---------------------------------------------------------------------------------
_O = {"Am7": "[A2 C3 E3 G3]", "D7": "[D3 F#3 A3 C4]", "Gmaj7": "[G2 B2 D3 F#3]", "Cmaj7": "[C3 E3 G3 B3]",
      "F#m7b5": "[F#2 A2 C3 E3]", "B7": "[B2 D#3 F#3 A3]", "Em7": "[E3 G3 B3 D4]"}


def _two(name):
    return f"{_O[name]}:h {_O[name]}"


_OCT_ROUND = [_two("Am7"), _two("D7"), _two("Gmaj7"), _two("Cmaj7"), _two("F#m7b5"), _two("B7"), _two("Em7")]
_OCT_LH = _bars(_OCT_ROUND + [_two("Em7")] + _OCT_ROUND + [f"{_O['Em7']}:w"])
_OCT_RH = _bars([
    "r:q E5 C5 A4", "F#4:h A4:q C5", "B4:h. D5:q", "E5:q D5 B4:h",
    "r:q A4 C5 E5", "D#5:h B4", "G4:h. B4:q", "E4:w",
    "r:q G5 E5 C5", "D5:q C5 A4 F#4", "G4:q B4 D5 F#5", "E5:h. r:q",
    "A4:q C5 E5:h", "D#5:q C5 B4 A4", "G4:q B4 E5:h", "E5:w",
])

# ---------------------------------------------------------------------------------
# 7. Rooftop Strut. A funk groove in E minor, straight sixteenths. The left hand plays a bass line that jumps the
# octave; the right hand plays short chord stabs off the beat, then a sixteenth-note riff. Owner's example of the
# style: Uptown Funk. Nothing of it is used.
# ---------------------------------------------------------------------------------
def _groove(low, high, a, b, c):
    return f"{low}:e. {low}:s r:e {high}:e {a}:e {b}:s {low}:s r:e {c}:e"


_EG, _AG, _BG = _groove("E2", "E3", "D3", "B2", "G2"), _groove("A2", "A3", "G3", "E3", "C#3"), _groove("B2", "B3", "A3", "F#3", "D#3")
_EM_STAB, _A_STAB = "r:e [E4 G4 D5]:s r:s r:q r:e [E4 G4 D5]:e r:q", "r:e [E4 G4 C#5]:s r:s r:q r:e [E4 G4 C#5]:e r:q"
_B_STAB = "[D#4 A4 B4]:e r:e r:q [D#4 A4 B4]:e r:e r:q"
_EM_RIFF, _A_RIFF = "E5:s G5 r:e A5:e. G5:s E5:e D5:e r:q", "C#5:s E5 r:e G5:e. E5:s C#5:e A4:e r:q"
_ROOF_LH = _bars([_EG, _EG, _EG, _EG, _AG, _AG, _EG, _EG, _EG, _EG, _AG, _AG, _EG, _EG, _BG, "[E2 E3]:q r:q r:h"])
_ROOF_RH = _bars([_EM_STAB, _EM_STAB, _EM_STAB, _EM_STAB, _A_STAB, _A_STAB, _EM_STAB, _EM_STAB,
                  _EM_RIFF, _EM_RIFF, _A_RIFF, _A_RIFF, _EM_RIFF, _EM_STAB, _B_STAB, "[E4 G4 D5]:q r:q r:h"])


PIECES = [
    dict(id="penny-rag", level=2, title="Penny Rag", key=0, time="2/4", tempo=76,
         genre="ragtime",
         about=("An original easy rag, in the style of ragtime. The left hand goes \"oom-pah\": a bass note, then two notes "
                "of the chord. The right hand plays the rag's catchy short-long-short rhythm, so the long note lands between "
                "the beats. Count \"one-and-two-and\" and keep the left hand steady. It does not copy an existing song."),
         skills=["m.rhythm", "p.handIndependence", "p.blockChords"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Sixteen bars in C major, in two-four time.",
                  "Chords are C, G7, D7 and F. The left hand plays the bass note on beat one and two notes of the chord on beat two.",
                  "The right hand's short-long-short rhythm (an eighth, a quarter, an eighth) is ragtime's basic syncopation."],
         rh=_PENNY_RH, lh=_PENNY_LH),
    dict(id="lamplight-waltz", level=3, title="Lamplight Waltz", key=-1, time="3/4", tempo=120,
         genre="a jazz waltz",
         about=("An original jazz waltz in F: three beats in a bar, and seventh chords instead of plain ones. The left hand "
                "plays the root on beat one, then holds the rest of the chord: its third, fifth and seventh. The tune walks through G minor 7 to "
                "C7 to F, the move jazz musicians call \"two-five-one\". It does not copy an existing song."),
         skills=["m.seventhChords", "p.handIndependence", "m.rhythm"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["Sixteen bars in F major, in three-four time.",
                  "Chords are F major 7, D minor 7, G minor 7, C7, D7, A minor 7 and B flat major 7.",
                  "Left hand: the root on beat one, then the third, fifth and seventh held together on beats two and three."],
         # Each bar's low note and chord are one seventh chord in root position, never wider than an octave: 5 on the low
         # note and 3 2 1 on the chord, so the hand stays where it is for the whole bar. (By itself each chord would get
         # 5 3 1, and the hand would hop up after every low note.)
         rh=_LAMP_RH, lh=_LAMP_LH, lh_chords=(3, 2, 1)),
    dict(id="late-bus-swing", level=4, title="Late Bus Swing", key=-1, time="12/8", tempo=80,
         anchor="The app's own measure, not an exam list (an original piece is on none): it measures 49.8, higher than most of level 4 and than all the rest of level 3.",
         hint_level=3,   # its fingers, hand lines and hard parts stay as they were at that level
         genre="a swing blues",
         about=("An original twelve-bar blues in F with a swing feel. Swing is written out in twelve-eight: each beat is a "
                "long note and a short one. The left hand walks one note per beat through each chord, the way a jazz bass "
                "player does, and the right hand answers with a short riff using the blues notes A flat and E flat. "
                "It does not copy an existing song."),
         skills=["m.compoundMeter", "m.rhythm", "p.handIndependence"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Twelve-bar blues in F: F7, B flat 7 and C7, in a twelve-eight swing.",
                  "Left hand walks up and down each chord, one note per beat, ending on a three-note F7.",
                  "Right hand plays a two-bar riff from the F blues scale, with rests between its phrases, and ends on an F7 chord."],
         rh=_LATE_RH, lh=_LATE_LH),
    dict(id="velvet-hour", level=2, title="Velvet Hour", key=0, time="4/4", tempo=66,
         anchor="The app's own measure, not an exam list (an original piece is on none): it measures 19.1, the lowest of level 3 before it moved.",
         hint_level=3,   # its hard parts stay as they were at that level
         genre="a jazz ballad",
         about=("An original slow jazz ballad in C. The left hand holds four-note seventh chords (C major 7, A minor 7, "
                "D minor 7, G7 and others) while the right hand sings a long-note tune over them. A good piece for learning "
                "how seventh chords sound and feel under the hand: turn on chord names to see each one named. "
                "It does not copy an existing song."),
         skills=["m.seventhChords", "p.blockChords", "p.legato"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["Sixteen bars in C major, in four-four time, slow.",
                  "Every chord is a seventh chord, in close position in the left hand: C major 7, A minor 7, D minor 7, G7, "
                  "E minor 7, A7 and F major 7, often in the order ii-V-I.",
                  "Right hand plays a tune of chord notes, with the major seventh and ninth for colour."],
         rh=_VELVET_RH, lh=_VELVET_LH),
    dict(id="count-of-five", level=3, title="Count of Five", key=-1, minor=True, time="5/4", tempo=132,
         genre="cool jazz in five-four",
         about=("An original cool-jazz piece in D minor with five beats in every bar. Feel them as \"one-two, one-two-three\": "
                "the left hand plays the root and a chord, takes a breath, then holds the chord for the last three beats. "
                "Odd meters feel strange at first; count out loud until five feels natural. It does not copy an existing song."),
         skills=["m.rhythm", "m.seventhChords", "p.handIndependence"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["Sixteen bars in D minor, in five-four time, played straight (not swung).",
                  "Chords are D minor 7, G minor 7, A7 and B flat major 7.",
                  "Written in the style of five-four cool jazz. No existing tune, bass pattern or beat grouping is used."],
         rh=_FIVE_RH, lh=_FIVE_LH),
    dict(id="october-steps", level=3, title="October Steps", key=1, minor=True, time="4/4", tempo=72,
         genre="a minor-key jazz ballad",
         about=("An original jazz ballad in E minor. The chords step round the circle of fifths, each one a fifth below the "
                "last: A minor 7, D7, G major 7, C major 7, F sharp half-diminished, B7, E minor 7. Many jazz standards use "
                "this sequence; learn it here and you will hear it everywhere. Turn on chord names to follow it. "
                "The tune is new: it does not copy an existing song."),
         skills=["m.seventhChords", "p.blockChords", "m.minorKeys"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["Sixteen bars in E minor, in four-four time, slow: the same eight-bar chord round played twice.",
                  "The chord sequence (two-five-one in G major, then two-five-one in E minor) is common stock shared by many "
                  "jazz standards. The melody is original.",
                  "Left hand plays each four-note seventh chord twice, in half notes."],
         rh=_OCT_RH, lh=_OCT_LH),
    dict(id="rooftop-strut", level=4, title="Rooftop Strut", key=1, minor=True, time="4/4", tempo=92,
         genre="funk",
         about=("An original funk groove in E minor. The left hand plays a bass line in sixteenth notes that jumps up the "
                "octave; the right hand answers with short, crisp chords off the beat, then a quick riff. Funk lives on the "
                "rests: lift the hands exactly where the music is silent. It does not copy an existing song."),
         skills=["m.rhythm", "p.handIndependence", "p.blockChords"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Sixteen bars in E minor, in four-four time, straight sixteenths.",
                  "Chords are E minor 7, A7 and B7. The right hand's chords leave out the root, which the bass plays.",
                  "Written in the style of funk. No existing song's bass line, riff or hook is used."],
         rh=_ROOF_RH, lh=_ROOF_LH),
]


def _chord_fingers(voice, fingers):
    """The voice with these fingers, lowest key first, on every three-note chord held for a half note (`:h`)."""
    a, b, c = fingers
    return re.sub(r"\[(\S+) (\S+) (\S+)\]:h(?!\.)", rf"[\1/{a} \2/{b} \3/{c}]:h", voice)


def add(song):
    """Append every original ragtime and jazz piece. `song` is build_songs.song."""
    for spec in PIECES:
        song(spec["id"], spec["level"], spec["title"], "Original",
             spec["about"], spec["skills"], spec["key"], spec["time"], spec["tempo"],
             spec["rh"], _chord_fingers(spec["lh"], spec["lh_chords"]) if "lh_chords" in spec else spec["lh"], minor=spec.get("minor", False), rights=RIGHTS, anchor=spec.get("anchor"), hint_level=spec.get("hint_level"))
        INTENT[spec["id"]] = spec["intent"]
        PROVENANCE[spec["id"]] = {
            "melodySource": (f"Original composition written for this app, in the style of {spec['genre']}. "
                             "It does not quote or paraphrase any existing song, tune or title."),
            "referenceEdition": None,
            "measureMap": None,
            "arrangementChanges": spec["changes"] + ["Suggested finger numbers are an unchecked draft."],
            "checks": dict(_rock.CHECKS),
            "signedOffBy": None,
            "signedOffOn": None,
        }


def validate():
    """Bar lengths, range, chord spans and jumps, with the same limits as the rock originals."""
    problems = []
    for spec in PIECES:
        num, den = spec["time"].split("/")
        length = Fraction(int(num), int(den))
        hands = {name: _rock._bars_of(spec[name]) for name in ("rh", "lh")}
        counts = {name: len(bars) for name, bars in hands.items()}
        if len(set(counts.values())) != 1:
            problems.append(f"{spec['id']}: bar counts {counts}")
            continue
        for i in range(counts["rh"]):
            for hand, bars in hands.items():
                events, total = bars[i]
                if total != length:
                    problems.append(f"{spec['id']} m{i + 1} {hand}: lasts {total}, wants {length}")
                prev = None
                for _, _, pitches in events:
                    if not pitches:
                        prev = None
                        continue
                    if max(pitches) - min(pitches) > 14:
                        problems.append(f"{spec['id']} m{i + 1} {hand}: chord spans {max(pitches) - min(pitches)}")
                    for m in pitches:
                        if not 33 <= m <= 96:
                            problems.append(f"{spec['id']} m{i + 1} {hand}: midi {m} out of range")
                    if prev is not None:
                        jump = max(max(pitches) - max(prev), min(prev) - min(pitches), 0)
                        if jump > 12:
                            problems.append(f"{spec['id']} m{i + 1} {hand}: jump of {jump}")
                    prev = pitches
    return problems


if __name__ == "__main__":
    found = validate()
    if found:
        print("\n".join(found))
        raise SystemExit(1)
    print(f"{len(PIECES)} pieces ok")
