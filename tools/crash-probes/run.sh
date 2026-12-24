#!/usr/bin/env bash
# Review R5 and audit finding 14 (c): imports every hostile or odd file in this folder, and the test fixtures, and works
# out everything the app works out for an imported song (`pianotool analyse`): hints, hand guide and places, fingering,
# difficulty, outline, hard parts, steps, a warm-up, chord fingers, writing MusicXML and grading. Each file has a process
# of its own. A file may be refused (exit 1), but a crash (a signal, exit 128 or more), any other exit code, or more
# than the time limit fails the probe, without taking any other file down with it.
# The `odd-*` files must import: refused, they would test nothing after the import, so that fails too.
# Usage: tools/crash-probes/run.sh path/to/pianotool [seconds each file may take, 60 unless given]
# bash 3.2 and no `timeout`, for the Mac: perl's alarm ends a process that runs too long (exit 142).
set -u
tool=${1:?path to pianotool}
limit=${2:-60}
here=$(cd "$(dirname "$0")" && pwd)
fixtures="$here/../../PianoCore/Tests/PianoCoreTests/Fixtures"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export tool limit out

probe() {
  f=$1; name=$(basename "$f"); log="$out/$name.log"
  perl -e 'alarm shift; exec @ARGV or exit 127' "$limit" "$tool" analyse "$f" > "$log" 2>&1
  code=$?
  # The last part it had started: where it stopped.
  last=$(grep -E '^ *[0-9.]+ s  ' "$log" | tail -1 | sed -E 's/^ *[0-9.]+ s  //')
  if [ "$code" -eq 142 ]; then echo "HANG (over $limit s) $name in: $last"
  elif [ "$code" -ge 128 ]; then echo "CRASH ($code) $name in: $last"; grep -m1 -i "fatal error" "$log"
  elif [ "$code" -eq 0 ] && [ "$last" = "done" ]; then echo "ok (analysed) $name"
  elif [ "$code" -eq 1 ] && grep -q "^refused: " "$log"; then
    case "$name" in odd-*) echo "REFUSED $name, which must import: $(grep "^refused: " "$log")" ;; *) echo "ok (refused) $name" ;; esac
  else echo "FAILED ($code) $name in: $last"; tail -3 "$log"; fi
}
export -f probe

# Three at a time; each prints its lines at once.
printf '%s\0' "$here"/*.musicxml "$fixtures"/*.mxl | xargs -0 -P 3 -n 1 bash -c 'line=$(probe "$1"); printf "%s\n" "$line"' _ | tee "$out/summary"
files=$(ls "$here"/*.musicxml "$fixtures"/*.mxl | wc -l)
passed=$(grep -c "^ok " "$out/summary" || true)
echo "$passed of $((files)) files passed"
[ "$passed" -eq "$((files))" ]
