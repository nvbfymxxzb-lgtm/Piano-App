"""Tests for the speed check. Run from the repository root: python3 -B -m unittest tools/perf/test_check.py"""

import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check  # noqa: E402

SONGS = ("the-entertainer", "clair-de-lune")


def run_file(song, draw=1500.0, key_ms=10.0, notes=100, stutters=0, **extra):
    """One repetition as the app writes it: every key at `key_ms`, except the slowest 10% at 1.5 x (so p95 is 1.5 x)."""
    slow = max(1, notes // 10)
    latencies = [key_ms] * (notes - slow) + [key_ms * 1.5] * slow
    data = {"song": song, "drawMs": draw, "keysSent": notes, "keyToScreenMs": latencies,
            "stutters50": stutters, "frameGapsOver50Ms": [60.0] * stutters, "result": "pass"}
    data.update(extra)
    return data


class SpeedCheckTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.runs = os.path.join(self.tmp.name, "runs")
        os.makedirs(self.runs)
        self.baseline = os.path.join(self.tmp.name, "baseline.json")

    def tearDown(self):
        self.tmp.cleanup()

    def write_runs(self, make):
        for rep in (1, 2, 3):
            for song in SONGS:
                with open(os.path.join(self.runs, f"perf-{song}-{rep}.json"), "w") as f:
                    json.dump(make(song, rep), f)

    def write_baseline(self):
        """The baseline is what record mode prints for runs like `run_file` with its defaults."""
        self.write_runs(lambda song, rep: run_file(song))
        summary, _ = check.summarize(check.load_runs(self.runs))
        with open(self.baseline, "w") as f:
            json.dump(check.baseline_json(summary), f)

    def check(self, *extra):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = check.main([self.runs, "--baseline", self.baseline, *extra])
        return code, out.getvalue()

    def test_passes_at_baseline(self):
        self.write_baseline()
        code, out = self.check()
        self.assertEqual(code, 0, out)
        self.assertIn("SPEED CHECK passed", out)

    def test_fails_when_key_to_screen_is_half_as_slow_again(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=15.0))
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("SPEED CHECK FAILED", out)
        self.assertIn("key to screen p95", out)

    def test_small_slowdown_within_budget_passes(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=11.0, draw=1700.0))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_fails_when_drawing_is_much_slower(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, draw=3000.0))
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("score draw", out)

    def test_draw_noise_within_half_again_passes(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, draw=2200.0))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def write_baseline_with_stutters(self, stutters):
        self.write_runs(lambda song, rep: run_file(song, stutters=stutters))
        summary, _ = check.summarize(check.load_runs(self.runs))
        with open(self.baseline, "w") as f:
            json.dump(check.baseline_json(summary), f)

    def test_stutters_up_to_a_quarter_more_pass(self):
        self.write_baseline_with_stutters(100)
        self.write_runs(lambda song, rep: run_file(song, stutters=125))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_stutters_over_a_quarter_more_fail(self):
        self.write_baseline_with_stutters(100)
        self.write_runs(lambda song, rep: run_file(song, stutters=126))
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("stutters over 50 ms", out)

    def test_fails_on_extra_stutters(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, stutters=6))
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("stutters over 50 ms", out)

    def test_a_few_extra_stutters_are_tolerated(self):
        # Same code on one machine read 5, 8, 2 and 15 stutters (Clair de Lune, 9 December 2026).
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, stutters=5))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_median_ignores_one_noisy_repetition(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=40.0, stutters=20) if rep == 2 else run_file(song))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_floor_keeps_tiny_baselines_from_flaking(self):
        self.write_runs(lambda song, rep: run_file(song, key_ms=2.0))
        summary, _ = check.summarize(check.load_runs(self.runs))
        with open(self.baseline, "w") as f:
            json.dump(check.baseline_json(summary), f)
        # p95 3 ms to 5.25 ms is 75% slower, but within the few-millisecond floor.
        self.write_runs(lambda song, rep: run_file(song, key_ms=3.5))
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_record_mode_without_baseline(self):
        self.write_runs(lambda song, rep: run_file(song))
        results = os.path.join(self.tmp.name, "results.json")
        with open(results, "w") as f:
            json.dump({"wait-one-slip": {"result": "pass"}}, f)
        code, out = self.check("--merge-into", results)
        self.assertEqual(code, 0, out)
        self.assertIn("Record mode", out)
        printed = json.loads(out[out.index("{"):])
        self.assertEqual(set(printed["songs"]), set(SONGS))
        self.assertEqual(printed["songs"]["the-entertainer"],
                         {"drawMs": 1500.0, "keyToScreenP95Ms": 15.0, "stutters50": 0})
        with open(results) as f:
            merged = json.load(f)
        self.assertEqual(merged["wait-one-slip"], {"result": "pass"})
        self.assertEqual(merged["perf"]["verdict"], "recorded (no baseline yet)")
        self.assertEqual(len(merged["perf"]["runs"]), 6)

    def test_record_mode_refuses_an_incomplete_baseline(self):
        self.write_runs(lambda song, rep: {"song": song, "missing": True} if song == "clair-de-lune" and rep > 1 else run_file(song))
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("did not measure every song", out)
        self.assertNotIn("commit this as that file", out)

    def test_record_mode_needs_both_songs(self):
        self.write_runs(lambda song, rep: run_file(song) if song == "the-entertainer" else {"song": song, "missing": True})
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("clair-de-lune: 0 usable runs", out)

    def test_song_missing_from_baseline_fails_as_a_run_problem(self):
        self.write_baseline()
        with open(self.baseline) as f:
            base = json.load(f)
        del base["songs"]["clair-de-lune"]
        with open(self.baseline, "w") as f:
            json.dump(base, f)
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("clair-de-lune: measured, but not in the baseline", out)
        self.assertIn("a problem with the run, not a slowdown", out)

    def test_run_that_did_not_pass_is_unusable(self):
        self.assertIn("graded 'fail'", check.run_problem(run_file("x", result="fail")))
        self.assertIn("graded 'nothing'", check.run_problem({k: v for k, v in run_file("x").items() if k != "result"}))
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, result="interrupted") if rep > 1 else run_file(song))
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("left out perf-the-entertainer-2.json: the run was graded 'interrupted'", out)

    def test_missing_runs_fail_with_their_own_label(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: {"song": song, "missing": True} if song == "clair-de-lune" and rep > 1 else run_file(song))
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("did not measure every song", out)

    def test_no_measurements_at_all_fails(self):
        self.write_runs(lambda song, rep: {"song": song, "missing": True})
        code, out = self.check()
        self.assertEqual(code, 2, out)
        self.assertIn("saved no usable measurements", out)

    def test_run_with_unmeasured_keys_is_left_out(self):
        self.assertIsNotNone(check.run_problem(run_file("x", notes=100) | {"keyToScreenMs": [10.0] * 50}))
        self.assertIsNone(check.run_problem(run_file("x")))

    def write_reference(self, make, reps=(1, 2, 3)):
        """main's runs from the same job, in their own folder."""
        ref = os.path.join(self.tmp.name, "main-runs")
        os.makedirs(ref, exist_ok=True)
        for rep in reps:
            for song in SONGS:
                with open(os.path.join(ref, f"perf-{song}-{rep}.json"), "w") as f:
                    json.dump(make(song, rep), f)
        return ref

    def test_slow_machine_passes_when_main_is_as_slow_on_it(self):
        # The fixed baseline was recorded on a fast machine; this machine runs everything twice as slowly.
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=20.0, draw=3500.0, stutters=4))
        ref = self.write_reference(lambda song, rep: run_file(song, key_ms=19.0, draw=3400.0, stutters=4))
        code, out = self.check("--reference", ref)
        self.assertEqual(code, 0, out)
        self.assertIn("comparing with main, measured on this machine", out)
        self.assertIn("main on this machine", out)
        self.assertIn("for information only, the fixed baseline: over", out)
        self.assertIn("SPEED CHECK passed", out)

    def test_slower_than_main_on_the_same_machine_fails(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=15.0))
        ref = self.write_reference(lambda song, rep: run_file(song))
        code, out = self.check("--reference", ref)
        self.assertEqual(code, 1, out)
        self.assertIn("key to screen p95 22.5ms is over the limit of 18.0ms (main on this machine 15.0ms; over its partner's limit in 3 of 3 paired runs)", out)

    def test_one_noisy_pair_cannot_fail_a_median(self):
        # The medians are 15 against 10 ms, over the 12 ms limit, but only pair 2 is over its own partner's limit
        # (pair 1: 10 against 8, limit 11; pair 3: 15 against 15).
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms={1: 10.0, 2: 15.0, 3: 15.0}[rep]))
        ref = self.write_reference(lambda song, rep: run_file(song, key_ms={1: 8.0, 2: 10.0, 3: 15.0}[rep]))
        code, out = self.check("--reference", ref)
        self.assertEqual(code, 0, out)
        self.assertIn("over its partner's limit in 1 of 3 paired runs, not most, so passed", out)

    def test_slowdown_in_most_pairs_fails(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms={1: 15.0, 2: 15.0, 3: 10.0}[rep]))
        ref = self.write_reference(lambda song, rep: run_file(song))
        code, out = self.check("--reference", ref)
        self.assertEqual(code, 1, out)
        self.assertIn("over its partner's limit in 2 of 3 paired runs", out)

    def test_falls_back_to_the_fixed_baseline_when_main_has_too_few_runs(self):
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=15.0))
        ref = self.write_reference(lambda song, rep: run_file(song, key_ms=15.0), reps=(1, 2))
        results = os.path.join(self.tmp.name, "results.json")
        code, out = self.check("--reference", ref, "--merge-into", results)
        self.assertEqual(code, 1, out)
        self.assertIn("main's runs cannot be used", out)
        self.assertIn("(baseline 15.0ms", out)
        with open(results) as f:
            merged = json.load(f)
        self.assertFalse(merged["perf"]["reference"]["used"])

    def test_results_keep_every_key_press_of_both_apps(self):
        # A slowdown is looked into key by key, this change against main on the same machine.
        self.write_baseline()
        self.write_runs(lambda song, rep: run_file(song, key_ms=15.0))
        ref = self.write_reference(lambda song, rep: run_file(song, key_ms=10.0 + rep))
        results = os.path.join(self.tmp.name, "results.json")
        code, out = self.check("--reference", ref, "--merge-into", results)
        with open(results) as f:
            perf = json.load(f)["perf"]
        self.assertEqual(sorted(perf["reference"]["runs"]), sorted(perf["runs"]))
        self.assertEqual(len(perf["reference"]["runs"]), 6)
        self.assertEqual(perf["runs"]["perf-clair-de-lune-2.json"], run_file("clair-de-lune", key_ms=15.0))
        self.assertEqual(perf["reference"]["runs"]["perf-clair-de-lune-2.json"], run_file("clair-de-lune", key_ms=12.0))

    def test_missing_reference_folder_falls_back(self):
        self.write_baseline()
        code, out = self.check("--reference", os.path.join(self.tmp.name, "no-such-folder"))
        self.assertEqual(code, 0, out)
        self.assertIn("main's runs cannot be used", out)

    def test_reference_works_without_a_fixed_baseline(self):
        self.write_runs(lambda song, rep: run_file(song))
        ref = self.write_reference(lambda song, rep: run_file(song))
        code, out = self.check("--reference", ref)
        self.assertEqual(code, 0, out)
        self.assertNotIn("Record mode", out)
        self.assertIn("SPEED CHECK passed", out)

    def git_repo(self):
        repo = os.path.join(self.tmp.name, "repo")
        os.makedirs(os.path.join(repo, "App"))
        os.makedirs(os.path.join(repo, "PianoCore", "Sources"))
        os.makedirs(os.path.join(repo, "docs"))
        def write(path, text):
            with open(os.path.join(repo, path), "w") as f:
                f.write(text)
        def commit(message):
            subprocess.run(["git", "-C", repo, "add", "-A"], check=True)
            subprocess.run(["git", "-C", repo, "-c", "user.name=t", "-c", "user.email=t@example.org",
                            "commit", "-q", "-m", message], check=True)
            return subprocess.run(["git", "-C", repo, "rev-parse", "HEAD"], check=True,
                                  capture_output=True, text=True).stdout.strip()
        subprocess.run(["git", "init", "-q", repo], check=True)
        write("App/View.swift", "one")
        write("PianoCore/Sources/Core.swift", "core")
        write("project.yml", "name: app")
        write("docs/STATUS.md", "status")
        return repo, write, commit

    def test_app_code_identical_after_a_docs_only_change(self):
        repo, write, commit = self.git_repo()
        main = commit("main")
        write("docs/STATUS.md", "new status")
        commit("docs only")
        self.assertIs(check.app_code_identical(main, repo), True)

    def test_app_code_differs_after_an_app_change(self):
        repo, write, commit = self.git_repo()
        main = commit("main")
        write("App/View.swift", "two")
        commit("app change")
        self.assertIs(check.app_code_identical(main, repo), False)

    def test_app_code_differs_after_a_project_change(self):
        repo, write, commit = self.git_repo()
        main = commit("main")
        write("project.yml", "name: app2")
        commit("project change")
        self.assertIs(check.app_code_identical(main, repo), False)

    def test_app_code_unknown_for_a_missing_commit(self):
        repo, _, commit = self.git_repo()
        commit("main")
        self.assertIsNone(check.app_code_identical("0" * 40, repo))

    def test_percentile_is_nearest_rank(self):
        self.assertEqual(check.percentile(list(range(1, 101)), 0.95), 95)
        self.assertEqual(check.percentile([7.0], 0.95), 7.0)
        self.assertIsNone(check.percentile([], 0.95))


if __name__ == "__main__":
    unittest.main()
