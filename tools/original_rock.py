"""Original piano pieces with a rock, metal, boogie and blues feel.

Written for this app. None of them quotes an existing song's melody, riff or title.
Each song page says the piece is an original in the style of a genre, not of a named band.

Call add(song) from build_songs.py. INTENT and PROVENANCE are merged in by that script.
"""
from fractions import Fraction

CHECKS = {k: "pending" for k in
          ["pitches", "rhythm", "bass", "accidentals", "repeats", "ties", "phrases", "physicalSpans"]}

RIGHTS = ("Original composition written for this app. "
          "In the style of a genre only: no existing song, riff or title is copied.")

INTENT = {}
PROVENANCE = {}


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


def _register(sid, genre, changes):
    INTENT[sid] = intent[sid]
    PROVENANCE[sid] = _provenance(genre, changes)


# Filled in as the songs are defined. melody / touch / dynamics.
intent = {}


def add(song):
    """Append every original rock piece. `song` is build_songs.song."""
    for spec in PIECES:
        song(spec["id"], spec["level"], spec["title"], "Original",
             spec["about"], spec["skills"], spec["key"], spec["time"], spec["tempo"],
             spec["rh"], spec["lh"], minor=spec.get("minor", False),
             rights=RIGHTS, anchor=spec.get("anchor"), hint_level=spec.get("hint_level"))
        intent[spec["id"]] = spec["intent"]
        _register(spec["id"], spec["genre"], spec["changes"])


def _dur(code):
    value = {"w": Fraction(1), "h": Fraction(1, 2), "q": Fraction(1, 4),
             "e": Fraction(1, 8), "s": Fraction(1, 16)}[code[0]]
    for c in code[1:]:
        if c == ".":
            value *= Fraction(3, 2)
        elif c == "t":
            value *= Fraction(2, 3)
        else:
            raise ValueError(code)
    return value


def _tokens(text):
    out, cur, depth = [], "", 0
    for ch in text:
        if ch == "[":
            depth += 1
        elif ch == "]":
            depth -= 1
        if ch.isspace() and depth == 0:
            if cur:
                out.append(cur)
                cur = ""
        else:
            cur += ch
    if cur:
        out.append(cur)
    return out


_LETTER = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def _midi(name):
    i = 1
    acc = 0
    while i < len(name) and name[i] in "#b":
        acc += 1 if name[i] == "#" else -1
        i += 1
    return (int(name[i:]) + 1) * 12 + _LETTER[name[0]] + acc


def _bars_of(text):
    """Events per bar. Duration sticks across barlines, as in TinyNotation."""
    sticky = Fraction(1, 4)
    bars, events, start = [], [], Fraction(0)
    for tok in _tokens(text):
        if tok == "|":
            bars.append((events, start))
            events, start = [], Fraction(0)
            continue
        body = tok.split("/")[0]
        if body.endswith("~"):
            body = body[:-1]
        if ":" in body:
            pitch, code = body.rsplit(":", 1)
            sticky = _dur(code)
        else:
            pitch = body
        if pitch == "r":
            pitches = []
        elif pitch.startswith("["):
            pitches = [_midi(n) for n in pitch[1:-1].split()]
        else:
            pitches = [_midi(pitch)]
        events.append((start, sticky, pitches))
        start += sticky
    bars.append((events, start))
    return bars


def validate():
    """Check bar lengths, range, chord spans, jumps, and (where asked) exact harmony."""
    problems = []
    for spec in PIECES:
        length = {"4/4": Fraction(1), "12/8": Fraction(3, 2), "7/8": Fraction(7, 8)}[spec["time"]]
        try:
            hands = {name: _bars_of(spec[name]) for name in ("rh", "lh")}
        except Exception as exc:
            problems.append(f"{spec['id']}: {exc}")
            continue
        counts = {name: len(bars) for name, bars in hands.items()}
        if len(set(counts.values())) != 1:
            problems.append(f"{spec['id']}: bar counts {counts}")
            continue
        n = counts["rh"]
        for i in range(n):
            for hand, bars in hands.items():
                events, total = bars[i]
                if total != length:
                    problems.append(f"{spec['id']} m{i + 1} {hand}: lasts {total}, wants {length}")
                prev = None
                for _, _, pitches in events:
                    if not pitches:
                        prev = None
                        continue
                    span = max(pitches) - min(pitches)
                    if span > 14:
                        problems.append(f"{spec['id']} m{i + 1} {hand}: chord spans {span}")
                    for m in pitches:
                        if not 33 <= m <= 96:
                            problems.append(f"{spec['id']} m{i + 1} {hand}: midi {m} out of range")
                    if prev is not None:
                        jump = max(max(pitches) - max(prev), min(prev) - min(pitches), 0)
                        if jump > 12:
                            problems.append(f"{spec['id']} m{i + 1} {hand}: jump of {jump}")
                    prev = pitches
            if "harmony" in spec:
                allowed = spec["harmony"][i]
                got = set()
                for bars in hands.values():
                    for _, _, pitches in bars[i][0]:
                        for m in pitches:
                            got.add(m % 12)
                if got != allowed:
                    problems.append(f"{spec['id']} m{i + 1}: pitches {sorted(got)} != chord {sorted(allowed)}")
    return problems


# --- harmony sets (pitch classes) -------------------------------------------------
D, Fs, A, G, B, Cs, E, Gn, C, F, Bb, Dn, En = (
    2, 6, 9, 7, 11, 1, 4, 7, 0, 5, 10, 2, 4)
# Gn is G natural (7), same as G. Kept so call sites read clearly.
Dmaj, Gmaj, Amaj = {D, Fs, A}, {G, B, D}, {A, Cs, E}
Em, Am, Dm = {E, Gn, B}, {A, C, E}, {D, F, A}
Cmaj, Fmaj, Bbmaj = {C, E, G}, {F, A, C}, {Bb, D, F}
Bm, Fsm = {B, D, Fs}, {Fs, A, Cs}
C7, F7, G7 = {C, E, G, Bb}, {F, A, C, 3}, {G, B, D, F}  # Eb = 3


