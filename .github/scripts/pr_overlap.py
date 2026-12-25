#!/usr/bin/env python3
"""Overlap and freshness report for a pull request (or a planned change).

Asked for by Block, 2026-12-24, after many conflicts and some doubled work
came from branches started on an old copy, or on top of other unmerged
branches, instead of on current main.

It says, for one pull request:
  - how many pull requests have merged to main since the branch last took it in;
  - which other open pull requests' commits it carries (stacked on them);
  - which other open pull requests change the same files, split into
    ordinary files (likely real overlap) and shared index files that every
    branch adds a line to (usually merge cleanly);
  - which other open pull requests also bump SaveSystem.VERSION or rewrite
    the generation golden, since only one can take each number.

It never fails a build: it only reports. In CI it writes the report to the
job summary and keeps one comment on the pull request up to date
(.github/workflows/pr-overlap.yml).

Run it yourself at the start of a session, before you build anything:
  python3 .github/scripts/pr_overlap.py --paths scripts/world/sea.gd docs/design/sea.md
  python3 .github/scripts/pr_overlap.py --pr 714
With GITHUB_TOKEN (or GH_TOKEN) set it calls the GitHub API itself; without
one it goes through `gh api`, which a cloud session already has.

With --git (CI) it reads each pull request's files, commits and how far it is
behind from git instead, after one fetch of the open pull requests' heads
(trees only, no file contents), so a run makes three or four API calls
instead of one or more per open pull request. With about 80 open pull
requests and every push running it, the API way used up the repository's
hourly Actions allowance on 2026-12-24 and every Smoke test run failed with
"API rate limit exceeded" (Block chose the fix, 2026-12-24). Anything git
can't answer falls back to the API.
"""
import argparse
import json
import os
import subprocess
import sys
import urllib.request

REPO = os.environ.get("GITHUB_REPOSITORY", "Bigblock0118/survival-game-name-tbd")
MARK = "<!-- pr-overlap-report -->"
BEHIND_WARN = 15  # pull requests merged to main that the branch hasn't taken in

# Files nearly every branch adds a line to. Overlap here is expected and
# usually merges line by line; it is counted, not listed per pull request.
SHARED = (
    "tests/smoke_test.gd", "data/guide.json", "data/textures.json",
    "data/items.json", "CLAUDE.md", "CONVENTIONS.md", "ROADMAP.md",
    "STATUS.md", "docs/agents/handoff.md", "assets/models/voxel_items.json",
    "assets/models/voxel_plants.json", "data/far_art.json",
)
SAVE = "scripts/save/save_system.gd"
GOLDEN = "tests/golden/generation.txt"
GIT = False   # set by --git: read pull requests from git (see the top)
BASES = {}    # pull request number: the branch it merges into (a stacked one may not be main)


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout


def base_ref(n):
    return "refs/remotes/origin/" + BASES.get(n, "main")


def git_fetch(prs):
    """One fetch of the pull requests' heads and the branches they merge
    into, trees only. prs: the API's pull request objects."""
    for p in prs:
        BASES[p["number"]] = p["base"]["ref"]
    refs = [f"+refs/heads/{b}:refs/remotes/origin/{b}" for b in sorted(set(BASES.values()) | {"main"})]
    refs += [f"+refs/pull/{n}/head:refs/remotes/pr/{n}" for n in sorted(BASES)]
    git("fetch", "-q", "--filter=blob:none", "--no-tags", "origin", *refs)


def merge_base(n):
    return git("merge-base", base_ref(n), f"refs/remotes/pr/{n}").strip()


