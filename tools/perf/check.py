#!/usr/bin/env python3
"""Speed check for the cloud build (docs/UX-PLAN.md, "Speed budget").

Reads the files the app's performance run wrote (one per song and repetition, see App/PianoTutor/Services/PerfProbe.swift),
takes the median of the repetitions for each song, and compares it with tools/perf/baseline.json.

Rules, per song:
  1. Key press to the score update (the JavaScript call finishing), 95th percentile: at most 20% slower than the baseline.
  2. Score draw time: at most 50% slower than the baseline (DRAW_SLOWER_ALLOWED).
  3. Frame gaps over 50 ms during the run: at most 25% more than the baseline (STUTTERS_MORE_ALLOWED).

Why draw and stutters are looser: the first cloud runs (build of 090aaf0, 2 December 2026) measured Clair de Lune's
draw at 1401, 2094 and 2770 ms and its stutters at 59, 70 and 74 for the same code, while key-to-screen stayed within
about 10%. A real slowdown in those two (redrawing the score, or work added to every note) is far larger than that.

Small baselines: a time limit is never tighter than the baseline plus a few milliseconds (KEY_FLOOR_MS, DRAW_FLOOR_MS).
On a shared cloud simulator a key-to-screen time of 8 ms can read 10 ms on the next run for no reason in the app;
20% of 8 ms is 1.6 ms, which would make the check fail by chance.

Record mode: when the baseline file does not exist, the measured numbers are printed as ready-to-commit JSON and the
check passes, but only when every song in EXPECTED_SONGS has enough usable runs, so an incomplete baseline is never
offered for committing.

A run is usable only if it saved a draw time, timed at least 90% of its keys, and its grade was a pass (the simulated
piano plays every note on time, so anything else means the run itself went wrong).

Usage: check.py RUNS_DIR [--baseline tools/perf/baseline.json] [--merge-into screenshots/results.json]
Exit status: 0 passed (or record mode), 1 slower than the budget, 2 the measurements are missing or unusable.
"""

import argparse
import glob
import json
import math
import os
import statistics
import sys

SLOWER_ALLOWED = 0.20      # key to screen: 20% slower than the baseline
DRAW_SLOWER_ALLOWED = 0.50 # score draw: 50% slower (draw time varies a lot on the shared simulator)
STUTTERS_MORE_ALLOWED = 0.25  # stutters over 50 ms: 25% more (counts vary about 15% run to run)
KEY_FLOOR_MS = 3.0         # key-to-screen limit is at least baseline + 3 ms
DRAW_FLOOR_MS = 25.0       # draw limit is at least baseline + 25 ms
# At least one extra stutter is always allowed, so a tiny baseline does not fail by chance.
STUTTER_TOLERANCE = 1
MIN_REPETITIONS = 3        # a song needs at least this many usable runs (of five) to be judged
EXPECTED_SONGS = ("the-entertainer", "clair-de-lune")   # the songs the cloud build's performance run plays
MIN_MEASURED_SHARE = 0.9   # at least this share of the keys sent must have a key-to-screen time

LABEL = "SPEED CHECK"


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
        entry = songs.setdefault(song, {"draw": [], "p95": [], "stutters": [], "results": [], "unusable": 0})
        if problem:
            entry["unusable"] += 1
            problems.append(f"{run['_file']}: {problem}")
            continue
        entry["draw"].append(float(run["drawMs"]))
        entry["p95"].append(float(percentile(run["keyToScreenMs"], 0.95)))
        entry["stutters"].append(int(run.get("stutters50", 0)))
        entry["results"].append(run.get("result", "?"))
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
        }
    return summary, problems


def time_limit(base, floor, slower=SLOWER_ALLOWED):
    return max(base * (1 + slower), base + floor)


def stutter_limit(base):
    return max(math.floor(base * (1 + STUTTERS_MORE_ALLOWED)), base + STUTTER_TOLERANCE)


