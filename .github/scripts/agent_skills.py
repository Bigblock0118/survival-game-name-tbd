#!/usr/bin/env python3
"""Keep the pointer skills in .agents/skills in step with .claude/skills.

The steps of the procedures every session repeats are skills in
.claude/skills/<name>/SKILL.md ("Procedures are skills" in CLAUDE.md). Claude
Code and GitHub Copilot read that folder; Codex looks for skills only in
.agents/skills, so until now it had to be told to open the right file.

This script writes one small SKILL.md per skill into .agents/skills/<name>/:
the same name and description, so Codex lists it and picks it by itself, and a
body that sends the reader to the one real file. The steps are never copied,
so there is still one place to change them.

    python3 .github/scripts/agent_skills.py           # write the pointer skills
    python3 .github/scripts/agent_skills.py --check   # exit 1 if they differ

CI runs --check in the `changes` job for a pull request that changes a file
under .claude/skills/ or .agents/skills/. Standard library only.
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / ".claude" / "skills"
POINTERS = ROOT / ".agents" / "skills"
README = """# Pointer skills for Codex

Written by `python3 .github/scripts/agent_skills.py`: don't edit these files by hand.

Codex looks for skills in `.agents/skills`, and the repository keeps its skills in `.claude/skills` (`.claude/skills/README.md`).
Each folder here holds a `SKILL.md` with a skill's name and description and one instruction: open the real file and follow it.
After adding, renaming or removing a skill, or changing its description, run the script again and commit what it changes.
"""


def front_matter(path: Path) -> dict:
    """The `key: value` lines between the first two `---` lines of a SKILL.md."""
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "---":
        raise ValueError(f"{path.relative_to(ROOT)}: no front matter (the file must start with ---)")
    out = {}
    for line in lines[1:]:
        if line.strip() == "---":
            return out
        key, sep, value = line.partition(":")
        if sep and key.strip() and not key.startswith((" ", "\t", "#")):
            out[key.strip()] = value.strip()
    raise ValueError(f"{path.relative_to(ROOT)}: front matter is not closed with ---")


def pointer(name: str, description: str) -> str:
    return (
        "---\n"
        f"name: {name}\n"
        f"description: {description}\n"
        "---\n"
        "\n"
        f"# {name}\n"
        "\n"
        f"This skill's steps are kept in one file for every agent: `.claude/skills/{name}/SKILL.md`.\n"
        "Open that file now and follow it.\n"
        "The rules are in `CLAUDE.md`, which is right where a skill and it differ.\n"
        "\n"
        "Written by `python3 .github/scripts/agent_skills.py`: change the real file, then run the script again.\n"
    )


def wanted() -> dict:
    """Every file .agents/skills should hold, by path relative to it."""
    files = {"README.md": README}
    problems = []
    for skill in sorted(SOURCE.glob("*/SKILL.md")):
        try:
            meta = front_matter(skill)
        except ValueError as err:
            problems.append(str(err))
            continue
        folder = skill.parent.name
        name = meta.get("name", "")
        description = meta.get("description", "")
        if name != folder:
            problems.append(f"{skill.relative_to(ROOT)}: name is '{name}', but its folder is '{folder}'")
        if not description:
            problems.append(f"{skill.relative_to(ROOT)}: no description")
        files[f"{folder}/SKILL.md"] = pointer(folder, description)
    if problems:
        for p in problems:
            print(p)
        sys.exit(1)
    return files


def present() -> dict:
    if not POINTERS.is_dir():
        return {}
    return {p.relative_to(POINTERS).as_posix(): p.read_text(encoding="utf-8") for p in sorted(POINTERS.rglob("*")) if p.is_file()}


def main() -> int:
    check = "--check" in sys.argv[1:]
    want = wanted()
    have = present()
    missing = [f for f in want if f not in have]
    stale = [f for f in want if f in have and have[f] != want[f]]
    extra = [f for f in have if f not in want]
    skills = len(want) - 1
    if check:
        for f in missing:
            print(f".agents/skills/{f}: missing")
        for f in stale:
            print(f".agents/skills/{f}: differs from its skill in .claude/skills")
        for f in extra:
            print(f".agents/skills/{f}: no skill in .claude/skills has this name")
        bad = len(missing) + len(stale) + len(extra)
        print(f"skills: {skills}, pointer files out of step: {bad}")
        if bad:
            print("Run `python3 .github/scripts/agent_skills.py` and commit what it changes.")
        return 1 if bad else 0
    for f in missing + stale:
        path = POINTERS / f
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(want[f], encoding="utf-8", newline="\n")
    for f in extra:
        (POINTERS / f).unlink()
        parent = (POINTERS / f).parent
        if parent != POINTERS and not any(parent.iterdir()):
            parent.rmdir()
    print(f"skills: {skills}, written: {len(missing) + len(stale)}, removed: {len(extra)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
