"""Checks the fingering search against trying every fingering (the guide's sanity check, and Parncutt et al. 1997, whose
own program tried every fingering of fragments up to 8 notes).

Run: python3 -B -m unittest tools/test_draft_fingerings.py
"""
import math
import os
import random
import re
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import draft_fingerings as d  # noqa: E402


def brute_force(notes, hand_dir, level, gaps, bass=()):
    """The lowest total_cost over every fingering, by depth-first search. Every cost term is zero or more, so a branch
    whose cost so far is already above the best is skipped; that changes how long it takes, not the answer."""
    policy = d.Policy(level, bass)
    gaps = d.with_resets(gaps, policy.bass)
    n = len(notes)
    best = [math.inf, None]

    def visit(path, cost):
        if cost >= best[0]:
            return
        if len(path) == n:
            best[0], best[1] = cost, list(path)
            return
        i = len(path)
        for f in range(1, 6):
            step = d._unary_cost(i, f, notes, policy)
            if i == 0:
                step += 0.1 * abs(f - 3)
            if i >= 1:
                step += d._pair_cost(path[-1], notes[i - 1], f, notes[i], hand_dir, policy, gaps[i])
            if i >= 2:
                step += d._triple_cost(path[-2], path[-1], f, notes[i - 2], notes[i - 1], notes[i], hand_dir, policy,
                                       d._move_moment(notes, gaps, i))
            path.append(f)
            visit(path, cost + step)
            path.pop()

    visit([], 0.0)
    return best[0], best[1]


def fragment(rng, n):
    """A random line: mostly steps and small skips, some leaps and repeated notes, white and black keys."""
    notes = [rng.randint(55, 76)]
    for _ in range(n - 1):
        move = rng.choice([0, 1, -1, 2, -2, 2, -2, 3, -3, 4, -4, 5, -5, 7, -7, 12, -12])
        notes.append(max(36, min(96, notes[-1] + move)))
    gaps = [False] + [rng.random() < 0.25 for _ in range(n - 1)]
    return notes, gaps


class SearchMatchesBruteForce(unittest.TestCase):
    def check(self, notes, hand_dir, level, gaps, bass=()):
        policy = d.Policy(level, bass)
        unary = [[d._unary_cost(i, f, notes, policy) for f in range(6)] for i in range(len(notes))]
        found = d._optimal_sequence(notes, hand_dir, policy, d.with_resets(gaps, policy.bass), unary)
        found_cost = d.total_cost(notes, found, hand_dir, level, gaps, bass)
        best_cost, best = brute_force(notes, hand_dir, level, gaps, bass)
        # The brute force's own sum agrees with total_cost, so both use the same definition of the cost.
        self.assertTrue(math.isclose(d.total_cost(notes, best, hand_dir, level, gaps, bass), best_cost, abs_tol=1e-9))
        self.assertTrue(math.isclose(found_cost, best_cost, abs_tol=1e-9),
                        f"notes {notes} hand {hand_dir} level {level} gaps {gaps}: search {found} costs {found_cost}, "
                        f"best {best} costs {best_cost}")

    def test_short_fragments_every_level_both_hands(self):
        rng = random.Random(1997)
        for n in range(2, 7):
            for _ in range(40):
                notes, gaps = fragment(rng, n)
                bass = [i for i in range(n) if gaps[i] and rng.random() < 0.5]
                self.check(notes, rng.choice([1, -1]), rng.choice([1, 2, 3, 4, 5, 6]), gaps, bass)

    def test_eight_note_fragments(self):
        rng = random.Random(8)
        for _ in range(12):
            notes, gaps = fragment(rng, 8)
            self.check(notes, rng.choice([1, -1]), rng.choice([1, 3, 4, 6]), gaps)

    def test_known_lines(self):
        # Ode to Joy's opening, a C major scale with its thumb turn, the Für Elise turn, a left-hand bass leap.
        self.check([64, 64, 65, 67, 67, 65, 64, 62], 1, 1, [False] * 8)
        self.check([60, 62, 64, 65, 67, 69, 71, 72], 1, 3, [False] * 8)
        self.check([76, 75, 76, 75, 76, 71, 74, 72], 1, 5, [False] * 8)
        self.check([60, 62, 50, 55, 43], -1, 3, [False, False, True, False, True])
        # A waltz bass: G2 and D2 under chords, each after a chord.
        self.check([43, 38, 43, 38], -1, 4, [False, True, True, True], [0, 1, 2, 3])


