"""Drafts a suggested fingering for the single notes of a hand.

Output is a suggestion for a musician to check, not a verified fingering. Chords are left as written (the app suggests
chord fingers itself, in PracticeEngine/HandGuide.swift). For the hand-written songs, each single-note attack gets a
suffix "/n" with n = 1...5. For a MusicXML file from the converter, the same choice is written as a fingering mark.

The cost model is the ergonomic model of Parncutt, Sloboda, Clarke, Raekallio and Desain (1997), "An Ergonomic Model of
Keyboard Fingering for Melodic Fragments", Music Perception 14(4): its span table (Table A below) and its twelve rules.
The search is a dynamic program over pairs of fingers, so the rules that look at three notes in a row are exact.
On top of the paper, the app's level policy (docs/FINGERING.md):
- Levels 1-3: one finger on a repeated note, the thumb on white keys, few thumb crossings, and a hand move goes on a
  long note, after a rest or at a real leap. The weak-finger and black-key rules count for more.
- Level 4 and up: the paper's weights, and a long finger may cross a shorter one on a step.
- Two different notes in a row never get the same finger, unless the hand has time to move (a rest or a long note
  before), or the leap is too wide for any two fingers.
- A note struck together with other notes of the same hand, in any voice, is part of a chord: the line knows what each
  finger would do to that chord (chord_extra), so two voices never ask one hand for a shape it cannot make.
"""
import functools
import itertools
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


# Table A of Parncutt et al. (1997), right hand, in semitones: (MinPrac, MinComf, MinRel, MaxRel, MaxComf, MaxPrac)
# for the interval from the lower-numbered finger's note to the higher-numbered finger's note. Positive is upwards in the
# right hand. The left hand is the mirror image. A negative interval with the thumb is the thumb passing under (or a
# finger crossing over it). MinPrac and MaxPrac are the limits of the possible; the rest are where costs start.
SPANS = {
    (1, 2): (-5, -3, 1, 5, 8, 10),
    (1, 3): (-4, -2, 3, 7, 10, 12),
    (1, 4): (-3, -1, 5, 9, 12, 14),
    (1, 5): (-1, 1, 7, 10, 13, 15),
    (2, 3): (1, 1, 1, 2, 3, 5),
    (2, 4): (1, 1, 3, 4, 5, 7),
    (2, 5): (2, 2, 5, 6, 8, 10),
    (3, 4): (1, 1, 1, 2, 2, 4),
    (3, 5): (1, 1, 3, 4, 5, 7),
    (4, 5): (1, 1, 1, 2, 3, 5),
}
MIN_PRAC, MIN_COMF, MIN_REL, MAX_REL, MAX_COMF, MAX_PRAC = range(6)

# Added to a chord fingering the drawn hand could not hold, so that the page and the drawn hand agree
# (FingeringRules.outsideTheHand in the app, which this must equal).
OUTSIDE_THE_HAND = 5.5

# How much worse than its best fingering a chord may be made for the sake of the line one of its notes belongs to.
# Up to this a line keeps the fingers it would have alone.
CHORD_SLACK = 2.5
# Added for each note of a line that gets another finger than it has when the line is fingered alone: a chord changes the
# line no more than it has to, and only near it (within NEAR_A_CHORD of the line's notes; further off it costs
# FAR_FROM_A_CHORD).
KEEP_THE_LINE = 1.0
NEAR_A_CHORD = 5
FAR_FROM_A_CHORD = 50.0
# Added when a note struck with a chord gets another finger than the hand's other voice gives the same key next to it
# (within two moments): the hand is already on that key.
SAME_KEY_NEARBY = 3.0
# What a finger costs that does not go with one on a key another voice of the hand still holds (clash; times 1 when the
# two are only too wide apart, IMPOSSIBLE when no hand can have them at once).
HELD_FINGER = 16.0
# The cost of a finger that leaves the rest of the chord no fingering at all. Less than a hard rule.
NO_CHORD = 400.0

# Rough finger lengths, for crossings: only a longer finger crosses over a shorter one (3 over 4, 4 over 5, 3 over 2),
# never 5 over 4 or 2 over 3. The thumb passing under is rule 12.
LENGTH = {1: 0, 2: 2, 3: 3, 4: 2, 5: 1}

# The cost of breaking a hard rule. The search uses it only when nothing else fits (an owner's override, say).
FORBIDDEN = 1000.0

# A gap value: between two notes the hand left this line to play a chord above a bass note (a waltz or stride bass), or,
# in a line fingered together with the hand's other voices, struck other keys after the first was over (_Line).
# The two notes are then not played from one hand position, so no pair or three-note rule links them.
RESET = "reset"


def span_of(fa, pa, fb, pb, hand_dir):
    """The pair (lower finger, higher finger) and the interval between their notes, as the table measures it."""
    if fa > fb:
        fa, pa, fb, pb = fb, pb, fa, pa
    return (fa, fb), (pb - pa) * hand_dir


class Policy:
    """Rule weights for one level. The paper's weights are 1; the beginner levels lean on the habits that are hardest
    to unlearn later (the guide's Part 5)."""

    def __init__(self, level, bass=(), chords=None):
        beginner = level <= 3
        # What each finger costs the chord a note of this line is struck with: {note index: {finger: cost}} (chord_extra).
        self.chords = chords or {}
        # Notes of this line that are a bass note under a chord the same hand plays next (see bass_under_chords).
        self.bass = frozenset(bass)
        self.level = level
        # In a five-finger position every finger has its own key, so for a beginner the weak-finger rules count for
        # less than staying in place: C-D-E-F-G is 1-2-3-4-5, as in every method book.
        self.weak = 0.5 if beginner else 1.0               # rules 6 and 7
        self.three_four = 0.5 if beginner else 1.0         # rules 8 and 9
        self.black = 3.0 if beginner else 1.0              # rules 10 and 11
        self.passing = 2.0 if level <= 2 else 1.5 if beginner else 1.0   # rule 12, and how often the thumb crosses
        self.repeat_change = FORBIDDEN if beginner else 1.5   # a different finger on a repeated note
        self.move_in_run = 2.0 if beginner else 1.0        # a position change in the middle of a run of short notes
        self.long_crossing = level >= 4                    # 3 over 2, 4 over 3 and the like, on a step
        self.beginner = beginner
        self.stretch = 2.0 if beginner else 1.0            # rule 1

    def frame_cost(self, moved, gap):
        """Leaving the five-finger position the hand is in, by `moved` white keys."""
        if not moved:
            return 0.0
        if self.beginner:
            cost = 1.5 * min(moved, 2)
        else:
            cost = 0.25 if moved == 1 else 1.0             # one white key is a small reach, as in a broken chord
        return cost * (0.3 if gap else 1.0)


