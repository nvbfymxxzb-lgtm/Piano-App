#!/bin/bash
# The core tests and crash probes on the cloud Mac (builds of main only). Run it in PianoCore.
#
# Apple's test runner sometimes never starts: "Timed out while preparing execution worker" after about ten minutes, and
# no test ran (main's builds of 24e48e7 and ad5d442; in the second, a retry straight afterwards did the same). So: up to
# three tries, a minute apart, only when no test began and the log has that message. A run in which any test began is
# never repeated, and a run that counted no tests is never a pass.
# Tests, with made-up logs: python3 -B -m unittest tools/ci/test_mac_core_tests.py
set -o pipefail
tries=3
pause=${MAC_TESTS_PAUSE:-60}
message="Timed out while preparing execution worker"
here=$(cd "$(dirname "$0")" && pwd)

# One run of the tests: keeps the whole log, prints the summary lines, and sets $status and $executed (the number of
# XCTest tests run, from the last "Executed N tests" line).
run_tests() {
  status=0
  swift test > test.log 2>&1 || status=$?
  grep -E "error:|Executed [0-9]+ tests?" test.log | tail -20 || true
  # The hint time test's own line, so the log shows the Mac's margin under its limit (audit finding 14 a).
  grep -E "Hints for every song" test.log || true
  executed=$(grep -oE "Executed [0-9]+ tests?" test.log | tail -1 | grep -oE "[0-9]+" || true)
  executed=${executed:-0}
}

never_started() {
  [ "$executed" -eq 0 ] && grep -q "$message" test.log && ! grep -qE "Test Case .* started" test.log
}

try=1
run_tests
while never_started && [ "$try" -lt "$tries" ]; do
  try=$((try + 1))
  echo "XCTest's runner did not start (\"$message\"), no test ran: try $try of $tries in $pause s."
  sleep "$pause"
  run_tests
done

# On a failure, show what went wrong: the lines naming a failure or crash, then the end of the whole log.
if [ "$status" -ne 0 ] || [ "$executed" -eq 0 ]; then
  if never_started; then echo "XCTest's runner did not start in any of $tries tries, so no core test ran on the Mac."; fi
  if [ "$status" -eq 0 ]; then echo "swift test ran no tests (it exited with 0, but no \"Executed N tests\" line counted any)."; fi
  echo "--- failures and crashes in test.log ---"
  grep -nE "error:|Error |failed|Fatal error|signal|✘|Assertion|Precondition|Timed out" test.log | tail -40 || true
  echo "--- end of test.log ---"
  tail -80 test.log
  exit 1
fi
echo "Core tests on the Mac: $executed ran and passed (try $try of $tries)."
swift build --product pianotool && "$here/../crash-probes/run.sh" .build/debug/pianotool