def _bars(chunks):
    return " | ".join(chunks)


def _eights(note):
    return f"{note}:e " + " ".join([note] * 7)


def _gallop(note):
    cell = f"{note}:e {note}:s {note}"
    return " ".join([cell] * 4)


def _dyad(root, third, fifth, shape="55353353"):
    upper = {"5": fifth, "3": third}
    bits = []
    for i, s in enumerate(shape):
        chord = f"[{root} {upper[s]}]"
        bits.append(chord + (":e" if i == 0 else ""))
    return " ".join(bits)


def _shuffle(chord, chick):
    cell = f"{chord}:q {chick}:e"
    return " ".join([cell] * 4)


def _arp(a, b, c, d=None):
    d = b if d is None else d
    return f"{a}:e {b} {c} {d} {a} {b} {c} {d}"


# ---------------------------------------------------------------------------------
# 1. Gravel Road. Driving rock, power-chord fifths. D major.
# A 16-bar tune: quarters, then a busier eight-bar answer, then a short close.
# Left-hand fifths sit under the fingers and change with the harmony.
# ---------------------------------------------------------------------------------
_GRAVEL_RH = _bars([
    "F#4:q A4 F#4 D4", "A4 F#4 A4 D5", "B4 G4 B4 D5", "A4 F#4 D4 F#4",
    "C#5:q A4 C#5 E5", "B4 G4 D5 B4", "A4 F#4 A4 D5", "C#5 A4 E5 C#5",
    "B4:e G4 B4 D5 B4 G4 B4 D5", "C#5:e A4 C#5 E5 C#5 A4 C#5 E5",
    "A4:e F#4 A4 D5 A4 F#4 A4 F#4", "G4:e B4 D5 B4 G4 B4 D5 B4",
    "A4:q F#4 A4 D5", "C#5 A4 C#5 E5", "B4 G4 B4 D5", "A4 F#4 D4:h",
])
_GRAVEL_LH = _bars([
    "[D3 A3]:h [D3 A3]", "[D3 A3]:h [D3 A3]", "[G3 D4]:h [G3 D4]", "[D3 A3]:h [D3 A3]",
    "[A3 E4]:h [A3 E4]", "[G3 D4]:h [G3 D4]", "[D3 A3]:h [D3 A3]", "[A3 E4]:h [A3 E4]",
    "[G3 D4]:h [G3 D4]", "[A3 E4]:h [A3 E4]", "[D3 A3]:h [D3 A3]", "[G3 D4]:h [G3 D4]",
    "[D3 A3]:h [D3 A3]", "[A3 E4]:h [A3 E4]", "[G3 D4]:h [G3 D4]", "[D3 A3]:w",
])
_GRAVEL_H = [Dmaj, Dmaj, Gmaj, Dmaj, Amaj, Gmaj, Dmaj, Amaj,
             Gmaj, Amaj, Dmaj, Gmaj, Dmaj, Amaj, Gmaj, Dmaj]

# ---------------------------------------------------------------------------------
# 2. Piston Row. Palm-mute eighths. The bass walks by step: D, Em, F#m, G.
# ---------------------------------------------------------------------------------
_PISTON_RH = _bars([
    "F#4:q A4 F#4 D4", "E4 G4 B4 G4", "F#4 A4 C#5 A4", "B4 G4 E4 B4",
    "A4 F#4 A4 D5", "B4 G4 B4 E5", "C#5 A4 F#4 C#5", "A4 F#4 D4 A4",
    "G4 B4 E5 B4", "A4 C#5 F#5 C#5", "B4 D5 G5 D5", "C#5 A4 F#4 A4",
    "B4 G4 E4 G4", "F#4 A4 D5 A4", "G4 B4 E4 B4", "A4 F#4 D4:h",
])
_PISTON_LH = _bars([
    _eights("D3"), _eights("E3"), _eights("F#3"), _eights("E3"),
    _eights("D3"), _eights("E3"), _eights("F#3"), _eights("D3"),
    _eights("E3"), _eights("F#3"), _eights("G3"), _eights("F#3"),
    _eights("E3"), _eights("D3"), _eights("E3"), "D3:e D3 D3 D3 D3 D3 D3:q",
])
_PISTON_H = [Dmaj, Em, Fsm, Em, Dmaj, Em, Fsm, Dmaj, Em, Fsm, Gmaj, Fsm, Em, Dmaj, Em, Dmaj]

# ---------------------------------------------------------------------------------
# 3. Foundation Fire. A pedal-tone riff: the root stays in every left-hand dyad
# while the note above rocks between the third and the fifth. A minor.
# ---------------------------------------------------------------------------------
_FIRE_SHAPE = "55353353"
_FIRE_LH = _bars([
    _dyad("A2", "C3", "E3", _FIRE_SHAPE), _dyad("C3", "E3", "G3", _FIRE_SHAPE),
    _dyad("D3", "F3", "A3", _FIRE_SHAPE), _dyad("C3", "E3", "G3", _FIRE_SHAPE),
    _dyad("A2", "C3", "E3", _FIRE_SHAPE), _dyad("C3", "E3", "G3", _FIRE_SHAPE),
    _dyad("D3", "F3", "A3", _FIRE_SHAPE), _dyad("A2", "C3", "E3", _FIRE_SHAPE),
    _dyad("D3", "F3", "A3", _FIRE_SHAPE), _dyad("E3", "G3", "B3", _FIRE_SHAPE),
    _dyad("D3", "F3", "A3", _FIRE_SHAPE), _dyad("C3", "E3", "G3", _FIRE_SHAPE),
    _dyad("A2", "C3", "E3", _FIRE_SHAPE), _dyad("C3", "E3", "G3", _FIRE_SHAPE),
    _dyad("D3", "F3", "A3", _FIRE_SHAPE), _dyad("A2", "C3", "E3", "55553333"),
])
_FIRE_RH = _bars([
    "E4:q. C5:e A4:q. E4:e", "G4:q. E4:e G4:q. C5:e",
    "A4:q. F4:e A4:q. D5:e", "G4:q. E4:e C5:q. G4:e",
    "A4:q. C5:e E5:q. C5:e", "G4:q. E4:e G4:q. C4:e",
    "F4:q. A4:e D5:q. A4:e", "E4:q. C5:e A4:q. E4:e",
    "F4:q. A4:e D5:q. A4:e", "B4:q. G4:e E4:q. G4:e",
    "A4:q. F4:e D4:q. A4:e", "G4:q. E4:e C4:q. E4:e",
    "E4:q. A4:e C5:q. E4:e", "G4:q. C5:e E4:q. G4:e",
    "A4:q. F4:e A4:q. D4:e", "E4:q. C5:e A4:h",
])
_FIRE_H = [Am, Cmaj, Dm, Cmaj, Am, Cmaj, Dm, Am, Dm, Em, Dm, Cmaj, Am, Cmaj, Dm, Am]

