"""Four short original samples, jazzy and bluesy, for the owner to listen to and choose from (27 December 2026).

DRAFTS, NOT IN THE APP. build_songs.py does not read this file. Nobody has played these on a real piano.
Owner's wish: "something cool like a level 3-4 that's jazzy or bluesy that doesn't require so much hand movement".

Same notation as original_jazz.py. Swing is written out in twelve-eight (sample 1) and six-eight (sample 3);
samples 2 and 4 are played straight. `tempo` is quarter notes a minute, as in the app.
Each sample's other riffs, written and not used, stand above it with the reason. The choice was made on paper, by
interval, rhythm and how the riff fits the chords. It was not made by ear.

Run: python3 -B tools/original_jazz_samples.py   (bar lengths, ranges, spans and jumps)
"""
import re

import original_jazz as _jazz
import original_rock as _rock

RIGHTS = _jazz.RIGHTS


def _bars(chunks):
    return " | ".join(chunks)


# ---------------------------------------------------------------------------------
# 1. Last Stool at the Counter. Late-night blues in C, twelve bars, slow swing.
# The left hand holds only the third and seventh of each chord. Each change slides both fingers one key: C7 is E and
# B flat, F7 is E flat and A, G7 is F and B. Bar 8 walks up one key more than expected, to A flat 7 (G flat and C):
# the surprising chord, in bar 9, and the slide back down through G7 to C7 is the way home.
# The riff: silence, then "da-DAH da-DAH": G, G flat, F and a drop to a long C. Then a two-note tag.
#
# Not used: "r:q G4:e C5:q Eb5:e F5:h."  It only climbs the blues scale and stops at the top: any blues exercise has it.
# Not used: "C5:q C5:e Eb5:q C5:e r:h."  A good rhythm, but close to stock shuffle riffs and to Late Bus Swing's.
# Kept: the sliding half steps and then a drop past the expected E flat give it a shape of its own, and it leaves
# most of the next bar empty for the answer.
# ---------------------------------------------------------------------------------
_C7, _F7, _G7, _AB7 = "[E3 Bb3]", "[Eb3 A3]", "[F3 B3]", "[Gb3 C4]"


def _held(chord):
    return f"{chord}:w."


def _twice(chord):
    """On beat one, and again just before beat three, held."""
    return f"{chord}:q.~ {chord}:e r:e {chord}:e~ {chord}:h."


_STOOL_LH = _bars([
    _held(_C7), _twice(_F7), _held(_C7), _held(_C7),
    _held(_F7), _held(_F7), _twice(_C7), f"{_C7}:h. r:q. {_G7}:q.",
    _held(_AB7), _held(_G7), _held(_C7), f"{_F7}:h. [C3 Bb3]:h.",
])
_CALL = "r:q G5:e Gb5:q F5:e C5:h."
_STOOL_RH = _bars([
    _CALL, "r:h. Eb5:q C5:e r:q.", _CALL, "r:h. E5:q C5:e r:q.",
    "r:q G5:e Gb5:q F5:e Eb5:h.", "r:q. r:q C5:e Eb5:q F5:e C5:q.", "r:w.", "r:q. r:q C5:e Eb5:q C5:e r:q.",
    "r:q G5:e Gb5:q Eb5:e C5:h.", "r:q F5:e Eb5:q D5:e B4:h.", _CALL, "Eb5:q C5:e r:q. [E5 A5]:h.",
])

# ---------------------------------------------------------------------------------
# 2. The Umbrella Did It. Cool groove in D minor, sixteen bars, straight eighths.
# The left hand's pattern is D, D again just before beat three, F, and a last note that takes turns: G sharp asks,
# A answers. One key apart. The right hand's riff is three notes, D B C, played in the pattern's gaps, answered upside
# down, D E F. Bars 11 and 12 are the surprise: the pattern lifts one key to E flat 7, then everything stops on A.
#
# Not used, left hand: "D3:q. A3:e r:e G#3:e G3:e F3:e", the slide down from A. In D minor it comes too near the riff
# of Sunshine of Your Love. Also not used: the pattern with G after F, too near Smoke on the Water.
# Not used, right hand: "r:q A4:e C5:e D5:q F5:q", which only climbs the chord and covers the bass's last note.
# Kept: a turn round one note (down past it, then back up to it) with a gap in the middle.
# Kept away from on purpose: the chromatic climbing line and the minor chord with a raised seventh of the spy films.
# ---------------------------------------------------------------------------------
_ASK, _TELL = "D3:q. D3:e F3:q G#3:q", "D3:q. D3:e F3:q A3:q"
_ON_G = "G3:q. G3:e F3:q D3:q"
_RIFF_DOWN, _RIFF_UP = "r:q D5:e B4:e r:e C5:q.", "r:q D5:e E5:e r:e F5:q."
_UMBRELLA_LH = _bars([
    _ASK, _TELL, _ASK, _TELL,
    _ASK, _TELL, _ASK, _TELL,
    _ON_G, _ON_G, "Eb3:q. Eb3:e G3:q Bb3:q", "A3:q r:h.",
    _ASK, _TELL, _ASK, "D3:q. Eb3:e [D3 A3]:h",
])
_UMBRELLA_RH = _bars([
    "r:w", "r:w", _RIFF_DOWN, "r:h. r:e A4:e",
    _RIFF_DOWN, _RIFF_UP, _RIFF_DOWN, "r:q A4:e C5:e r:e D5:q.",
    "r:q [B4 F5]:e r:e r:e [B4 F5]:e r:q", "r:q D5:e B4:e r:e F5:q.", "r:q Db5:e A4:e r:e F5:q.", "r:q r:e E5:e F5:e E5:e C#5:q",
    _RIFF_DOWN, _RIFF_UP, _RIFF_DOWN, "r:q D5:e Db5:e [B4 F5]:h",
])

