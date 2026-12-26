#!/usr/bin/env python3
"""Change notes for a playtest: what merged to main since the last playtest build, sorted by system.

Run it from the repository root, in a clone that has main's history and the tags (`git fetch origin main --tags`):

    python3 tools/playtest/change_notes.py                     # since the newest playtest-* tag, up to origin/main
    python3 tools/playtest/change_notes.py --since 2026-12-24  # since a day, a tag or a commit
    python3 tools/playtest/change_notes.py --until playtest-2026-12-26 --since playtest-2026-12-19
    python3 tools/playtest/change_notes.py --out /tmp/notes.md # write the Markdown to a file
    python3 tools/playtest/change_notes.py --json              # the same, for other tools

It reads only git: every pull request merged on main's first-parent line between the two points (GitHub's
merge commit names the number and carries the title), and the files each one changed. A pull request goes
under each system whose design file it changed (`docs/design/<system>.md`, by that file's title), since a
branch that changes how a system works updates that file. One that changed no design file goes under the
roadmap file it changed, and one that changed neither under "Game code and data" or "Tools, tests, CI and docs".

Each line also says what a player or a tester needs to know: the report file the branch wrote, a save version
change (worlds saved before it won't load) and new question files. The notes head the playtest's own check
sheet in `docs/playtest/sheets/`; the prerelease's own text already lists the same pull requests unsorted.

Nothing here decides what is played: the priorities are in `STATUS.md`, and only Block or Kyle choose them.
"""

import argparse
import json
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MERGE = re.compile(r"^Merge pull request #(\d+) from (\S+)")
DAY = re.compile(r"^\d{4}-\d{2}-\d{2}$")
VERSION = re.compile(r"^const VERSION := (\d+)", re.M)
SAVE_FILE = "scripts/save/save_system.gd"
# Design files every branch may touch for bookkeeping: they don't say which system changed.
NOT_A_SYSTEM = {"save-versions.md", "authority-helpers.md", "system-registry.md"}
NOT_GAME = ("docs/", "tests/", "tools/", ".github/", ".claude/", ".agents/", ".codex/", ".githooks/")
GAME = "Game code and data (no design file changed)"
REST = "Tools, tests, CI and docs"


def git(*args, check=True):
    done = subprocess.run(["git", "-C", ROOT, *args], capture_output=True, text=True, encoding="utf-8")
    if check and done.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed: {done.stderr.strip()}")
    return done.stdout if done.returncode == 0 else ""


def resolve(ref):
    sha = git("rev-parse", "--verify", "--quiet", ref + "^{commit}", check=False).strip()
    if not sha:
        hint = " (this clone is shallow: `git fetch --unshallow origin main`)" if shallow() else ""
        sys.exit(f"'{ref}' is not a commit, tag or branch this clone has{hint}. Try `git fetch origin main --tags`.")
    return sha


def shallow():
    return git("rev-parse", "--is-shallow-repository", check=False).strip() == "true"


def start_point(since, until):
    """The commit the notes start after: a day's last commit on main, a tag, a commit, or the newest playtest tag."""
    if since and DAY.match(since):
        sha = git("rev-list", "-1", "--first-parent", f"--before={since}T00:00:00", until).strip()
        if not sha:
            sys.exit(f"No commit on main before {since} in this clone" + (" (it is shallow)." if shallow() else "."))
        return sha, f"the start of {since}"
    if since:
        return resolve(since), since
    tags = git("tag", "--list", "playtest-*", "--sort=-creatordate", "--merged", until).split()
    if not tags:
        sys.exit("No playtest-* tag is in this clone's history of main. Fetch the tags (`git fetch origin --tags`), "
                 "or name the start: --since 2026-12-24, --since <tag> or --since <commit>.")
    return resolve(tags[0]), tags[0]


def title_of(path, sha):
    """The first heading of a Markdown file as it was at a commit, without a trailing '(current design)'."""
    text = git("show", f"{sha}:{path}", check=False)
    for line in text.splitlines():
        if line.startswith("# "):
            return re.sub(r"\s*\((current design|early draft|first draft)\)\s*$", "", line[2:].strip())
    return os.path.basename(path)[:-3]


def save_version(sha):
    found = VERSION.search(git("show", f"{sha}:{SAVE_FILE}", check=False))
    return int(found.group(1)) if found else None