# ---------------------------------------------------------------------------------
# 4. Dust and Diesel. Blues-rock shuffle in 12/8. Close-position chords, flat 7ths
# in the melody. C major, twelve bars.
# ---------------------------------------------------------------------------------
_DUST_LH = _bars([
    _shuffle("[C3 E3 G3]", "[E3 G3]"), _shuffle("[C3 E3 G3]", "[E3 G3]"),
    _shuffle("[C3 E3 G3]", "[E3 G3]"), _shuffle("[C3 E3 G3]", "[E3 G3]"),
    _shuffle("[C3 F3 A3]", "[F3 A3]"), _shuffle("[C3 F3 A3]", "[F3 A3]"),
    _shuffle("[C3 E3 G3]", "[E3 G3]"), _shuffle("[C3 E3 G3]", "[E3 G3]"),
    _shuffle("[B2 D3 G3]", "[D3 G3]"), _shuffle("[C3 F3 A3]", "[F3 A3]"),
    _shuffle("[C3 E3 G3]", "[E3 G3]"), _shuffle("[B2 D3 G3]", "[D3 G3]"),
])
_DUST_RH = _bars([
    "E4:q. G4:q Bb4:e G4:q. E4:q C4:e",
    "E4:q. Bb4:q G4:e E4:q. C4:q G4:e",
    "Bb4:q. G4:q E4:e G4:q. Bb4:q G4:e",
    "E4:q. G4:q Bb4:e G4:q. E4:q C4:e",
    "Eb4:q. F4:q A4:e F4:q. Eb4:q C4:e",
    "Eb4:q. F4:q A4:e C5:q. A4:q F4:e",
    "E4:q. G4:q Bb4:e G4:q. E4:q C4:e",
    "E4:q. G4:q Bb4:e G4:q. E4:q G4:e",
    "F4:q. G4:q B4:e D5:q. B4:q G4:e",
    "F4:q. A4:q C5:e A4:q. F4:q Eb4:e",
    "E4:q. G4:q Bb4:e E4:q. C4:q G4:e",
    "B4:q. G4:q F4:e D4:q. F4:q G4:e",
])
_DUST_H = [C7, C7, C7, C7, F7, F7, C7, C7, G7, F7, C7, G7]

# ---------------------------------------------------------------------------------
# 5. Ember Hymn. Power ballad. Slow broken chords and a long melody. C major.
# ---------------------------------------------------------------------------------
_EMBER_RH = _bars([
    "E4:h G4:q E4", "G4:h C5:q G4", "A4:h C5:q A4", "E4:h C5:q A4",
    "A4:h F4:q A4", "G4:h E4:q C4", "D4:h B4:q G4", "B4:h D5:q B4",
    "C5:h A4:q E4", "A4:h C5:q F4", "E4:h G4:q C5", "D5:h B4:q G4",
    "A4:h C5:q A4", "B4:h G4:q D4", "E4:h G4:q E4", "C5:h. C4:q",
])
_EMBER_LH = _bars([
    _arp("C3", "E3", "G3", "E3"), _arp("C3", "E3", "G3", "E3"),
    _arp("A2", "C3", "E3", "C3"), _arp("A2", "C3", "E3", "C3"),
    _arp("F3", "A3", "C4", "A3"), _arp("C3", "E3", "G3", "E3"),
    _arp("G3", "B3", "D4", "B3"), _arp("G3", "B3", "D4", "G3"),
    _arp("A2", "C3", "E3", "C3"), _arp("F3", "A3", "C4", "A3"),
    _arp("C3", "E3", "G3", "E3"), _arp("G3", "B3", "D4", "G3"),
    _arp("F3", "A3", "C4", "A3"), _arp("G3", "B3", "D4", "B3"),
    _arp("C3", "E3", "G3", "E3"), _arp("C3", "E3", "G3", "C3"),
])
_EMBER_H = [Cmaj, Cmaj, Am, Am, Fmaj, Cmaj, Gmaj, Gmaj,
            Am, Fmaj, Cmaj, Gmaj, Fmaj, Gmaj, Cmaj, Cmaj]