WHITE_IN_OCTAVE = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]


def _centre(midi):
    """The centre of a key in white keys, as HandShape.centre(of:) in the app."""
    return _white_index(midi) + (1.0 if is_black(midi) else 0.5)


def _outside(keys, fingers):
    """How far these keys are outside what the drawn hand holds (HandShape.holds in the app), 0 to 1: it holds up to
    three white keys between thumb and index finger and two between the other neighbours, and needs at least half a key
    for each finger. Thumb and index finger, the pair that opens furthest, count three quarters while they are less than a
    white key past it."""
    worst = 0.0
    for (a, fa), (b, fb) in itertools.combinations(list(zip(keys, fingers)), 2):
        gap = abs(_centre(b) - _centre(a))
        steps = fb - fa
        over = gap - 2.0 * steps - (1.0 if fa == 1 else 0.0)
        if gap < 0.5 * steps - 0.01 or over > 0:
            worst = max(worst, 0.75 if (fa, fb) == (1, 2) and 0 < over < 1 else 1.0)
    return worst


def chord_cost(keys, fingers, hand_dir, rolled=False):
    """The cost of notes struck together, thumb side first: FingeringRules.cost in the app, the same span table between
    every pair. None when a pair is out of reach. rolled: the hand opens along the chord, so only neighbours count."""
    total = 0.0
    for i, j in itertools.combinations(range(len(keys)), 2):
        if rolled and j > i + 1:
            continue
        lo_prac, _, lo_rel, hi_rel, hi_comf, hi_prac = SPANS[(fingers[i], fingers[j])]
        iv = (keys[j] - keys[i]) * hand_dir
        if iv < lo_prac or iv > hi_prac:
            return None
        total += 2.0 * max(0, iv - hi_comf)
        if j == i + 1:
            per = 1.0 if fingers[i] == 1 else 2.0
            total += per * max(0, lo_rel - iv) + per * max(0, iv - hi_rel)
            total += 0.5 * abs(abs(_centre(keys[j]) - _centre(keys[i])) - (fingers[j] - fingers[i]))
    for key, finger in zip(keys, fingers):
        total += {4: 1.0, 1: 1.0 * is_black(key), 5: 0.5 * is_black(key)}.get(finger, 0.0)
    return total + (0.0 if rolled else OUTSIDE_THE_HAND * _outside(keys, fingers))


def chord_options(keys, hand_dir, given=None, in_reach=False):
    """Every fingering of a chord that is in reach and keeps the fingers `given` ({key: finger}), cheapest first, as
    (cost, {key: finger}); for a chord wider than the hand, the fingerings that reach from each key to the next, as the
    hand opens when it rolls the chord (FingeringRules.options in the app; none of those with `in_reach`)."""
    ordered = sorted(set(keys), reverse=hand_dir == -1)
    for rolled in (False,) if in_reach else (False, True):
        out = []
        for fingers in itertools.combinations(range(1, 6), len(ordered)):
            by_key = dict(zip(ordered, fingers))
            if any(by_key.get(k) != f for k, f in (given or {}).items()):
                continue
            cost = chord_cost(ordered, fingers, hand_dir, rolled)
            if cost is not None:
                out.append((cost, by_key))
        if out:
            return sorted(out, key=lambda o: o[0])
    return []


def chord_extra(keys, key, hand_dir, given=None):
    """What each finger on `key` costs the chord it is struck with, for the line `key` belongs to: how much worse the
    whole chord gets than its best fingering, past CHORD_SLACK. `given`: fingers the hand's other voices already have.
    In a chord beyond one hand only the key on the little finger's side is sure: finger 5."""
    options = chord_options(keys, hand_dir, given) or chord_options(keys, hand_dir)
    if not options:
        outer = key == (max(keys) if hand_dir == 1 else min(keys))
        return {f: NO_CHORD if f != 5 else 0.0 for f in range(1, 6)} if outer else {}
    best = options[0][0]
    out = {}
    for finger in range(1, 6):
        cost = next((c for c, by_key in options if by_key[key] == finger), None)
        out[finger] = NO_CHORD if cost is None else max(0.0, cost - best - CHORD_SLACK)
    return out


# How bad two fingers are that no hand can have at once: crossed, or one finger on two keys. Too wide apart is 1.
IMPOSSIBLE = 2.0
# The same for a key the hand has already let go of (the pedal holds it on).
OUT_OF_ORDER = 0.5


def held_clash(finger, key, other, other_key, hand_dir):
    """How badly these two fingers go together on two keys held at once: 0 when one hand can have them, in order and within
    practical reach; 1 when they are in order but too wide apart (the pedal can hold one on); IMPOSSIBLE when they are
    crossed, or the same finger. A finger passes beyond the thumb in a run, not while the thumb's key is held."""
    if finger == other:
        return IMPOSSIBLE
    lo, hi = sorted([(finger, key), (other, other_key)])
    span, between = SPANS[(lo[0], hi[0])], (hi[1] - lo[1]) * hand_dir
    return IMPOSSIBLE if between < max(1, span[MIN_PRAC]) else 1.0 if between > span[MAX_PRAC] else 0.0


def clash(note, finger, other, other_finger, hand_dir):
    """`held_clash` for two notes of one hand ({"midi", "on", "end": when the hand lets go of it, "written": when the page
    does, "rolled": it is in a rolled chord too wide to hold}). Struck together is a chord, which chord_extra judges: 0
    here. A key the hand has let go of is no longer in reach of anything; that the hand moves on in the order of its
    fingers is then only better, and a must inside a rolled chord."""
    first, second = (note, other) if note["on"] < other["on"] else (other, note)
    if note["midi"] == other["midi"] or first["on"] == second["on"] or second["on"] >= first["written"]:
        return 0.0
    bad = held_clash(finger, note["midi"], other_finger, other["midi"], hand_dir)
    if second["on"] < first["end"] or bad < IMPOSSIBLE:
        return bad if second["on"] < first["end"] else 0.0
    return IMPOSSIBLE if second["on"] <= first.get("rolled", first["on"]) else OUT_OF_ORDER