def api(path, method="GET", body=None):
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token:
        req = urllib.request.Request(
            "https://api.github.com/" + path, method=method,
            data=json.dumps(body).encode() if body is not None else None,
            headers={"Authorization": "Bearer " + token,
                     "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(req, timeout=30) as r:
            data = r.read()
            return json.loads(data) if data else None
    cmd = ["gh", "api", "-X", method, path]
    if body is not None:
        cmd += ["--input", "-"]
    out = subprocess.run(cmd, input=json.dumps(body) if body is not None else None,
                         capture_output=True, text=True, check=True).stdout
    return json.loads(out) if out.strip() else None


def paged(path):
    out, page = [], 1
    sep = "&" if "?" in path else "?"
    while True:
        got = api(f"{path}{sep}per_page=100&page={page}")
        out += got
        if len(got) < 100:
            return out
        page += 1


def pr_files(n):
    """{path: patch text} for one pull request. From git, only the save
    version's file carries its patch (all bumps_version reads)."""
    if GIT:
        try:
            mb = merge_base(n)
            head = f"refs/remotes/pr/{n}"
            files = {f: "" for f in git("diff", "--name-only", "--no-renames", mb, head).split("\n") if f}
            if SAVE in files:
                files[SAVE] = git("diff", mb, head, "--", SAVE)
            return files
        except subprocess.CalledProcessError:
            pass
    return {f["filename"]: f.get("patch", "") for f in paged(f"repos/{REPO}/pulls/{n}/files")}


def bumps_version(files):
    patch = files.get(SAVE, "")
    return any(l.startswith("+const VERSION") for l in patch.split("\n"))


def report(me, open_prs, my_files, my_commits=None, behind=None):
    """Markdown report. me is a pull request number or None (planned paths)."""
    others = [p for p in open_prs if p["number"] != me]
    heads = {p["head"]["sha"]: p for p in others}
    stacked = [heads[s] for s in (my_commits or []) if s in heads]
    mine = set(my_files)

    def common(files):
        # A planned path ending in "/" stands for every file under it.
        dirs = [m for m in mine if m.endswith("/")]
        return {f for f in files if f in mine or any(f.startswith(d) for d in dirs)}
    real, shared, save_too = [], {}, []
    my_bump = bumps_version(my_files) if me else False
    for p in others:
        files = pr_files(p["number"])
        both = common(files)
        ordinary = sorted(f for f in both if f not in SHARED and f not in (SAVE, GOLDEN))
        if ordinary:
            real.append((p, ordinary))
        for f in both & set(SHARED):
            shared[f] = shared.get(f, 0) + 1
        if (my_bump or not me) and (bumps_version(files) or GOLDEN in files) and (
                SAVE in mine or GOLDEN in mine or "tests/golden/" in mine):
            save_too.append(p)

    def tag(p):
        who = p["user"]["login"]
        draft = " (draft)" if p.get("draft") else ""
        return f"#{p['number']}{draft} by {who}: {p['title'][:70]}"

    lines = [MARK, "### Overlap and freshness check", ""]
    if behind is not None:
        if behind > BEHIND_WARN:
            lines.append(f"- **{behind} pull requests have merged to main since this branch last took it in.** Merge `origin/main` into this branch and test that head before asking for a look or marking it ready.")
        else:
            lines.append(f"- {behind} pull requests have merged to main since this branch last took it in.")
    if stacked:
        lines.append("- **Stacked on other open pull requests:** " + ", ".join(f"#{p['number']}" for p in stacked)
                     + ". If this change doesn't truly need them, start it again from `origin/main`; if it does, say so in the first line of the description.")
    if real:
        lines.append(f"- **Changes the same files as {len(real)} other open pull request(s)** (check for doubled work before going on):")
        for p, fs in real[:25]:
            shown = ", ".join(f"`{f}`" for f in fs[:6]) + (f" and {len(fs) - 6} more" if len(fs) > 6 else "")
            lines.append(f"  - {tag(p)}: {shown}")
        if len(real) > 25:
            lines.append(f"  - and {len(real) - 25} more")
    else:
        lines.append("- No other open pull request changes the same files (shared index files aside).")
    if save_too:
        lines.append("- **Also changing the save version or generation golden:** " + ", ".join(f"#{p['number']}" for p in save_too)
                     + ". Only one can take each number: whichever merges later takes main's next number when it merges main in.")
    if shared:
        lines.append("- Shared index files also changed by others (usually merge line by line): "
                     + ", ".join(f"`{f}` ({n})" for f, n in sorted(shared.items())) + ".")
    lines += ["", "_Reports only; it never fails. Main merges only pull requests GitHub shows as conflict-free with green checks, so a conflict is fixed on this branch by merging `origin/main` in. Rules: \"Start of every session\" and \"Test what will merge\" in `CLAUDE.md`._"]
    return "\n".join(lines)


def upsert_comment(n, text):
    for c in paged(f"repos/{REPO}/issues/{n}/comments"):
        if MARK in (c.get("body") or ""):
            if c["body"].strip() != text.strip():
                api(f"repos/{REPO}/issues/comments/{c['id']}", "PATCH", {"body": text})
            return
    api(f"repos/{REPO}/issues/{n}/comments", "POST", {"body": text})


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--pr", type=int, help="pull request number")
    ap.add_argument("--paths", nargs="+", help="files you plan to change (no pull request yet)")
    ap.add_argument("--comment", action="store_true", help="keep one comment on the pull request up to date (CI)")
    ap.add_argument("--git", action="store_true", help="read pull requests from git, not one API call each (CI)")
    a = ap.parse_args()
    if not a.pr and not a.paths:
        ap.error("give --pr N or --paths FILE...")
    global GIT
    open_prs = paged(f"repos/{REPO}/pulls?state=open")
    pr = api(f"repos/{REPO}/pulls/{a.pr}") if a.pr else None
    if a.git:
        try:
            git_fetch(open_prs + ([pr] if pr else []))
            GIT = True
        except subprocess.CalledProcessError as e:
            print(f"pr_overlap: git fetch failed, using the API ({e.stderr.strip()[:200]})", file=sys.stderr)
    if a.pr:
        behind = commits = None
        if GIT:
            try:
                mb = merge_base(a.pr)
                # Pull requests merged to the base since the branch last took it in.
                behind = sum(1 for line in git("log", "--merges", "--format=%s", f"{mb}..{base_ref(a.pr)}").split("\n")
                             if line.startswith("Merge pull request"))
                commits = git("rev-list", f"{mb}..refs/remotes/pr/{a.pr}").split()
            except subprocess.CalledProcessError:
                behind = commits = None
        if behind is None:
            # Main's side of the comparison: pull requests merged since the branch
            # last took main in (the compare lists up to 250 commits).
            cmp = api(f"repos/{REPO}/compare/{pr['head']['sha']}...{pr['base']['ref']}")
            behind = sum(1 for c in cmp.get("commits", [])
                         if len(c.get("parents", [])) > 1
                         and c["commit"]["message"].startswith("Merge pull request"))
            commits = [c["sha"] for c in paged(f"repos/{REPO}/pulls/{a.pr}/commits")]
        text = report(a.pr, open_prs, pr_files(a.pr), commits, behind)
    else:
        text = report(None, open_prs, {p: "" for p in a.paths})
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if a.comment and a.pr:
        upsert_comment(a.pr, text)


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # a report, never a gate
        print(f"pr_overlap: could not finish ({e})", file=sys.stderr)
        sys.exit(0)
