"""Four original jazzy and bluesy pieces with whole chords and little hand movement (27 December 2026).

Owner's wish: "something cool like a level 3-4 that's jazzy or bluesy that doesn't require so much hand movement".
Written for this app. None of them quotes an existing song's melody, riff, bass line or title. Drafts: written and
checked by a computer, not played on a real piano, not seen by a teacher.

How they are made:
- the left hand holds a whole chord (root, third, fifth, and often the seventh), so a piano alone tells the harmony;
- the chord changes are familiar ones that go home, with one surprising chord in each piece;
- long tune notes belong to the chord; a colour note is an eighth and steps at once to a chord note;
- the hands stay near home by using the nearest shape of each chord.
JazzyPiecesTests holds the pieces to this.

Same notation as original_jazz.py. Swing is written out in twelve-eight (piece 1) and six-eight (piece 3); pieces 2 and
4 are played straight. `tempo` is quarter notes a minute. Each bar is (chord, right hand, left hand).

Call add(song) from build_songs.py. INTENT, PROVENANCE and FINGER_OVERRIDES are merged in by that script.
"""
import re

import original_jazz as _jazz
import original_rock as _rock

RIGHTS = _jazz.RIGHTS

INTENT = {}
PROVENANCE = {}
# The finger numbers of single notes: {song id: {hand: {index of the single-note attack: finger}}}. The chords' numbers
# are written inside their brackets.
FINGER_OVERRIDES = {}


# ---------------------------------------------------------------------------------
# 1. Last Stool at the Counter. A twelve-bar blues in C, slow swing: C7, F7, G7. The left hand has one shape in two
# spots. The surprising chord is F minor 7 in bar 6: one finger drops one key (A to A flat) and then on down to G.
# The riff: silence, then "da-DAH da-DAH": a blue note slides up into G, and the tune drops through D to a long C.
# ---------------------------------------------------------------------------------
_C7, _F7, _FM7, _G7 = "[C3 E3 G3 Bb3]", "[F2 A2 C3 Eb3]", "[F2 Ab2 C3 Eb3]", "[G2 B2 D3 F3]"


def _held(chord):
    return f"{chord}:w."


def _twice(chord):
    """On beat one, and again just before beat three, held."""
    return f"{chord}:h r:e {chord}:e~ {chord}:h."


_CALL = "r:q Gb5:e G5:q D5:e C5:h."
_STOOL = [
    ("C7", _CALL, _held(_C7)),
    ("C7", "r:q. r:q Eb5:e E5:q C5:e r:q.", _twice(_C7)),
    ("C7", _CALL, _held(_C7)),
    ("C7", "r:q. r:q Eb5:e E5:q G5:e r:q.", _twice(_C7)),
    ("F7", "r:q E5:e F5:q D5:e C5:h.", _held(_F7)),
    ("Fm7", "r:h. Eb5:q C5:e r:q.", _twice(_FM7)),
    ("C7", "r:w.", _twice(_C7)),
    ("C7", "r:q. r:q Gb5:e G5:q E5:e C5:q.", _held(_C7)),
    ("G7", "r:q F#5:e G5:q E5:e D5:h.", _held(_G7)),
    ("F7", "r:q E5:e F5:q D5:e C5:h.", _held(_F7)),
    ("C7", _CALL, _held(_C7)),
    ("F/C C", "F5:q D5:e C5:q. [E5 G5]:h.", "[C3 F3 A3]:h. [C3 E3 G3]:h."),
]


# ---------------------------------------------------------------------------------
# 2. The Umbrella Did It. Cool groove in D minor, sixteen bars, straight eighths: D minor, G minor, A.
# The left hand is a groove of whole chords with the chord's lowest note tapped in between. The right hand's riff is
# three notes: D, a quick G sharp below, and A, one key up, which is the chord's own note. It is answered upside down,
# D E F. The surprising chord is E flat in bar 11: the whole hand lifts one key, then falls to A and stops.
# The A chords are plain: with the seventh too, the app counts the piece as level 5.
# ---------------------------------------------------------------------------------
_DM, _GM, _A, _GM_D, _EB, _A_C = ("[D3 F3 A3]", "[G2 Bb2 D3]", "[A2 C#3 E3]", "[D3 G3 Bb3]", "[Eb3 G3 Bb3]",
                                  "[C#3 E3 A3]")


