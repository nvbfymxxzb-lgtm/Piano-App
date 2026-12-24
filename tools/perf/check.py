#!/usr/bin/env python3
"""Speed check for the cloud build (docs/UX-PLAN.md, "Speed budget").

Reads the files the app's performance run wrote (one per song and repetition, see App/PianoTutor/Services/PerfProbe.swift),
takes the median of the repetitions for each song, and compares it with a reference.

The reference: with --reference, the runs of main's app measured in the same cloud job, on the same simulator, taking
turns with this change's runs. Cloud machines differ a lot (the same code read 52 ms on one build and 74 ms on another,
9 December 2026), so a fixed number failed changes for running on a slow machine. When main's runs are missing or too
few (main's app did not build, say), the check falls back to tools/perf/baseline.json and says so. With a reference,
the fixed baseline is still printed for information, never failed on.

Rules, per song:
  1. Key press to the score update (the JavaScript call finishing), 95th percentile: at most 20% slower than the baseline.
  2. Score draw time: at most 50% slower than the baseline (DRAW_SLOWER_ALLOWED).
  3. Frame gaps over 50 ms during the run: at most 25% more than the baseline (STUTTERS_MORE_ALLOWED).

Why draw and stutters are looser: the first cloud runs (build of 090aaf0, 2 December 2026) measured Clair de Lune's
draw at 1401, 2094 and 2770 ms and its stutters at 59, 70 and 74 for the same code, while key-to-screen stayed within
about 10%. A real slowdown in those two (redrawing the score, or work added to every note) is far larger than that.
Single stutter counts can swing much further (The Entertainer, main against itself on one machine, 10 December 2026:
67, 40, 14, 38 against 67, 59, 37, 59). So when this check fails a slowdown (exit 1), the cloud build measures four more
runs of each app and runs it again on all eight (the second look, .github/workflows/build.yml).

Paired runs (12 December 2026, owner's choice): with main's runs as the reference, the runs pair up by repetition (run 3 of
this change and run 3 of main ran back to back). A measure over its limit fails only when the change is also over the
limit worked out from its partner in more than half of the pairs. One or two noisy runs can pull a median over the limit;
a real slowdown shows in most pairs. Calibration: over 71 builds, two identical apps put Clair de Lune's key-to-screen
medians as far as 33% apart (docs/UX-PLAN.md, "Speed check fairness").

Small baselines: a time limit is never tighter than the baseline plus a few milliseconds (KEY_FLOOR_MS, DRAW_FLOOR_MS).
On a shared cloud simulator a key-to-screen time of 8 ms can read 10 ms on the next run for no reason in the app;
20% of 8 ms is 1.6 ms, which would make the check fail by chance.

Record mode: when the baseline file does not exist, the measured numbers are printed as ready-to-commit JSON and the
check passes, but only when every song in EXPECTED_SONGS has enough usable runs, so an incomplete baseline is never
offered for committing.

A run is usable only if it saved a draw time, timed at least 90% of its keys, and its grade was a pass (the simulated
piano plays every note on time, so anything else means the run itself went wrong).

Usage: check.py RUNS_DIR [--reference MAIN_RUNS_DIR] [--baseline tools/perf/baseline.json] [--merge-into screenshots/results.json]
Exit status: 0 passed (or record mode), 1 slower than the budget, 2 the measurements are missing or unusable.
"""

import argparse
import glob
import json
import math
import os
import statistics
import subprocess
import sys

SLOWER_ALLOWED = 0.20      # key to screen: 20% slower than the baseline
DRAW_SLOWER_ALLOWED = 0.50 # score draw: 50% slower (draw time varies a lot on the shared simulator)
STUTTERS_MORE_ALLOWED = 0.25  # stutters over 50 ms: 25% more (single runs vary far more; see the second look in build.yml)
KEY_FLOOR_MS = 3.0         # key-to-screen limit is at least baseline + 3 ms
DRAW_FLOOR_MS = 25.0       # draw limit is at least baseline + 25 ms
# At least five extra stutters are always allowed, so a small count does not fail by chance. Measured with main's app
# on one machine (9 December 2026, four runs of the same code): Clair de Lune's count read 5, 8, 2 and 15. Work added
# to every note stalls dozens of frames more, far above five.
STUTTER_TOLERANCE = 5
MIN_REPETITIONS = 3        # a song needs at least this many usable runs (of five) to be judged
EXPECTED_SONGS = ("the-entertainer", "clair-de-lune")   # the songs the cloud build's performance run plays
MIN_MEASURED_SHARE = 0.9   # at least this share of the keys sent must have a key-to-screen time

