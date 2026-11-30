"""Drafts a suggested fingering for the single notes of a hand.

Output is a suggestion for a musician to check, not a verified fingering. Chords and rests are left as written
(the notation has no fingering for chords). For the hand-written songs, each single-note attack gets a suffix
"/n" with n = 1...5. For a MusicXML file from the converter, the same choice is written as a fingering mark.

Cost model (lower is better), per step from one note to the next:
- Same pitch: keep the same finger. A substitution (a different finger on the repeated note) costs extra,
  so it is used only when a later note makes it worth it.
- Different pitch: the finger should move in the same direction as the pitch. A thumb passing under, or a
  finger crossing over the thumb, is allowed. Crossing on a step that is not a thumb turn costs more.
- The hand prefers to stay in one five-key place. Moving that place for a step or a third costs extra.
  A real leap (more than a fifth) may change place, and a thumb turn onto a neighbouring key may too.
- Stretch: the wider the interval for the finger distance, the more it costs. A comfortable interval is about
  2 semitones per finger step plus one (for example, 3 semitones for fingers 1 and 2, 5 for 1 and 3).
  A step uses a neighbouring finger.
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


WHITE_IN_OCTAVE = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]


def _white_index(midi):
    return (midi // 12) * 7 + WHITE_IN_OCTAVE[midi % 12]


def _frame(midi, finger, hand_dir):
    """Lowest white key of the five-key place this finger implies. Right hand: thumb is the bottom."""
    white = _white_index(midi)
    if hand_dir == 1:
        return white - (finger - 1)
    return white - (5 - finger)


def transition(prev, cur, hand_dir):
    (f, x), (g, y) = prev, cur
    iv = y - x
    k = (g - f) * hand_dir          # finger movement in the direction of the hand
    span = abs(iv)
    if iv == 0:
        cost = 0.0 if g == f else 1.2      # keep the same finger on a repeated note
    else:
        cost = 0.0
        if k == 0:
            cost += 2.0             # same finger for a different pitch
        elif (iv > 0) != (k > 0):
            # A thumb turn on a step: the thumb passes under (new finger 1), or finger 2, 3 or 4 crosses over it.
            thumb_turn = span <= 2 and ((g == 1 and 2 <= f <= 4) or (f == 1 and 2 <= g <= 4))
            if thumb_turn and (f >= 4 or g >= 4):
                cost += 2.0         # turning with the fourth finger: less usual than with the third
            elif thumb_turn:
                cost += 1.2         # the ordinary thumb-under or crossing
            elif g == 1 and f >= 4:
                cost += 2.0         # thumb under after a wider interval
            elif f == 1 or g == 1:
                cost += 1.5
            else:
                cost += 3.0         # two fingers crossing, neither of them the thumb
        ideal = 2 * abs(g - f) + 1 if g != f else 1
        if span > ideal:
            cost += (span - ideal) * 1.0
        elif g != f and span < ideal - 5:
            cost += 0.3 * (ideal - 5 - span)
        if g != f and span <= 2 and abs(g - f) >= 2:
            # A step between neighbouring keys uses neighbouring fingers. Skipping two is a twist.
            cost += 2.5 * (abs(g - f) - 1)
    frame_gap = abs(_frame(x, f, hand_dir) - _frame(y, g, hand_dir))
    if frame_gap:
        thumb_pass = (f == 1 or g == 1) and span <= 3
        leap = span >= 8            # more than a fifth: the hand may honestly change place
        if iv == 0:
            cost += 1.5             # do not change place on a repeated note
        elif frame_gap == 1 and span <= 7:
            cost += 0.35            # one white key of reach, still one hand
        elif not thumb_pass and not leap:
            cost += 2.2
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
    return _reuse_repeated_groups(list(reversed(path)), notes)


def _reuse_repeated_groups(fingers, notes):
    """A broken-chord cell that repeats keeps the fingers of its first statement.

    The same three notes, four times in a row, should not change fingering on each repeat.
    """
    out = list(fingers)
    n = len(notes)
    for period in (2, 3, 4):
        i = 0
        while i + 2 * period <= n:
            group = notes[i:i + period]
            if notes[i + period:i + 2 * period] != group:
                i += 1
                continue
            j = i + period
            while j + period <= n and notes[j:j + period] == group:
                for k in range(period):
                    out[j + k] = out[i + k]
                j += period
            i = j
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
        if "|" in tok or tok.startswith("["):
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


def annotate_musicxml(xml_text):
    """Returns the MusicXML with a draft finger on every single-note attack.

    One sequence per staff and voice, so a held note in a second voice is fingered on its own.
    A chord (two notes struck together in one voice) is left without fingers. A tie's later notes
    keep no new finger. The pitches and timing are not changed.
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
        })

    groups = {}
    for note in notes:
        groups.setdefault((note["staff"], note["voice"], note["on"]), []).append(note)
    by_voice = {}
    for members in groups.values():
        # Two pitches at once are a chord, even when one of them is held over with a tie. Chords get no finger.
        if len(members) != 1 or not members[0]["attack"]:
            continue
        note = members[0]
        by_voice.setdefault((note["staff"], note["voice"]), []).append(note)

    fingers_for_line = {}
    for (staff, _), seq in by_voice.items():
        seq.sort(key=lambda n: (n["on"], n["midi"]))
        direction = 1 if staff == 1 else -1
        for note, finger in zip(seq, draft_sequence([n["midi"] for n in seq], direction)):
            fingers_for_line[note["idx"]] = finger

    return "\n".join(_insert_finger(line, fingers_for_line[i]) if i in fingers_for_line else line
                     for i, line in enumerate(lines))
