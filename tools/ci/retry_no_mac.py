#!/usr/bin/env python3
"""Restarts cloud builds that GitHub dropped because it had no Mac free. Run by .github/workflows/retry-no-mac.yml.

A build is restarted only when all of this is true:
- it was started by a push to this repository in the last 24 hours, and is the newest of its workflow on its branch;
- its branch still exists and is main or holds work that main does not;
- every job that did not pass was dropped for want of a machine: cancelled, never given a runner, no step run, and with
  GitHub's own message saying so (jobs skipped because of it do not count against it);
- it has been restarted fewer than five times, by anyone.

Only the dropped jobs are restarted. One build at a time: the next waits until this one has a Mac or is dropped again.
It does not wait for a build that no longer needs it (its branch merged or gone, or a newer build on it), nor for one
GitHub has lost: GitHub drops a job after about 15 minutes without a Mac, so after 45 it is not coming. On 24 December
2026 GitHub took a restart of run 51512877984 and never made it (the run said "queued", still at the attempt before, with
no jobs), and two other dropped builds waited behind it for hours.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

WORKFLOWS = (".github/workflows/build.yml", ".github/workflows/installer.yml")  # the first is restarted first
MESSAGE = "was not acquired by Runner"
MOST_ATTEMPTS = 6            # the first and five restarts
LOOK_BACK = timedelta(hours=24)
WAIT_AFTER_DROP = 10 * 60    # seconds before trying again after GitHub had none
LOST_AFTER = 45 * 60         # seconds without a Mac or a drop before a restart counts as lost
POLL = 60
TIME_LIMIT = 5.5 * 3600      # GitHub ends a job at 6 hours


class GitHub:
    def __init__(self, repository, token):
        self.base = f"https://api.github.com/repos/{repository}/"
        self.token = token

    def call(self, path, method="GET"):
        request = urllib.request.Request(self.base + path, method=method, headers={
            "Authorization": f"Bearer {self.token}", "Accept": "application/vnd.github+json"})
        for tries_left in (3, 2, 1, 0):
            try:
                with urllib.request.urlopen(request, timeout=30) as answer:
                    body = answer.read()
                    return json.loads(body) if body else {}
            except urllib.error.HTTPError as error:
                if error.code == 404 and method == "GET":
                    return None
                # A restart is not sent twice: the first may have arrived.
                if error.code < 500 or method != "GET" or not tries_left:
                    raise
            except OSError:
                if method != "GET" or not tries_left:
                    raise
            time.sleep(20)

    def runs(self):
        return self.call("actions/runs?per_page=100")["workflow_runs"]

    def run(self, run_id):
        return self.call(f"actions/runs/{run_id}")

    def jobs(self, run_id):
        return self.call(f"actions/runs/{run_id}/jobs?per_page=100")["jobs"]

    def messages(self, job_id):
        return [a.get("message") or "" for a in self.call(f"check-runs/{job_id}/annotations") or []]

    def has_unmerged_work(self, branch):
        """None when the branch is gone."""
        compared = self.call(f"compare/main...{urllib.parse.quote(branch, safe='')}?per_page=1")
        return None if compared is None else compared["ahead_by"] > 0

    def restart(self, run_id):
        self.call(f"actions/runs/{run_id}/rerun-failed-jobs", method="POST")


def without_runner(job):
    return not job.get("runner_id") and not job.get("runner_name") and not job.get("steps")


def on_mac(job):
    return any(label.startswith("macos") for label in job.get("labels") or [])


def dropped(jobs, messages):
    """Whether this run ended only because no Mac was free. `messages(job_id)` gives GitHub's notes on a job."""
    bad = [j for j in jobs if j["conclusion"] not in ("success", "skipped", "neutral")]
    return bool(bad) and all(
        j["status"] == "completed" and j["conclusion"] == "cancelled" and on_mac(j) and without_runner(j)
        and any(MESSAGE in m for m in messages(j["id"])) for j in bad)


def newest_runs(github):
    """The newest run of each of our workflows on each branch."""
    newest = {}
    for run in github.runs():
        key = (run["path"].split("@")[0], run["head_branch"])
        if key[0] in WORKFLOWS and (key not in newest or run["run_number"] > newest[key]["run_number"]):
            newest[key] = run
    return newest


def branch_needs_build(github, branch):
    return branch == "main" or bool(github.has_unmerged_work(branch))


