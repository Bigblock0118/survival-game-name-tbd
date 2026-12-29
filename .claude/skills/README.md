# Skills: the steps of the procedures every session repeats

Asked for by Block (2026-12-25, from the tools review; `docs/roadmap/agent-tools.md`).
Each folder here holds one `SKILL.md`: a short description that says when it applies, and the steps.
Claude Code lists the descriptions at the start of a session and loads a skill's steps only when the work calls for it, or when someone types `/<name>`.
GitHub Copilot reads this folder too.
Codex looks for skills only in `.agents/skills`, so that folder holds a small pointer file for each skill here, written by a script (Block, 2026-12-26): the same name and description, and one instruction, to open the real file.
Other agents open the file that fits before they start (`AGENTS.md`).

- `CLAUDE.md` holds the rules; a skill holds only the commands and their order.
  Where the two differ, `CLAUDE.md` is right: fix the skill in the same pull request.
- A skill decides nothing.
  A new rule goes in `CLAUDE.md`, with who decided it.
- Keep each one short, one sentence per line, and use only `name` and `description` in the front matter, so every agent can read it.
- A new skill is for steps that several sessions have repeated, not for one task.
- After adding, renaming or removing a skill, or changing its description, run `python3 .github/scripts/agent_skills.py` and commit what it changes in `.agents/skills/`.
  CI checks the two folders agree on a pull request that changes either (`--check`).

| Skill | Use it when |
|---|---|
| `start-work` | a session starts, or takes a new task |
| `run-tests` | running the smoke, boot or walk test or the lint, on a PC or in a cloud container |
| `bump-save-version` | a branch changes the save format or what the seed generates |
| `add-item` | a branch adds an item, placed piece or world object |
| `add-placed-system` | a branch adds a thing with its own entity type that is set down, used and taken up |
| `add-recipe-or-craft` | a branch adds or changes a recipe or a way of crafting something |
| `add-motion` | a branch adds or tunes a tool, hand or crafting motion |
| `art-preview` | a branch adds or changes an icon, texture, model or guide picture, or needs a picture that shows colour |
| `open-question` | a choice comes up that the plan doesn't cover |
| `ready-pull-request` | a branch's work is finished, or a ready pull request conflicts, fails a check or waits for its merge |
| `review-agent-pr` | reviewing a Codex or Copilot pull request before it merges |
| `f10-benchmark` | real graphics card numbers or screenshots are needed from Block's PC |
| `playtest-build` | Block or Kyle ask for the weekly playtest's tagged build, or its results need filing |
| `failing-check` | a CI check is red, cancelled or stuck and the cause isn't known yet |
| `run-game-mcp` | a menu, panel, HUD or input change needs a real frame drawn, a button pressed or a controller event sent, on a PC |
