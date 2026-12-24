"""Tests for mac_core_tests.sh, with a stand-in for swift and made-up logs:
python3 -B -m unittest tools/ci/test_mac_core_tests.py"""
import os
import shutil
import stat
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mac_core_tests.sh")

# (log, exit code) of one `swift test`. The timeout is worded as in main's build 51510321784.
TIMEOUT = ("Build complete! (0.47s)\nError while discovering and preparing to run tests: Error Domain=com.apple.dt.XCTest."
           "XCTFuture Code=1000 \"Timed out while preparing execution worker.\"\n"
           "✔ Test run with 0 tests passed after 0.001 seconds.\n", 1)
STARTED = "Test Case '-[PianoCoreTests.A testOne]' started.\n"
PASS = (STARTED + "Hints for every song worked out in 1.0 s of processor time: 12.0 yardsticks (limit 40)\n"
        "\t Executed 768 tests, with 0 failures (0 unexpected) in 1.0 (1.0) seconds\n", 0)
FAIL = (STARTED + "A.swift:3: error: -[PianoCoreTests.A testOne] : XCTAssertEqual failed\n"
        "\t Executed 768 tests, with 1 failure (0 unexpected) in 1.0 (1.0) seconds\n", 1)
CRASH = (STARTED + "Fatal error: Index out of range\nerror: Exited with unexpected signal code 5\n", 1)
EMPTY = ("Build complete!\n\t Executed 0 tests, with 0 failures (0 unexpected) in 0.0 (0.0) seconds\n", 0)


class MacCoreTests(unittest.TestCase):
    def run_script(self, *runs, probes=0):
        """Runs the script in a folder of its own; returns its exit code, output, `swift test` runs and probe runs."""
        root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, root)
        for d in ("tools/ci", "tools/crash-probes", "PianoCore", "bin"):
            os.makedirs(os.path.join(root, d))
        shutil.copy(SCRIPT, os.path.join(root, "tools/ci"))
        for i, (log, code) in enumerate(runs, 1):
            self.write(root, f"log{i}", log)
            self.write(root, f"code{i}", str(code))
        self.program(root, "bin/swift", f"""#!/bin/bash
[ "$1" = test ] || exit 0
echo x >> {root}/tests; n=$(wc -l < {root}/tests | tr -d ' ')
cat {root}/log$n; exit $(cat {root}/code$n)
""")
        self.program(root, "tools/crash-probes/run.sh", f"#!/bin/bash\necho x >> {root}/probes; exit {probes}\n")
        env = dict(os.environ, PATH=os.path.join(root, "bin") + ":" + os.environ["PATH"], MAC_TESTS_PAUSE="0")
        p = subprocess.run(["bash", os.path.join(root, "tools/ci/mac_core_tests.sh")], cwd=os.path.join(root, "PianoCore"),
                           env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        return p.returncode, p.stdout, self.lines(root, "tests"), self.lines(root, "probes")

    @staticmethod
    def write(root, name, text):
        with open(os.path.join(root, name), "w") as f:
            f.write(text)

    def program(self, root, name, text):
        self.write(root, name, text)
        os.chmod(os.path.join(root, name), stat.S_IRWXU)

    @staticmethod
    def lines(root, name):
        path = os.path.join(root, name)
        return len(open(path).readlines()) if os.path.exists(path) else 0

    def test_a_pass_runs_once_and_then_the_probes(self):
        code, out, tests, probes = self.run_script(PASS)
        self.assertEqual((code, tests, probes), (0, 1, 1), out)
        self.assertIn("12.0 yardsticks", out)

    def test_a_timeout_then_a_pass(self):
        code, out, tests, probes = self.run_script(TIMEOUT, PASS)
        self.assertEqual((code, tests, probes), (0, 2, 1), out)
        self.assertIn("768 ran and passed (try 2 of 3)", out)

    def test_two_timeouts_then_a_pass(self):
        self.assertEqual(self.run_script(TIMEOUT, TIMEOUT, PASS)[::2], (0, 3))

    def test_three_timeouts_fail_and_stop(self):
        code, out, tests, probes = self.run_script(TIMEOUT, TIMEOUT, TIMEOUT, PASS)
        self.assertEqual((code, tests, probes), (1, 3, 0), out)
        self.assertIn("no core test ran on the Mac", out)

    def test_a_timeout_that_exits_with_0_is_no_pass(self):
        quiet = (TIMEOUT[0], 0)
        self.assertEqual(self.run_script(quiet, quiet, quiet)[::2], (1, 3))

    def test_a_failed_test_is_never_repeated(self):
        code, out, tests, probes = self.run_script(FAIL, PASS)
        self.assertEqual((code, tests, probes), (1, 1, 0), out)
        self.assertIn("XCTAssertEqual failed", out)

    def test_a_timeout_then_a_failed_test_fails(self):
        self.assertEqual(self.run_script(TIMEOUT, FAIL, PASS)[::2], (1, 2))

    def test_a_crash_is_never_repeated(self):
        self.assertEqual(self.run_script(CRASH, PASS)[::2], (1, 1))

    def test_a_timeout_after_a_test_began_is_never_repeated(self):
        self.assertEqual(self.run_script((STARTED + TIMEOUT[0], 1), PASS)[::2], (1, 1))

    def test_no_tests_with_exit_0_is_no_pass(self):
        for log in (EMPTY, ("Build complete!\n", 0)):
            code, out, tests, probes = self.run_script(log, PASS)
            self.assertEqual((code, tests, probes), (1, 1, 0), out)
            self.assertIn("ran no tests", out)

    def test_a_failed_probe_fails(self):
        self.assertEqual(self.run_script(PASS, probes=1)[0], 1)


if __name__ == "__main__":
    unittest.main()
