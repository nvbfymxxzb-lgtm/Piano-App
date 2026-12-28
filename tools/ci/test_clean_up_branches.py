"""The clean-up button's rules, and a real deletion in a throwaway repository. No network."""
import os, subprocess, sys, tempfile, unittest
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).parent))
import clean_up_branches as c

A, B = "a" * 40, "b" * 40


class Rules(unittest.TestCase):
    def go(self, really=True, listed=None, now=None, in_main=lambda x: True, ahead=lambda x: 0, prs=(), refuse=(), after=None):
        listed = {"claude/done": A} if listed is None else listed
        now = {"main": B, "ci-screenshots": B, "claude/done": A, "claude/other": A} if now is None else now
        gone, said = [], []

        def delete(branch, commit):
            if branch in refuse:
                return SimpleNamespace(returncode=1, stderr="stale info")
            gone.append((branch, commit))
            return SimpleNamespace(returncode=0, stderr="")
        good = c.run(really, listed, now, in_main, ahead, set(prs), delete,
                     after or (lambda: {b: s for b, s in now.items() if b not in [g[0] for g in gone]}), said.append)
        return good, gone, "\n".join(said)

    def test_a_finished_branch_goes_and_nothing_else(self):
        self.assertEqual(self.go()[:2], (True, [("claude/done", A)]))

    def test_practice_deletes_nothing(self):
        good, gone, said = self.go(really=False)
        self.assertEqual((good, gone), (True, []))
        self.assertIn("would delete `claude/done`", said)

    def test_each_doubt_alone_keeps_it(self):
        def boom(_): raise OSError("no answer")
        self.assertEqual(self.go(now={"main": B, "claude/done": B})[1], [])      # changed since
        self.assertEqual(self.go(now={"main": B})[1], [])                        # already gone
        self.assertEqual(self.go(in_main=lambda x: False)[1], [])
        self.assertEqual(self.go(in_main=lambda x: None)[1], [])
        self.assertEqual(self.go(ahead=lambda x: 1)[1], [])
        self.assertEqual(self.go(ahead=lambda x: None)[1], [])
        self.assertEqual(self.go(prs=["claude/done"])[1], [])
        for keep in c.KEEP:
            self.assertEqual(self.go(listed={keep: A}, now={"main": A, keep: A})[1], [], keep)
        with self.assertRaises(OSError):
            self.go(ahead=boom)                                                  # GitHub silent: stops before deleting

    def test_without_main_nothing_goes(self):
        self.assertEqual(self.go(now={"claude/done": A})[:2], (False, []))

    def test_a_refusal_or_a_lost_branch_is_a_failure(self):
        self.assertFalse(self.go(refuse=["claude/done"])[0])
        good, _, said = self.go(after=lambda: {"main": B, "ci-screenshots": B})
        self.assertFalse(good)
        self.assertIn("claude/other", said)

    def test_the_list(self):
        listed = c.read_list(c.LIST.read_text())
        self.assertEqual(len(listed), 102)
        self.assertFalse(set(listed) & c.KEEP)
        for bad in [f"{A} main", f"{A} ci-screenshots", f"{A[:7]} claude/x", f"{A} claude/x y", f"{A} claude/*", f"{A} claude/modern-songs-listen",
                    f"{A} other/x", f"{A} claude/x\n{B} claude/x"]:
            with self.assertRaises(SystemExit, msg=bad):
                c.read_list(bad)


class RealGit(unittest.TestCase):
    def test_git_deletes_only_at_the_commit_that_was_checked(self):
        with tempfile.TemporaryDirectory() as d:
            def git(*a, cwd=d): return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", *a], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()
            git("init", "-q", "--bare", "hub"); git("clone", "-q", "hub", "work")
            w = os.path.join(d, "work")
            git("checkout", "-q", "-b", "main", cwd=w); git("commit", "-q", "--allow-empty", "-m", "1", cwd=w)
            old = git("rev-parse", "HEAD", cwd=w)
            git("branch", "claude/done", cwd=w); git("branch", "claude/moved", cwd=w)
            git("push", "-q", "origin", "main", "claude/done", "claude/moved", cwd=w)
            git("checkout", "-q", "claude/moved", cwd=w); git("commit", "-q", "--allow-empty", "-m", "new work", cwd=w); git("push", "-q", "origin", "claude/moved", cwd=w)
            here = os.getcwd()
            try:
                os.chdir(w)
                self.assertEqual(c.delete("claude/done", old).returncode, 0)
                self.assertNotEqual(c.delete("claude/moved", old).returncode, 0)   # someone added to it after the check
                self.assertEqual(set(c.heads()), {"main", "claude/moved"})
            finally:
                os.chdir(here)


if __name__ == "__main__":
    unittest.main()
