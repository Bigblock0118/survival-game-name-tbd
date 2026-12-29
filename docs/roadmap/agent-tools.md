# Agent tools: skills, the code graph, session hooks and the cloud environment

Block asked on 2026-12-24 for a review of everything built so far and of the skills, add-ons and other tools that could help.
The review found more to gain from tools the project already has, and from Claude Code features the repository did not use, than from anything new: the repository had no skills, no hooks and no cloud setup script, and the connected code graph had barely been called.
It ranked six proposals, and Block chose the first four on a card on 2026-12-25 ("The recommended four").
Nothing here changes the game, and the rules for how to work stay in `CLAUDE.md`.

## Chosen by Block (2026-12-25)

- **Repository skills.** The procedures every session repeats are skills in `.claude/skills/`, one folder each, so a session loads the steps when it needs them: `start-work`, `run-tests`, `bump-save-version`, `add-item`, `open-question`, `review-agent-pr` and `f10-benchmark` (listed in `.claude/skills/README.md`).
  First draft on main (pull request 862).
  They hold commands and their order; the rules stay in `CLAUDE.md`, which is right where the two differ.
  Claude Code's cloud threads and PC sessions load them from the repository, GitHub Copilot reads the same folder, and `AGENTS.md` points Codex at them.
  Next step: see in the first new threads after the merge that they are listed and used, and add a skill only for steps several sessions have repeated.
- **The code graph in build threads.** A session that has the Graphify connector asks it for callers, impact and linked tests before it changes a function other systems call, and when it reviews a pull request ("The code graph" under "Workflow" in `CLAUDE.md`).
  First draft on main (pull request 862).
  The graph is built from a commit that can be behind `main`, so its answers are checked with `grep`.
  Graphify's own pull request reviews are 10 a month on the plan in use and were used up for December by 2026-12-24; which pull requests they go to is a setting in Graphify's app, not in this repository.
- **Hooks for sessions on a PC.** A session on a developer's PC fetches `origin`'s `main` and reports how far its copy is behind when it starts, and has Godot check a GDScript file right after an edit (`.claude/settings.json`, `.claude/hooks/`).
  First draft on main (pull request 863); it runs on both developers' PCs, and Kyle agreed to it (2026-12-26).
  Next step after that: each developer sets `GODOT` on their PC, and the first PC session checks that the hooks run under Git Bash on Windows, which was not tested.
- **A cloud environment with Godot 4.8 and gdlint.** Cloud threads start with the tools the tests need instead of downloading them each time.
  This is a setting of Block's Claude account, not a file in the repository: the environment was made on 2026-12-25 with a setup script that installs both (run in a thread first: 5 seconds), and Block selects it for the project in Project settings.
  Its network starts as a short list of allowed sites, where the default environment was open; Block widens it in the environment's settings if threads need more.
  Kyle's cloud sessions are on his own account and would need their own.

## Also chosen by Block (2026-12-25, a second card)

- **Look Godot up instead of remembering it.** A line in `CLAUDE.md` sends a session with the Context7 connector to Godot's documentation before it uses an engine feature the repository doesn't use yet.
  First draft on main (pull request 862).
- **Faster CI.** Rebalance the smoke shards, since one shard took about 16 minutes while the others took 3 to 7, and keep the import between runs.
  First draft on main (pull request 864); detail and measured times in `docs/roadmap/ci-speed.md`.
- **A security review before outside testers play** (the Update button's download, the mods folder, co-op and the bug report's scrubbing).
  Done in its own thread on 2026-12-25; its fixes are on main (pull requests 865 and 882), and the Update button's signed updates are in pull request 894.

## Also chosen by Block (2026-12-25, a third card)

Block chose "Three skills and a picture check" from what the review still had open.

- **Three more skills.** `add-placed-system`, `ready-pull-request` and `art-preview`, in the same form as the first seven (ten in all).
  First draft on main (pull request 876).
- **A picture comparison script.** `python3 tools/pictures/picture_diff.py before.png after.png` compares two pictures pixel by pixel and can write a picture that marks what differs, so a rendering change can show it left a shot alone.
  First draft on main (pull request 876); not yet used on a real rendering change.

## Also chosen by Block (2026-12-26, a fifth card)

Block chose "Docs link check and two skills" from what the reviews had left (his fourth card chose the scripted run to night 3, which is in `docs/roadmap/m6-stone-age-playtest.md`).

