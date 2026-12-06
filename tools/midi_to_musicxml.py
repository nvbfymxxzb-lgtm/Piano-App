#!/usr/bin/env python3
"""Converts a two-staff piano MIDI file (one track per staff) into MusicXML for the app's importer.

Built for the Mutopia Project's public-domain piano scores, whose MIDI files are rendered from the engraved score:
every note's pitch and timing is the printed one. What a MIDI file does not carry, and so what this converter decides:
- Note spelling (C-sharp or D-flat): chosen from the key signature (sharps for sharp keys and C, flats for flat keys).
- Voices: overlapping notes in one staff are split into voices, and chords are notes that start and end together.
- Rests, barlines and ties are rebuilt from the time signature and the note timings.
- Repeats are written out in full (the MIDI file plays them out), and phrasing, dynamics and articulation are not kept.
  Some files do not play the repeats: they play each section once, and a repeat's first and second endings one after
  the other. For those, `skip` leaves the first endings out, so each section is played once. A da capo the file does not
  play is written out with `da_capo`.

The converter checks itself: it reads its own MusicXML back and compares every note (start, length, pitch) with the
MIDI notes, and stops with an error if anything differs.

Two more things the MIDI file does differently from the printed score, handled here:
- Grace notes are played as very short notes that take their time from the note before them. They are left out, and the
  note before gets its printed length back. (The importer leaves measures with grace notes ungraded, so they are not kept.)
  A grace note the length rule misses (older LilyPond versions play it at full length) is named per file by `grace_ticks`.
- Some files carry a tempo change every few beats to imitate expression (a slowing at the end, for example). A file with
  more than a few tempo events gets one tempo: the one that lasts longest.

Usage: midi_to_musicxml.py in.mid out.musicxml "Title" "Composer" [--upper TRACK --lower TRACK]
"""
import struct
import sys
import xml.sax.saxutils as sx

UNITS_PER_QUARTER = 24          # a quarter note is 24 units, so 16th = 6, 32nd = 3, triplet 8th = 8, triplet 16th = 4

# ---------------------------------------------------------------- MIDI reading


def _vlq(data, i):
    v = 0
    while True:
        b = data[i]
        i += 1
        v = (v << 7) | (b & 0x7F)
        if not b & 0x80:
            return v, i


def read_midi(path):
    """Returns (ticks per quarter, tracks); a track is a list of (tick, kind, a, b, c) events."""
    d = open(path, "rb").read()
    if d[:4] != b"MThd":
        raise ValueError("not a MIDI file")
    _, ntracks, ppq = struct.unpack(">HHH", d[8:14])
    pos = 14
    tracks = []
    for _ in range(ntracks):
        if d[pos:pos + 4] != b"MTrk":
            raise ValueError("bad track header")
        length = struct.unpack(">I", d[pos + 4:pos + 8])[0]
        j, end = pos + 8, pos + 8 + length
        tick, running, events = 0, None, []
        while j < end:
            delta, j = _vlq(d, j)
            tick += delta
            status = d[j]
            if status == 0xFF:
                typ = d[j + 1]
                n, k = _vlq(d, j + 2)
                events.append((tick, "meta", typ, d[k:k + n], None))
                j = k + n
                continue
            if status in (0xF0, 0xF7):
                n, k = _vlq(d, j + 1)
                j = k + n
                continue
            if status & 0x80:
                running = status
                j += 1
            kind = running & 0xF0
            if kind in (0xC0, 0xD0):
                events.append((tick, "ch", running, d[j], None))
                j += 1
            else:
                events.append((tick, "ch", running, d[j], d[j + 1]))
                j += 2
        tracks.append(events)
        pos = end
    return ppq, tracks


def track_notes(events):
    """(start tick, end tick, pitch) for every note in a track."""
    pending, out = {}, []
    for tick, kind, status, a, b in events:
        if kind != "ch":
            continue
        k = status & 0xF0
        if k == 0x90 and b and b > 0:
            pending.setdefault((status & 15, a), []).append(tick)
        elif k == 0x80 or (k == 0x90 and not b):
            starts = pending.get((status & 15, a))
            if starts:
                out.append((starts.pop(0), tick, a))
    return sorted(out)