# ---------------------------------------------------------------------------------
# 6. Iron Hooves. Metal gallop (long-short-short) on one note per bar. D minor.
# The bass moves by step, so the hand stays put while the rhythm does the work.
# ---------------------------------------------------------------------------------
_HOOF_RH = _bars([
    "A4:q F4 A4 D5", "F4:e A4 F4 A4 D5:q A4", "G4:q E4 G4 C5", "E4:e G4 E4 G4 C5:q G4",
    "F4:q D4 F4 Bb4", "D4:e F4 D4 F4 Bb4:q F4", "E4:q G4 C5 G4", "A4:q F4 D4 A4",
    "D5:q A4 F4 A4", "G4:e E4 G4 C5 E4:q G4", "D4:q F4 Bb4 F4", "E4:e G4 C5 G4 E4:q G4",
    "F4:q D4 Bb4 F4", "G4:e E4 G4 C5 G4:q E4", "A4:q F4 D5 A4", "F4:q A4 D5:h",
])
_HOOF_LH = _bars([
    _gallop("D3"), _gallop("D3"), _gallop("C3"), _gallop("C3"),
    _gallop("Bb2"), _gallop("Bb2"), _gallop("C3"), _gallop("D3"),
    _gallop("D3"), _gallop("C3"), _gallop("Bb2"), _gallop("C3"),
    _gallop("Bb2"), _gallop("C3"), _gallop("D3"), _gallop("D3"),
])
_HOOF_H = [Dm, Dm, Cmaj, Cmaj, Bbmaj, Bbmaj, Cmaj, Dm,
           Dm, Cmaj, Bbmaj, Cmaj, Bbmaj, Cmaj, Dm, Dm]

# ---------------------------------------------------------------------------------
# 7. Uneven Ground. Progressive rock in 7/8 (2+2+3). B minor.
# The first half is a riff and a melody. The second half answers in sixteenths,
# still inside one chord per bar, so it can be learned a hand at a time.
# ---------------------------------------------------------------------------------
def _seven(notes, last_dur="e"):
    """Seven attacks. The first carries the duration; `last_dur` ends the bar on an eighth when set."""
    bits = [f"{notes[0]}:e"]
    bits.extend(notes[1:])
    if last_dur != "e":
        bits[-1] = notes[-1] + ":" + last_dur
    return " ".join(bits)


def _arp16(low, mid, high, ending=None):
    """14 sixteenths: up and down a triad, three times, then two notes to fill 7/8.
    The hand stays inside one fifth or sixth. `ending` replaces those last two notes."""
    cell = [low, mid, high, mid]
    seq = cell * 3 if ending else cell * 3 + [low, mid]
    bits = [f"{seq[0]}:s"]
    bits.extend(seq[1:])
    if ending:
        bits.append(ending)
    return " ".join(bits)


_UNEVEN_LH = _bars([
    _seven("B3 D4 F#4 D4 B3 D4 F#4".split()),
    _seven("E4 C#4 A3 C#4 E4 C#4 A3".split()),
    _seven("B3 D4 B3 G3 B3 D4 B3".split()),
    _seven("E4 C#4 A3 E4 C#4 A3 C#4".split()),
    _seven("D4 B3 F#4 D4 B3 D4 F#4".split()),
    _seven("C#4 A3 E4 C#4 A3 C#4 E4".split()),
    _seven("B3 G3 D4 B3 G3 B3 D4".split()),
    _seven("F#4 D4 B3 D4 F#4 D4 B3".split()),
    _arp16("D4", "F#4", "A4"),
    _arp16("E4", "G4", "B4"),
    _arp16("D4", "F#4", "A4"),
    _arp16("E4", "G4", "B4"),
    _arp16("G3", "B3", "D4"),
    _arp16("A3", "C#4", "E4"),
    _arp16("G3", "B3", "D4"),
    _arp16("B3", "D4", "F#4", "[B3 B4]:e"),
])
_UNEVEN_RH = _bars([
    "D5:q B4:q F#5:e D5:e B4:e",
    "C#5:q A4:q E5:e C#5:e A4:e",
    "B4:q G4:q D5:e B4:e G4:e",
    "E5:q C#5:q A4:e C#5:e E5:e",
    "B4:q F#5:q D5:e B4:e F#5:e",
    "A4:q E5:q C#5:e A4:e E5:e",
    "G4:q D5:q B4:e G4:e D5:e",
    "B4:q D5:q F#5:e D5:e B4:e",
    _arp16("D5", "F#5", "A5"),
    _arp16("E5", "G5", "B5"),
    _arp16("D5", "F#5", "A5"),
    _arp16("E5", "G5", "B5"),
    _arp16("G4", "B4", "D5"),
    _arp16("A4", "C#5", "E5"),
    _arp16("G4", "B4", "D5"),
    _arp16("B4", "D5", "F#5"),
])
# D major and E minor for the second half, plus the first-half chords.
_UNEVEN_H = [Bm, Amaj, Gmaj, Amaj, Bm, Amaj, Gmaj, Bm,
             Dmaj, Em, Dmaj, Em, Gmaj, Amaj, Gmaj, Bm]


def _picked_bar(root, third, fifth):
    return f"{root}:e {third} {fifth} {third} {root} {third} {fifth} {third}"


def _metal_pulse(root, fifth):
    return f"{root}:e {root} {fifth}:q {root}:e {root} {fifth}:q"


_SIGNAL_INTRO_LH = " | ".join([
    _picked_bar("D3", "F3", "A3"),
    _picked_bar("Bb2", "D3", "F3"),
    _picked_bar("G2", "Bb2", "D3"),
    _picked_bar("A2", "C#3", "E3"),
])
_SIGNAL_HEAVY_LH = " | ".join([
    _metal_pulse("D3", "A3"), _metal_pulse("Bb2", "F3"),
    _metal_pulse("C3", "G3"), _metal_pulse("D3", "A3"),
    _metal_pulse("D3", "A3"), _metal_pulse("Bb2", "F3"),
    _metal_pulse("A2", "E3"), "[D3 A3]:w",
])

# ---------------------------------------------------------------------------------
# 9. Neon Pinwheel Boogie. Rock-and-roll boogie, twelve-bar blues in G.
# The left hand climbs fifth, sixth, flat seventh, sixth above a repeated low root, in straight eighths.
# These shapes are not triads, so the app shows no chord names for this piece.
# ---------------------------------------------------------------------------------
def _boogie(root, fifth, sixth, seventh):
    return f"[{root} {fifth}]:e [{root} {fifth}] [{root} {sixth}] [{root} {sixth}] " \
           f"[{root} {seventh}] [{root} {seventh}] [{root} {sixth}] [{root} {sixth}]"


