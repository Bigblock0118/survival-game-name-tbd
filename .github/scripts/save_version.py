#!/usr/bin/env python3
"""Save version check for pull requests.

`const VERSION := N` in scripts/save/save_system.gd is a bare number, and a
branch holds no number in advance (question 4600): it writes main's next one
just before it is marked ready. Two branches that both write the same next
number merge without a conflict, so this check catches what the conflict used
to: a pull request that raises the version must raise it to exactly one above
the base branch's. When another pull request with the same number merged
first, the merged result equals the base and this fails, naming the number
to take.

Usage: save_version.py BASE_REF PATCHES_FILE   (run from the repository root,
in a checkout of the pull request merged with its base)
PATCHES_FILE holds the pull request's own diff of save_system.gd, as the
pull request files API gives it (empty when it doesn't change the file).
"""
import re
import subprocess
import sys

PATH = "scripts/save/save_system.gd"
LINE = re.compile(r"^const VERSION := (\d+)", re.M)
ADDED = re.compile(r"^\+const VERSION := (\d+)", re.M)
REMOVED = re.compile(r"^-const VERSION := (\d+)", re.M)


def version_in(text):
    m = LINE.search(text)
    return int(m.group(1)) if m else 0


def problem(base, merged, patch):
    """Why the pull request's bump is wrong, or "" when it is fine."""
    m = ADDED.search(patch)
    if not m:
        return ""
    wrote = int(m.group(1))
    old = REMOVED.search(patch)
    if old and int(old.group(1)) == wrote:
        return ""   # the line changed, the number didn't
    if merged != base + 1:
        return ("this pull request sets the save version to %d, and the base branch is "
                "already at %d: merge the base branch and write %d (hold no numbers, "
                "question 4600), then write tests/golden/generation.txt again"
                % (wrote, base, base + 1))
    return ""


def main():
    base = version_in(subprocess.run(["git", "show", sys.argv[1] + ":" + PATH], check=True,
                                     capture_output=True, text=True).stdout)
    merged = version_in(open(PATH, encoding="utf-8").read())
    patch = open(sys.argv[2], encoding="utf-8").read()
    why = problem(base, merged, patch)
    print("save version: base %d, with this pull request %d" % (base, merged))
    if why:
        print(why)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
