"""Tests for retry_no_mac.py, with a stand-in for GitHub: python3 -B -m unittest tools/ci/test_retry_no_mac.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import retry_no_mac as r

NOTE = "The job was not acquired by Runner of type hosted even after multiple attempts"
BUILD, INSTALLER = r.WORKFLOWS
START = 1_800_000_000


def job(conclusion="success", mac=True, machine=True, status="completed", notes=(), id=1):
    return {"id": id, "status": status, "conclusion": conclusion, "labels": ["macos-15" if mac else "ubuntu-latest"],
            "runner_id": 7 if machine else 0, "runner_name": "GitHub Actions 7" if machine else "",
            "steps": [{}] if machine else [], "notes": list(notes)}


def no_mac(id=1):
    return job("cancelled", machine=False, notes=["Due to capacity constraints", NOTE], id=id)


class Fake:
    """Runs with their jobs. Each restart takes the next of `answers`: True gives it a Mac, False drops it."""

    def __init__(self, answers=()):
        self.all, self.job_lists, self.answers, self.restarted, self.now = [], {}, list(answers), [], START
        self.merged, self.gone, self.pending = set(), set(), {}

    def add(self, id, jobs, branch="topic", path=BUILD, conclusion="failure", attempt=1, status="completed",
            event="push", age=3600, fork=False):
        created = r.datetime.fromtimestamp(START - age, r.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        self.all.append({"id": id, "run_number": id, "path": path, "name": "Build", "head_branch": branch, "event": event,
                         "status": status, "conclusion": conclusion, "run_attempt": attempt, "head_sha": "abcdef0123",
                         "created_at": created, "repository": {"full_name": "o/r"},
                         "head_repository": {"full_name": "x/r" if fork else "o/r"}})
        self.job_lists[id] = jobs
        return self

    def runs(self): return [dict(x) for x in self.all]
    def run(self, id): return next(dict(x) for x in self.all if x["id"] == id)
    def jobs(self, id): return self.job_lists[id]
    def messages(self, id): return next(j["notes"] for js in self.job_lists.values() for j in js if j["id"] == id)
    def has_unmerged_work(self, branch): return None if branch in self.gone else branch not in self.merged

    def restart(self, id):
        self.restarted.append(id)
        run = next(x for x in self.all if x["id"] == id)
        run.update(run_attempt=run["run_attempt"] + 1, status="queued", conclusion=None)
        job_id = self.job_lists[id][0]["id"]
        self.job_lists[id] = [job(None, machine=False, status="queued", id=job_id)]
        self.pending[id] = (self.now + (120 if self.answers[0] else 900), self.answers.pop(0), job_id)

    def sleep(self, seconds):
        self.now += seconds
        for id, (when, gets_mac, job_id) in list(self.pending.items()):
            if self.now >= when:
                del self.pending[id]
                run = next(x for x in self.all if x["id"] == id)
                if gets_mac:
                    run["status"], self.job_lists[id] = "in_progress", [job(None, status="in_progress", id=job_id)]
                else:
                    run.update(status="completed", conclusion="failure")
                    self.job_lists[id] = [no_mac(job_id)]

    def go(self):
        self.said = []
        r.work(self, clock=lambda: self.now, sleep=self.sleep, say=self.said.append)
        return self.restarted


class Rules(unittest.TestCase):
    def test_dropped_build_is_restarted_until_it_has_a_mac(self):
        self.assertEqual(Fake([False, False, True]).add(1, [no_mac(), job(mac=False, id=2)]).go(), [1, 1, 1])

    def test_at_most_five_restarts(self):
        fake = Fake([False] * 9).add(1, [no_mac()])
        self.assertEqual(fake.go(), [1] * 5)
        self.assertEqual(fake.all[0]["run_attempt"], 6)

    def test_restarts_by_the_owner_count(self):
        self.assertEqual(len(Fake([False] * 9).add(1, [no_mac()], attempt=4).go()), 2)

    def test_real_failures_are_left_alone(self):
        real = {"a test failed": [job("failure")],
                "failed beside a dropped job": [no_mac(), job("failure", mac=False, id=2)],
                "ran out of time on its Mac": [job("cancelled", notes=["exceeded the maximum execution time"])],
                "stopped while waiting": [job("cancelled", machine=False)],
                "dropped, but a Linux job was stopped": [no_mac(), job("cancelled", mac=False, id=2)],
                "timed out": [job("timed_out")], "no jobs": []}
        for name, jobs in real.items():
            with self.subTest(name):
                self.assertEqual(Fake().add(1, jobs).go(), [])

    def test_job_skipped_because_of_the_dropped_one_does_not_matter(self):
        self.assertEqual(Fake([True]).add(1, [no_mac(), job("skipped", machine=False, id=2)]).go(), [1])

    def test_runs_that_are_not_ours_to_restart(self):
        for name, extra in {"fork": {"fork": True}, "pull request": {"event": "pull_request"}, "old": {"age": 90000},
                            "by hand": {"event": "workflow_dispatch"}, "running": {"status": "in_progress", "conclusion": None},
                            "other workflow": {"path": ".github/workflows/other.yml"}}.items():
            with self.subTest(name):
                self.assertEqual(Fake().add(1, [no_mac()], **extra).go(), [])

    def test_a_newer_build_on_the_branch_wins(self):
        for conclusion, status in (("success", "completed"), (None, "in_progress")):
            fake = Fake().add(1, [no_mac(1)]).add(2, [job(id=2, status=status)], conclusion=conclusion, status=status)
            self.assertEqual(fake.go(), [])

    def test_merged_or_deleted_branches_are_left_alone_but_main_is_not(self):
        fake = Fake([True]).add(1, [no_mac(1)], branch="merged").add(2, [no_mac(2)], branch="gone").add(3, [no_mac(3)], branch="main")
        fake.merged, fake.gone = {"merged", "main"}, {"gone"}
        self.assertEqual(fake.go(), [3])

    def test_builds_go_before_installer_checks_then_the_least_tried(self):
        fake = Fake([True] * 3).add(1, [no_mac(1)], path=INSTALLER).add(2, [no_mac(2)], branch="b", attempt=3).add(3, [no_mac(3)], branch="c")
        self.assertEqual(fake.go(), [3, 2, 1])

    def test_waits_while_another_of_our_jobs_is_queued(self):
        fake = Fake([True]).add(1, [no_mac(1)]).add(2, [job(None, machine=False, status="queued", id=2)], branch="b",
                                                     status="queued", conclusion=None)
        fake.pending[2] = (START + 600, True, 2)
        fake.go()
        self.assertEqual(fake.restarted, [1])
        self.assertGreaterEqual(fake.now, START + 600)


if __name__ == "__main__":
    unittest.main()