# ---------------------------------------------------------------------------------
# 3. Sunday Shoes on the Step. Soul blues in G, sixteen bars of six-eight, slow.
# The left hand rocks low, middle, high, middle in long and short notes. Its little finger has only G and F sharp.
# The riff: one blue note, B flat, slides up a key into B with D above it, then the pair opens to C and E and comes
# home. Over C (bar 3) the same slide is one black key higher, E flat into E. The surprising chord is B7 in bar 6, on that
# same black key, now D sharp. In bar 12 it is E flat again, and the chord darkens.
#
# Not used: "[B4 D5]:q [B4 D5]:e [C5 E5]:q [B4 D5]:e", a rock on every beat: every bar equally full, like the left hand.
# Not used: "D5:q E5:e G5:q E5:e D5:q", the plain major pentatonic, near several old hymns.
# Kept: the blue note sliding into a chord is the sound the style is known for, and its second bar is half empty.
# ---------------------------------------------------------------------------------
_ROCK_G, _ROCK_C = "G2:q D3:e E3:q D3:e", "G2:q C3:e E3:q C3:e"
_ROCK_CM, _ROCK_D7 = "G2:q C3:e Eb3:q C3:e", "F#2:q C3:e D3:q C3:e"
_ROCK_B7 = "F#2:q B2:e D#3:q B2:e"
_AMEN = "Bb4:e [B4 D5]:q [C5 E5]:q."
_HOME = "[B4 D5]:q G4:e r:q."
_SHOES_LH = _bars([
    _ROCK_G, _ROCK_G, _ROCK_C, _ROCK_C,
    _ROCK_G, _ROCK_B7, _ROCK_C, "[F#2 C3 D3]:h.",
    _ROCK_G, _ROCK_G, _ROCK_C, _ROCK_CM,
    _ROCK_G, _ROCK_D7, _ROCK_G, "[G2 D3]:h.",
])
_SHOES_RH = _bars([
    _AMEN, _HOME, "Eb5:e [C5 E5]:q D5:q.", "[C5 E5]:q G4:e r:q.",
    _AMEN, "[B4 D#5]:q A4:e r:q.", "r:e [C5 E5]:q D5:q C5:e", "[A4 C5]:q B4:e A4:q.",
    _AMEN, _HOME, "r:e [C5 E5]:q [C5 E5]:q.", "[C5 Eb5]:q G4:e r:q.",
    "D5:q Bb4:e G4:q.", "r:e [A4 C5]:q [F#4 C5]:q.", _AMEN, "[G4 B4 D5]:h.",
])

# ---------------------------------------------------------------------------------
# 4. Three Keys to the Beach. Bossa in C, sixteen bars, straight eighths.
# The left hand's little finger walks three keys that lie side by side: D, D flat, C, C sharp and back to D. Above it
# two notes are held, and from chord to chord one of them moves one key, or none: Dm7, D flat 7, C major 7, C sharp
# diminished. The surprising chord is D flat 7, where G7 is expected.
# The riff: E, D and A, each between the beats, then a long G on the new chord. Next time it lands on B, then B flat.
#
# Not used: "G4:q. G4:e r:e G4:q.", one note over changing chords: One Note Samba is known for that.
# Not used: "r:e A4:e C5:e E5:e r:e D5:q.", straight up the chord, and busy where the left hand is busy.
# Kept: three notes and a long one, so every second bar is calm; the long notes A, G, B, B flat make a line of their own.
# ---------------------------------------------------------------------------------


def _bossa(low, pair):
    """The low note on beat one; the pair just before beat three, and on beat four."""
    return f"{low}:q. {pair}:e r:q {pair}:q"


_B_D, _B_DB = _bossa("D3", "[F3 C4]"), _bossa("Db3", "[F3 B3]")
_B_C, _B_CS = _bossa("C3", "[E3 B3]"), _bossa("C#3", "[E3 Bb3]")
_ROUND = [_B_D, _B_DB, _B_C, _B_CS]
_BEACH_LH = _bars(_ROUND + _ROUND + [
    _bossa("C3", "[F3 A3]"), _bossa("C3", "[F3 Ab3]"), _B_C, _B_CS,
    _B_D, _B_DB, _B_C, "C3:q. [E3 B3]:e~ [E3 B3]:h",
])
_WAVE_A, _WAVE_B = "r:e E5:e r:e D5:e r:e A4:q.", "r:e E5:e r:e D5:e r:e B4:q."
_BEACH_RH = _bars([
    _WAVE_A, "G4:h. r:q", _WAVE_B, "Bb4:h. r:q",
    _WAVE_A, "r:e G4:e r:e B4:e r:e Eb5:q.", "E5:h. r:q", "r:w",
    "F5:q. E5:e C5:h", "F5:q. D5:e C5:h", "E5:q. D5:e B4:h", "Bb4:h r:h",
    _WAVE_A, "G4:h. r:q", _WAVE_B, "r:q. [G4 D5]:e~ [G4 D5]:h",
])