- **A link check for the Markdown files.** `python3 .github/scripts/doc_links.py` reads every `.md` file git tracks and fails on a link to a file, folder or heading in the repository that isn't there; CI runs it in the `changes` job for every push, docs-only or not.
  First draft on main (pull request 884); main had 500 such links and none broken when it was added.
- **Two more skills.** `playtest-build` (the weekly playtest's tagged build and its results) and `failing-check` (tracking down a red CI check), in the same form as the others.
  First draft on main (pull request 884); the playtest skill's tag push has not been run, since no playtest build has been asked for yet.

## Chosen by Block (2026-12-26)

- **The Godot MCP Runtime server.** A session on a PC can run the game with no window, press its menus, send keys, mouse and injected controller events, read the interface's buttons and take screenshots.
  Block approved a trial on his PC on 2026-12-26 and then said to keep it and use it where practical.
  The trial, on a fresh clone of `main` with Godot 4.8: it started in about 10 s after the first import (60 s); every start screen, Options, Esc menu and Load game button that was pressed responded; a new world, a save, a load, movement and the inventory worked; and it showed no errors of its own.
  On `main` as it was then (before pull request 834, the controller work, merged) it showed two things: opening the pause menu focuses no button, and `ui_accept` has no pad button; Block has since tried 834 with a real controller.
  It has no joypad input type; events injected from a script reach focus and the `ui_*` actions like a real pad, but not device connection or button prompts.
  What it leaves in a copy: an autoload line in `project.godot` (removed when the game stops), a `.mcp/` folder, and a `.mcp/` line in `.gitignore` that stays.
  Without a custom user folder the game opens the developer's real saves and logs, which the trial hit once at the start and put right with `override.cfg`.
  First draft on main (pull request 895): skill `run-game-mcp`, `tools/mcp-runtime/` (`setup.sh` makes the throwaway clone and installs the server pinned to 4.0.1 with `--ignore-scripts`, `driver.mjs` and `call.mjs` talk to it) and a rule in `CLAUDE.md`.
  Next step: use it on the next menu, panel or input change on a PC, and add what goes wrong to the skill.
  It also runs in a cloud thread (tried 2026-12-26 with `xvfb-run`, the software OpenGL fallback): the start screen, Options, a new world, the character creator and the HUD were drawn and read, so layout, text and which button reacts can be checked there without Remote Control, while light, colour and speed still need Block's PC.
  Not done: nothing runs it in CI.

## Also chosen by Block (2026-12-26): the Godot docs lookup for Codex

Block said yes on 2026-12-26 to giving Codex the same Godot documentation lookup Claude Code's sessions have.

- **Context7 for Codex.** `.codex/config.toml` names the Context7 documentation server, and `AGENTS.md` tells Codex when to ask it (library `/websites/godotengine_en_stable`, before an engine feature the repository doesn't use yet).
  First draft on main (pull request 891).
  The server answers without an account or a key, and no key goes in the file, since the repository is public.
  Checked with the Codex command line 0.180.0 in a scratch copy: it lists the server from this file once the folder is trusted and not before; a lookup from a signed-in Codex session was not run.
  Next step: Block's Codex trusts the repository folder on his PC (Codex asks the first time it opens a folder), and its first session after the merge shows whether `codex mcp list` names `context7`.
  Kyle's Codex, if he uses one, gets the same server the same way.

## Also chosen by Block (2026-12-26, a sixth card)

Block chose "All of those and a rain run" from what the reviews and that night's work had left (his sixth card on this, 2026-12-26).

- **Skills that Codex lists by itself.** Codex looks for skills only in `.agents/skills`, so until now it had to be told to open the right file under `.claude/skills`.
  `.github/scripts/agent_skills.py` writes a pointer file there for each skill: the same name and description, and one instruction, to open the real file, so the steps still live in one place.
  CI's `changes` job runs its `--check` on a pull request that changes either folder.
  First draft on main (pull request 898).
  Checked with the Codex command line 0.180.0 in a scratch copy: the prompt it builds lists all twelve skills from `.agents/skills`; a signed-in Codex session picking one was not run.
  GitHub Copilot reads both folders, so it may list each skill twice; the pointer sends it to the same file.
  The thirteenth skill, `run-game-mcp`, merged the same hour (pull request 895) and had no pointer on main; pull request 906 adds it.
- **A list of what no test names.** `python3 tools/progression/test_gaps.py` lists the recipes, items, animals, plants and `request_*` actions that no file under `tests/` names, as a report that never fails, like the progression check.
  First draft on main (pull request 898).
  Its first run, on main as of 2026-12-26: every one of the 51 request actions and all 41 animals are named in a test; 43 of 400 recipes, 41 of 650 items and 2 of 65 plants are not (the list is in `docs/report/2026-12-26-test-gaps-and-change-notes.md`).
  Next step: nobody has chosen which of those get a test; the report groups them so Block or Kyle can.
- **Change notes for a playtest build.** `python3 tools/playtest/change_notes.py` lists what merged to main since the last playtest tag, or since a day, tag or commit, under each system whose design file a pull request changed, with save version changes, report files and new question files.
  First draft on main (pull request 898); skill `playtest-build` and `docs/playtest/README.md` name it.
  It reads only git, so it needs a clone with main's history and the tags.
  Not done: no playtest tag exists yet, so its default start (the newest `playtest-*` tag) has only been run against a tag made in a scratch copy; the prerelease's own text still uses GitHub's unsorted list.
- **A third night 3 run, in the rain.** A game test, so it has its own pull request and its plan lines are in [the Stone Age playtest plan](m6-stone-age-playtest.md).
  First draft on main (pull request 906).

## Preview tools, a save and stack rule and two skills (asked for by Block, 2026-12-28)

First draft on main (pull request 1153).

- **See art without loading a world.** `tools/lookdev/lookdev.tscn` is a small stage under the game's own light, with dawn, noon, dusk, campfire, rain and snow.
  `tools/pictures/tile_sheet.py` shows a block texture tiled at 1 m, 10 m and 40 m, and `tools/animation/motion_strip.gd` shows six frames of any motion.
  All three are under `tools/`, which Godot ignores and the export leaves out, so none of it ships; Block's words named `scenes/lookdev.tscn`, and it is under `tools/` for that reason.
- **A rule for stacks, saves and co-op.** `.claude/rules/state-and-saves.md` is a short checklist of the places a new stack key, saved state or request has to be wired.
- **Two skills.** `add-recipe-or-craft` and `add-motion`.
- **Art sources.** Block lets Material Maker graphs, Blockbench models and CC0 pictures reworked by a script be used beside the Python generators, with the usual provenance record, and wants a block texture shown tiled 4×4 (skill `art-preview`).
- **The GDScript lint** Block's message asked about was already on main (pull request 435): it catches unused variables, not unreachable code.

## Shorter agent rules (asked for by Block, 2026-12-28)

From Block's audit of the agent workflow the same day.

- **`CLAUDE.md` is about 15 KB instead of 59 KB, and `CONVENTIONS.md` is gone.**
  Plan and question rules moved to `.claude/rules/plan.md` and content rules to `.claude/rules/content.md`, which load only when matching files are read; the old text is kept in `docs/process-history.md`, which nothing loads.
  A local model reads `CLAUDE.md` now.
- **Start-up reading is `STATUS.md`, then only the files of the system being changed.**
- **No per-change report files.** The pull request description and the git history are the build log; `docs/report/` keeps the old ones.
- **Rules added:** lanes for each agent, a short spec (with a mock-up for UI or art) before a new UX, UI or multi-file change, splitting a slice out of a very large script when adding to it, and at most 3 tracks at once for Block's agents, after what is open now is finished (Block, on a card).
- **"Looks good" from Block means ready to merge** once checks pass, unless Block adds more; anything risky or changing one of Kyle's decisions is still asked (Block, 2026-12-28).
- Block chose to move handoffs and open questions to GitHub issues, on a card; that is its own pull request.

## The visual sheet (asked for by Block, 2026-12-28)

From Block's audit of the workflow: fixed pictures of the real game on every UI, art or shader pull request, looked at before it merges.
Block asked for six; there are seven, since the hint box and the craft list are two screens.
First draft on main: `tools/bench/visual_sheet.gd` and `.github/workflows/visual-sheet.yml` (how it runs is in `.claude/rules/ci.md`).
The job is not a required check.

## Not chosen yet

- Uploading playtest builds to itch.io with `butler` for testers outside the team: Block left it for later on the second card and again on the third.
- A GDScript language server plugin: worth a trial on a PC first, nobody has asked for one.

## Tried and dropped

- Godot's shader baker on the Windows export (Block asked 2026-12-26): measured on Block's PC, it doubled the export time (43 s against 21 s), added 10 MB to the pck, and cut first-start CPU time by about 4% once the graphics driver's own cache was empty (20 to 25% only with that cache kept); CI can't bake (no headless export, and a Linux editor bakes Vulkan only while the game uses Direct3D 12).
  Dropped; the branch `claude/shader-baking` keeps the preset and scripts, and `docs/report/2026-12-26-shader-baking-tried.md` has the table.

