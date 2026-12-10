#!/usr/bin/env python3
"""Prints a short summary of the app's crash reports (.ips files) from the cloud Mac, for the build log.

The simulator writes an app's crash reports to ~/Library/Logs/DiagnosticReports on the Mac. An .ips file is one JSON
line (the header), then one JSON object (the report). This prints, for each report: when, the exception and
termination reason, and the crashed thread's top frames, so a screenshot that shows the home screen instead of the app
(26c, large-text Progress) can be explained.

With --fail it exits with 1 when there is any report, so the build can fail on a crash (it does since the large-text
crash was fixed, PR #24 and UX plan 5.6).

Usage: crash_summary.py [DIR] [--name PianoTutor] [--frames 25] [--fail]
"""

import argparse
import glob
import json
import os
import sys


def summarize(path, frames):
    with open(path, errors="replace") as f:
        text = f.read()
    first, _, rest = text.partition("\n")
    try:
        header = json.loads(first)
        report = json.loads(rest)
    except ValueError as e:
        return [f"{os.path.basename(path)}: could not read ({e})"]
    lines = [f"{os.path.basename(path)}  {header.get('timestamp', '')}  {header.get('app_name', '')} {header.get('app_version', '')}"]
    exc = report.get("exception", {})
    if exc:
        lines.append(f"  exception: {exc.get('type', '')} {exc.get('signal', '')} {exc.get('subtype', '')}".rstrip())
    term = report.get("termination", {})
    if term:
        lines.append(f"  termination: {term.get('namespace', '')} {term.get('indicator', '')}".rstrip())
    # Messages such as a Swift fatal error ("Index out of range") are kept under "asi".
    for owner, messages in report.get("asi", {}).items():
        for m in messages:
            lines.append(f"  message ({owner}): {m}")
    images = report.get("usedImages", [])
    threads = report.get("threads", [])
    crashed = next((t for t in threads if t.get("triggered")), threads[report.get("faultingThread", 0)] if threads else None)
    if crashed:
        lines.append("  crashed thread:")
        for fr in crashed.get("frames", [])[:frames]:
            image = images[fr["imageIndex"]].get("name", "?") if fr.get("imageIndex") is not None and fr["imageIndex"] < len(images) else "?"
            symbol = fr.get("symbol", "?")
            where = f" ({fr['sourceFile']}:{fr.get('sourceLine', '?')})" if "sourceFile" in fr else ""
            lines.append(f"    {image}  {symbol}{where}")
    return lines


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("dir", nargs="?", default=os.path.expanduser("~/Library/Logs/DiagnosticReports"))
    parser.add_argument("--name", default="PianoTutor")
    parser.add_argument("--frames", type=int, default=25)
    parser.add_argument("--fail", action="store_true", help="exit with 1 when there is any crash report")
    args = parser.parse_args(argv)
    paths = sorted(glob.glob(os.path.join(args.dir, f"{args.name}*.ips")), key=os.path.getmtime)
    if not paths:
        print(f"No {args.name} crash reports in {args.dir}.")
        return 0
    for p in paths:
        print("\n".join(summarize(p, args.frames)))
    return 1 if args.fail else 0


if __name__ == "__main__":
    sys.exit(main())