GRACE_MAX_TICKS = 40   # a note shorter than this is a grace note


def drop_graces(notes, grid, also=()):
    """Removes grace notes from one track's notes and restores the length of the notes they took time from.

    notes: [(start tick, end tick, pitch)]. Returns (notes without graces, number of grace notes removed)."""
    notes = sorted(notes)

    # also: start ticks of grace notes the length rule misses, named per file from the LilyPond source's \grace notes.
    # Older LilyPond versions play a grace note at its full written length, starting a little before the beat, and some
    # files make a grace note a little longer than GRACE_MAX_TICKS.
    quarter = grid * UNITS_PER_QUARTER
    for tick in sorted(set(also)):
        named = [n for n in notes if n[0] == tick]
        if not named:
            raise ValueError(f"no note starts at the grace-note tick {tick}")
        if len(named) > 1 or any(n[0] != tick and abs(n[0] - tick) <= 2 for n in notes):
            raise ValueError(f"the grace note at tick {tick} is part of a chord")
        s, e, _ = named[0]
        if e - s >= quarter and min(s % grid, grid - s % grid) <= 2:
            raise ValueError(f"the note at tick {tick} is a quarter or longer and on the grid: not a grace note")
    short = [i for i, (s, e, _) in enumerate(notes) if e - s < GRACE_MAX_TICKS or s in also]
    if not short:
        return notes, 0
    clusters, current = [], [short[0]]
    for i in short[1:]:
        if notes[i][0] - notes[current[-1]][1] <= 3:
            current.append(i)
        else:
            clusters.append(current)
            current = [i]
    clusters.append(current)
    keep = [True] * len(notes)
    fixed = list(notes)
    named_clusters = [c for c in clusters if any(notes[i][0] in also for i in c)]
    for cluster in clusters:
        if cluster in named_clusters:
            continue
        t0 = min(notes[i][0] for i in cluster)
        t1 = max(notes[i][1] for i in cluster)
        snap = ((t1 + grid // 2) // grid) * grid      # the beat the grace notes lead to
        for i in cluster:
            keep[i] = False
        for j, (s, e, p) in enumerate(notes):
            if keep[j] and abs(e - t0) <= 2 and s < t0:
                fixed[j] = (s, snap, p)
    # Named grace notes: the beat they lead to is the start of the next note kept in this staff. A grace note that
    # overlaps that note (played at full length) took no time from the note before it, so no note may end where it
    # starts; a short one took its time from the note before, which gets its length back up to that beat.
    for cluster in named_clusters:
        for i in cluster:
            keep[i] = False
    for cluster in named_clusters:
        t0 = min(notes[i][0] for i in cluster)
        t1 = max(notes[i][1] for i in cluster)
        following = [s for j, (s, _, _) in enumerate(notes) if keep[j] and s > t0]
        if not following:
            raise ValueError(f"no note follows the grace notes at tick {t0}")
        snap = min(following)
        before = [j for j, (s, e, _) in enumerate(notes) if keep[j] and abs(e - t0) <= 2 and s < t0]
        if t1 > snap + 2:
            if before:
                raise ValueError(f"a note ends where the full-length grace note at tick {t0} starts")
        else:
            for j in before:
                fixed[j] = (notes[j][0], snap, notes[j][2])
    return [n for n, k in zip(fixed, keep) if k], sum(1 for k in keep if not k)


# ---------------------------------------------------------------- rhythm

PLAIN = [(96, "whole", 0), (72, "half", 1), (48, "half", 0), (36, "quarter", 1), (24, "quarter", 0), (18, "eighth", 1),
         (12, "eighth", 0), (9, "16th", 1), (6, "16th", 0), (3, "32nd", 0)]
TRIPLET = [(32, "half"), (16, "quarter"), (8, "eighth"), (4, "16th"), (2, "32nd")]


def split_duration(start, units):
    """Splits a length into notes the notation can show: [(units, type, dots, triplet)]. Triplets only when the timing needs them."""
    out = []
    plain = start % 3 == 0 and units % 3 == 0
    remaining = units
    while remaining > 0:
        if plain:
            piece = next(((u, t, d) for u, t, d in PLAIN if u <= remaining), None)
            if piece is None:
                raise ValueError(f"cannot write a length of {remaining} units")
            out.append((piece[0], piece[1], piece[2], False))
            remaining -= piece[0]
        else:
            piece = next(((u, t) for u, t in TRIPLET if u <= remaining and (start + units - remaining) % 2 == 0), None)
            if piece is None:
                raise ValueError(f"cannot write a length of {remaining} units at {start}")
            out.append((piece[0], piece[1], 0, True))
            remaining -= piece[0]
    return out


# ---------------------------------------------------------------- spelling

SHARP_NAMES = [("C", 0), ("C", 1), ("D", 0), ("D", 1), ("E", 0), ("F", 0), ("F", 1), ("G", 0), ("G", 1), ("A", 0), ("A", 1), ("B", 0)]
FLAT_NAMES = [("C", 0), ("D", -1), ("D", 0), ("E", -1), ("E", 0), ("F", 0), ("G", -1), ("G", 0), ("A", -1), ("A", 0), ("B", -1), ("B", 0)]


def spell(midi, fifths):
    step, alter = (FLAT_NAMES if fifths < 0 else SHARP_NAMES)[midi % 12]
    return step, alter, midi // 12 - 1


# ---------------------------------------------------------------- building


class Piece:
    """One sounding piece of a note inside one measure."""
    __slots__ = ("on", "off", "pitch", "tie_in", "tie_out")

    def __init__(self, on, off, pitch, tie_in, tie_out):
        self.on, self.off, self.pitch, self.tie_in, self.tie_out = on, off, pitch, tie_in, tie_out


def convert(midi_path, title, composer, upper=1, lower=2, pickup=None, tempo=None, skip=None, grace_ticks=None,
            da_capo=None, cut=None):
    """pickup: length in units of a short first measure (a quarter note is 24), when the piece starts with a pickup.
    tempo: quarter notes per minute, for a piece whose MIDI file only carries a default tempo.
    skip: measures of the MIDI file to leave out, counted from 1 in the file's own order (a pickup counts as a measure).
    For a file that plays a repeat's first and second endings one after the other: leaving out the first ending plays
    each section once. A note that crosses into or out of a skipped measure stops the conversion.
    grace_ticks: {staff (1 upper, 2 lower): [MIDI start ticks]} of grace notes the length rule misses (see drop_graces).
    da_capo: (first, last) measures, counted as for skip but after it, written out again at the end: a da capo that
    the MIDI file does not play. A note that crosses into or out of those measures stops the conversion.
    cut: [(start unit, length in units)] spans of the file's own time to leave out, before measures are counted. For a
    first ending shorter than a measure (it completes a measure that began with a pickup), which `skip` cannot take out
    because the file's barlines after it are then shifted. A note that crosses into or out of a span stops the conversion."""
    ppq, tracks = read_midi(midi_path)
    grid = ppq // UNITS_PER_QUARTER
    if ppq % UNITS_PER_QUARTER:
        raise ValueError("unexpected ticks per quarter")

    def q(tick):
        return (tick + grid // 2) // grid

    # time signatures, tempo, key
    metas = [e for track in tracks for e in track if e[1] == "meta"]
    timesigs = sorted({(q(t), d[0], 2 ** d[1]) for t, k, typ, d, _ in metas if typ == 0x58})
    tempo_events = sorted({(t, int.from_bytes(d, "big")) for t, k, typ, d, _ in metas if typ == 0x51})
    tempos = [(q(t), round(60e6 / us)) for t, us in tempo_events]
    if len(tempos) > 3:
        # One tempo for a file that imitates expression with many small changes: the one that lasts longest.
        end_tick = max(e[0] for track in tracks for e in track)
        spans = {}
        for (t, us), nxt in zip(tempo_events, tempo_events[1:] + [(end_tick, 0)]):
            spans[round(60e6 / us)] = spans.get(round(60e6 / us), 0) + (nxt[0] - t)
        tempos = [(0, max(spans, key=spans.get))]
    keys = sorted((q(t), struct.unpack("b", d[:1])[0], d[1]) for t, k, typ, d, _ in tracks[upper] if k == "meta" and typ == 0x59)
    if not timesigs:
        timesigs = [(0, 4, 4)]

    def measure_units(num, den):
        return num * UNITS_PER_QUARTER * 4 // den

    cleaned = {}
    graces = 0
    for staff, index in ((1, upper), (2, lower)):
        cleaned[staff], count = drop_graces(track_notes(tracks[index]), grid, set((grace_ticks or {}).get(staff, ())))
        graces += count
    staves = {staff: [(q(s), max(q(e), q(s) + 1), p) for s, e, p in notes] for staff, notes in cleaned.items()}
    convert.graces_dropped = graces
    total = max(e for notes in staves.values() for _, e, _ in notes)

    convert.cut_notes = 0
    if cut:
        spans = sorted((a, a + n) for a, n in cut)
        for t, what in [(e[0], "time signature") for e in timesigs] + [(q(t), "key") for t, k, typ, d, _ in tracks[upper]
                                                                          if k == "meta" and typ == 0x59]:
            if any(a < t < b for a, b in spans):
                raise ValueError(f"cut: a {what} change at unit {t} falls inside a cut span")

        def shift_cut(unit):
            return unit - sum(b - a for a, b in spans if b <= unit)

        for staff, notes in staves.items():
            kept = []
            for on, off, p in notes:
                if any(a <= on and off <= b for a, b in spans):
                    convert.cut_notes += 1
                elif any(on < b and off > a for a, b in spans):
                    raise ValueError(f"cut: a note ({p} at {on}) crosses into or out of a cut span")
                else:
                    kept.append((shift_cut(on), shift_cut(off), p))
            staves[staff] = kept
        timesigs = sorted({(shift_cut(t), n, d) for t, n, d in timesigs})
        keys = [(shift_cut(t), f, m) for t, f, m in keys]
        tempos = [(shift_cut(t), bpm) for t, bpm in tempos]
        total = max(e for notes in staves.values() for _, e, _ in notes)

    # measure table: (start unit, length, num, den)
    if tempo:
        tempos = [(0, tempo)]

    def measure_table():
        table = []
        pos = 0
        ts_index = 0
        num, den = timesigs[0][1], timesigs[0][2]
        if pickup:
            table.append((0, pickup, num, den))
            pos = pickup
        while pos < total:
            while ts_index + 1 < len(timesigs) and timesigs[ts_index + 1][0] <= pos:
                ts_index += 1
                num, den = timesigs[ts_index][1], timesigs[ts_index][2]
            length = measure_units(num, den)
            table.append((pos, length, num, den))
            pos += length
        return table

    def at_entry(table, unit):
        best = None
        for entry in table:
            if entry[0] <= unit:
                best = entry
        return best

    measures = measure_table()
    convert.skipped_notes = 0
    if skip:
        bad = [n for n in skip if not 1 <= n <= len(measures)]
        if bad:
            raise ValueError(f"skip: no measures {bad} (the file has {len(measures)})")
        cuts = [(measures[n - 1][0], measures[n - 1][0] + measures[n - 1][1]) for n in sorted(set(skip))]
        for t, what in [(e[0], "time signature") for e in timesigs] + [(e[0], "key") for e in keys] + [(e[0], "tempo") for e in tempos]:
            if any(a < t < b for a, b in cuts):
                raise ValueError(f"skip: a {what} change at unit {t} falls inside a skipped measure")

        def shift(unit):
            return unit - sum(b - a for a, b in cuts if b <= unit)

        for staff, notes in staves.items():
            kept = []
            for on, off, p in notes:
                if any(a <= on and off <= b for a, b in cuts):
                    convert.skipped_notes += 1
                elif any(on < b and off > a for a, b in cuts):
                    raise ValueError(f"a note ({p} at {on}) crosses into or out of a skipped measure")
                else:
                    kept.append((shift(on), shift(off), p))
            staves[staff] = kept
        timesigs = sorted({(shift(t), n, d) for t, n, d in timesigs})
        keys = [(shift(t), f, m) for t, f, m in keys]
        tempos = [(shift(t), bpm) for t, bpm in tempos]
        total = max(e for notes in staves.values() for _, e, _ in notes)
        measures = measure_table()
    convert.da_capo_notes = 0
    if da_capo:
        first, last = da_capo
        if not 1 <= first <= last <= len(measures):
            raise ValueError(f"da_capo: measures {first}-{last} are not in the file (it has {len(measures)})")
        a, b = measures[first - 1][0], measures[last - 1][0] + measures[last - 1][1]
        if any(m[2:] != measures[0][2:] for m in measures[first - 1:last]) or measures[-1][2:] != measures[first - 1][2:]:
            raise ValueError("da_capo: the time signature changes, which this option does not handle")
        end = measures[-1][0] + measures[-1][1]
        for staff, notes in staves.items():
            copies = []
            for on, off, p in notes:
                if a <= on and off <= b:
                    copies.append((end + on - a, end + off - a, p))
                elif on < b and off > a:
                    raise ValueError(f"da_capo: a note ({p} at {on}) crosses into or out of the repeated measures")
            staves[staff] = notes + copies
            convert.da_capo_notes += len(copies)
        key_then = at_entry(keys, a)
        if key_then is not None:
            keys = sorted(keys + [(end, key_then[1], key_then[2])])
        total = max(e for notes in staves.values() for _, e, _ in notes)
        measures = measure_table()
        if measures[-1][0] + measures[-1][1] != end + b - a:
            raise ValueError("da_capo: the repeated measures do not end on a barline")

    def at(table, unit, default):
        best = default
        for entry in table:
            if entry[0] <= unit:
                best = entry
        return best

    # cut the notes at barlines
    pieces = {1: [[] for _ in measures], 2: [[] for _ in measures]}
    for staff, notes in staves.items():
        for on, off, pitch in notes:
            for i, (start, length, _, _) in enumerate(measures):
                lo, hi = max(on, start), min(off, start + length)
                if lo < hi:
                    pieces[staff][i].append(Piece(lo - start, hi - start, pitch, on < start, off > start + length))

    # build the XML
    out = ['<?xml version="1.0" encoding="UTF-8"?>', '<score-partwise version="4.0">',
           f"<work><work-title>{sx.escape(title)}</work-title></work>",
           f'<identification><creator type="composer">{sx.escape(composer)}</creator></identification>',
           '<part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>', '<part id="P1">']
    written = []   # (staff, absolute start, absolute end, pitch) for the check, ties merged later
    last_key = None
    last_ts = None
    last_tempo = None
    for mi, (start, length, num, den) in enumerate(measures):
        label = mi if pickup else mi + 1
        out.append(f'<measure number="{label}"{" implicit=\"yes\"" if pickup and mi == 0 else ""}>')
        attrs = []
        if mi == 0:
            attrs.append(f"<divisions>{UNITS_PER_QUARTER}</divisions>")
        key = at([(k[0], k[1], k[2]) for k in keys], start, (0, 0, 0))
        if (key[1], key[2]) != last_key:
            attrs.append(f"<key><fifths>{key[1]}</fifths><mode>{'minor' if key[2] else 'major'}</mode></key>")
            last_key = (key[1], key[2])
        if (num, den) != last_ts:
            attrs.append(f"<time><beats>{num}</beats><beat-type>{den}</beat-type></time>")
            last_ts = (num, den)
        if mi == 0:
            attrs.append('<staves>2</staves><clef number="1"><sign>G</sign><line>2</line></clef>'
                         '<clef number="2"><sign>F</sign><line>4</line></clef>')
        if attrs:
            out.append("<attributes>" + "".join(attrs) + "</attributes>")
        tempo = [t for t in tempos if start <= t[0] < start + length]
        if mi == 0 and not tempo and tempos:
            tempo = [tempos[0]]
        for _, bpm in tempo[:1]:
            if bpm != last_tempo:
                out.append(f'<direction placement="above"><direction-type><metronome><beat-unit>quarter</beat-unit>'
                           f'<per-minute>{bpm}</per-minute></metronome></direction-type><sound tempo="{bpm}"/></direction>')
                last_tempo = bpm
        fifths = key[1]
        voices_xml = []
        for staff in (1, 2):
            events = {}
            for p in pieces[staff][mi]:
                events.setdefault((p.on, p.off), []).append(p)
            ordered = sorted(events.items(), key=lambda kv: (kv[0][0], -max(p.pitch for p in kv[1]), -kv[0][1]))
            voices = []   # each: {"end": unit, "events": [(on, off, [pieces])]}
            for (on, off), ps in ordered:
                target = next((v for v in voices if v["end"] <= on), None)
                if target is None:
                    target = {"end": 0, "events": []}
                    voices.append(target)
                target["events"].append((on, off, ps))
                target["end"] = off
            if len(voices) > 4:
                raise ValueError(f"measure {mi + 1}, staff {staff}: {len(voices)} voices")
            if not voices:
                voices = [{"end": 0, "events": []}]
            for vi, voice in enumerate(voices):
                voice_number = (staff - 1) * 4 + vi + 1
                body = []
                cursor = 0

                def gap(upto, vn=voice_number, first=(vi == 0), st=staff):
                    nonlocal cursor
                    if upto <= cursor:
                        return
                    if first:
                        if cursor == 0 and upto == length:
                            body.append(f'<note><rest measure="yes"/><duration>{length}</duration><voice>{vn}</voice><staff>{st}</staff></note>')
                        else:
                            for u, t, dots, trip in split_duration(cursor, upto - cursor):
                                body.append(note_xml(None, u, t, dots, trip, vn, st, False, False, False))
                    else:
                        body.append(f"<forward><duration>{upto - cursor}</duration><staff>{st}</staff></forward>")
                    cursor = upto

                for on, off, ps in voice["events"]:
                    gap(on)
                    parts = split_duration(on, off - on)
                    here = on
                    for pi, (u, t, dots, trip) in enumerate(parts):
                        for ci, p in enumerate(sorted(ps, key=lambda x: x.pitch)):
                            tie_in = p.tie_in if pi == 0 else True
                            tie_out = p.tie_out if pi == len(parts) - 1 else True
                            body.append(note_xml((p.pitch, fifths), u, t, dots, trip, voice_number, staff, ci > 0, tie_in, tie_out))
                        here += u
                    for p in ps:
                        written.append((staff, start + on, start + off, p.pitch, p.tie_in, p.tie_out))
                    cursor = off
                gap(length)
                voices_xml.append((cursor, body))
        for i, (cursor, body) in enumerate(voices_xml):
            out.extend(body)
            if i < len(voices_xml) - 1:
                out.append(f"<backup><duration>{cursor}</duration></backup>")
        out.append("</measure>")
    out.append("</part>")
    out.append("</score-partwise>")
    return "\n".join(out), staves, measures


def note_xml(pitch_fifths, units, ntype, dots, triplet, voice, staff, chord, tie_in, tie_out):
    parts = ["<note>"]
    if chord:
        parts.append("<chord/>")
    if pitch_fifths is None:
        parts.append("<rest/>")
    else:
        step, alter, octave = spell(*pitch_fifths)
        parts.append(f"<pitch><step>{step}</step>{f'<alter>{alter}</alter>' if alter else ''}<octave>{octave}</octave></pitch>")
    parts.append(f"<duration>{units}</duration>")
    if pitch_fifths is not None:
        if tie_in:
            parts.append('<tie type="stop"/>')
        if tie_out:
            parts.append('<tie type="start"/>')
    parts.append(f"<voice>{voice}</voice><type>{ntype}</type>" + "<dot/>" * dots)
    if triplet:
        parts.append("<time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>")
    parts.append(f"<staff>{staff}</staff>")
    if pitch_fifths is not None and (tie_in or tie_out):
        parts.append("<notations>" + ('<tied type="stop"/>' if tie_in else "") + ('<tied type="start"/>' if tie_out else "") + "</notations>")
    parts.append("</note>")
    return "".join(parts)


# ---------------------------------------------------------------- self-check


def read_back(xml_text):
    """Reads the MusicXML this module writes and returns [(staff, start, end, pitch)] with ties joined.

    Ties are joined by time, as the app's importer does: a piece that is tied from the one before starts exactly where that
    one ends, for the same pitch in the same staff (file order does not matter, since voices are written one after another)."""
    import xml.etree.ElementTree as ET
    root = ET.fromstring(xml_text)
    pieces = []
    base = 0
    steps = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    for measure in root.iter("measure"):
        cursor, maxc, last_on = 0, 0, 0
        for el in measure:
            if el.tag == "backup":
                cursor -= int(el.find("duration").text)
            elif el.tag == "forward":
                cursor += int(el.find("duration").text)
            elif el.tag == "note":
                dur = int(el.find("duration").text)
                is_chord = el.find("chord") is not None
                on = last_on if is_chord else cursor
                if not is_chord:
                    last_on = cursor
                    cursor += dur
                if el.find("rest") is None:
                    p = el.find("pitch")
                    alter = int(p.find("alter").text) if p.find("alter") is not None else 0
                    midi = (int(p.find("octave").text) + 1) * 12 + steps[p.find("step").text] + alter
                    tie_in = any(t.get("type") == "stop" for t in el.findall("tie"))
                    tie_out = any(t.get("type") == "start" for t in el.findall("tie"))
                    pieces.append((int(el.find("staff").text), midi, base + on, base + on + dur, tie_in, tie_out))
            maxc = max(maxc, cursor)
        base += maxc
    result, open_chains = [], {}
    for staff, midi, start, end, tie_in, tie_out in sorted(pieces):
        key = (staff, midi)
        chain = open_chains.pop(key, None) if tie_in else None
        if tie_in and (chain is None or chain[1] != start):
            raise ValueError(f"a tie into {key} at {start} has nothing before it")
        s0 = chain[0] if chain else start
        if tie_out:
            if key in open_chains:
                raise ValueError(f"two ties open on {key} at {start}")
            open_chains[key] = (s0, end)
        else:
            result.append((staff, s0, end, midi))
    if open_chains:
        raise ValueError(f"unfinished ties: {open_chains}")
    return sorted(result)


def check(xml_text, staves):
    expected = sorted((staff, on, off, p) for staff, notes in staves.items() for on, off, p in notes)
    found = read_back(xml_text)
    if expected != found:
        only_a = [x for x in expected if x not in set(found)][:5]
        only_b = [x for x in found if x not in set(expected)][:5]
        raise SystemExit(f"CHECK FAILED: {len(expected)} MIDI notes, {len(found)} in the MusicXML.\n"
                         f"  only in the MIDI: {only_a}\n  only in the MusicXML: {only_b}")
    return len(expected)


if __name__ == "__main__":
    args = sys.argv[1:]
    upper = lower = None
    if "--upper" in args:
        i = args.index("--upper")
        upper = int(args[i + 1])
        del args[i:i + 2]
    if "--lower" in args:
        i = args.index("--lower")
        lower = int(args[i + 1])
        del args[i:i + 2]
    midi_path, out_path, title, composer = args[:4]
    text, staves, measures = convert(midi_path, title, composer, upper or 1, lower or 2)
    n = check(text, staves)
    open(out_path, "w", encoding="utf-8").write(text)
    print(f"wrote {out_path}: {len(measures)} measures, {n} notes, all of them matching the MIDI file")
