#!/usr/bin/env bash
# Review R5: imports every hostile file in this folder in its own process. A file may be refused (exit 1),
# but a crash (a signal, exit 128 or more) fails the probe, without taking any other test down with it.
# Usage: tools/crash-probes/run.sh path/to/pianotool
set -u
tool=${1:?path to pianotool}
here=$(cd "$(dirname "$0")" && pwd)
failed=0
for f in "$here"/*.musicxml; do
  "$tool" check "$f" > /dev/null 2>&1
  code=$?
  if [ "$code" -ge 128 ]; then echo "CRASH ($code) $(basename "$f")"; failed=1; else echo "ok ($code) $(basename "$f")"; fi
done
exit $failed