def _long(chord):
    low = chord[1:].split()[0]
    return f"{chord}:q. {low}:e {chord}:h"


def _push(chord):
    low = chord[1:].split()[0]
    return f"{chord}:q. {low}:e {chord}:q. {low}:e"


_DOWN, _UP = "r:q D5:e G#4:e r:e A4:q.", "r:q D5:e E5:e r:e F5:q."
_UMBRELLA = [
    ("Dm", "r:w", _long(_DM)),
    ("Dm", "r:w", _push(_DM)),
    ("Dm", _DOWN, _long(_DM)),
    ("Dm", "r:h. r:e D5:e", _push(_DM)),
    ("Gm", "r:q D5:e A4:e r:e Bb4:q.", _long(_GM)),
    ("A", "r:q E5:e D5:e r:e C#5:q.", _push(_A)),
    ("Dm", _DOWN, _long(_DM)),
    ("Dm", _UP, _push(_DM)),
    ("Gm/D", "r:q [Bb4 D5]:e r:e r:e [Bb4 D5]:e r:q", _long(_GM_D)),
    ("Dm", "r:q [A4 D5]:e r:e r:e [A4 D5]:e r:q", _push(_DM)),
    ("Eb", "r:q Eb5:e A4:e r:e Bb4:q.", _long(_EB)),
    ("A/C#", "r:q r:e D5:e E5:e D5:e C#5:q", f"{_A_C}:h. r:q"),
    ("Dm", _DOWN, _long(_DM)),
    ("Dm", _UP, _push(_DM)),
    ("A/C#", "r:q E5:e D5:e r:e C#5:q.", _long(_A_C)),
    ("Dm", "r:q r:e C#5:e [D5 F5]:h", f"{_DM}:q. C#3:e {_DM}:h"),
]


# ---------------------------------------------------------------------------------
# 3. Sunday Shoes on the Step. Soul blues in G, sixteen bars of six-eight, slow: G, C and D7, with the gospel rock from
# G to C and back over one low G ("amen"). The riff: two notes, B and D, twice, open to C and E and come home. Later a
# soft blue note just before it, B flat, slides up a key into it. The surprising chord is C minor in bar 12: one key
# lower inside the C chord.
# ---------------------------------------------------------------------------------
_G, _C_G, _CM_G, _G7S = "[G2 B2 D3]", "[G2 C3 E3]", "[G2 C3 Eb3]", "[G2 B2 D3 F3]"
_C, _D7, _D7_F = "[C3 E3 G3]", "[D3 F#3 A3 C4]", "[F#2 A2 C3 D3]"


def _rock_to(first, second):
    """A chord, its top note as a pickup, and the second chord."""
    top = first[:-1].split()[-1]
    return f"{first}:q {top}:e {second}:q."


def _rest_on(first, second):
    """Two held chords, for the answering bars, where the tune has the short note."""
    return f"{first}:q. {second}:q."


_AMEN = ("G C/G", "[B4 D5]:q [B4 D5]:e [C5 E5]:q.", _rock_to(_G, _C_G))
_HOME = ("G", "[B4 D5]:q G4:e r:q.", _rest_on(_G, _G))
_SHOES = [
    _AMEN,
    ("G", "[B4 D5]:q G4:e r:q Eb5:e", _rest_on(_G, _G)),
    ("C", "[C5 E5]:q [C5 E5]:e [G4 E5]:q.", _rock_to(_C, _C)),
    ("C", "[C5 E5]:q G4:e r:q Bb4:e", _rest_on(_C, _C)),
    _AMEN,
    ("G7", "[B4 D5]:q G4:e r:q.", _rest_on(_G, _G7S)),
    ("C", "r:e [C5 E5]:q E5:q D5:e", _rock_to(_C, _C)),
    ("D7", "[A4 C5]:q B4:e A4:q Bb4:e", f"{_D7}:h."),
    _AMEN,
    _HOME,
    ("C/G", "r:e [C5 E5]:q [C5 E5]:q.", _rock_to(_C_G, _C_G)),
    ("Cm/G", "[C5 Eb5]:q G4:e r:q.", _rest_on(_CM_G, _CM_G)),
    ("G", "D5:q Bb4:e B4:q.", _rock_to(_G, _G)),
    ("D7/F#", "r:e [A4 C5]:q [A4 D5]:q Bb4:e", _rock_to(_D7_F, _D7_F)),
    _AMEN,
    ("G", "[G4 B4 D5]:h.", f"{_G}:h."),
]


