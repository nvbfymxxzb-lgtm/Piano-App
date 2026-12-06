"""Scale check: any scale run of 8 or more notes in a song must use the standard scale fingering.

The tables are the corrected fingering guide's one-octave scale fingerings (Part 3; the same as the common teaching
charts, e.g. R. T. Kelley's scale chart). A run counts when 8 or more notes in a row move by step in one direction and
all belong to the song's key (major, or harmonic minor). Only the inner notes are compared: the first and last finger
of a run depend on what comes before and after.

Today no song has such a run, so this is a guard for new songs. On its own, the generator does not reproduce the table
for black-key scales (see docs/FINGERING.md, "Scale table check"); a song with a long run would fail here first.

Run: python3 -B -m unittest tools/test_scale_runs.py
"""
import glob
import json
import os
import re
import sys
import unittest

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import draft_fingerings as d  # noqa: E402

CONTENT = os.path.join(TOOLS, "..", "PianoCore", "Sources", "Curriculum", "Content")
MIN_RUN = 8

# Key name: (right hand, left hand), one octave going up, tonic to tonic.
MAJOR = {
    "C": ("12312345", "54321321"), "G": ("12312345", "54321321"), "D": ("12312345", "54321321"),
    "A": ("12312345", "54321321"), "E": ("12312345", "54321321"), "B": ("12312345", "43214321"),
    "F": ("12341234", "54321321"), "Bb": ("41231234", "32143213"), "Eb": ("31234123", "32143213"),
    "Ab": ("34123123", "32143213"), "Db": ("23123412", "32143213"), "Gb": ("23412312", "43213214"),
}
MINOR = {
    "A": ("12312345", "54321321"), "E": ("12312345", "54321321"), "D": ("12312345", "54321321"),
    "G": ("12312345", "54321321"), "C": ("12312345", "54321321"), "B": ("12312345", "43214321"),
    "F": ("12341234", "54321321"), "Bb": ("21231234", "21321432"), "Eb": ("31234123", "21432132"),
    "Ab": ("34123123", "32132143"), "C#": ("34123123", "32143213"), "F#": ("23123123", "43213214"),
}
MAJOR_BY_FIFTHS = {0: "C", 1: "G", 2: "D", 3: "A", 4: "E", 5: "B", 6: "Gb", 7: "Db", -1: "F", -2: "Bb", -3: "Eb",
                   -4: "Ab", -5: "Db", -6: "Gb", -7: "B"}
MINOR_BY_FIFTHS = {0: "A", 1: "E", 2: "B", 3: "F#", 4: "C#", 5: "Ab", 6: "Eb", -1: "D", -2: "G", -3: "C", -4: "F",
                   -5: "Bb", -6: "Eb"}
PITCH_CLASS = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "Ab": 8, "A": 9,
               "Bb": 10, "B": 11}
MAJOR_STEPS = [0, 2, 4, 5, 7, 9, 11]
MINOR_STEPS = [0, 2, 3, 5, 7, 8, 11]          # harmonic minor, as the table assumes


def expected_finger(midi, tonic, minor, right_hand):
    """The table's finger for one inner note of a run."""
    steps = MINOR_STEPS if minor else MAJOR_STEPS
    degree = steps.index((midi - PITCH_CLASS[tonic]) % 12)
    table = (MINOR if minor else MAJOR)[tonic][0 if right_hand else 1]
    # The table goes up: the left hand's tonic is its first digit inside a run, the right hand's too.
    return int(table[degree])


def scale_runs(seq, tonic, minor):
    """(start, end) of every run of MIN_RUN or more stepwise notes in one direction, all in the key."""
    steps = MINOR_STEPS if minor else MAJOR_STEPS
    in_key = {(PITCH_CLASS[tonic] + s) % 12 for s in steps}
    runs, i = [], 0
    while i < len(seq) - 1:
        direction = 1 if seq[i + 1][0] > seq[i][0] else -1
        j = i
        while (j + 1 < len(seq) and 0 < (seq[j + 1][0] - seq[j][0]) * direction <= 3
               and seq[j][0] % 12 in in_key and seq[j + 1][0] % 12 in in_key):
            j += 1
        if j - i + 1 >= MIN_RUN:
            runs.append((i, j))
        i = max(j, i + 1)
    return runs