_BOOGIE_G, _BOOGIE_C, _BOOGIE_D = (_boogie("G2", "D3", "E3", "F3"), _boogie("C3", "G3", "A3", "Bb3"),
                                   _boogie("D3", "A3", "B3", "C4"))
_NEON_LH = _bars([
    _BOOGIE_G, _BOOGIE_G, _BOOGIE_G, _BOOGIE_G,
    _BOOGIE_C, _BOOGIE_C, _BOOGIE_G, _BOOGIE_G,
    _BOOGIE_D, _BOOGIE_C, _BOOGIE_G, "[G2 D3]:h [G2 D3]",
])
_NEON_RH = _bars([
    "D5:q B4 G4 B4", "D5:e E5 D5 B4 G4:h", "B4:q D5 E5 D5", "B4:e A4 G4 A4 B4:h",
    "E5:q C5 G4 C5", "E5:e F5 E5 C5 G4:h", "D5:q B4 G4 B4", "D5:e B4 A4 G4 B4:h",
    "A4:q D5 F#5 D5", "G4:q C5 E5 C5", "B4:e D5 B4 G4 D4:q G4", "G4:h [G4 B4 D5]:h",
])

# ---------------------------------------------------------------------------------
# 10. Tidewater Lantern. Power-chord ballad in E minor. Open fifths in the left hand,
# held under a slow singing melody; the last bar adds the octave.
# ---------------------------------------------------------------------------------
_TIDE_LH = _bars([
    "[E2 B2]:h [E2 B2]", "[C3 G3]:h [C3 G3]", "[G2 D3]:h [G2 D3]", "[D3 A3]:h [D3 A3]",
    "[E2 B2]:h [E2 B2]", "[C3 G3]:h [C3 G3]", "[A2 E3]:h [A2 E3]", "[B2 F#3]:h [B2 F#3]",
    "[C3 G3]:h [C3 G3]", "[G2 D3]:h [G2 D3]", "[D3 A3]:h [D3 A3]", "[E2 B2]:h [E2 B2]",
    "[C3 G3]:h [C3 G3]", "[G2 D3]:h [G2 D3]", "[A2 E3]:h [B2 F#3]", "[E2 B2 E3]:w",
])
_TIDE_RH = _bars([
    "B4:h G4:q E4", "G4:h. E4:q", "D4:q G4 B4 D5", "A4:h. F#4:q",
    "G4:q B4 E5 D5", "E5:h C5:q G4", "A4:q C5 E5 C5", "B4:h. D#5:q",
    "E5:h G4:q C5", "B4:h. G4:q", "A4:q D5 A4 F#4", "E4:h G4:q B4",
    "C5:q B4 G4 E4", "D5:h B4:q G4", "A4:h B4", "[G4 B4 E5]:w",
])

# ---------------------------------------------------------------------------------
# 11. Cypress Porch Shuffle. Southern rock shuffle in 12/8, A major, with the G-natural
# (flat seventh) of the style. The left hand plays a long root and a short pair above it on each beat.
# ---------------------------------------------------------------------------------
def _root_shuffle(root, third, fifth):
    return " ".join([f"{root}:q [{third} {fifth}]:e"] * 4)


_SH_A, _SH_G, _SH_D, _SH_E = (_root_shuffle("A2", "C#3", "E3"), _root_shuffle("G2", "B2", "D3"),
                              _root_shuffle("D3", "F#3", "A3"), _root_shuffle("E2", "B2", "E3"))
_CYPRESS_LH = _bars([
    _SH_A, _SH_A, _SH_G, _SH_D,
    _SH_A, _SH_A, _SH_G, _SH_D,
    _SH_D, _SH_D, _SH_A, _SH_A,
    _SH_E, _SH_D, _SH_A, "[A2 E3]:h. [A2 E3]:h.",
])
_CYPRESS_RH = _bars([
    "E5:q. C#5:q A4:e C#5:q. E5:q.", "F#5:q E5:e C#5:q A4:e B4:h.",
    "D5:q. B4:q G4:e B4:q. D5:q.", "A4:q F#4:e A4:q D5:e F#5:h.",
    "E5:q. A5:q E5:e C#5:q. A4:q.", "B4:q C#5:e E5:q C#5:e A4:h.",
    "G4:q. B4:q D5:e G5:q. D5:q.", "F#5:q E5:e D5:q A4:e D5:h.",
    "F#5:q. A5:q F#5:e D5:q. A4:q.", "B4:q D5:e F#5:q D5:e A4:h.",
    "C#5:q. E5:q C#5:e A4:q. E4:q.", "G4:q A4:e C#5:q A4:e E4:h.",
    "B4:q. G#4:q E4:e G#4:q. B4:q.", "A4:q. F#4:q D4:e F#4:q. A4:q.",
    "C#5:q E5:e C#5:q A4:e G4:q. E4:q.", "A4:h. [A4 C#5 E5]:h.",
])

# ---------------------------------------------------------------------------------
# 12. Rusted Weathervane Blues. A slow twelve-bar minor blues in A minor, in straight eighths.
# The left hand walks up each chord in quarters; the right hand answers with short phrases and rests.
# ---------------------------------------------------------------------------------
_WEATHER_LH = _bars([
    "A2:q C3 E3 G3", "A2:q C3 E3 G3", "A2:q C3 E3 G3", "A2:q C3 E3 G3",
    "D3:q F3 A3 F3", "D3:q F3 A3 F3", "A2:q C3 E3 G3", "A2:q C3 E3 G3",
    "E2:q G#2 B2 D3", "D3:q F3 A3 F3", "A2:q C3 E3 C3", "[A2 E3]:w",
])
_WEATHER_RH = _bars([
    "r:q E5:e D5 C5:q A4", "C5:h. r:q", "r:q G4:e A4 C5:q D5:e Eb5", "E5:h. r:q",
    "r:q F5:e E5 D5:q A4", "D5:h. r:q", "r:q C5:e D5 E5:q C5", "A4:h. r:q",
    "B4:e C5 D5 B4 G#4:h", "A4:e B4 C5 A4 F4 E4 D4:q", "E4:e A4 C5 A4 E5:h", "A4:w",
])