def compare(summary, baseline):
    """Returns (lines, failures, missing): failures are slowdowns, missing are songs without enough usable runs."""
    lines, failures, missing = [], [], []
    for song in sorted(set(summary) - set(baseline.get("songs", {}))):
        missing.append(f"{song}: measured, but not in the baseline (add it to the baseline on purpose)")
    for song, base in sorted(baseline.get("songs", {}).items()):
        got = summary.get(song)
        if not got or got["repetitions"] < MIN_REPETITIONS:
            missing.append(f"{song}: {got['repetitions'] if got else 0} usable runs, need {MIN_REPETITIONS}")
            continue
        checks = [
            ("key to screen p95", got["keyToScreenP95Ms"], base["keyToScreenP95Ms"], time_limit(base["keyToScreenP95Ms"], KEY_FLOOR_MS), "ms"),
            ("score draw", got["drawMs"], base["drawMs"], time_limit(base["drawMs"], DRAW_FLOOR_MS, DRAW_SLOWER_ALLOWED), "ms"),
            ("stutters over 50 ms", got["stutters50"], base["stutters50"], stutter_limit(base["stutters50"]), ""),
        ]
        for name, value, was, limit, unit in checks:
            ok = value <= limit
            lines.append(f"{'ok  ' if ok else 'FAIL'} {song}: {name} {value}{unit} (baseline {was}{unit}, limit {round(limit, 2)}{unit})")
            if not ok:
                failures.append(f"{song}: {name} {value}{unit} is over the limit of {round(limit, 2)}{unit} (baseline {was}{unit})")
    return lines, failures, missing


def baseline_json(summary):
    return {
        "about": "Speed budget baseline for tools/perf/check.py: medians of the usable cloud simulator runs (up to five per song). "
                 "Replace only on purpose, from a cloud build of main, and note it in docs/STATUS.md.",
        "songs": {song: {"drawMs": s["drawMs"], "keyToScreenP95Ms": s["keyToScreenP95Ms"], "stutters50": s["stutters50"]}
                  for song, s in summary.items() if s["repetitions"] > 0},
    }


def merge(path, runs, summary, verdict):
    results = {}
    if os.path.exists(path):
        try:
            with open(path) as f:
                results = json.load(f)
        except (OSError, ValueError):
            results = {}
    results["perf"] = {"verdict": verdict, "summary": summary,
                       "runs": {r["_file"]: {k: v for k, v in r.items() if k != "_file"} for r in runs}}
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "w") as f:
        json.dump(results, f, indent=1, sort_keys=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("runs_dir")
    parser.add_argument("--baseline", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "baseline.json"))
    parser.add_argument("--merge-into", help="add the measurements to this results.json")
    args = parser.parse_args(argv)

    runs = load_runs(args.runs_dir)
    summary, problems = summarize(runs)
    for p in problems:
        print(f"{LABEL}: left out {p}")
    for song, s in summary.items():
        print(f"{LABEL}: {song}: {s['repetitions']} usable runs, draw {s['drawMs']} ms, key to screen p95 {s['keyToScreenP95Ms']} ms, "
              f"stutters over 50 ms {s['stutters50']} (grades {', '.join(s['grades']) or 'none'})")

    if not any(s["repetitions"] > 0 for s in summary.values()):
        verdict = "no measurements"
        if args.merge_into:
            merge(args.merge_into, runs, summary, verdict)
        print(f"{LABEL} FAILED: the performance run saved no usable measurements.")
        return 2

    if not os.path.exists(args.baseline):
        short = [f"{song}: {summary[song]['repetitions'] if song in summary else 0} usable runs, need {MIN_REPETITIONS}"
                 for song in EXPECTED_SONGS if song not in summary or summary[song]["repetitions"] < MIN_REPETITIONS]
        verdict = "recorded (no baseline yet)" if not short else "incomplete (no baseline yet)"
        if args.merge_into:
            merge(args.merge_into, runs, summary, verdict)
        if short:
            print(f"{LABEL} FAILED: record mode, but the performance run did not measure every song "
                  "(a problem with the run, not a slowdown). No baseline to commit from this run:")
            for m in short:
                print(f"  - {m}")
            return 2
        print(f"{LABEL}: no baseline at {args.baseline}. Record mode: passing. To set the baseline, commit this as that file:")
        print(json.dumps(baseline_json(summary), indent=2, sort_keys=True))
        return 0

    with open(args.baseline) as f:
        baseline = json.load(f)
    lines, failures, missing = compare(summary, baseline)
    for line in lines:
        print(f"{LABEL}: {line}")
    verdict = "failed" if failures else ("incomplete" if missing else "passed")
    if args.merge_into:
        merge(args.merge_into, runs, summary, verdict)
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