# ---------------------------------------------------------------------------------
# 4. Three Keys to the Beach. Bossa in C, sixteen bars, straight eighths: D minor 7, G7, C major 7, A minor 7.
# The first time round each chord has its root lowest. After that the left hand's little finger has three keys side by
# side, D, C and C sharp, and the other fingers take the nearest notes. The surprising chord is A7 over C sharp, in
# bars 8 and 12, a half step from the chords before and after it.
# The riff: E, D and A, each between the beats, then a long G on the new chord.
# ---------------------------------------------------------------------------------
def _bossa(chord):
    """The whole chord on beat one, just before beat three, and on beat four."""
    return f"{chord}:q. {chord}:e~ {chord}:q {chord}:q"


_DM7, _G7_D, _CMAJ7, _AM7, _A7_C = ("[D3 F3 A3 C4]", "[D3 F3 G3 B3]", "[C3 E3 G3 B3]", "[A2 C3 E3 G3]",
                                        "[C#3 E3 G3 A3]")
_WAVE, _WAVE_BACK = "r:e E5:e r:e D5:e r:e A4:q.", "r:e E5:e r:e D5:e r:e E5:q."
_BEACH = [
    ("Dm7", _WAVE, _bossa(_DM7)),
    ("G7", "G4:h. r:q", _bossa(_G7)),
    ("Cmaj7", _WAVE_BACK, _bossa(_CMAJ7)),
    ("Am7", "C5:h. r:q", _bossa(_AM7)),
    ("Dm7", _WAVE, _bossa(_DM7)),
    ("G7/D", "r:e G4:e r:e B4:e r:e D5:q.", _bossa(_G7_D)),
    ("Cmaj7", "E5:h. r:q", _bossa(_CMAJ7)),
    ("A7/C#", "r:h C#5:h", _bossa(_A7_C)),
    ("Dm7", "F5:q. E5:e D5:h", _bossa(_DM7)),
    ("G7/D", "D5:q. C5:e B4:h", _bossa(_G7_D)),
    ("Cmaj7", "E5:q. D5:e E5:h", _bossa(_CMAJ7)),
    ("A7/C#", "C#5:h r:h", _bossa(_A7_C)),
    ("Dm7", _WAVE, _bossa(_DM7)),
    ("G7/D", "G4:h. r:q", _bossa(_G7_D)),
    ("Cmaj7", _WAVE_BACK, _bossa(_CMAJ7)),
    ("Cmaj7", "r:q. [G4 E5]:e~ [G4 E5]:h", f"{_CMAJ7}:q. {_CMAJ7}:e~ {_CMAJ7}:h"),
]


def _piece(bars, **spec):
    return dict(spec, rh=" | ".join(b[1] for b in bars), lh=" | ".join(b[2] for b in bars))