# ---------------------------------------------------------------------------------
# 13. First Spark. The easy one: rock in C major for a first week at the piano.
# The right hand stays on C D E F G with the thumb on C; the left hand holds a power-chord
# fifth or one note for a whole bar, so only one hand moves at a time.
# ---------------------------------------------------------------------------------
_SPARK_RH = _bars([
    "C4:q C4 G4:h", "E4:q E4 D4:h", "C4:q C4 G4:h", "F4:q E4 D4:h",
    "E4:q F4 G4 G4", "F4:q E4 D4 C4", "D4:q D4 E4 D4", "C4:w",
    "G4:q G4 E4:h", "F4:q F4 D4:h", "E4:q G4 F4 E4", "D4:h G4:h",
    "C4:q C4 G4:h", "E4:q E4 D4:h", "F4:q E4 D4 D4", "C4:w",
])
_SPARK_LH = _bars([
    "[C3 G3]:w", "G3:w", "[C3 G3]:w", "G3:w",
    "[C3 G3]:w", "F3:w", "G3:w", "[C3 G3]:w",
    "[C3 G3]:w", "G3:w", "F3:w", "G3:w",
    "[C3 G3]:w", "G3:w", "G3:w", "[C3 G3]:w",
])

# ---------------------------------------------------------------------------------
# 14. Night Drive. Steady rock eighths in A minor: the left hand rocks between a root and
# its fifth, the right hand plays only notes of each bar's chord. A minor, F, C, G.
# ---------------------------------------------------------------------------------
def _root_fifth(root, fifth):
    return f"{root}:e {fifth} {root} {fifth} {root} {fifth} {root} {fifth}"


_DRIVE_LH = _bars([
    _root_fifth("A2", "E3"), _root_fifth("F2", "C3"), _root_fifth("C3", "G3"), _root_fifth("G2", "D3"),
    _root_fifth("A2", "E3"), _root_fifth("F2", "C3"), _root_fifth("C3", "G3"), _root_fifth("G2", "D3"),
    _root_fifth("A2", "E3"), _root_fifth("F2", "C3"), _root_fifth("C3", "G3"), _root_fifth("G2", "D3"),
    _root_fifth("A2", "E3"), _root_fifth("F2", "C3"), _root_fifth("G2", "D3"), "[A2 E3]:w",
])
_DRIVE_RH = _bars([
    "A4:q C5 E5 C5", "A4:h C5:q A4", "G4:q E4 G4 C5", "B4:h D5:q B4",
    "C5:q E5 C5 A4", "C5:h A4:q F4", "E4:q G4 C5 E5", "D5:h B4:h",
    "E5:q. C5:e A4:q C5", "F5:q. C5:e A4:q C5", "E5:q. C5:e G4:q C5", "D5:q. B4:e G4:q B4",
    "A4:q C5 E5 C5", "A4:q C5 F5 C5", "B4:q D5 G5 D5", "C5:h A4:h",
])
_DRIVE_H = [Am, Fmaj, Cmaj, Gmaj, Am, Fmaj, Cmaj, Gmaj, Am, Fmaj, Cmaj, Gmaj, Am, Fmaj, Gmaj, Am]

# ---------------------------------------------------------------------------------
# 15. Steel Horizon. A harder rock piece in E minor. The left hand plays a riff that climbs
# root, fifth, octave and back, touching the chord's seventh; the right hand has dotted
# rhythms, broken chords and sixteenth pickups.
# ---------------------------------------------------------------------------------
def _climb(root, fifth, octave, seventh):
    return f"{root}:e {fifth} {octave} {fifth} {seventh} {fifth} {octave} {fifth}"


_ST_E, _ST_C, _ST_D, _ST_A = (_climb("E2", "B2", "E3", "D3"), _climb("C3", "G3", "C4", "B3"),
                              _climb("D3", "A3", "D4", "C4"), _climb("A2", "E3", "A3", "G3"))
_STEEL_LH = _bars([
    _ST_E, _ST_C, _ST_D, _ST_E,
    _ST_E, _ST_C, _ST_D, _ST_E,
    _ST_A, _ST_C, _ST_D, _ST_E,
    _ST_E, _ST_C, _ST_D, "[E2 B2 E3]:w",
])
_STEEL_RH = _bars([
    "B4:q. G4:e E4:q G4:e B4", "C5:q. B4:e G4:q E4", "A4:q. F#4:e D4:q F#4:e A4", "G4:h E4:h",
    "E5:q D5:e B4 G4:q B4", "C5:e E5 D5 C5 G4:h", "D5:q. A4:e F#4:q A4", "B4:w",
    "A4:e C5 E5 C5 A4:h", "G4:e C5 E5 C5 G4:h", "F#4:e A4 D5 A4 F#4:h", "E4:e G4 B4 E5 B4:h",
    "E5:s D5 B4 D5 E5:q G5 E5", "G5:s E5 C5 E5 G5:q E5 C5", "F#5:s D5 A4 D5 F#5:q D5 A4", "[G4 B4 E5]:w",
])


