#!/usr/bin/env python3
"""List the tuning-number questions that wait for a playtest.

A question that only asks about a number is not sent to Block or Kyle on a
card (decided by Block, 2026-12-24; "Deciding what to do next" in CLAUDE.md).
It is written in its question file ending with the line

    **As built until a playtest (Block's rule, 2026-12-24).**

and the value built stands until the numbers are reviewed together at a
playtest. This prints every such question that has no "Answered by" line
yet, for the playtest's check sheet. It reads only; it never fails a build.

Usage: tuning_questions.py [--count]
(run from the repository root)
"""
import glob
import os
import re
import sys

MARK = "as built until a playtest"
START = re.compile(r"^(\d+)\. ")


def questions(path):
    """Each numbered question in the file as (number, lines)."""
    out = []
    number, lines = None, []
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            m = START.match(line)
            if m or line.startswith("#"):
                if number is not None:
                    out.append((number, lines))
                number, lines = (m.group(1), [line]) if m else (None, [])
            elif number is not None:
                lines.append(line)
    if number is not None:
        out.append((number, lines))
    return out


def waiting(root="docs/questions"):
    found = []
    for path in sorted(glob.glob(os.path.join(root, "*.md"))):
        for number, lines in questions(path):
            text = "\n".join(lines).lower()
            if MARK in text and "answered by" not in text:
                found.append((path, number, lines[0]))
    return found


def main():
    found = waiting()
    if "--count" in sys.argv[1:]:
        print(len(found))
        return 0
    if not found:
        print("No tuning-number questions are waiting for a playtest.")
        return 0
    print("Tuning numbers kept as built until a playtest: %d" % len(found))
    for path, number, first in found:
        print("- %s (%s)" % (first.strip(), path))
    return 0


if __name__ == "__main__":
    sys.exit(main())
