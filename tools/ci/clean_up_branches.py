"""Deletes finished branches on GitHub, for the owner's "Clean up finished branches" button (28 December 2026).

Without --delete it only lists. A branch goes only when every check says yes; any doubt leaves it alone:
 1. it is in finished_branches.txt, and still stands at exactly the commit written there;
 2. git finds that commit in main's history;
 3. GitHub, asked separately, says the branch has nothing main lacks;
 4. no open pull request uses it, and it is not on the keep list below.
GitHub then deletes it only if it still stands at that commit (--force-with-lease). At the end the branches that are left
are counted again. A deleted branch's commits stay in main, and the page of the run names each one with its commit.
"""
import json, os, re, subprocess, sys, urllib.parse, urllib.request
from pathlib import Path

KEEP = {
    "main", "ci-screenshots",
    # Not completely in main when checked: recordings, tests and drafts.
    "claude/blissful-knuth-ec0ai3", "claude/canon-rhapsody-listen", "claude/hand-closeups", "claude/hand-look-draft",
    "claude/jazzy-samples-listen", "claude/key-press-experiment", "claude/look-8-2-test-practice",
    "claude/look-8-2-test-rest", "claude/look-8-8-theory-progress", "claude/look-8-chain-test",
    "claude/modern-songs-listen", "codex/rhythm-intel-validation", "codex/transition-intel-validation",
}
LIST = Path(__file__).with_name("finished_branches.txt")


def read_list(text):
    """{branch: commit}. Anything odd in the list stops everything."""
    out = {}
    for line in text.splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        m = re.fullmatch(r"([0-9a-f]{40}) ((?:claude|codex|cursor)/[A-Za-z0-9._-]+)", line)
        if not m or m[2] in KEEP or m[2] in out:
            raise SystemExit(f"The list has a line it should not have, so nothing was deleted: {line!r}")
        out[m[2]] = m[1]
    return out


def why_not(branch, commit, now, in_main, ahead, open_prs):
    """None when every check says yes, or the reason the branch stays."""
    if branch in KEEP:
        return "on the keep list"
    if branch not in now:
        return "already gone"
    if now[branch] != commit:
        return "it changed since it was checked"
    if branch in open_prs:
        return "an open pull request uses it"
    if in_main(commit) is not True:
        return "git does not find it in main"
    if ahead(branch) != 0:
        return "GitHub says it has something main lacks"
    return None


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True)


def heads():
    r = git("ls-remote", "--heads", "origin")
    if r.returncode or not r.stdout.strip():
        raise SystemExit("GitHub's branches could not be read, so nothing was deleted.\n" + r.stderr)
    return {ref.removeprefix("refs/heads/"): sha for sha, ref in (l.split("\t") for l in r.stdout.splitlines())}


def api(path):
    req = urllib.request.Request(f"https://api.github.com/repos/{os.environ['GITHUB_REPOSITORY']}/{path}",
                                 headers={"Authorization": f"Bearer {os.environ['GITHUB_TOKEN']}", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def delete(branch, commit):
    """GitHub refuses when the branch no longer stands at this commit."""
    return git("push", f"--force-with-lease=refs/heads/{branch}:{commit}", "origin", f":refs/heads/{branch}")


def run(really, listed, now, in_main, ahead, open_prs, delete, heads_after, say):
    """Checks, deletes when `really`, checks again. True when all is as it should be."""
    if "main" not in now:
        say("main was not found, so nothing was deleted.")
        return False
    go, stay = {}, {}
    for branch, commit in listed.items():
        reason = why_not(branch, commit, now, in_main, ahead, open_prs)
        if reason:
            stay[branch] = reason
        else:
            go[branch] = commit
    others = [b for b in now if b not in listed]
    say(f"## {'Deleting' if really else 'Practice run: nothing is deleted'}\n")
    say(f"{len(go)} finished branches pass every check. {len(others)} are not on the list and are never touched.\n")
    failed = []
    for branch, commit in go.items():
        if really:
            r = delete(branch, commit)
            if r.returncode:
                failed.append(branch)
                say(f"- NOT deleted, GitHub refused: `{branch}` {r.stderr.strip().splitlines()[-1:]}")
                continue
        say(f"- {'deleted' if really else 'would delete'} `{branch}` (was at {commit})")
    say("\n### Left alone\n")
    for branch, reason in stay.items():
        say(f"- `{branch}`: {reason}")
    for branch in others:
        say(f"- `{branch}`: not on the list")
    if not really:
        return True
    left = heads_after()
    lost = [b for b in now if b not in left and b not in go]
    say(f"\n**{len(go) - len(failed)} deleted, {len(failed)} refused, {len(left)} branches left.**")
    if lost:
        say(f"\n**Missing though nothing here deleted them: {lost}**")
    return not lost and not failed


def main():
    if not set(sys.argv[1:]) <= {"--delete"}:
        raise SystemExit("usage: clean_up_branches.py [--delete]")
    out = open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a")

    def say(text):
        print(text, flush=True)
        out.write(text + "\n")
        out.flush()
    if git("rev-parse", "--is-shallow-repository").stdout.strip() != "false" or git("fetch", "-q", "origin", "main:refs/remotes/origin/main").returncode:
        raise SystemExit("main's whole history is needed, so nothing was deleted.")
    pulls, page = [], 1
    while batch := api(f"pulls?state=open&per_page=100&page={page}"):
        pulls, page = pulls + batch, page + 1
    good = run("--delete" in sys.argv, read_list(LIST.read_text()), heads(),
               in_main=lambda c: git("merge-base", "--is-ancestor", c, "refs/remotes/origin/main").returncode == 0,
               ahead=lambda b: api(f"compare/main...{urllib.parse.quote(b, safe='')}?per_page=1")["ahead_by"],
               open_prs={p["head"]["ref"] for p in pulls} | {p["base"]["ref"] for p in pulls},
               delete=delete, heads_after=heads, say=say)
    sys.exit(0 if good else 1)


if __name__ == "__main__":
    main()