def beside_chords(note, chords, hand_dir):
    """What the chords of the hand's other voices cost each finger on `note`: {finger: cost}. A chord that sounds with it,
    held when it is struck or struck while it is held (`chords`: (start, end, voice, keys)), needs fingers of its own
    beside this one, in order. The app gives chords their fingers, so all that counts is that there are some."""
    out = dict.fromkeys(range(1, 6), 0.0)
    for on, end, voice, keys in chords:
        if voice != note["voice"] and (on < note["on"] < end or note["on"] < on < note["end"]):
            options = chord_options(keys | {note["midi"]}, hand_dir, in_reach=True)
            for f in set(out) - {by_key[note["midi"]] for _, by_key in options} if options else ():
                out[f] += IMPOSSIBLE
    return out


def _white_index(midi):
    return (midi // 12) * 7 + WHITE_IN_OCTAVE[midi % 12]


def _frame(midi, finger, hand_dir):
    """Lowest white key of the five-finger position this finger implies. Right hand: the thumb is the bottom."""
    white = _white_index(midi)
    if hand_dir == 1:
        return white - (finger - 1)
    return white - (5 - finger)


def _pair_cost(fa, pa, fb, pb, hand_dir, policy, gap):
    """Cost of two consecutive notes: rules 1, 2, 3, 8, 9 and 12, plus the app's same-finger and leap rules."""
    if gap == RESET:
        return 0.0
    if fa == fb:
        if pa == pb:
            return 0.0
        # The same finger on two different notes breaks the line: only for a leap, when the hand has time to move.
        moved = abs(_frame(pa, fa, hand_dir) - _frame(pb, fb, hand_dir))
        return (6.0 if gap and abs(pb - pa) > 2 else FORBIDDEN) + policy.frame_cost(moved, True) + 0.3 * moved
    if pa == pb:
        return policy.repeat_change
    pair, iv = span_of(fa, pa, fb, pb, hand_dir)
    lo_prac, lo_comf, lo_rel, hi_rel, hi_comf, hi_prac = SPANS[pair]
    thumb = pair[0] == 1
    # The app's five-finger rule: moving the hand's place costs, a lot for a beginner, much less on a long note or
    # after a rest. One white key is a small reach (a hand opening for a broken chord), not a new place.
    # A real leap (a fourth or more) is also a good moment to move.
    cost = policy.frame_cost(abs(_frame(pa, fa, hand_dir) - _frame(pb, fb, hand_dir)), gap or abs(pb - pa) >= 5)
    # A leap of a fifth or more: the whole hand can move there, easily after a rest or a long note. Then the span
    # between the two fingers does not matter, but the hand travels no further than it must: leaping down to a bass
    # note, the left hand lands on finger 5, not the thumb, unless the notes after it need the thumb there.
    moved = abs(_frame(pa, fa, hand_dir) - _frame(pb, fb, hand_dir))
    leap = cost + (4.0 if gap else 7.0 * policy.move_in_run) + 0.3 * moved if abs(pb - pa) >= 7 else None
    if iv < lo_prac or iv > hi_prac:
        if not thumb and abs(pb - pa) <= 2 and iv < 0 and policy.long_crossing and LENGTH[fb] > LENGTH[fa]:
            return cost + 5.0                              # a long finger crossing over a shorter one on a step
        return FORBIDDEN if leap is None else leap         # outside the hand on a small interval: never needed
    # Rule 1, Stretch. A beginner takes a hand move rather than a stretch.
    cost += policy.stretch * (2.0 * max(0, iv - hi_comf) + 2.0 * max(0, lo_comf - iv))
    # Rules 2 and 3, Small-Span and Large-Span.
    per = 1.0 if thumb else 2.0
    cost += per * max(0, lo_rel - iv) + per * max(0, iv - hi_rel)
    # Rule 8, Three-to-Four: 3 followed by 4.
    if fa == 3 and fb == 4:
        cost += 1.0 * policy.three_four
    # Rule 9, Four-on-Black: 3 on a white key and 4 on a black key, next to each other.
    if {fa, fb} == {3, 4}:
        p3, p4 = (pa, pb) if fa == 3 else (pb, pa)
        if not is_black(p3) and is_black(p4):
            cost += 1.0 * policy.three_four
    # Rule 12, Thumb-Passing: the thumb and a finger cross.
    if thumb and iv < 0:
        p_thumb, p_finger = (pa, pb) if fa == 1 else (pb, pa)
        if is_black(p_thumb) == is_black(p_finger):
            cost += 1.0 * policy.passing
        elif is_black(p_thumb):
            cost += 3.0 * policy.passing
        cost += 1.0 * (policy.passing - 1.0)               # the beginner levels cross less often
    return cost if leap is None else min(cost, leap)


def _unary_cost(i, finger, notes, policy):
    """Rules 6, 10 and 11: the finger on its own key."""
    p = notes[i]
    cost = policy.chords.get(i, {}).get(finger, 0.0)      # the chord it is struck with
    if finger in (4, 5):
        cost += 1.0 * policy.weak                          # rule 6, Weak-Finger
    prev_white = i > 0 and not is_black(notes[i - 1])
    next_white = i + 1 < len(notes) and not is_black(notes[i + 1])
    if is_black(p) and finger == 1:                        # rule 10, Thumb-on-Black
        cost += (1.0 + 2.0 * prev_white + 2.0 * next_white) * policy.black
        if policy.beginner:
            cost += FORBIDDEN                              # levels 1-3: the thumb stays on white keys
    if is_black(p) and finger == 5:                        # rule 11, Five-on-Black
        cost += (2.0 * prev_white + 2.0 * next_white) * policy.black
    if i in policy.bass:
        # The app's bass rule: a left-hand bass note with a chord above it next takes the little finger, so the hand
        # moves in toward the chord (waltz and stride basses), not the thumb with the hand stretched out beyond it.
        cost += 1.0 * (5 - finger)
    return cost


def _triple_cost(f1, f2, f3, p1, p2, p3, hand_dir, policy, gap):
    """Rules 4, 5 and 7, over three notes in a row."""
    if gap == RESET:
        return 0.0
    cost = 0.0
    if {f1, f2, f3} == {3, 4, 5}:
        cost += 1.0 * policy.weak                          # rule 7, Three-Four-Five
    if f1 == f3:
        if p1 == p3:
            return cost
        change, size, full = True, abs(p3 - p1), False
    else:
        pair, iv = span_of(f1, p1, f3, p3, hand_dir)
        lo_prac, lo_comf, _, _, hi_comf, hi_prac = SPANS[pair]
        change = iv < lo_comf or iv > hi_comf
        size = (lo_comf - iv) if iv < lo_comf else (iv - hi_comf) if iv > hi_comf else 0
        full = f2 == 1 and min(p1, p3) < p2 < max(p1, p3) and (iv < lo_prac or iv > hi_prac)
    if change:
        # Rule 4, Position-Change-Count (2 for a full change, 1 for a half), and rule 5, Position-Change-Size.
        weight = 0.5 if gap else policy.move_in_run
        cost += weight * ((2.0 if full else 1.0) + size)
    return cost


def _move_moment(notes, gaps, i):
    """Whether the three notes ending at i give the hand a good moment to move: a rest or a long note, or a real leap
    (a fourth or more)."""
    if RESET in (gaps[i - 1], gaps[i]):
        return RESET
    return gaps[i - 1] or gaps[i] or abs(notes[i] - notes[i - 1]) >= 5 or abs(notes[i - 1] - notes[i - 2]) >= 5


def with_resets(gaps, bass):
    """The gaps, with RESET after each bass note under a chord: the hand went up to the chord before the next note."""
    return [RESET if g and (i - 1) in bass else g for i, g in enumerate(gaps)]


def draft_sequence(notes, hand_dir, level=3, gaps=None, bass=(), chords=None):
    """notes: list of midi numbers, one hand's line. gaps[i] is True when the hand has time to move before note i
    (a rest, a chord or a long note before it). bass: indexes of bass notes under a chord (bass_under_chords).
    chords: what each finger costs the chord a note is struck with (chord_extra), by note index.
    Returns a list of fingers 1...5, one per note."""
    n = len(notes)
    if n == 0:
        return []
    policy = Policy(level, bass, chords)
    gaps = with_resets(gaps or [False] * n, policy.bass)
    fingers = range(1, 6)
    unary = [[cost + policy.chords.get(i, {}).get(f, 0.0) for f, cost in enumerate(alone)]
             for i, alone in enumerate(_tables(tuple(notes), hand_dir, level, tuple(gaps), policy.bass)[0])]
    if n == 1:
        return [min(fingers, key=lambda f: (unary[0][f], abs(f - 3)))]
    return _same_notes_same_fingers(_optimal_sequence(notes, hand_dir, policy, gaps, unary), notes, hand_dir, policy, gaps)


@functools.lru_cache(maxsize=32)
def _tables(notes, hand_dir, level, gaps, bass):
    """What the rules say about a line whatever its chords cost, so that fingering it again is quick: by note, each finger
    alone; each finger after another ([before][finger]); each finger after two others ([first][second][finger])."""
    policy, n, fingers = Policy(level, bass), len(notes), range(6)
    unary = [[_unary_cost(i, f, notes, policy) for f in fingers] for i in range(n)]
    pairs = [None] + [[[_pair_cost(a, notes[i - 1], b, notes[i], hand_dir, policy, gaps[i]) if a and b else 0.0
                        for b in fingers] for a in fingers] for i in range(1, n)]
    triples = [None, None]
    for i in range(2, n):
        moment = _move_moment(notes, gaps, i)
        triples.append([[[_triple_cost(a, b, c, notes[i - 2], notes[i - 1], notes[i], hand_dir, policy, moment)
                          if a and b and c else 0.0 for c in fingers] for b in fingers] for a in fingers])
    return unary, pairs, triples


def _optimal_sequence(notes, hand_dir, policy, gaps, unary):
    """The cheapest fingering by the model, exactly: a dynamic program whose state is the fingers on the last two notes,
    so the three-note rules (4, 5 and 7) are scored exactly, as in the paper's own network (its Figure 6).
    tools/test_draft_fingerings.py checks it against trying every fingering."""
    n = len(notes)
    fingers = range(1, 6)
    _, pairs, triples = _tables(tuple(notes), hand_dir, policy.level, tuple(gaps), policy.bass)
    # State: the fingers on notes i-1 and i. A light preference for the middle of the hand on the first note.
    best = [[0.0] * 6 for _ in range(6)]
    for a in fingers:
        for b in fingers:
            best[a][b] = unary[0][a] + 0.1 * abs(a - 3) + unary[1][b] + pairs[1][a][b]
    history = []
    for i in range(2, n):
        new, back = [[0.0] * 6 for _ in range(6)], [[0] * 6 for _ in range(6)]
        alone, pair, triple = unary[i], pairs[i], triples[i]
        for b in fingers:
            before = [(a, best[a][b], triple[a][b]) for a in fingers]
            for c in fingers:
                value, choice = min([(cost + three[c], a) for a, cost, three in before])
                new[b][c] = value + alone[c] + pair[b][c]
                back[b][c] = choice
        history.append(back)
        best = new
    _, a, b = min((best[a][b], a, b) for a in fingers for b in fingers)
    path = [b, a]
    for back in reversed(history):
        path.append(back[path[-1]][path[-2]])
    return list(reversed(path))


def _local_cost(fingers, notes, hand_dir, policy, gaps, lo, hi):
    """The model's cost of the notes lo..hi-1, with the pairs and triples that end inside that range."""
    cost = sum(_unary_cost(i, fingers[i], notes, policy) for i in range(lo, hi))
    for i in range(max(lo, 1), hi):
        cost += _pair_cost(fingers[i - 1], notes[i - 1], fingers[i], notes[i], hand_dir, policy, gaps[i])
    for i in range(max(lo, 2), hi):
        cost += _triple_cost(fingers[i - 2], fingers[i - 1], fingers[i], notes[i - 2], notes[i - 1], notes[i],
                             hand_dir, policy, _move_moment(notes, gaps, i))
    return cost


# How much worse a copied fingering may be than the best one, per note copied, for the sake of playing the same notes
# the same way (and at most CONSISTENCY_CAP for one passage).
CONSISTENCY_PER_NOTE = 0.75
CONSISTENCY_CAP = 8.0


def _same_notes_same_fingers(fingers, notes, hand_dir, policy, gaps):
    """The guide's consistency rule: notes that repeat get the fingers they had the first time.

    Two cases: a short cell repeated straight away (a broken chord played four times), and a longer passage (six notes
    or more) that comes back later. The copy is kept only when it stays playable and costs little more than the best.
    """
    out = list(fingers)
    n = len(notes)

    def copied(src, dst, length):
        """The extra cost of giving the notes at dst the fingers of the notes at src, or None if it does not fit."""
        candidate = out[:dst] + out[src:src + length] + out[dst + length:]
        lo, hi = max(0, dst - 2), min(n, dst + length + 2)
        new = _local_cost(candidate, notes, hand_dir, policy, gaps, lo, hi)
        if new >= FORBIDDEN:
            return None
        return new - _local_cost(out, notes, hand_dir, policy, gaps, lo, hi), candidate

    def try_copy(src, dst, length):
        """Makes two statements of the same notes match: the later takes the earlier's fingers, or the other way
        round when that is cheaper."""
        if out[src:src + length] == out[dst:dst + length]:
            return
        allowance = min(CONSISTENCY_CAP, CONSISTENCY_PER_NOTE * length)
        options = [o for o in (copied(src, dst, length), copied(dst, src, length)) if o is not None]
        if options:
            extra, candidate = min(options, key=lambda o: o[0])
            if extra <= allowance:
                out[:] = candidate

    # Short cells repeated straight away.
    for period in (2, 3, 4):
        i = 0
        while i + 2 * period <= n:
            group = notes[i:i + period]
            if notes[i + period:i + 2 * period] != group:
                i += 1
                continue
            j = i + period
            while j + period <= n and notes[j:j + period] == group:
                try_copy(i, j, period)
                j += period
            i = j
    # Longer passages that come back.
    seen = {}
    i = 0
    while i + 6 <= n:
        key = tuple(notes[i:i + 6])
        first = seen.get(key)
        if first is None or first + 6 > i:
            seen.setdefault(key, i)
            i += 1
            continue
        length = 6
        while i + length < n and first + length < i and notes[first + length] == notes[i + length]:
            length += 1
        try_copy(first, i, length)
        i += length
    return out


def replace_fingers(source, by_index):
    """Replaces the drafted finger at some single-note attack indexes. `by_index` maps an index to 1...5."""
    if not by_index:
        return source
    tokens = TOKEN.findall(source)
    attacks = []
    prev = None
    fingered = re.compile(r"^([A-G][#b]?\d)(:[^~/]+)?(~)?(?:/[1-5])?$")
    for i, tok in enumerate(tokens):
        if "|" in tok:
            continue                 # a tie carries over the bar line
        if tok.startswith("["):
            prev = None
            continue
        m = fingered.match(tok)
        if not m:
            prev = None
            continue
        midi = midi_of(m.group(1))
        continuation = prev is not None and prev[0] == midi and prev[1]
        if not continuation:
            attacks.append(i)
        prev = (midi, bool(m.group(3)))
    missing = [n for n in by_index if n < 0 or n >= len(attacks)]
    if missing:
        raise SystemExit(f"finger override has no such note: {sorted(missing)} (this hand has {len(attacks)} single notes)")
    out = list(tokens)
    for n, i in enumerate(attacks):
        if n not in by_index:
            continue
        base = re.sub(r"/[1-5]$", "", tokens[i])
        out[i] = f"{base}/{int(by_index[n])}"
    return " ".join(out)


LENGTHS = {"w": 4.0, "h": 2.0, "q": 1.0, "e": 0.5, "s": 0.25}


def _length(code):
    """Quarter notes in a duration code such as "q", "h.", "et" (a triplet eighth)."""
    value = LENGTHS.get(code[:1], 1.0)
    if "." in code:
        value *= 1.5
    if "t" in code[1:]:
        value *= 2.0 / 3.0
    return value


def gaps_for(lengths, breaks):
    """Where the hand has time to move: after a rest or a chord (`breaks`), or after a note that is long for this line."""
    ordered = sorted(lengths)
    median = ordered[len(ordered) // 2] if ordered else 1.0
    out = []
    for i in range(len(lengths)):
        long_before = i > 0 and lengths[i - 1] >= 1.5 * median and lengths[i - 1] > lengths[i] * 0.99
        out.append(i > 0 and (breaks[i] or long_before))
    return out


def bass_under_chords(line, attacks_by_onset):
    """Indexes of the notes in `line` (a left hand's single notes, as (onset, midi), in order) that are a bass note
    under a chord: the next thing the same hand strikes, in any voice, is two or more notes, all at least a minor
    third above it. attacks_by_onset: {onset: set of midis} for every attack of that hand."""
    onsets = sorted(attacks_by_onset)
    out = []
    for k, (on, midi) in enumerate(line):
        later = [t for t in onsets if t > on]
        if not later:
            continue
        nxt = attacks_by_onset[later[0]]
        if len(nxt) >= 2 and min(nxt) >= midi + 3:
            out.append(k)
    return out


def timeline(source):
    """Every attack of a hand-written line, in order: (token index, onset in quarter notes, midis, single).
    Rests and tied continuations take time but strike nothing."""
    out = []
    t = 0.0
    length = 1.0
    prev = None
    for i, tok in enumerate(TOKEN.findall(re.sub(r"/[1-5](?=\s|$)", "", source))):
        code = re.search(r":([^~/\s]+)", tok)
        if code:
            length = _length(code.group(1))
        if "|" in tok:
            continue
        if tok.startswith("["):
            out.append((i, t, [midi_of(n) for n in re.findall(r"[A-G][#b]?\d", tok.split("]")[0])], False))
            prev = None
        else:
            m = SINGLE.match(tok)
            if m:
                midi = midi_of(m.group(1))
                if not (prev is not None and prev[0] == midi and prev[1]):
                    out.append((i, t, [midi], True))
                prev = (midi, bool(m.group(3)))
            else:
                prev = None
        t += length
    return out


def draft(source, hand_dir, level=3, others=()):
    """Returns the source string with suggested fingers added to single-note attacks of one hand.
    others: the hand's other voices (hand-written sources), for the bass rule."""
    tokens = TOKEN.findall(source)
    attacks = []                     # (index in tokens, midi)
    lengths, breaks = [], []
    prev = None                      # (midi, tied) of the previous single note
    length = 1.0                     # the duration code carries over to the next note until it changes
    broke = False                    # a rest or a chord since the last single note
    for i, tok in enumerate(tokens):
        code = re.search(r":([^~/\s]+)", tok)
        if code:
            length = _length(code.group(1))
        if "|" in tok:
            continue
        if tok.startswith("["):
            prev = None
            broke = True
            continue
        m = SINGLE.match(tok)
        if not m:
            prev = None              # rest or other token
            broke = True
            continue
        midi = midi_of(m.group(1))
        continuation = prev is not None and prev[0] == midi and prev[1]
        if continuation:
            lengths[-1] += length
        else:
            attacks.append((i, midi))
            lengths.append(length)
            breaks.append(broke)
        broke = False
        prev = (midi, bool(m.group(3)))
    # The hand's other voices: a chord struck there between two of this line's notes is a break too (the hand
    # left to play it), and the bass rule looks at what the hand strikes next.
    groups = {}
    mine = {}
    for src in (source,) + tuple(others):
        for i, on, midis, single in timeline(src):
            groups.setdefault(on, set()).update(midis)
            if src is source and single:
                mine[i] = on
    onsets = [mine[i] for i, _ in attacks]
    chord_onsets = [t for t, ms in groups.items() if len(ms) >= 2]
    for k in range(1, len(attacks)):
        if any(onsets[k - 1] < t < onsets[k] for t in chord_onsets):
            breaks[k] = True
    bass = bass_under_chords(list(zip(onsets, [m for _, m in attacks])), groups) if hand_dir == -1 else ()
    fingers = draft_sequence([m for _, m in attacks], hand_dir, level, gaps_for(lengths, breaks), bass)
    out = list(tokens)
    for (i, _), f in zip(attacks, fingers):
        out[i] = f"{tokens[i]}/{f}"
    return " ".join(out)


def _int_tag(fragment, name):
    found = re.search(rf"<{name}>(-?\d+)</{name}>", fragment)
    return int(found.group(1)) if found else None


def _text_tag(fragment, name):
    found = re.search(rf"<{name}>([^<]*)</{name}>", fragment)
    return found.group(1) if found else None


def _insert_finger(line, finger):
    """Puts a fingering mark on one note line, keeping a tie's notations if it has them."""
    if "<fingering>" in line:
        return line
    tag = f"<technical><fingering>{finger}</fingering></technical>"
    if "<notations>" in line:
        return line.replace("<notations>", "<notations>" + tag, 1)
    return line.replace("</note>", f"<notations>{tag}</notations></note>", 1)


class _Line:
    """One voice of one hand, while the hand's voices are fingered together."""

    def __init__(self, seq, gaps, direction, level, bass, fixed, strikes):
        self.seq, self.direction, self.level, self.bass, self.fixed = seq, direction, level, bass, fixed
        self.midis = [n["midi"] for n in seq]
        # The fingers the line would have by itself; the ones it has now (0: left to the app's chord rule).
        self.alone = draft_sequence(self.midis, direction, level, gaps, bass)
        # Where the hand struck other keys (`strikes`: the hand's moments) between two notes of the line, no rule links
        # the two: what counts is where those keys left the hand. That is so when the first was over, as written, at two
        # such moments (FingeringRulesTests knows this too), or when the hand had let go of it and leaps to the second.
        self.gaps = list(gaps)
        for i in range(1, len(seq)):
            over = [t for t in strikes if seq[i - 1]["end"] <= t < seq[i]["on"]]
            if sum(t >= seq[i - 1]["written"] for t in over) > 1 or over and abs(self.midis[i] - self.midis[i - 1]) >= 7:
                self.gaps[i] = RESET
        self.fingers = None
        # The notes that may well take another finger, for a chord near them. Empty: the line stays as it is alone.
        self.near = set()

    def finger(self, costs=None):
        drafted = draft_sequence(self.midis, self.direction, self.level, self.gaps, self.bass, costs) if costs else self.alone
        self.fingers = [self.fixed.get(i, f) for i, f in enumerate(drafted)]

    def held(self):
        """Its notes with a finger."""
        return [(n, f) for n, f in zip(self.seq, self.fingers or []) if f]

    def outer(self, i, finger):
        """What a finger costs a key the hand lets go of to go further than it reaches, by the bass rule."""
        side = self.seq[i].get("outer")
        return 1.0 * abs(side - finger) if side else 0.0


# How often the voices of a hand are gone through again, each one fingered to suit what the others have by then.
ROUNDS = 4


class _Hand:
    """The voices of one hand (`lines`), fingered together.
    attacks: {time: keys struck}; chords: (start, end, voice, keys) of every chord written in one voice."""

    def __init__(self, lines, attacks, chords):
        self.lines, self.attacks, self.direction = lines, attacks, lines[0].direction
        self.times = sorted(attacks)
        self.index = {t: i for i, t in enumerate(self.times)}
        # Per line and note: the notes of the other voices it can clash with, as (line, index).
        self.partners = [[[] for _ in line.seq] for line in lines]
        for a, line in enumerate(lines):
            for b in range(a + 1, len(lines)):
                for i, n in enumerate(line.seq):
                    for j, m in enumerate(lines[b].seq):
                        first, second = (n, m) if n["on"] < m["on"] else (m, n)
                        if n["on"] != m["on"] and n["midi"] != m["midi"] and second["on"] < first["written"]:
                            self.partners[a][i].append((b, j))
                            self.partners[b][j].append((a, i))
        # Per line and note: what each finger costs beside the chords of the other voices.
        self.beside = [[beside_chords(n, chords, self.direction) for n in line.seq] for line in lines]
        self.extras = {}

    def chord_costs(self, k):
        """What each finger of line `k` costs the chords its notes are part of, by the fingers the other lines have. A
        note struck with others of the same hand, in any voice, or while a tie holds others, is part of a chord."""
        given = {}
        for other in self.lines:
            if other is not self.lines[k]:
                for n, f in other.held():
                    given.setdefault(n["on"], {})[n["midi"]] = f
        out = {}
        for i, n in enumerate(self.lines[k].seq):
            keys = self.attacks[n["on"]]
            if n["held"] and chord_options(keys | n["held"], self.direction, in_reach=True):
                keys = keys | n["held"]
            if len(keys) < 2:
                continue
            here = given.get(n["on"])
            asked = (frozenset(keys), n["midi"], tuple(sorted((here or {}).items())))
            if asked not in self.extras:
                self.extras[asked] = chord_extra(keys, n["midi"], self.direction, here)
            out[i] = self.extras[asked]
            at = self.index[n["on"]]
            near = {given.get(t, {}).get(n["midi"]) for t in self.times[max(0, at - 2):at + 3]} - {None}
            if near and out[i]:
                out[i] = {f: cost + (0.0 if f in near else SAME_KEY_NEARBY) for f, cost in out[i].items()}
        return out

    def clash(self, k, i, finger):
        """What the keys the other voices hold cost this finger on note `i` of line `k`."""
        note, out = self.lines[k].seq[i], 0.0
        for b, j in self.partners[k][i]:
            other = self.lines[b]
            if other.fingers and other.fingers[j]:
                out += clash(note, finger, other.seq[j], other.fingers[j], self.direction)
        return out

    def own_costs(self, k, chords):
        """What each finger costs a note of line `k` by its chords, for leaving the line, and as a key left early."""
        line = self.lines[k]
        return {i: {f: (chords.get(i) or {}).get(f, 0.0) + line.outer(i, f)
                    + ((KEEP_THE_LINE if i in line.near else FAR_FROM_A_CHORD) if f != line.alone[i] else 0.0)
                    for f in range(1, 6)} for i in range(len(line.seq))}

    def refit(self, k, forced=None):
        """Fingers line `k` again for the fingers the others have now; `forced`: (note, finger) it must have."""
        costs = self.own_costs(k, self.chord_costs(k))
        for i, by_finger in costs.items():
            for f in by_finger:
                by_finger[f] += HELD_FINGER * (self.clash(k, i, f) + self.beside[k][i][f])
        if forced:
            costs[forced[0]] = {f: c + (0.0 if f == forced[1] else FORBIDDEN) for f, c in costs[forced[0]].items()}
        self.lines[k].finger(costs)

    def total(self):
        """The whole hand's cost: every line by its own rules and its chords, and every clash with a held key once."""
        out = 0.0
        for k, line in enumerate(self.lines):
            fingers = [f or a for f, a in zip(line.fingers, line.alone)]
            out += total_cost(line.midis, fingers, self.direction, line.level, line.gaps, line.bass,
                              self.own_costs(k, self.chord_costs(k)))
            out += HELD_FINGER * sum(self.clash(k, i, f) / 2 + self.beside[k][i][f] for i, f in enumerate(line.fingers) if f)
        return out

    def clashing(self):
        """The pairs of notes whose fingers do not go together: ((line, note), (line, note))."""
        return [((k, i), (b, j)) for k, line in enumerate(self.lines) for i, f in enumerate(line.fingers) if f
                for b, j in self.partners[k][i] if b > k and self.lines[b].fingers[j]
                and clash(line.seq[i], f, self.lines[b].seq[j], self.lines[b].fingers[j], self.direction)]

    def finger(self):
        """Each voice by itself first. Where one does not suit a chord, or a key another voice holds, the notes near it
        may change, and so may the notes that sound with those: the voices are fingered again, one after the other, each
        fitted to the fingers the others have, until nothing changes. A clash that is left is tried from both its notes,
        with every finger. The cheapest hand found is kept."""
        lines = self.lines
        for line in lines:
            line.finger()
        unsuited = [{i for i, cost in self.chord_costs(k).items() if cost and cost[line.alone[i]] > 0} for k, line in enumerate(lines)]
        for pair in self.clashing():
            for k, i in pair:
                unsuited[k].add(i)
        for line, notes in zip(lines, unsuited):
            line.near = {i for u in notes for i in range(u - NEAR_A_CHORD, u + NEAR_A_CHORD + 1)}
        spans = [(n["on"], n["end"]) for line in lines for i, n in enumerate(line.seq) if i in line.near]
        if not spans:
            return
        for line in lines:
            line.near |= {i for i, n in enumerate(line.seq) if any(a < n["end"] and n["on"] < b for a, b in spans)}

        best, kept = None, None

        def keep_if_better():
            nonlocal best, kept
            now = self.total()
            if best is None or now < best - 1e-6:
                best, kept = now, [line.fingers for line in lines]
                return True
            return False

        def restore():
            for line, fingers in zip(lines, kept):
                line.fingers = fingers

        # Each voice fitted to the ones done before it, from the first voice down, then from the last voice up.
        for order in (range(len(lines)), range(len(lines) - 1, -1, -1)):
            for line in lines:
                line.fingers = None
            for _ in range(ROUNDS):
                before = [line.fingers for line in lines]
                for k in order:
                    self.refit(k)
                keep_if_better()
                if [line.fingers for line in lines] == before:
                    break
        restore()
        # Two notes that clash may both have to move: each finger on the one, then the other voice fitted to it.
        tried = set()
        while True:
            left = [pair for pair in self.clashing() if pair not in tried]
            if not left:
                break
            tried.add(left[0])
            for (k, i), (b, _) in (left[0], left[0][::-1]):
                for f in range(1, 6):
                    restore()
                    self.refit(k, (i, f))
                    self.refit(b)
                    if not keep_if_better():
                        self.refit(k)
                        keep_if_better()
            restore()


def _let_go(notes, roll):
    """Shortens the notes the hand cannot hold as long as they are written ("end"): the pedal holds them on. That is when
    the hand has to strike a key that no two fingers span from the held one; it goes with a run of notes that leads
    there (two or more) once only the thumb and the little finger span them from it. "outer" is the finger such a key is
    best left with, by the bass rule: the little finger when the hand goes on to the thumb's side. "rolled" is the last
    note of a rolled chord (no further on than `roll`) that leads there."""
    struck = {}
    for note in notes:
        if note["attack"]:
            struck.setdefault(note["staff"], {}).setdefault(note["on"], []).append(note["midi"])
    for note in notes:
        during = [(on, keys) for on, keys in sorted(struck.get(note["staff"], {}).items()) if note["on"] < on < note["end"]]
        beyond = next((i for i, (_, keys) in enumerate(during)
                       if any(abs(k - note["midi"]) > SPANS[(1, 5)][MAX_PRAC] for k in keys)), None)
        if beyond is None:
            continue
        up = max(during[beyond][1], key=lambda k: abs(k - note["midi"])) > note["midi"]
        edge, far = max if up else min, beyond
        while beyond and (edge(during[beyond][1]) > edge(during[beyond - 1][1])) == up \
                and (edge(during[beyond - 1][1]) - note["midi"]) * (1 if up else -1) > SPANS[(2, 5)][MAX_PRAC]:
            beyond -= 1
        if beyond == far - 1:
            beyond = far          # one key alone: the thumb takes it, with the other still held
        note["end"] = max(note["on"], during[beyond][0] - roll)
        if note["end"] == note["on"]:
            note["rolled"] = during[far][0] if during[far][0] <= note["on"] + roll else note["on"]
        note["outer"] = 1 if up == (note["staff"] == 1) else 5


def annotate_musicxml(xml_text, level=3, overrides=None):
    """Returns the MusicXML with a draft finger on every single-note attack.

    `overrides` replaces the draft for single notes, the way a teacher would:
    {(staff, voice): {index among that voice's fingered single notes, from 0: finger}}. Finger 0 leaves the note without
    a printed finger, for the app to finger with the chord it is struck in.

    One sequence per staff and voice, so a held note in a second voice is fingered on its own.
    A chord (two notes struck together in one voice) is left without fingers: the app gives it chord fingers around
    the fingers written here. A note struck together with another voice of the same hand is fingered for both, its
    line and the chord it is part of (chord_extra). A tie's later notes keep no new finger. The pitches and timing
    are not changed.
    """
    lines = xml_text.split("\n")
    notes = []
    measure_start = 0
    measure_len = 0
    cursor = 0
    last_on = 0
    for idx, line in enumerate(lines):
        if line.startswith("<measure"):
            measure_start += measure_len
            cursor = 0
            last_on = 0
            measure_len = 0
            continue
        if "<backup>" in line:
            cursor -= _int_tag(line, "duration") or 0
            continue
        if "<forward>" in line:
            cursor += _int_tag(line, "duration") or 0
            measure_len = max(measure_len, cursor)
            continue
        if "<note>" not in line:
            continue
        dur = _int_tag(line, "duration") or 0
        is_chord = "<chord/>" in line
        on = last_on if is_chord else cursor
        if not is_chord:
            last_on = on
            cursor += dur
            measure_len = max(measure_len, cursor)
        if "<rest" in line:
            continue
        step = _text_tag(line, "step")
        octave = _int_tag(line, "octave")
        if step is None or octave is None:
            continue
        alter = _int_tag(line, "alter") or 0
        midi = (octave + 1) * 12 + LETTER[step] + alter
        notes.append({
            "idx": idx,
            "staff": _int_tag(line, "staff") or 1,
            "voice": _text_tag(line, "voice") or "1",
            "on": measure_start + on,
            "midi": midi,
            "attack": 'tie type="stop"' not in line,
            "dur": dur,
        })

    # When each key goes up: a tie holds it past the note as written.
    tied = {}
    for note in sorted(notes, key=lambda n: -n["on"]):
        end = note["on"] + note["dur"]
        note["end"] = note["written"] = tied.get((note["staff"], note["midi"], end), end)
        if not note["attack"]:
            tied[(note["staff"], note["midi"], note["on"])] = note["end"]
    _let_go(notes, (_int_tag(xml_text, "divisions") or 1) // 8)

    groups = {}
    for note in notes:
        groups.setdefault((note["staff"], note["voice"], note["on"]), []).append(note)
    by_voice = {}
    chord_times = {}
    for members in groups.values():
        # Two pitches struck at once are a chord: chords get no finger. One struck while a tie holds the others is a
        # note of the line, and the keys the tie holds are part of the hand's shape there (held).
        struck = [n for n in members if n["attack"]]
        if len(struck) != 1:
            chord_times.setdefault((members[0]["staff"], members[0]["voice"]), []).append(members[0]["on"])
            continue
        struck[0]["held"] = {n["midi"] for n in members if not n["attack"]}
        by_voice.setdefault((struck[0]["staff"], struck[0]["voice"]), []).append(struck[0])

    # Every attack of each staff, all voices together, for the bass rule.
    staff_attacks = {}
    for note in notes:
        if note["attack"]:
            staff_attacks.setdefault(note["staff"], {}).setdefault(note["on"], set()).add(note["midi"])

    chords_of = {}
    for (staff, voice, on), members in groups.items():
        struck = [n for n in members if n["attack"]]
        if len(struck) > 1:
            chords_of.setdefault(staff, []).append((on, min(n["end"] for n in struck), voice, {n["midi"] for n in struck}))

    parts = {}
    for (staff, voice), seq in sorted(by_voice.items()):
        seq.sort(key=lambda n: (n["on"], n["midi"]))
        direction = 1 if staff == 1 else -1
        # A chord in this voice, or in another voice of the same hand, between two notes is a break: the hand left.
        chords = chord_times.get((staff, voice), []) + [t for t, ms in staff_attacks[staff].items() if len(ms) >= 2]
        breaks = [i > 0 and (n["on"] > seq[i - 1]["on"] + seq[i - 1]["dur"]
                             or any(seq[i - 1]["on"] < t < n["on"] for t in chords))
                  for i, n in enumerate(seq)]
        under = bass_under_chords([(n["on"], n["midi"]) for n in seq], staff_attacks[staff]) if direction == -1 else ()
        held = [(n["on"], n["written"], n["midi"]) for n in notes if n["attack"] and n["staff"] == staff]
        bass = [i for i in under if not any(on < seq[i]["on"] < end and key < seq[i]["midi"] for on, end, key in held)]
        for i in set(under) - set(bass):
            # A lower key is still down, so this is not the bass, but the hand still moves in toward the chord above.
            seq[i].setdefault("outer", 5)
        parts.setdefault(staff, []).append(_Line(
            seq=seq, gaps=gaps_for([n["dur"] for n in seq], breaks), direction=direction, level=level,
            bass=bass,
            fixed=(overrides or {}).get((staff, voice), {}), strikes=sorted(staff_attacks[staff])))
    for staff, lines_of_hand in parts.items():
        _Hand(lines_of_hand, staff_attacks[staff], chords_of.get(staff, [])).finger()

    fingers_for_line = {}
    written = {}      # {(staff, onset): {key: finger}}
    for staff, hand in parts.items():
        for line in hand:
            for note, finger in zip(line.seq, line.fingers):
                if finger:
                    fingers_for_line[note["idx"]] = finger
                    written.setdefault((staff, note["on"]), {})[note["midi"]] = finger

    # A chord one hand can play, but not with the fingers its lines were given (a hard rule of the line won): like a
    # chord in one voice, its notes keep no printed finger, and the app gives the whole chord one.
    for note in notes:
        moment = (note["staff"], note["on"])
        if note["idx"] not in fingers_for_line or len(staff_attacks[moment[0]][moment[1]]) < 2:
            continue
        keys, direction = staff_attacks[moment[0]][moment[1]], 1 if note["staff"] == 1 else -1
        if chord_options(keys, direction) and not chord_options(keys, direction, written[moment]):
            del fingers_for_line[note["idx"]]

    return "\n".join(_insert_finger(line, fingers_for_line[i]) if i in fingers_for_line else line
                     for i, line in enumerate(lines))


def total_cost(notes, fingers, hand_dir, level=3, gaps=None, bass=(), chords=None):
    """The model's cost of one given fingering, for comparing alternatives by hand."""
    gaps = with_resets(gaps or [False] * len(notes), frozenset(bass))
    unary, pairs, triples = _tables(tuple(notes), hand_dir, level, tuple(gaps), frozenset(bass))
    cost = 0.1 * abs(fingers[0] - 3)
    for i, f in enumerate(fingers):
        cost += unary[i][f] + (chords or {}).get(i, {}).get(f, 0.0)
        if i > 0:
            cost += pairs[i][fingers[i - 1]][f]
        if i > 1:
            cost += triples[i][fingers[i - 2]][fingers[i - 1]][f]
    return cost