class ChordsAsInTheApp(unittest.TestCase):
    """The app fingers the chords (FingeringRules.swift) and this script the lines through them, by the same rule."""

    # Keys and fingers thumb side first, the hand (1 right, -1 left), the cost, and the cost when the chord is rolled.
    # FingeringRulesTests.testChordCostsMatchTheDraftGenerator has the same list.
    COSTS = [
        ([60, 64, 67], (1, 3, 5), 1, 0.0, 0.0),
        ([75, 81, 84, 87], (1, 2, 4, 5), 1, 11.125, 7.0),
        ([75, 81, 84, 87], (1, 3, 4, 5), 1, 12.0, 10.0),
        ([69, 64, 57], (1, 2, 5), -1, 3.5, 3.5),
        ([69, 64, 57], (1, 3, 5), -1, 11.5, 11.5),
        ([66, 72, 78], (1, 2, 5), 1, 8.125, 4.0),
        ([60, 48, 36], (1, 3, 5), -1, None, None),
    ]

    def test_costs(self):
        for keys, fingers, hand, cost, rolled in self.COSTS:
            self.assertEqual(d.chord_cost(keys, fingers, hand), cost, (keys, fingers))
            self.assertEqual(d.chord_cost(keys, fingers, hand, rolled=True), rolled, (keys, fingers))

    def test_the_span_table_is_the_apps(self):
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "PianoCore", "Sources", "PracticeEngine", "FingeringRules.swift")
        with open(path, encoding="utf-8") as f:
            swift = f.read()
        rows = re.findall(r"(\d)(\d): Spans\(minPrac: (-?\d+), minComf: (-?\d+), minRel: (-?\d+), maxRel: (-?\d+), maxComf: (-?\d+), maxPrac: (-?\d+)\)", swift)
        table = {(int(r[0]), int(r[1])): tuple(int(x) for x in r[2:]) for r in rows}
        self.assertEqual(table, {k: v for k, v in d.SPANS.items() if k[0] < k[1]})
        self.assertEqual(float(re.search(r"outsideTheHand = ([\d.]+)", swift).group(1)), d.OUTSIDE_THE_HAND)

    def test_a_held_key_keeps_its_finger(self):
        # The thumb holds A3 while the left hand plays on below it: no thumb there, and no finger past the held one's side.
        held = [(0, 24, 57, 1)]
        clash = d.held_clashes({"midi": 52, "on": 12, "dur": 12}, held, [], -1)
        self.assertIn(1, clash)
        self.assertNotIn(4, clash)
        # Once A3 is up, every finger is free again.
        self.assertEqual(d.held_clashes({"midi": 52, "on": 24, "dur": 12}, held, [], -1), set())


class BassUnderChords(unittest.TestCase):
    def test_gymnopedie_bass_takes_the_little_finger(self):
        # The bass on beat 1, the chord above it on beat 2, in another voice of the left hand.
        bass = "G2:h. | D2:h. | G2:h. | D2:h."
        chords = "r:q [B3 D4 F#4]:h | r:q [A3 C#4 F#4]:h | r:q [B3 D4 F#4]:h | r:q [A3 C#4 F#4]:h"
        fingers = [int(f) for f in __import__("re").findall(r"/([1-5])", d.draft(bass, -1, 4, [chords]))]
        self.assertEqual(fingers, [5, 5, 5, 5])

    def test_a_line_without_chords_is_unchanged(self):
        self.assertEqual(d.bass_under_chords([(0, 43), (1, 50)], {0: {43}, 1: {50}}), [])
        self.assertEqual(d.bass_under_chords([(0, 43)], {0: {43}, 1: {55, 59}}), [0])
        self.assertEqual(d.bass_under_chords([(0, 48)], {0: {48}, 1: {52, 55}}), [0], "C, then E and G above it")
        self.assertEqual(d.bass_under_chords([(0, 43)], {0: {43}, 1: {45, 59}}), [], "a chord starting a step above")

    def test_waltz_bass_keeps_the_little_finger_through_a_step(self):
        # Brahms Lullaby: C C C B under close chords. Level 3: every bass note on 5, the step down included.
        bass = "C3:q r r | C3:q r r | C3:q r r | B2:q r r"
        chords = "r:q [E3 G3] [E3 G3] | r:q [E3 G3] [E3 G3] | r:q [E3 G3] [E3 G3] | r:q [F3 G3] [F3 G3]"
        fingers = [int(f) for f in __import__("re").findall(r"/([1-5])", d.draft(bass, -1, 3, [chords]))]
        self.assertEqual(fingers, [5, 5, 5, 5])


if __name__ == "__main__":
    unittest.main()