LABEL = "SPEED CHECK"
# What the app is built from. When these match main's, this build compares main with itself: a calibration run that
# shows how far two identical apps land apart on one machine (docs/UX-PLAN.md, "Speed check fairness").
APP_CODE_PATHS = ("App", "PianoCore/Sources", "project.yml")


def percentile(values, p):
    """Nearest-rank percentile, the same definition the app uses."""
    if not values:
        return None
    ordered = sorted(values)
    rank = max(1, math.ceil(p * len(ordered)))
    return ordered[min(rank, len(ordered)) - 1]


def load_runs(runs_dir):
    runs = []
    for path in sorted(glob.glob(os.path.join(runs_dir, "*.json"))):
        try:
            with open(path) as f:
                data = json.load(f)
        except (OSError, ValueError) as e:
            data = {"error": f"unreadable: {e}"}
        data["_file"] = os.path.basename(path)
        runs.append(data)
    return runs


def run_problem(run):
    """Why a run cannot be used, or None."""
    if run.get("missing"):
        return "no result was saved"
    if run.get("error"):
        return run["error"]
    if "drawMs" not in run:
        return "no draw time"
    sent = run.get("keysSent", 0)
    measured = len(run.get("keyToScreenMs", []))
    if sent <= 0:
        return "no keys were played"
    if measured < MIN_MEASURED_SHARE * sent:
        return f"only {measured} of {sent} keys have a key-to-screen time"
    if run.get("result") != "pass":
        return f"the run was graded {run.get('result', 'nothing')!r}, not 'pass' (the simulated piano should pass)"
    return None


def summarize(runs):
    """Per song: the median over usable repetitions, plus what was left out."""
    songs = {}
    problems = []
    for run in runs:
        song = run.get("song") or run["_file"].rsplit("-", 1)[0].replace("perf-", "")
        problem = run_problem(run)
        entry = songs.setdefault(song, {"draw": [], "p95": [], "stutters": [], "results": [], "reps": [], "unusable": 0})
        if problem:
            entry["unusable"] += 1
            problems.append(f"{run['_file']}: {problem}")
            continue
        entry["draw"].append(float(run["drawMs"]))
        entry["p95"].append(float(percentile(run["keyToScreenMs"], 0.95)))
        entry["stutters"].append(int(run.get("stutters50", 0)))
        entry["results"].append(run.get("result", "?"))
        entry["reps"].append(os.path.splitext(run["_file"])[0].rsplit("-", 1)[-1])
    summary = {}
    for song, e in sorted(songs.items()):
        n = len(e["draw"])
        summary[song] = {
            "repetitions": n,
            "unusable": e["unusable"],
            "drawMs": round(statistics.median(e["draw"]), 1) if n else None,
            "keyToScreenP95Ms": round(statistics.median(e["p95"]), 2) if n else None,
            "stutters50": int(statistics.median_low(e["stutters"])) if n else None,
            "runsDrawMs": e["draw"],
            "runsKeyToScreenP95Ms": e["p95"],
            "runsStutters50": e["stutters"],
            "grades": e["results"],
            "runsRep": e["reps"],
        }
    return summary, problems


def time_limit(base, floor, slower=SLOWER_ALLOWED):
    return max(base * (1 + slower), base + floor)


def stutter_limit(base):
    return max(math.floor(base * (1 + STUTTERS_MORE_ALLOWED)), base + STUTTER_TOLERANCE)


def pairs_over(got, ref, key, limit_of):
    """(pairs over their own limit, pairs): this change's run against main's run of the same repetition."""
    mine = dict(zip(got.get("runsRep", []), got.get(key, [])))
    theirs = dict(zip(ref.get("runsRep", []), ref.get(key, [])))
    common = sorted(set(mine) & set(theirs))
    return sum(1 for r in common if mine[r] > limit_of(theirs[r])), len(common)