def mismatches(seq, tonic, minor, right_hand):
    """Inner notes of scale runs whose finger differs from the table: [(index, midi, finger, expected)]."""
    out = []
    for start, end in scale_runs(seq, tonic, minor):
        for k in range(start + 1, end):
            midi, finger = seq[k]
            want = expected_finger(midi, tonic, minor, right_hand)
            if finger != want:
                out.append((k, midi, finger, want))
    return out


def song_lines():
    """Every song's fingered lines: (song id, part, right hand?, key fifths, minor?, [(midi, finger)])."""
    for path in sorted(glob.glob(os.path.join(CONTENT, "songs", "*.json"))):
        song = json.load(open(path))
        if "source" in song:
            source = song["source"]
            fifths, minor = source.get("keyFifths", 0), bool(source.get("minor"))
            for part in ("rh", "rh2", "lh", "lh2"):
                if part not in source:
                    continue
                seq = []
                for token in d.TOKEN.findall(source[part]):
                    m = re.match(r"^([A-G][#b]?\d)(:[^~/]+)?(~)?/([1-5])$", token)
                    if m:
                        seq.append((d.midi_of(m.group(1)), int(m.group(4))))
                yield song["id"], part, part.startswith("rh"), fifths, minor, seq
        else:
            xml = open(os.path.join(CONTENT, "scores", song["scoreFile"])).read()
            fifths = int(re.search(r"<fifths>(-?\d+)", xml).group(1))
            mode = re.search(r"<mode>(\w+)", xml)
            minor = bool(mode and mode.group(1) == "minor")
            parts = {}
            for line in xml.split("\n"):
                if "<fingering>" not in line:
                    continue
                staff = d._int_tag(line, "staff") or 1
                voice = d._text_tag(line, "voice") or "1"
                midi = ((d._int_tag(line, "octave") + 1) * 12 + d.LETTER[d._text_tag(line, "step")]
                        + (d._int_tag(line, "alter") or 0))
                parts.setdefault((staff, voice), []).append((midi, int(re.search(r"<fingering>(\d)", line).group(1))))
            for (staff, voice), seq in parts.items():
                yield song["id"], f"staff {staff} voice {voice}", staff == 1, fifths, minor, seq


class ScaleRunsUseTheTable(unittest.TestCase):
    def test_the_check_itself(self):
        c_major = [60, 62, 64, 65, 67, 69, 71, 72]
        self.assertEqual(mismatches(list(zip(c_major, [1, 2, 3, 1, 2, 3, 4, 5])), "C", False, True), [])
        self.assertEqual(len(mismatches(list(zip(c_major, [1, 2, 3, 4, 1, 2, 3, 4])), "C", False, True)), 4)
        down = list(reversed(c_major))
        self.assertEqual(mismatches(list(zip(down, [1, 2, 3, 1, 2, 3, 4, 5])), "C", False, False), [])
        self.assertEqual(scale_runs(list(zip(c_major[:7], [1] * 7)), "C", False), [], "seven notes is not a run")
        self.assertEqual(scale_runs(list(zip([60, 62, 63, 65, 67, 69, 71, 72], [1] * 8)), "C", False), [],
                         "a note outside the key breaks the run")
        b_flat = [58, 60, 62, 63, 65, 67, 69, 70]
        self.assertEqual(mismatches(list(zip(b_flat, [4, 1, 2, 3, 1, 2, 3, 4])), "Bb", False, True), [])

    def test_every_song(self):
        found = []
        for song, part, right_hand, fifths, minor, seq in song_lines():
            tonic = (MINOR_BY_FIFTHS if minor else MAJOR_BY_FIFTHS)[fifths]
            for k, midi, finger, want in mismatches(seq, tonic, minor, right_hand):
                found.append(f"{song} {part} note {k + 1}: finger {finger}, the scale table says {want}")
        self.assertEqual(found, [], "\n".join(found))


if __name__ == "__main__":
    unittest.main()