PIECES = [
    _piece(_STOOL, id="last-stool-at-the-counter", level=4, title="Last Stool at the Counter", key=0, time="12/8", tempo=99,
           genre="a late-night blues",
           about="A slow twelve-bar blues with a swing feel, written out in twelve-eight: each beat is a long note and a short one. "
                 "The left hand holds whole chords in one shape and has two spots to learn. The right hand stays over five "
                 "white keys: a short note slides up a key into G, then the tune drops to a long C. Leave the gaps empty; they are part of the tune.",
           skills=["m.compoundMeter", "m.seventhChords", "p.blockChords", "p.handIndependence"],
           intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
           changes=["Twelve-bar blues in C, in a twelve-eight swing: C7, F7 and G7, held as whole chords in the left hand.",
                    "In bar 6 the F7 becomes F minor 7: one finger moves down one key.",
                    "The short blue notes in the tune step at once to a note of the chord."]),
    _piece(_UMBRELLA, id="the-umbrella-did-it", level=4, title="The Umbrella Did It", key=-1, minor=True, time="4/4", tempo=112,
           genre="a cool minor-key groove",
           about="A sneaky groove in D minor. The left hand plays whole chords and taps the lowest note in between; learn that first, "
                 "until it runs by itself. Then add the right hand's three-note riff in the gaps. In bar 11 the left hand "
                 "lifts to E flat, and in bar 12 everything stops.",
           skills=["m.rhythm", "p.handIndependence", "p.blockChords", "m.minorKeys"],
           intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
           changes=["Sixteen bars in D minor, played straight (not swung).",
                    "Chords are D minor, G minor and A, with one E flat chord in bar 11.",
                    "The left hand plays each chord, taps its lowest note, and plays the chord again."]),
    _piece(_SHOES, id="sunday-shoes-on-the-step", level=4, title="Sunday Shoes on the Step", key=1, time="6/8", tempo=81,
           genre="a soul blues",
           about="Warm and churchy, with two slow beats in a bar. In the main riff the left hand rocks from G to C and back over "
                 "one low G. The right hand plays two notes together most of the time and never leaves its place. "
                 "Let the top note of each pair sing.",
           skills=["m.compoundMeter", "p.blockChords", "p.inversions", "p.handIndependence"],
           intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
           changes=["Sixteen bars in G major, in six-eight time.",
                    "Chords are G, C and D7. The change from G to C over the same low G is common in gospel music.",
                    "In bar 12 the C chord becomes C minor: one finger moves down one key."]),
    _piece(_BEACH, id="three-keys-to-the-beach", level=3, title="Three Keys to the Beach", key=0, time="4/4", tempo=116,
           genre="a bossa nova",
           about="Relaxed and Brazilian. The left hand holds four-note seventh chords and plays each one three times: on beat one, "
                 "just before beat three, and on beat four. After the first four bars its little finger has only three keys, "
                 "side by side: C, C sharp and D. Clap the left hand's rhythm before you play it.",
           skills=["m.seventhChords", "m.rhythm", "p.handIndependence", "p.inversions"],
           intent={"melody": "right", "touch": "legato", "dynamics": "even"},
           changes=["Sixteen bars in C major, in even eighth notes (not swung).",
                    "Chords are D minor 7, G7, C major 7 and A minor 7, with A7 in bars 8 and 12.",
                    "The first time round each chord has its root at the bottom; after that the left hand takes the nearest notes."]),
]


# ---------------------------------------------------------------------------------
# Draft finger numbers, written by hand so that each hand stays near home. Right hand: one finger for each key of the home
# position, and the bars that differ. Left hand: by chord shape; a single note takes its finger in the chord before it.
# No teacher has checked these.
# ---------------------------------------------------------------------------------
RIGHT = {
    "last-stool-at-the-counter": ({"C5": 1, "D5": 2, "Eb5": 2, "E5": 3, "F5": 4, "F#5": 4, "Gb5": 4, "G5": 5}, {6: {"Eb5": 3}}),
    "the-umbrella-did-it": ({"G#4": 1, "A4": 1, "Bb4": 2, "C#5": 2, "D5": 3, "Eb5": 4, "E5": 4, "F5": 5},
                          {3: {"A4": 2}, 7: {"A4": 2}, 13: {"A4": 2}, 9: {"Bb4": 1}}),
    "sunday-shoes-on-the-step": ({"G4": 1, "A4": 1, "Bb4": 2, "B4": 2, "C5": 3, "D5": 4, "Eb5": 4, "E5": 5},
                               {13: {"B4": 3}}),
    "three-keys-to-the-beach": ({"G4": 1, "A4": 2, "B4": 3, "C5": 3, "C#5": 3, "D5": 4, "E5": 5},
                            {9: {"F5": 5, "E5": 4, "D5": 3}, 10: {"D5": 3, "C5": 2, "B4": 1}}),
}
LEFT = {_C7: "5321", _F7: "5321", _FM7: "5321", _G7: "5321", "[C3 F3 A3]": "521", "[C3 E3 G3]": "531",
        _DM: "531", _GM: "531", _A: "531", _A_C: "531", _GM_D: "521", _EB: "421", _A7_C: "5321",
        _G: "531", _C_G: "521", _CM_G: "521", _D7: "5321", _D7_F: "5321",
        _DM7: "5321", _G7_D: "5321", _CMAJ7: "5321", _AM7: "5321"}
