# Three more skills and a picture comparison script

Follow-up to `docs/report/2026-12-25-agent-tools.md`, from the same tools review (`docs/roadmap/agent-tools.md`).
Block chose it on a card on 2026-12-25 ("Three skills and a picture check").
Nothing here changes the game.

## What changed

- `.claude/skills/add-placed-system/SKILL.md`: the steps for a thing with its own entity type, from `docs/design/system-registry.md`, the co-op checklist in `docs/design/coop.md` and `docs/design/target-hints.md`.
- `.claude/skills/ready-pull-request/SKILL.md`: from a finished draft to ready and on to its merge, from "Workflow" in `CLAUDE.md` and `.claude/rules/ci.md`.
- `.claude/skills/art-preview/SKILL.md`: making art, showing it as a preview and recording the answer, from `CLAUDE.md`, `docs/texture_style.md` and `docs/roadmap/art-and-textures.md`.
- `.claude/skills/README.md`: the three in the list.
- `docs/roadmap/agent-tools.md`: Block's choice, the security review's line brought up to date, and what was offered and not chosen.
- `tools/pictures/picture_diff.py`: compares two pictures pixel by pixel, for a change that should leave a rendered picture alone or change only part of it.
  It prints the count of differing pixels, the largest channel difference and the box that holds them, exits 0, 1 or 2, and `--out` writes a picture with the differing pixels in red.

The skills hold commands and their order only; each rule they name stays where it is.

## How it was checked

- Every `SKILL.md` front matter parses as YAML with exactly `name` and `description`, and the name matches its folder (ten skills).
- Each path, function and test the skills name was looked up on main at commit 84f4a1b8.
- `picture_diff.py` on a 64×64 block texture: the same picture twice (exit 0), two pixels changed (exit 1, box x 3 to 10 and y 5 to 20, both red in the `--out` picture), one channel off by 1 (exit 1, and exit 0 with `--tolerance 1`), two sizes (exit 2) and a missing file (exit 2).

## Not done

- No rendered game screenshots were compared with it yet; the first rendering change that should leave the picture alone is its first real use.
- The same steps are still also written in `CLAUDE.md`; shortening that file waits until fewer open pull requests edit it.
