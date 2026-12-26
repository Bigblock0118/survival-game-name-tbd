#!/usr/bin/env python3
"""Fail on a broken link between this repository's Markdown files.

The plan, the design notes and the rules for agents are small Markdown files
that link to each other (ROADMAP.md, CLAUDE.md, docs/, .claude/). A file that
is renamed, moved or folded into another leaves links pointing at nothing, and
nobody notices until a person or an agent follows one. This reads every .md
file git tracks and checks each link that points inside the repository:

- the file or folder it names exists (a path is read from the linking file's
  folder; one that starts with / from the top of the repository);
- when it ends in #heading and names a Markdown file (or is #heading alone),
  that file has such a heading.

Links to web addresses, mail addresses and other schemes are not fetched.
Text inside code fences and `code spans` is not read as links.

Usage: doc_links.py [--list] [FILE ...]
  no FILE: every .md file git tracks. --list prints each link checked.
Exit status 1 when a link is broken, else 0.
"""
import os
import re
import subprocess
import sys
import urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# [text](target) and ![alt](target); the target may be in <...> and may carry a "title".
LINK = re.compile(r"!?\[(?:[^\]\[]|\[[^\]]*\])*\]\(\s*(<[^>]*>|[^)\s]+)(?:\s+(?:\"[^\"]*\"|'[^']*'))?\s*\)")
# [label]: target   (a reference definition)
REF_DEF = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*(<[^>]*>|\S+)")
SCHEME = re.compile(r"^[a-zA-Z][a-zA-Z0-9+.\-]*:")
FENCE = re.compile(r"^\s{0,3}(```+|~~~+)")
CODE_SPAN = re.compile(r"(`+)(?:(?!\1).)+?\1")
HEADING = re.compile(r"^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$")
HTML_ANCHOR = re.compile(r"<a\s+(?:name|id)=[\"']([^\"']+)[\"']")


def tracked_markdown():
    out = subprocess.run(["git", "ls-files", "-z", "--", "*.md"], cwd=ROOT, check=True,
                         capture_output=True).stdout.decode("utf-8")
    return [p for p in out.split("\0") if p]


def prose_lines(text):
    """(line number, line) for every line outside a code fence, code spans blanked."""
    fence = ""
    for n, line in enumerate(text.split("\n"), 1):
        m = FENCE.match(line)
        if m:
            mark = m.group(1)
            if not fence:
                fence = mark[0] * 3
            elif mark.startswith(fence):
                fence = ""
            continue
        if fence:
            continue
        yield n, CODE_SPAN.sub(lambda s: " " * len(s.group(0)), line)


def slug(heading):
    """The anchor GitHub gives a heading: lower case, punctuation dropped,
    spaces to hyphens. Markup in the heading (links, code, emphasis) goes first."""
    h = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", heading)
    h = re.sub(r"<[^>]+>", "", h)
    h = h.replace("`", "").strip().lower()
    out = []
    for ch in h:
        if ch.isalnum() or ch in "-_":
            out.append(ch)
        elif ch == " ":
            out.append("-")
    return "".join(out)


_anchors = {}


def anchors_of(path):
    """Every anchor in the Markdown file at `path` (absolute): heading slugs,
    with -1, -2 ... for a heading that repeats, and <a name> or id anchors."""
    if path in _anchors:
        return _anchors[path]
    found = set()
    seen = {}
    try:
        text = open(path, encoding="utf-8").read()
    except (OSError, UnicodeDecodeError):
        _anchors[path] = found
        return found
    fence = ""
    for line in text.split("\n"):
        m = FENCE.match(line)
        if m:
            mark = m.group(1)
            if not fence:
                fence = mark[0] * 3
            elif mark.startswith(fence):
                fence = ""
            continue
        if fence:
            continue
        for a in HTML_ANCHOR.findall(line):
            found.add(a.lower())
        h = HEADING.match(line)
        if h:
            s = slug(h.group(2))
            k = seen.get(s, 0)
            seen[s] = k + 1
            found.add(s if k == 0 else "%s-%d" % (s, k))
    _anchors[path] = found
    return found


def check_file(rel, show):
    """Broken links of the tracked file `rel`: [(line, target, why)]."""
    problems = []
    src = os.path.join(ROOT, rel)
    try:
        text = open(src, encoding="utf-8").read()
    except UnicodeDecodeError:
        return [(0, rel, "is not UTF-8 text")]
    for n, line in prose_lines(text):
        targets = [m.group(1) for m in LINK.finditer(line)]
        d = REF_DEF.match(line)
        if d:
            targets.append(d.group(1))
        for raw in targets:
            target = raw[1:-1] if raw.startswith("<") and raw.endswith(">") else raw
            if not target or SCHEME.match(target) or target.startswith("//"):
                continue
            path, _, frag = target.partition("#")
            path = urllib.parse.unquote(path.split("?")[0])
            frag = urllib.parse.unquote(frag).lower()
            if path == "":
                dest = src
            elif path.startswith("/"):
                dest = os.path.join(ROOT, path.lstrip("/"))
            else:
                dest = os.path.normpath(os.path.join(os.path.dirname(src), path))
            if show:
                print("%s:%d: %s" % (rel, n, target))
            if not dest.startswith(ROOT):
                problems.append((n, target, "points outside the repository"))
            elif not os.path.exists(dest):
                problems.append((n, target, "no such file or folder"))
            elif frag and dest.endswith(".md") and os.path.isfile(dest) and frag not in anchors_of(dest):
                problems.append((n, target, "no heading '#%s' in %s" % (frag, os.path.relpath(dest, ROOT))))
    return problems


def main(argv):
    show = "--list" in argv
    files = [a for a in argv if not a.startswith("--")] or tracked_markdown()
    broken = 0
    for rel in files:
        for n, target, why in check_file(rel, show):
            broken += 1
            print("%s:%d: broken link (%s): %s" % (rel, n, target, why))
    print("Markdown files: %d, broken links: %d" % (len(files), broken))
    if broken:
        print("Fix the link, or the file it should point at. A link that is meant as an example goes in `code`.")
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