def compare(summary, baseline, name="baseline", paired=None):
    """Returns (lines, failures, missing): failures are slowdowns, missing are songs without enough usable runs.
    `name` says what the numbers are compared with, in the printed lines. `paired`: main's summary from the same job,
    whose runs pair with this change's by repetition (see "Paired runs" above)."""
    lines, failures, missing = [], [], []
    for song in sorted(set(summary) - set(baseline.get("songs", {}))):
        missing.append(f"{song}: measured, but not in the {name} (add it to the baseline on purpose)")
    for song, base in sorted(baseline.get("songs", {}).items()):
        got = summary.get(song)
        if not got or got["repetitions"] < MIN_REPETITIONS:
            missing.append(f"{song}: {got['repetitions'] if got else 0} usable runs, need {MIN_REPETITIONS}")
            continue
        checks = [
            ("key to screen p95", got["keyToScreenP95Ms"], base["keyToScreenP95Ms"], lambda b: time_limit(b, KEY_FLOOR_MS),
             "ms", "runsKeyToScreenP95Ms"),
            ("score draw", got["drawMs"], base["drawMs"], lambda b: time_limit(b, DRAW_FLOOR_MS, DRAW_SLOWER_ALLOWED),
             "ms", "runsDrawMs"),
            ("stutters over 50 ms", got["stutters50"], base["stutters50"], stutter_limit, "", "runsStutters50"),
        ]
        for what, value, was, limit_of, unit, key in checks:
            limit = limit_of(was)
            ok = value <= limit
            note = ""
            if not ok and paired and song in paired:
                over, n = pairs_over(got, paired[song], key, limit_of)
                if n >= MIN_REPETITIONS:
                    note = f"; over its partner's limit in {over} of {n} paired runs"
                    ok = over * 2 <= n
                    if ok:
                        note += ", not most, so passed"
            lines.append(f"{'ok  ' if ok else 'FAIL'} {song}: {what} {value}{unit} ({name} {was}{unit}, limit {round(limit, 2)}{unit}{note})")
            if not ok:
                failures.append(f"{song}: {what} {value}{unit} is over the limit of {round(limit, 2)}{unit} ({name} {was}{unit}{note})")
    return lines, failures, missing


def baseline_json(summary):
    return {
        "about": "Speed budget baseline for tools/perf/check.py: medians of the usable cloud simulator runs (up to five per song). "
                 "Replace only on purpose, from a cloud build of main, and note it in docs/STATUS.md.",
        "songs": {song: {"drawMs": s["drawMs"], "keyToScreenP95Ms": s["keyToScreenP95Ms"], "stutters50": s["stutters50"]}
                  for song, s in summary.items() if s["repetitions"] > 0},
    }


REFERENCE_NAME = "main on this machine"


def reference_from(ref_dir):
    """main's runs from the same job: (baseline-shaped dict or None, summary, why it cannot be used or None)."""
    ref_runs = load_runs(ref_dir) if os.path.isdir(ref_dir) else []
    ref_summary, ref_problems = summarize(ref_runs)
    for p in ref_problems:
        print(f"{LABEL}: main: left out {p}")
    for song, s in ref_summary.items():
        print(f"{LABEL}: main: {song}: {s['repetitions']} usable runs, draw {s['drawMs']} ms, key to screen p95 "
              f"{s['keyToScreenP95Ms']} ms, stutters over 50 ms {s['stutters50']}")
    short = [f"{song}: {ref_summary[song]['repetitions'] if song in ref_summary else 0} usable runs of main"
             for song in EXPECTED_SONGS if song not in ref_summary or ref_summary[song]["repetitions"] < MIN_REPETITIONS]
    if short:
        return None, ref_summary, "; ".join(short)
    return baseline_json(ref_summary), ref_summary, None


def app_code_identical(reference_commit, repo=".", paths=APP_CODE_PATHS):
    """True when HEAD and `reference_commit` hold the same app code (the same git objects at every path in `paths`),
    False when any differs, None when git cannot tell (a commit or path missing from the checkout)."""
    def objects(commit):
        found = []
        for path in paths:
            try:
                out = subprocess.run(["git", "-C", repo, "rev-parse", "--verify", "--quiet", f"{commit}:{path}"],
                                     capture_output=True, text=True, check=False)
            except OSError:
                return None
            if out.returncode != 0:
                return None
            found.append(out.stdout.strip())
        return found
    mine, theirs = objects("HEAD"), objects(reference_commit)
    if mine is None or theirs is None:
        return None
    return mine == theirs


def runs_by_file(runs):
    """The runs as results.json keeps them: every measurement, single key presses included, under the run's file name."""
    return {r["_file"]: {k: v for k, v in r.items() if k != "_file"} for r in runs}