# From bar 13 of The Umbrella the D minor chord goes down to C sharp and back: finger 4 on D leaves the little finger free.
LEFT_CHANGES = {"the-umbrella-did-it": {13: {_DM: "421"}, 14: {_DM: "421"}, 16: {_DM: "421"}}}
_NOTE = r"[A-G][#b]?\d"


def fingered(piece, hand):
    """The hand's music with the finger numbers written in, chords included."""
    home, changes = RIGHT[piece["id"]]
    out, last = [], {}
    for number, bar in enumerate(piece[hand].split(" | "), 1):
        words = []
        for word in _rock._tokens(bar):
            names = re.findall(_NOTE, word)
            if hand == "rh":
                last = {**home, **changes.get(number, {})}
            elif word.startswith("["):
                shapes = {**LEFT, **LEFT_CHANGES.get(piece["id"], {}).get(number, {})}
                last = dict(zip(names, map(int, shapes[word.split(":")[0]])))
                last.setdefault("C#3", 5)   # the little finger, just under D, in The Umbrella's last bar
            if word.startswith("["):
                words.append(re.sub(_NOTE, lambda m: f"{m[0]}/{last[m[0]]}", word))
            else:
                words.append(f"{word}/{last[names[0]]}" if names else word)
        out.append(" ".join(words))
    return " | ".join(out)


def _single_fingers(text):
    """{index of the single-note attack: finger}, for build_songs.py. No single note is tied in these pieces."""
    words = [w for w in _rock._tokens(text) if re.match(_NOTE, w)]
    assert not any("~" in w for w in words)
    return {i: int(w.split("/")[1]) for i, w in enumerate(words)}


def _without_single_fingers(text):
    return " ".join(w.split("/")[0] if re.match(_NOTE, w) else w for w in _rock._tokens(text))


def add(song):
    """Append the four pieces. `song` is build_songs.song."""
    for spec in PIECES:
        hands = {hand: fingered(spec, hand) for hand in ("rh", "lh")}
        bars = len(spec["rh"].split(" | "))
        song(spec["id"], spec["level"], spec["title"], "Original", _rock._about(spec["genre"], spec["about"]), spec["skills"],
             spec["key"], spec["time"], spec["tempo"], _without_single_fingers(hands["rh"]), _without_single_fingers(hands["lh"]),
             minor=spec.get("minor", False), rights=RIGHTS, phrases=[[i, i + 3] for i in range(0, bars, 4)])
        FINGER_OVERRIDES[spec["id"]] = {hand: _single_fingers(text) for hand, text in hands.items()}
        INTENT[spec["id"]] = spec["intent"]
        PROVENANCE[spec["id"]] = {
            "melodySource": (f"Original composition written for this app, in the style of {spec['genre']}. "
                             "It does not quote or paraphrase any existing song, tune or title."),
            "referenceEdition": None,
            "measureMap": None,
            "arrangementChanges": spec["changes"] + [
                "A draft made by a computer: not played on a real piano, and no teacher has checked it.",
                "Suggested finger numbers, chords included, are an unchecked draft."],
            "checks": dict(_rock.CHECKS),
            "signedOffBy": None,
            "signedOffOn": None,
        }


def validate():
    """The same limits as the pieces in original_jazz.py: bar lengths, range, spans and jumps."""
    kept, _jazz.PIECES = _jazz.PIECES, PIECES
    try:
        return _jazz.validate()
    finally:
        _jazz.PIECES = kept


if __name__ == "__main__":
    found = validate()
    if found:
        print("\n".join(found))
        raise SystemExit(1)
    print(f"{len(PIECES)} pieces ok")
