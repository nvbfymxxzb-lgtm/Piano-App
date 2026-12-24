"""Experiment branch only. The rule, written before any run:
- The measure is the app's own: each run's 95th percentile of key press to screen, paired within a round.
- `change` is compared with the geometric mean of `main` and `again` in the same round (t interval, 95%).
- SLOWER if the whole interval is above 1. NOT SLOWER BY A FIFTH if it is not, and the interval ends below 1.2.
  Otherwise UNDECIDED.
- `again` against `main` shows the noise; `oldpage` against main shows whether a slowdown is in the page's script."""
import json, math, os, statistics as st, sys

ARMS = ("main", "again", "change", "oldpage")
T95 = {8: 2.36, 9: 2.31, 10: 2.26, 11: 2.23, 12: 2.20, 13: 2.18, 14: 2.16, 15: 2.14, 16: 2.13}


def load(folder):
    runs = {}
    for name in sorted(os.listdir(folder)):
        arm, rep = name[:-5].rsplit("-", 1)
        d = json.load(open(os.path.join(folder, name)))
        keys = d.get("keyToScreenMs", [])
        if d.get("error") or d.get("result") != "pass" or len(keys) < 0.9 * d.get("keysSent", 1e9):
            print(f"left out {name}: {d.get('error') or d.get('result')}, {len(keys)} keys")
            continue
        runs[arm, int(rep)] = d
    return runs


def p95(d):
    k = sorted(d["keyToScreenMs"])
    return k[math.ceil(0.95 * len(k)) - 1]


def interval(logs):
    m, half = st.mean(logs), T95[len(logs)] * st.stdev(logs) / math.sqrt(len(logs))
    return math.exp(m), math.exp(m - half), math.exp(m + half)


def report(runs):
    rounds = [r for r in range(1, 17) if all((a, r) in runs for a in ARMS)]
    print(f"{len(rounds)} whole rounds")
    for a in ARMS:
        ds = [runs[a, r] for r in rounds]
        every = [v for d in ds for v in d["keyToScreenMs"]]
        print(f"{a:8} p95 median {st.median(map(p95, ds)):6.2f}  mean of all keys {st.mean(every):6.2f}  middle key {st.median(every):6.2f}"
              f"  over 33 ms {sum(v > 33 for v in every):3}  draw {st.median(d['drawMs'] for d in ds):7.1f}  runs " + " ".join(f"{p95(d):.0f}" for d in ds))
    if len(rounds) < 8:
        print("RESULT: too few rounds"); return
    log = {a: {r: math.log(p95(runs[a, r])) for r in rounds} for a in ARMS}
    base = {r: (log["main"][r] + log["again"][r]) / 2 for r in rounds}
    for name, logs in (("again / main", [log["again"][r] - log["main"][r] for r in rounds]),
                       ("change / main", [log["change"][r] - base[r] for r in rounds]),
                       ("oldpage / main", [log["oldpage"][r] - base[r] for r in rounds]),
                       ("change / oldpage", [log["change"][r] - log["oldpage"][r] for r in rounds])):
        mid, low, high = interval(logs)
        print(f"{name:17} {mid:.3f}  (95%: {low:.3f} to {high:.3f})  slower in {sum(x > 0 for x in logs)} of {len(logs)}")
        if name == "change / main":
            verdict = "SLOWER" if low > 1 else "NOT SLOWER BY A FIFTH" if high < 1.2 else "UNDECIDED"
    print("RESULT:", verdict)
    print("Keys, mean over the rounds (main and again together, change, oldpage):")
    for i in range(min(len(runs[a, r]["keyToScreenMs"]) for a in ARMS for r in rounds)):
        at = lambda *arms: st.mean(runs[a, r]["keyToScreenMs"][i] for a in arms for r in rounds)
        print(f"  key {i:2} {at('main', 'again'):6.1f} {at('change'):6.1f} {at('oldpage'):6.1f}")


if __name__ == "__main__":
    report(load(sys.argv[1]))
