"""Drafts a suggested fingering for the single notes of a hand, for the bundled songs.

Output is a suggestion for a teacher to check, not a verified fingering. Chords and rests are left as written
(the notation has no fingering for chords). Each single-note attack gets a suffix "/n" with n = 1...5.

Cost model (lower is better), per step from one note to the next:
- Same pitch: repeating the same finger costs little, a different finger costs nothing.
- Different pitch: the finger should move in the same direction as the pitch (thumb-under and crossing are allowed
  at a small extra cost).
- Stretch: the wider the interval for the finger distance, the more it costs. A comfortable interval is about
  2 semitones per finger step plus one (for example, 3 semitones for fingers 1 and 2, 5 for 1 and 3).
- Thumb on a black key costs a little, because it is harder to play.
"""
import re

TOKEN = re.compile(r"\[[^\]]*\][^\s]*|[^\s]+")
SINGLE = re.compile(r"^([A-G][#b]?\d)(:[^~/]+)?(~)?$")
LETTER = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi_of(name):
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in "#b":
        acc += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    octave = int(rest)
    return (octave + 1) * 12 + LETTER[letter] + acc


def is_black(midi):
    return midi % 12 in (1, 3, 6, 8, 10)


def transition(prev, cur, hand_dir):
    (f, x), (g, y) = prev, cur
    iv = y - x
    k = (g - f) * hand_dir          # finger movement in the direction of the hand
    if iv == 0:
        return 0.3 if g == f else 0.0      # a repeated note is played with a different finger
    cost = 0.0
    if k == 0:
        cost += 2.0                 # same finger for a different pitch
    elif (iv > 0) != (k > 0):
        if g == 1 and f >= 4:
            cost += 2.0             # thumb under after the fourth or fifth finger: the least usual choice
        elif f == 1 or g == 1:
            cost += 1.5             # thumb under after the third finger, or the thumb crossing: standard
        else:
            cost += 3.0
    ideal = 2 * abs(g - f) + 1 if g != f else 1
    span = abs(iv)
    if span > ideal:
        cost += (span - ideal) * 1.0
    elif g != f and span < ideal - 5:
        cost += 0.3 * (ideal - 5 - span)
    if g != f and span <= 2 and abs(g - f) >= 2:
        cost += 0.7                 # a step between neighbouring keys uses neighbouring fingers
    return cost


def draft_sequence(notes, hand_dir):
    """notes: list of midi numbers. Returns a list of fingers 1...5, one per note (Viterbi)."""
    if not notes:
        return []
    fingers = range(1, 6)
    best = {f: (0.0 + (0.5 if (f == 1 and is_black(notes[0])) else 0.0), None) for f in fingers}
    history = []
    for i in range(1, len(notes)):
        new = {}
        for g in fingers:
            cand = []
            for f in fingers:
                prev_cost, _ = best[f]
                step = transition((f, notes[i - 1]), (g, notes[i]), hand_dir)
                black = 0.5 if (g == 1 and is_black(notes[i])) else 0.0
                cand.append((prev_cost + step + black, f))
            c, f = min(cand)
            new[g] = (c, f)
        history.append({g: new[g][1] for g in fingers})
        best = new
    last = min(fingers, key=lambda f: best[f][0])
    path = [last]
    for back in reversed(history):
        path.append(back[path[-1]])
    return list(reversed(path))


def draft(source, hand_dir):
    """Returns the source string with suggested fingers added to single-note attacks of one hand."""
    tokens = TOKEN.findall(source)
    attacks = []                     # (index in tokens, midi)
    prev = None                      # (midi, tied) of the previous single note
    for i, tok in enumerate(tokens):
        if "|" in tok or tok.startswith("["):
            prev = None
            continue
        m = SINGLE.match(tok)
        if not m:
            prev = None              # rest or other token
            continue
        midi = midi_of(m.group(1))
        continuation = prev is not None and prev[0] == midi and prev[1]
        if not continuation:
            attacks.append((i, midi))
        prev = (midi, bool(m.group(3)))
    fingers = draft_sequence([m for _, m in attacks], hand_dir)
    out = list(tokens)
    for (i, _), f in zip(attacks, fingers):
        out[i] = f"{tokens[i]}/{f}"
    return " ".join(out)