def merge(path, runs, summary, verdict, reference=None):
    results = {}
    if os.path.exists(path):
        try:
            with open(path) as f:
                results = json.load(f)
        except (OSError, ValueError):
            results = {}
    results["perf"] = {"verdict": verdict, "summary": summary,
                       "runs": runs_by_file(runs)}
    if reference is not None:
        results["perf"]["reference"] = reference
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "w") as f:
        json.dump(results, f, indent=1, sort_keys=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("runs_dir")
    parser.add_argument("--baseline", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "baseline.json"))
    parser.add_argument("--reference", help="main's runs, measured in the same job on the same machine")
    parser.add_argument("--merge-into", help="add the measurements to this results.json")
    parser.add_argument("--reference-commit", help="main's commit, to say whether this build's app code is the same")
    args = parser.parse_args(argv)

    if args.reference_commit:
        same = app_code_identical(args.reference_commit)
        if same is True:
            print(f"{LABEL}: app code identical to main ({', '.join(APP_CODE_PATHS)}): this build measures main against "
                  "itself, so its numbers show the check's own noise.")
        elif same is False:
            print(f"{LABEL}: app code differs from main.")
        else:
            print(f"{LABEL}: cannot tell whether the app code matches main (commit {args.reference_commit} not in this checkout).")

    runs = load_runs(args.runs_dir)
    summary, problems = summarize(runs)
    for p in problems:
        print(f"{LABEL}: left out {p}")
    for song, s in summary.items():
        print(f"{LABEL}: {song}: {s['repetitions']} usable runs, draw {s['drawMs']} ms, key to screen p95 {s['keyToScreenP95Ms']} ms, "
              f"stutters over 50 ms {s['stutters50']} (grades {', '.join(s['grades']) or 'none'})")

    reference, ref_info = None, None
    if args.reference:
        reference, ref_summary, why = reference_from(args.reference)
        # Main's single runs too, so a slowdown can be compared key by key with main on the same machine.
        ref_info = {"used": reference is not None, "summary": ref_summary, "runs": runs_by_file(load_runs(args.reference))}
        if why:
            ref_info["why not"] = why
            print(f"{LABEL}: main's runs cannot be used ({why}), so this change is compared with the fixed baseline "
                  f"in {os.path.basename(args.baseline)} instead.")
        else:
            print(f"{LABEL}: comparing with main, measured on this machine in the same job.")

    if not any(s["repetitions"] > 0 for s in summary.values()):
        verdict = "no measurements"
        if args.merge_into:
            merge(args.merge_into, runs, summary, verdict, ref_info)
        print(f"{LABEL} FAILED: the performance run saved no usable measurements.")
        return 2

    if reference is None and not os.path.exists(args.baseline):
        short = [f"{song}: {summary[song]['repetitions'] if song in summary else 0} usable runs, need {MIN_REPETITIONS}"
                 for song in EXPECTED_SONGS if song not in summary or summary[song]["repetitions"] < MIN_REPETITIONS]
        verdict = "recorded (no baseline yet)" if not short else "incomplete (no baseline yet)"
        if args.merge_into:
            merge(args.merge_into, runs, summary, verdict, ref_info)
        if short:
            print(f"{LABEL} FAILED: record mode, but the performance run did not measure every song "
                  "(a problem with the run, not a slowdown). No baseline to commit from this run:")
            for m in short:
                print(f"  - {m}")
            return 2
        print(f"{LABEL}: no baseline at {args.baseline}. Record mode: passing. To set the baseline, commit this as that file:")
        print(json.dumps(baseline_json(summary), indent=2, sort_keys=True))
        return 0

    if reference is not None:
        if os.path.exists(args.baseline):
            with open(args.baseline) as f:
                fixed = json.load(f)
            info, _, _ = compare(summary, fixed)
            for line in info:
                print(f"{LABEL}: for information only, the fixed baseline: {line.replace('FAIL', 'over', 1)}")
        lines, failures, missing = compare(summary, reference, REFERENCE_NAME, paired=ref_info["summary"])
    else:
        with open(args.baseline) as f:
            baseline = json.load(f)
        lines, failures, missing = compare(summary, baseline)
    for line in lines:
        print(f"{LABEL}: {line}")
    verdict = "failed" if failures else ("incomplete" if missing else "passed")
    if args.merge_into:
        merge(args.merge_into, runs, summary, verdict, ref_info)
    if missing:
        print(f"{LABEL} FAILED: the performance run did not measure every song (a problem with the run, not a slowdown):")
        for m in missing:
            print(f"  - {m}")
    if failures:
        print(f"{LABEL} FAILED: this change is slower than the speed budget (docs/UX-PLAN.md):")
        for f in failures:
            print(f"  - {f}")
        return 1
    if missing:
        return 2
    print(f"{LABEL} passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
