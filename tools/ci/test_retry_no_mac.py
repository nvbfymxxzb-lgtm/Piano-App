"""Tests for retry_no_mac.py, with a stand-in for GitHub: python3 -B -m unittest tools/ci/test_retry_no_mac.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import retry_no_mac as r

NOTE = "The job was not acquired by Runner of type hosted even after multiple attempts"
BUILD, INSTALLER = r.WORKFLOWS
START = 1_800_000_000


def at(seconds):
    return r.datetime.fromtimestamp(seconds, r.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def job(conclusion="success", mac=True, machine=True, status="completed", notes=(), id=1, created=None):
    return {"id": id, "created_at": created and at(created), "status": status, "conclusion": conclusion, "labels": ["macos-15" if mac else "ubuntu-latest"],
            "runner_id": 7 if machine else 0, "runner_name": "GitHub Actions 7" if machine else "",
            "steps": [{}] if machine else [], "notes": list(notes)}


def no_mac(id=1):
    return job("cancelled", machine=False, notes=["Due to capacity constraints", NOTE], id=id)


class Fake:
    """Runs with their jobs. Each restart takes the next of `answers`: True gives it a Mac, False drops it, "ghost" leaves
    its job queued for good, and "never made" leaves the run queued at the attempt before, with no jobs."""

    def __init__(self, answers=()):
        self.all, self.job_lists, self.answers, self.restarted, self.now = [], {}, list(answers), [], START
        self.merged, self.gone, self.pending, self.later = set(), set(), {}, []

    def add(self, id, jobs, branch="topic", path=BUILD, conclusion="failure", attempt=1, status="completed",
            event="push", age=3600, fork=False):
        self.all.append({"id": id, "run_number": id, "path": path, "name": "Build", "head_branch": branch, "event": event,
                         "status": status, "conclusion": conclusion, "run_attempt": attempt, "head_sha": "abcdef0123",
                         "created_at": at(START - age), "repository": {"full_name": "o/r"},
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
        job_id, answer = self.job_lists[id][0]["id"], self.answers.pop(0)
        run.update(status="queued", conclusion=None)
        if answer == "never made":
            self.job_lists[id] = []
            return
        run["run_attempt"] += 1
        self.job_lists[id] = [job(None, machine=False, status="queued", id=job_id, created=self.now)]
        if answer != "ghost":
            self.pending[id] = (self.now + (120 if answer else 900), answer, job_id)

    def sleep(self, seconds):
        self.now += seconds
        for when, change in [x for x in self.later if self.now >= x[0]]:
            self.later.remove((when, change))
            change()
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

    def test_a_lost_restart_does_not_hold_up_another_dropped_build(self):
        for ghost in ("ghost", "never made"):
            with self.subTest(ghost):
                fake = Fake([ghost, True]).add(1, [no_mac(1)], age=7200).add(2, [no_mac(2)], branch="b")
                self.assertEqual(fake.go(), [1, 2])
                self.assertIn("lost", " ".join(fake.said))
                self.assertTrue(45 * 60 < fake.now - START < 55 * 60)

    def test_a_job_queued_for_hours_elsewhere_does_not_hold_up_a_dropped_build(self):
        fake = Fake([True]).add(1, [no_mac(1)]).add(2, [job(None, machine=False, status="queued", id=2, created=START - 46 * 60)],
                                                     branch="b", status="queued", conclusion=None)
        self.assertEqual(fake.go(), [1])
        self.assertLess(fake.now - START, 600)

    def test_a_job_queued_for_20_minutes_still_does(self):
        fake = Fake([True]).add(1, [no_mac(1)]).add(2, [job(None, machine=False, status="queued", id=2, created=START - 20 * 60)],
                                                     branch="b", status="queued", conclusion=None)
        fake.pending[2] = (START + 600, True, 2)
        self.assertEqual(fake.go(), [1])
        self.assertGreaterEqual(fake.now, START + 600)

    def test_the_jobs_own_time_counts_not_the_runs(self):
        # Pushed 20 hours ago and restarted just now: the run keeps its old created_at.
        fake = Fake([True]).add(1, [no_mac(1)]).add(2, [job(None, machine=False, status="queued", id=2, created=START)],
                                                     branch="b", status="queued", conclusion=None, age=72000)
        fake.pending[2] = (START + 600, True, 2)
        fake.go()
        self.assertGreaterEqual(fake.now, START + 600)

    def test_a_queued_job_without_a_time_is_waited_for(self):
        self.assertFalse(r.lost(job(None, machine=False, status="queued"), r.datetime.now(r.timezone.utc)))
        fake = Fake().add(1, [job(None, machine=False, status="queued")], status="queued", conclusion=None)
        now = r.datetime.fromtimestamp(START, r.timezone.utc)
        self.assertEqual(r.outcome(fake, 1, 1, now - r.timedelta(hours=3), now), "waiting")

    def test_stops_waiting_when_the_build_is_no_longer_needed(self):
        def newer(fake):
            fake.add(3, [job(id=3, status="in_progress", conclusion=None)], status="in_progress", conclusion=None)
        for name, change in {"merged": lambda f: f.merged.add("topic"), "gone": lambda f: f.gone.add("topic"), "newer": newer}.items():
            with self.subTest(name):
                fake = Fake(["never made", True]).add(1, [no_mac(1)], age=7200).add(2, [no_mac(2)], branch="b")
                fake.later.append((START + 300, lambda: change(fake)))
                self.assertEqual(fake.go(), [1, 2])
                self.assertLess(fake.now - START, 900)
                self.assertIn("newer build. Not waiting", " ".join(fake.said))

    def test_main_is_always_needed(self):
        fake = Fake([False, True]).add(1, [no_mac(1)], branch="main")
        fake.merged = {"main"}
        self.assertEqual(fake.go(), [1, 1])

    def test_at_most_five_restarts_when_the_last_is_lost(self):
        fake = Fake([False] * 4 + ["ghost"] + [True] * 3).add(1, [no_mac()])
        self.assertEqual(fake.go(), [1] * 5)

        def dropped_after_all():
            fake.all[0].update(status="completed", conclusion="failure")
            fake.job_lists[1] = [no_mac()]
        dropped_after_all()
        self.assertEqual(fake.go(), [1] * 5)


if __name__ == "__main__":
    unittest.main()
