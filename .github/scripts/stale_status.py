#!/usr/bin/env python3
"""Report stale status lines in the plan files (Block's task T-0128).

Reads ROADMAP.md, STATUS.md, docs/roadmap/*.md, docs/design/*.md and
docs/questions/*.md and
reports a line that still calls work unmerged when its pull request has
merged to main:

- a part of the line that says the work is on a branch, a draft or an open
  pull request ("first draft on branch `claude/x` (pull request 892)",
  "partly built on branch X", "draft pull request 912"), and names a pull
  request, or a branch, that has merged;
- a part of the line that says "not built yet" and names a merged pull
  request.

A line is split into parts at ";" and at the end of each sentence, so "first
draft on main (pull request 551); next on branch `x` (pull request 600)" is
judged part by part, and a part that says "on main" or "merged" is never
reported. "First draft on main" is how a merged first draft reads
(CLAUDE.md, "Write status as it is on main"), so it is never stale.

Which pull requests merged comes from main's history: the merge commits'
subjects ("Merge pull request #N from owner/branch"). CI checks out only two
commits, so --fetch reads them from a bare clone of main's commits (no trees
or files) in a temporary folder.

Prints file:line, what the line says and what is true, then a count.
Never fails: it is a report only.

Usage: stale_status.py [--fetch] [--ref REF]
  --fetch    read main's history from a fresh clone of its commits (CI)
  --ref REF  the ref whose history says what merged (default origin/main,
             or HEAD when there is no origin/main)
(run from the repository root)
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile

MERGE = re.compile(r"^Merge pull request #(\d+) from [^/\s]+/(\S+)")
# Pull request numbers: "pull request 892", "pull requests 474, 482 and 484",
# "PR 551", "PRs 85, 86", "#1171".
PR_LIST = re.compile(r"\b(?:pull requests?|PRs?)\s+((?:#?\d{2,5})(?:(?:\s*,\s*|\s+and\s+|\s+or\s+)#?\d{2,5})*)",
                     re.IGNORECASE)
HASH = re.compile(r"(?<![\w&])#(\d{2,5})\b")
NUMBER = re.compile(r"\d{2,5}")
BRANCH = re.compile(r"`([\w.-]+/[\w./-]+)`|\bbranch\s+([\w.-]+/[\w./-]+)")
UNMERGED = re.compile(r"\bon (?:the |its )?branch\b|\bdraft pull request\b|\bopen pull request \d|\bnot (?:yet )?merged\b|\(draft\)|,\s*draft\)",
                      re.IGNORECASE)
NOT_BUILT = re.compile(r"\bnot built yet\b", re.IGNORECASE)
MERGED = re.compile(r"\bon main\b|(?<!not )(?<!not yet )\bmerged\b", re.IGNORECASE)
# The end of a sentence: ". " then a capital, a backtick, a bracket or a star.
PARTS = re.compile(r";\s*|\.\s+(?=[A-Z`(\[*])")


def git(*args, git_dir=None):
    cmd = ["git", *(["--git-dir", git_dir] if git_dir else []), *args]
    return subprocess.run(cmd, capture_output=True, text=True, check=False).stdout


def fetch_main(tmp):
    """A bare clone of main's commits, without trees or files, in `tmp`.
    CI's checkout is two commits deep, and unshallowing it with a filter
    crashes git, so the history goes in a clone of its own. Returns its
    git dir, or None when the clone failed."""
    url = git("remote", "get-url", "origin").strip()
    if not url:
        return None
    out = subprocess.run(["git", "clone", "-q", "--bare", "--filter=tree:0", "--single-branch", "--branch", "main",
                          url, tmp], capture_output=True, text=True)
    if out.returncode != 0:
        print(f"Couldn't fetch main's history: {out.stderr.strip()}")
        return None
    return tmp


def merged_prs(ref, git_dir=None):
    """({pull request number: branch}, {branch: pull request number}) of the
    pull requests merged into `ref`."""
    by_number, by_branch = {}, {}
    for subject in git("log", ref, "--first-parent", "--format=%s", git_dir=git_dir).split("\n"):
        m = MERGE.match(subject)
        if m:
            n, branch = int(m.group(1)), m.group(2)
            by_number[n] = branch
            by_branch.setdefault(branch, n)   # newest first: the latest merge of a reused branch
    return by_number, by_branch


def pull_requests(text):
    """The pull request numbers `text` names."""
    out = []
    for m in PR_LIST.finditer(text):
        out += [int(n) for n in NUMBER.findall(m.group(1))]
    out += [int(n) for n in HASH.findall(text)]
    return list(dict.fromkeys(out))


def branches(text):
    return [a or b for a, b in BRANCH.findall(text)]


def parts(line):
    return [p for p in PARTS.split(line) if p.strip()]


def findings_in(line, by_number, by_branch):
    """[what is true] for each stale part of one line."""
    out = []
    for part in parts(line):
        if MERGED.search(part):
            continue
        unmerged = UNMERGED.search(part)
        not_built = NOT_BUILT.search(part)
        if not unmerged and not not_built:
            continue
        says = "on a branch or unmerged" if unmerged else "not built yet"
        named = [n for n in pull_requests(part) if n in by_number]
        # "Not merged" speaks of a pull request; a branch beside it may be another one's.
        if unmerged and not re.search(r"\bnot (?:yet )?merged\b", part, re.IGNORECASE):
            named += [by_branch[b] for b in branches(part) if b in by_branch]
        for n in dict.fromkeys(named):
            out.append((n, f"says {says}, but pull request {n} ({by_number[n]}) has merged to main"))
    if out and re.search(r"\b(?:it|they) (?:has|have) merged\b", line, re.IGNORECASE):
        return []   # the line already says so further on
    seen, unique = set(), []
    for n, text in out:
        if n not in seen:
            seen.add(n)
            unique.append(text)
    return unique


def plan_files():
    out = [f for f in ("ROADMAP.md", "STATUS.md") if os.path.isfile(f)]
    for d in ("docs/roadmap", "docs/design", "docs/questions"):
        if os.path.isdir(d):
            out += sorted(os.path.join(d, f) for f in os.listdir(d) if f.endswith(".md"))
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(description="Report stale status lines in the plan files (never fails).")
    ap.add_argument("--fetch", action="store_true", help="read main's history from a fresh clone of its commits (CI)")
    ap.add_argument("--ref", default=None, help="the ref whose history says what merged (default origin/main)")
    args = ap.parse_args(argv)
    if args.fetch:
        with tempfile.TemporaryDirectory() as tmp:
            git_dir = fetch_main(os.path.join(tmp, "main.git"))
            ref = args.ref or "main"
            by_number, by_branch = merged_prs(ref, git_dir) if git_dir else ({}, {})
            ref = "main (fetched)"
    else:
        ref = args.ref or ("origin/main" if git("rev-parse", "--verify", "-q", "origin/main").strip() else "HEAD")
        by_number, by_branch = merged_prs(ref)
    if not by_number:
        print(f"No merged pull requests found in the history of {ref}: nothing checked.")
        print("(A shallow checkout has no history; run with --fetch.)")
        return 0
    count = 0
    for path in plan_files():
        with open(path, encoding="utf-8") as f:
            for i, line in enumerate(f, 1):
                for true in findings_in(line, by_number, by_branch):
                    count += 1
                    print(f"{path}:{i}: {true}")
                    print(f"  Says: {line.strip()[:300]}")
    print(f"Stale status lines: {count} (from {len(by_number)} pull requests merged into {ref}; a report only)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
