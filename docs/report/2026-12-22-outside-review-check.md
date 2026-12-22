# An outside review checked against main (2026-12-22)

Block pasted a review of the repository written by another AI assistant (ChatGPT) on 2026-12-22.
It read the README, `CLAUDE.md`, `ROADMAP.md`, `REPORT.md`, `main.gd`, `game_authority.gd`, `save_system.gd` and the CI workflow, and didn't run anything.
Each claim was checked against main `90cefd6f` and the eight open pull requests (451, 465, 468, 471, 477, 479, 480, 484), after reading the earlier reviews (`docs/report/2026-12-18-second-code-review.md`, `docs/questions/q530-code-health-review.md`, `docs/questions/q730-second-code-review.md`, `docs/report/2026-12-21-efficiency-audit.md`, `docs/report/2026-12-21-bug-check.md`).
No game code changed; the three items worth building are questions 2200 to 2202.

## Verdicts

| Review point | Verdict | What main shows |
| --- | --- | --- |
| README says only M0 to M3.2 and M4 fire are built | **Wrong** | The README's status line lists M4.1, the world, most of M5, the M6 playtest with co-op, and M8 and M9 started; it was brought up to date by the 2026-12-21 bug check. |
| `REPORT.md` says save version 42, the code says 46 | **Right** | Four bumps (43 berry bushes to 46 salt) landed after the header was last brought up to date; feature branches are told not to edit it. Fixed here: the line now points at `SaveSystem.VERSION` instead of naming a number, so it can't fall behind again. |
| `main.gd` is about 1,096 lines and doing too much | **Partly right** | It is 1,201 lines now. The crosshair box and right-click line, where most new lines used to go, were already split out (2026-12-21, `docs/design/target-hints.md`). What is left that grows is starting a world (`_start_world`, about 150 lines) and the co-op wiring (`_start_net` and its callbacks, about 140). It was changed by 12 of the 135 pull requests merged since 2026-12-21 03:00 UTC (`game_authority.gd` by 17), and three of the eight open pull requests touch it. Question 2202. |
| `GameAuthority` is about 977 lines and owns every mechanic | **Stale** | It is 1,109 lines with 43 `request_*` gateways; each system's logic is in one of the 114 helpers listed in `docs/design/authority-helpers.md`, and new placed systems plug in through the registry (question 1603). The state it still holds (trails, dams, flow, beams, grass) is owned and changed by its helper; the authority keeps the dictionaries so a save and co-op have one place to read them. This is the "gateway, not owner" the review asks for. |
| Shared state needs one owner each | **Mostly done** | Owners are listed in `docs/design/authority-helpers.md` and `docs/design/coop.md` (what runs only on the host, how a new system is shared), trail columns change only through `Trails.put` and `Trails.drop`, and the smoke test checks every `request_*` is forwarded for co-op. |
| Save migration before the game grows | **Already decided** | Block answered this as question 734 on 2026-12-19: accept wipes while world generation keeps changing, with a clear message. That question's option (b) (carry players over to a fresh world) was noted as something to revisit before a wider playtest. Not asked again. |
| Back up old saves, explain why one won't load | **Already done** | A save from another version is refused and left untouched on disk; the world list says which build made it and what to do (`SaveSystem.version_error`). Saves are written to `.tmp` and swapped in, with the old one kept as `.bak` until then. |
| Rendering: 20 ms of a 26 ms frame in the draw step | **Stale** | That was Block's run before the draw call pass (2026-12-21). Block's solo High run is now 85 FPS with a 7.9 ms draw step (`docs/report/2026-12-22-f10-coop.md`). The laptop tiers have their own reviews and threads (`docs/report/2026-12-22-asus-f10-review.md`, `2026-12-22-m8-f10-review.md`). |
| Per-system frame budgets | **Already done** | `FrameBudget` shares one background budget, each system has its microsecond budget, `FrameTimes` names each part in the F10 report, and CI's walk test fails on long frames on High and on Low with two threads. |
| Keep testing on low-end hardware | **Already done** | The Low two-thread walk job in CI, and F10 runs on Block's laptops against the three hardware tiers (`docs/roadmap/hardware-targets.md`). Large settlements and long-lived worlds aren't measured yet; nothing in the plan builds them yet either. |
| Co-op issue 464, a 192.168 address | **Stale** | The address was Block's home network address and the port a non-default one; the game was fine. Pull request 467 made a failed join say what to check and the host line show the address and UDP port. Questions 2080 to 2082 (UPnP from the game, the address box's default, reading `ip:port`) are still open. Issue 464 is still open on GitHub and can be closed if Block and Kyle have since connected. |
| Timeouts, disconnects, rejoining | **Already done** | `NetSession` handles failed connections, a host leaving and a player leaving, with a link timeout; a player who leaves is kept aside by name until they rejoin. |
| Malformed JSON and missing data | **Already done** | `GameData` reads every data file into an error list and validates keys at startup; a broken file stops the game with its errors. |
| Duplicate item, recipe or material ids | **Right, a real gap** | The data files key items, recipes and materials by id in one JSON object, and Godot's JSON reader keeps the last of two equal keys without a word. Two branches that add the same id in different places both merge cleanly, and one entry silently wins. None today (checked with a strict reader). Question 2200. |
| Fixed-seed world generation tests | **Right, partly** | The smoke test checks that generating again from a save gives the same entities, but nothing notices when a branch changes what a seed generates. Saves keep generated entities as changes against what the seed makes, so a change without a `SaveSystem.VERSION` bump loads old saves wrong (a "Leave alone" rule only people enforce now). Question 2201. |
| Restructure folders (assets, data, tests by kind) | **Not worth it** | The review itself says not to move files now; moving whole files is on the "Leave alone" list because it conflicts with every open pull request. |
| `CLAUDE.md` is getting long | **Noted** | It was cut from 116 KB to 28 KB on 2026-12-18 by moving design into `docs/design/`; it has grown back to about 51 KB, mostly the "Engine and code" performance rules and the one-line index of 60-odd design files. Nothing to change unless Block wants another pass. |
| A new "M9 technical foundation" milestone | **Not needed** | M9 is already copper smelting in the roadmap. Most of the review's list for it is built (frame budgets, CI walk tests, draw call and video memory passes, the authority split and registry, co-op sending less) or decided (save wipes). The three real items are small enough for their own pull requests. |

## What is worth building

1. **A duplicate key check on the data files (question 2200).** A few lines in the docs-only CI job's Python, or a smoke step: read every `data/*.json` with a reader that refuses a key used twice in one object.
2. **A world generation fingerprint (question 2201).** A smoke step hashes the blocks and generated entities of a fixed seed's start area and compares them with `tests/golden/`, together with the `SaveSystem.VERSION` the hash was taken at. When generation changes, the check fails until the branch bumps the version and writes the new hash with a flag, as `smoke_target_hints` does.
3. **Starting a world and the co-op wiring out of `main.gd` (question 2202).** Two helpers, after the three open pull requests that change `main.gd` (468, 471, 477) have merged.

## Corrections (2026-12-22, later the same day)

Two figures in the first version of this report were wrong and are corrected above; the verdicts don't change.

- "`main.gd` was changed in 24 of about 300 merges since 2026-12-20" counted commits against every merge commit, branch catch-ups included.
  Counted per merged pull request: 12 of 135 since 2026-12-21 03:00 UTC, about the same share (9%).
- "About 60 helpers" was a count from 2026-12-18; `docs/design/authority-helpers.md` lists 114 now.