PIECES = [
    dict(id="sample-1-last-stool", file="1-last-stool-at-the-counter", level=4, title="Last Stool at the Counter",
         key=0, time="12/8", tempo=99, feel="late-night blues", rh=_STOOL_RH, lh=_STOOL_LH),
    dict(id="sample-2-umbrella", file="2-the-umbrella-did-it", level=3, title="The Umbrella Did It",
         key=-1, minor=True, time="4/4", tempo=112, feel="cool groove", rh=_UMBRELLA_RH, lh=_UMBRELLA_LH),
    dict(id="sample-3-sunday-shoes", file="3-sunday-shoes-on-the-step", level=4, title="Sunday Shoes on the Step",
         key=1, time="6/8", tempo=81, feel="soul blues", rh=_SHOES_RH, lh=_SHOES_LH),
    dict(id="sample-4-three-keys", file="4-three-keys-to-the-beach", level=3, title="Three Keys to the Beach",
         key=0, time="4/4", tempo=116, feel="bossa", rh=_BEACH_RH, lh=_BEACH_LH),
]


# ---------------------------------------------------------------------------------
# Draft finger numbers, so that hand moves can be counted fairly: one finger for each key of the home position, and the
# bars that differ. The automatic draft moves the hand where it need not. No teacher has checked these.
# {sample id: {hand: (home, {bar number: changes})}}
# ---------------------------------------------------------------------------------
FINGERS = {
    "sample-1-last-stool": {
        "rh": ({"C5": 1, "Eb5": 2, "E5": 2, "F5": 3, "Gb5": 4, "G5": 5, "A5": 5}, {10: {"B4": 1, "D5": 3, "Eb5": 4, "F5": 5}}),
        "lh": ({"Eb3": 4, "E3": 4, "F3": 4, "Gb3": 4, "A3": 1, "Bb3": 1, "B3": 1, "C4": 1, "C3": 5}, {}),
    },
    "sample-2-umbrella": {
        "rh": ({"A4": 1, "B4": 2, "C5": 3, "D5": 4, "E5": 4, "F5": 5},
               {6: {"D5": 3}, 11: {"Db5": 3}, 12: {"C#5": 2}, 16: {"Db5": 3}}),
        "lh": ({"D3": 5, "F3": 3, "G3": 2, "G#3": 2, "A3": 1}, {9: {"G3": 1, "F3": 2, "D3": 4}, 10: {"G3": 1, "F3": 2, "D3": 4},
               11: {"Eb3": 5, "G3": 3, "Bb3": 1}, 16: {"Eb3": 4}}),
    },
    "sample-3-sunday-shoes": {
        "rh": ({"F#4": 1, "G4": 1, "A4": 1, "Bb4": 2, "B4": 2, "C5": 3, "D5": 4, "D#5": 4, "Eb5": 4, "E5": 5},
               {}),
        "lh": ({"F#2": 5, "G2": 5, "B2": 3, "C3": 2, "D3": 2, "D#3": 1, "Eb3": 1, "E3": 1},
               {8: {"D3": 1}, 14: {"D3": 1}, 16: {"D3": 1}}),
    },
    "sample-4-three-keys": {
        "rh": ({"G4": 1, "A4": 2, "Bb4": 3, "B4": 3, "D5": 4, "Eb5": 5, "E5": 5},
               {9: {"F5": 5, "E5": 4, "C5": 2}, 10: {"F5": 5, "D5": 3, "C5": 2}}),
        "lh": ({"C3": 5, "C#3": 5, "Db3": 5, "D3": 5, "E3": 3, "F3": 3, "Ab3": 1, "A3": 1, "Bb3": 1, "B3": 1, "C4": 1}, {}),
    },
}


def fingered(piece, hand):
    """The hand's music with the finger numbers written in, chords included."""
    home, changes = FINGERS[piece["id"]][hand]
    out = []
    for number, bar in enumerate(piece[hand].split(" | "), 1):
        use = {**home, **changes.get(number, {})}

        def note(match):
            return f"{match[0]}/{use[match[0]]}"
        words = []
        for word in _rock._tokens(bar):
            if word.startswith("["):
                words.append(re.sub(r"[A-G][#b]?\d", note, word))
            elif word.startswith("r"):
                words.append(word)
            else:
                words.append(f"{word}/{use[re.match(r'[A-G][#b]?[0-9]', word)[0]]}")
        out.append(" ".join(words))
    return " | ".join(out)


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
    print(f"{len(PIECES)} samples ok")