def merged_pulls(start, until):
    out = git("log", "--first-parent", "--merges", "--reverse", "--format=%H%x1f%s%x1f%b%x1f%cs%x1e",
              f"{start}..{until}")
    pulls = []
    for row in out.split("\x1e"):
        parts = row.strip("\n").split("\x1f")
        if len(parts) < 4:
            continue
        sha, subject, body, day = parts[0], parts[1], parts[2], parts[3]
        found = MERGE.match(subject)
        if not found:
            continue
        title = next((ln.strip() for ln in body.splitlines() if ln.strip()), "(no title in the merge commit)")
        files = [f for f in git("diff", "--name-only", "--no-renames", f"{sha}^1", sha).splitlines() if f]
        pulls.append({"number": int(found.group(1)), "branch": found.group(2).split("/", 1)[-1], "title": title,
                      "day": day, "sha": sha, "files": files})
    return pulls


def sort_pull(pull):
    """Fill in where a pull request goes and what a tester should know about it."""
    files, sha = pull["files"], pull["sha"]
    design = [f for f in files if f.startswith("docs/design/") and f.endswith(".md")
              and os.path.basename(f) not in NOT_A_SYSTEM]
    roadmap = [f for f in files if f.startswith("docs/roadmap/") and f.endswith(".md")]
    game = [f for f in files if not f.startswith(NOT_GAME) and not (f.endswith(".md") and "/" not in f)]
    if design:
        pull["systems"] = sorted({title_of(f, sha) for f in design})
    elif roadmap and game:
        pull["systems"] = sorted({title_of(f, sha) for f in roadmap})
    elif game:
        pull["systems"] = [GAME]
    else:
        pull["systems"] = [REST]
    pull["reports"] = [f for f in files if f.startswith("docs/report/") and f.endswith(".md")]
    pull["questions"] = [f for f in files if f.startswith("docs/questions/") and f.endswith(".md")]
    pull["save"] = None
    if SAVE_FILE in files:
        before, after = save_version(sha + "^1"), save_version(sha)
        if before != after:
            pull["save"] = [before, after]
    return pull


def line_for(pull):
    notes = []
    if pull["save"]:
        notes.append(f"save version {pull['save'][0]} to {pull['save'][1]}")
    notes += [f"report `{r}`" for r in pull["reports"]]
    if pull["questions"]:
        notes.append("questions " + ", ".join(f"`{os.path.basename(q)}`" for q in pull["questions"]))
    tail = f" ({'; '.join(notes)})" if notes else ""
    return f"- {pull['title']} (pull request {pull['number']}, {pull['day']}){tail}"


def markdown(report):
    out = [f"# What merged since {report['since']}", ""]
    out.append(f"{len(report['pulls'])} pull requests merged to main after {report['since']} "
               f"(`{report['start'][:9]}`), up to `{report['until'][:9]}`.")
    was, now = report["save_was"], report["save_now"]
    if was != now:
        out.append(f"The save version went from {was} to {now}: worlds saved by the earlier build won't load.")
    else:
        out.append(f"The save version is unchanged at {now}.")
    out.append("A pull request is listed under each system whose design file it changed.")
    groups = {}
    for pull in report["pulls"]:
        for system in pull["systems"]:
            groups.setdefault(system, []).append(pull)
    last = [GAME, REST]
    for system in sorted(s for s in groups if s not in last) + [s for s in last if s in groups]:
        out += ["", f"## {system}", ""] + [line_for(p) for p in groups[system]]
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description="What merged to main since the last playtest build, by system.")
    ap.add_argument("--since", help="a day (YYYY-MM-DD), a tag or a commit; default: the newest playtest-* tag")
    ap.add_argument("--until", default="origin/main", help="the build's commit, tag or branch (default origin/main)")
    ap.add_argument("--out", help="write the Markdown to this file instead of printing it")
    ap.add_argument("--json", action="store_true", help="print the notes as JSON")
    args = ap.parse_args()
    until = resolve(args.until)
    start, since = start_point(args.since, until)
    if subprocess.run(["git", "-C", ROOT, "merge-base", "--is-ancestor", start, until]).returncode != 0:
        sys.exit(f"{since} is not in the history of {args.until}: the notes would list the wrong pull requests.")
    pulls = [sort_pull(p) for p in merged_pulls(start, until)]
    report = {"since": since, "start": start, "until": until, "save_was": save_version(start),
              "save_now": save_version(until), "pulls": pulls}
    if args.json:
        for p in pulls:
            del p["files"]
        json.dump(report, sys.stdout, indent=1)
        print()
        return 0
    text = markdown(report)
    if args.out:
        with open(args.out, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"{len(pulls)} pull requests, written to {args.out}")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