PIECES = [
    dict(id="first-spark", level=1, title="First Spark", key=0, time="4/4", tempo=80,
         genre="rock",
         about=_about("rock",
                      "The easy one: the right hand stays on five keys from C to G, and the left hand holds a power chord "
                      "or one note for each whole bar. Play it firmly, with a steady beat."),
         skills=["p.keyboard", "p.reading", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Right hand stays in one five-finger place, thumb on C, in quarters and halves.",
                  "Left hand holds a power-chord fifth (C and G) or a single F or G for a whole bar.",
                  "Harmony is C, F and G."],
         rh=_SPARK_RH, lh=_SPARK_LH),
    dict(id="night-drive", level=2, title="Night Drive", key=0, minor=True, time="4/4", tempo=96,
         genre="driving rock",
         about=_about("driving rock",
                      "The left hand rocks between a low note and the note a fifth above it in steady eighths. "
                      "The right hand plays only notes of each bar's chord: A minor, F, C, G, over and over."),
         skills=["m.minorKeys", "m.triads", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Sixteen bars in A minor; the chords go A minor, F, C, G four times.",
                  "Left hand alternates the root and its fifth in eighths.",
                  "Right hand uses only the notes of each bar's chord, with dotted rhythms in the third line."],
         rh=_DRIVE_RH, lh=_DRIVE_LH, harmony=_DRIVE_H),
    dict(id="steel-horizon", level=4, title="Steel Horizon", key=1, minor=True, time="4/4", tempo=104,
         genre="hard rock",
         about=_about("hard rock",
                      "The left hand plays a climbing riff in eighths, root to octave and back. The right hand answers with "
                      "dotted rhythms, broken chords and quick sixteenth notes. Learn the riff alone first."),
         skills=["m.minorKeys", "m.rhythm", "p.handIndependence", "p.brokenChords"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["Sixteen bars in E minor; chords E minor, C, D and A minor.",
                  "Left hand riff in eighths: root, fifth, octave, fifth, then the chord's seventh, inside one octave.",
                  "Right hand has dotted rhythms, broken chords in eighths and sixteenth pickups in the last line."],
         rh=_STEEL_RH, lh=_STEEL_LH),
         dict(id="gravel-road", level=2, title="Gravel Road", key=2, time="4/4", tempo=84,
         genre="driving rock",
         about=_about("driving rock",
                      "The left hand plays power-chord fifths and the right hand plays a short melody."),
         skills=["p.blockChords", "m.majorKeys", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Left hand holds power-chord fifths, two to a bar, in D major.",
                  "Right hand plays the melody, in quarters with one phrase of eighths.",
                  "Harmony is D, G and A, one chord to a bar."],
         rh=_GRAVEL_RH, lh=_GRAVEL_LH, harmony=_GRAVEL_H),
    dict(id="piston-row", level=2, title="Piston Row", key=2, time="4/4", tempo=108,
         genre="palm-muted rock",
         about=_about("palm-muted rock",
                      "The left hand repeats one note in steady eighths, the way a muted guitar string would, and the right hand plays the tune."),
         skills=["m.rhythm", "p.handIndependence", "m.majorKeys"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Left hand is a palm-mute pattern: eight repeated eighths on the root.",
                  "The root walks by step through D, E minor, F-sharp minor and G.",
                  "Right hand plays the melody in quarters."],
         rh=_PISTON_RH, lh=_PISTON_LH, harmony=_PISTON_H),
    dict(id="foundation-fire", level=3, title="Foundation Fire", key=0, minor=True, time="4/4", tempo=100,
         genre="heavy rock",
         about=_about("heavy rock",
                      "A pedal-tone riff: a low note stays under a moving third or fifth while the right hand plays a dotted melody."),
         skills=["p.blockChords", "m.minorKeys", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Left hand plays a pedal-tone riff in A minor: the root is in every chord, and the upper note moves between the third and the fifth.",
                  "Chords are A minor, C, D minor and E minor, moving by step.",
                  "Right hand plays a dotted-rhythm melody."],
         rh=_FIRE_RH, lh=_FIRE_LH, harmony=_FIRE_H),
    dict(id="dust-and-diesel", level=4, title="Dust and Diesel", key=0, time="12/8", tempo=92,
         genre="blues-rock",
         about=_about("blues-rock",
                      "A shuffle: the left hand rocks between a chord and its top notes, and the right hand plays a blues melody with flat sevenths."),
         skills=["m.compoundMeter", "m.rhythm", "m.seventhChords"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["Twelve-bar blues in C, in a 12/8 shuffle.",
                  "Left hand stays in close position: C, F with C at the bottom, and G with B at the bottom.",
                  "Right hand adds the flat seventh in the melody. The names above the music are the triads in the left hand."],
         rh=_DUST_RH, lh=_DUST_LH, harmony=_DUST_H),
    dict(id="ember-hymn", level=2, title="Ember Hymn", key=0, time="4/4", tempo=72,
         genre="a rock power ballad",
         about=_about("a rock power ballad",
                      "Slow broken chords under a long, singing melody."),
         skills=["p.brokenChords", "p.legato", "p.dynamics"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["A slow ballad in C major, sixteen bars.",
                  "Left hand plays a broken chord in eighths, staying inside an octave.",
                  "Right hand sings in half notes and quarters."],
         rh=_EMBER_RH, lh=_EMBER_LH, harmony=_EMBER_H),
    dict(id="iron-hooves", level=4, title="Iron Hooves", key=-1, minor=True, time="4/4", tempo=120,
         anchor="The app's own measure, not an exam list (an original piece is on none): it measures 43.6, the lowest of level 5 before it moved.",
         genre="metal",
         about=_about("metal",
                      "A gallop rhythm: the left hand plays long-short-short on one note, and the right hand plays a melody over it."),
         skills=["m.rhythm", "m.minorKeys", "p.handIndependence"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Left hand is a gallop (eighth, two sixteenths) on a single note, in D minor.",
                  "The note changes by step between D, C and B-flat, so the hand does not jump.",
                  "Right hand plays the melody in quarters and eighths."],
         rh=_HOOF_RH, lh=_HOOF_LH, harmony=_HOOF_H),
    dict(id="cold-iron-signal", level=3, title="Cold Iron Signal", key=-1, minor=True, time="4/4", tempo=88,
         genre="metal",
         about=_about("metal",
                      "Begin softly with a picked-sounding pattern. At bar 9, bring out the low riff. "
                      "Learn the riff with the left hand, then add the upper melody."),
         skills=["p.brokenChords", "p.handIndependence", "p.dynamics", "m.minorKeys", "m.rhythm"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["The opening uses picked eighth notes beneath a slow melody in D minor.",
                  "From bar 9 the left hand alternates repeated low notes and fifths.",
                  "The melody narrows back to D over a final low fifth."],
         rh="""A4:h F4:q E4 | D4:q F4 A4 Bb4 | Bb4:h G4:q D4 | E4:h C#4:q E4 |
               A4:q F4 E4 F4 | D4:h F4:q A4 | G4:q Bb4 A4 G4 | E4:h C#4:h |
               D4:q F4:e G4 A4:q F4 | Bb4:h F4:q D4 | G4:q E4:e F4 G4:q E4 | F4:q E4 D4:h |
               D4:q A4:e G4 F4:q D4 | F4:q Bb4:e A4 F4:q D4 | E4:q G4 E4 C#4 | D4:w""",
         lh=f"{_SIGNAL_INTRO_LH} | {_SIGNAL_INTRO_LH} | {_SIGNAL_HEAVY_LH}"),
    dict(id="uneven-ground", level=5, title="Uneven Ground", key=2, minor=True, time="7/8", tempo=126,
         anchor="The app's own measure, not an exam list (an original piece is on none): it measures 55.3, the lowest of level 6 before it moved.",
         hint_level=6,   # its hand lines stay as they were at that level
         genre="progressive rock",
         about=_about("progressive rock",
                      "It is in seven-eight time. The left hand keeps an uneven riff going, and the second half of the right hand answers in sixteenths."),
         skills=["m.rhythm", "m.minorKeys", "p.handIndependence"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "shaped"},
         changes=["Seven-eight time, grouped as two quarters plus three eighths, in B minor.",
                  "The first half is a riff under a melody. The second half plays each bar's chord in sixteenths, and the last bar ends on an octave in the left hand.",
                  "Chords change by a step or a third: B minor, A, G, D and E minor."],
         rh=_UNEVEN_RH, lh=_UNEVEN_LH, harmony=_UNEVEN_H),
    dict(id="neon-pinwheel-boogie", level=3, title="Neon Pinwheel Boogie", key=1, time="4/4", tempo=100,
         genre="rock-and-roll boogie",
         about=_about("rock-and-roll boogie",
                      "A twelve-bar blues: the left hand plays a boogie pattern, climbing and falling over a repeated low root, "
                      "and the right hand plays a bright tune."),
         skills=["m.rhythm", "p.handIndependence", "p.blockChords"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Twelve-bar blues in G: G, C and D, one chord to a bar.",
                  "Left hand plays a boogie pattern in straight eighths: a repeated low root under a note that moves fifth, sixth, flat seventh, sixth.",
                  "The left-hand shapes are not plain chords, so no chord names are shown.",
                  "Right hand plays the tune in quarters and eighths and ends on a G chord."],
         rh=_NEON_RH, lh=_NEON_LH),
    dict(id="tidewater-lantern", level=2, title="Tidewater Lantern", key=1, minor=True, time="4/4", tempo=66,
         genre="a power-chord ballad",
         about=_about("a power-chord ballad",
                      "The left hand holds open fifths, the power chords of rock guitar, while the right hand sings a slow melody. "
                      "Let each chord ring for its full length."),
         skills=["p.blockChords", "p.legato", "m.minorKeys"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["A slow ballad in E minor, sixteen bars.",
                  "Left hand plays power chords (a root and its fifth) in half notes, and a fifth with the octave at the end.",
                  "The right hand adds the thirds, so the chord names come from both hands.",
                  "Chords are E minor, C, G, D, A minor and B. The right hand plays the melody in half notes and quarters."],
         rh=_TIDE_RH, lh=_TIDE_LH),
    dict(id="cypress-porch-shuffle", level=3, title="Cypress Porch Shuffle", key=3, time="12/8", tempo=84,
         genre="Southern rock",
         about=_about("Southern rock",
                      "A shuffle in twelve-eight: each beat is a long note and a short one. The left hand plays a low root and then "
                      "two notes of the chord, and the right hand plays a tune with the flat seventh, G natural."),
         skills=["m.compoundMeter", "m.rhythm", "p.handIndependence"],
         intent={"melody": "right", "touch": "mixed", "dynamics": "even"},
         changes=["Sixteen bars in A major, in a 12/8 shuffle.",
                  "Chords are A, G, D and E. The move from A down to G is typical of the style.",
                  "Left hand plays a long-short shuffle pattern: the root, then two notes of the chord together (the fifth and octave on E)."],
         rh=_CYPRESS_RH, lh=_CYPRESS_LH),
    dict(id="rusted-weathervane-blues", level=3, title="Rusted Weathervane Blues", key=0, minor=True, time="4/4", tempo=66,
         genre="a slow minor blues",
         about=_about("a slow minor blues",
                      "The left hand walks up each chord in quarter notes, and the right hand answers with short phrases between "
                      "rests. Count the rests: they are part of the tune."),
         skills=["m.minorKeys", "m.rhythm", "p.brokenChords"],
         intent={"melody": "right", "touch": "legato", "dynamics": "shaped"},
         changes=["Twelve-bar blues in A minor: A minor, D minor and E, written in straight eighths.",
                  "Left hand walks up each chord in quarter notes and ends on an open fifth.",
                  "Right hand plays short phrases from the A minor scale with the blues E flat added, with rests between them, and runs of eighths near the end."],
         rh=_WEATHER_RH, lh=_WEATHER_LH),
]


if __name__ == "__main__":
    found = validate()
    if found:
        print("\n".join(found))
        raise SystemExit(1)
    print(f"{len(PIECES)} pieces ok")