def lost(job, now):
    """Whether a job has been queued so long that GitHub must have lost it. `created_at` is the job's own for this
    attempt; the run keeps the first attempt's. Without it, not lost."""
    created = job.get("created_at")
    return bool(created) and job["status"] == "queued" and (now - moment(created)).total_seconds() > LOST_AFTER


def moment(text):
    return datetime.fromisoformat(text.replace("Z", "+00:00"))


def candidates(github, now):
    """The runs to restart, the first to go first: builds before installer checks, then the least often tried."""
    found = []
    for (path, branch), run in newest_runs(github).items():
        if (run["event"] != "push" or run["status"] != "completed" or run["conclusion"] not in ("failure", "cancelled")
                or (run["head_repository"] or {}).get("full_name") != run["repository"]["full_name"]
                or now - moment(run["created_at"]) > LOOK_BACK or run["run_attempt"] >= MOST_ATTEMPTS):
            continue
        if not dropped(github.jobs(run["id"]), github.messages):
            continue
        if not branch_needs_build(github, branch):
            continue
        found.append((WORKFLOWS.index(path), run["run_attempt"], run["created_at"], run["id"], run))
    return [entry[-1] for entry in sorted(found, key=lambda entry: entry[:4])]


def mac_job_waiting(github, now):
    """Whether one of our runs is already waiting for a Mac: a second in the queue would only take its place."""
    return any(job["status"] == "queued" and on_mac(job) and not lost(job, now)
               for run in github.runs() if run["status"] != "completed"
               for job in github.jobs(run["id"]))


def outcome(github, run_id, attempt, asked, now):
    """What became of the restart asked for at `asked`: 'waiting', 'dropped', 'started' (every Mac job has a machine),
    'ended', 'lost' (GitHub neither gave it a Mac nor dropped it) or 'not needed' (branch merged or gone, or a newer build)."""
    run = github.run(run_id)
    if run["run_attempt"] > attempt:
        return "ended"  # someone restarted it again
    if run["run_attempt"] == attempt:
        jobs = github.jobs(run_id)
        if run["status"] == "completed":
            return "dropped" if dropped(jobs, github.messages) else "ended"
        macs = [j for j in jobs if on_mac(j)]
        if macs and not any(without_runner(j) for j in macs):
            return "started"
        gone = any(lost(j, now) for j in macs)
    else:
        macs, gone = [], False
    # No Mac job at all: GitHub never made the restart it was asked for, so there is no job whose time could tell.
    if gone or (not macs and (now - asked).total_seconds() > LOST_AFTER):
        return "lost"
    newest = newest_runs(github).get((run["path"].split("@")[0], run["head_branch"]))
    if (newest and newest["run_number"] > run["run_number"]) or not branch_needs_build(github, run["head_branch"]):
        return "not needed"
    return "waiting"


def work(github, clock=time.time, sleep=time.sleep, say=print):
    def now():
        return datetime.fromtimestamp(clock(), timezone.utc)

    end = clock() + TIME_LIMIT
    while clock() < end:
        waiting_runs = candidates(github, now())
        if not waiting_runs:
            say("No build is waiting for a restart.")
            return
        if mac_job_waiting(github, now()):
            sleep(POLL)
            continue
        run = waiting_runs[0]
        attempt = run["run_attempt"] + 1
        say(f"Restarting {run['name']} on {run['head_branch']} ({run['head_sha'][:7]}, run {run['id']}): "
            f"restart {attempt - 1} of {MOST_ATTEMPTS - 1}.")
        asked = now()
        github.restart(run["id"])
        result = "waiting"
        while result == "waiting" and clock() < end:
            sleep(POLL)
            result = outcome(github, run["id"], attempt, asked, now())
        if result == "started":
            say("It has a Mac.")
        elif result == "dropped":
            say(f"No Mac again. Waiting {WAIT_AFTER_DROP // 60} minutes.")
            sleep(WAIT_AFTER_DROP)
        elif result == "lost":
            say(f"No Mac and no drop in {LOST_AFTER // 60} minutes: GitHub has lost it. Not waiting for it any longer.")
        elif result == "not needed":
            say("Its branch is merged or gone, or has a newer build. Not waiting for it any longer.")
    say("Out of time. The next build to finish starts this again.")


if __name__ == "__main__":
    sys.stdout.reconfigure(line_buffering=True)
    work(GitHub(os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_TOKEN"]))
