# Skills Codex lists by itself, a test gap list and playtest change notes (2026-12-26)

Chosen by Block on a card on 2026-12-26 ("All of those and a rain run"), from what the tools reviews had left; the plan lines are in [the agent tools plan](../roadmap/agent-tools.md).
Nothing here changes the game or the save version.

## What was built

- `.github/scripts/agent_skills.py` writes a pointer file in `.agents/skills/` for each skill in `.claude/skills/`, and its `--check` runs in CI's `changes` job on a pull request that changes either folder.
  Codex looks for skills only in `.agents/skills`; a pointer has the skill's name and description and sends the reader to the real file, so the steps stay in one place.
- `tools/progression/test_gaps.py` lists what no test file names.
- `tools/playtest/change_notes.py` lists what merged since the last playtest build, sorted by system.

## What the test gap list showed

Run on main as of 2026-12-26, against the 316 `.gd` files under `tests/`.
A name in a test is not proof of a test, and some tests walk every item or recipe without naming them, so these are places to look.

- **Request actions:** all 51 `request_*` functions are named in a test.
- **Animals:** all 41 species are named.
- **Plants:** 2 of 65 are not: `birch_shoots` and `elm_shoots`.
- **Recipes:** 43 of 400 are not.
  - Hide work by animal (25): `scrape_*` for badger, bear, beaver, boar, fox, red deer, roe deer and wolf; `brain_tan_*` for badger, bear, beaver, fox, wolf and bare boar and roe deer hides; `dehair_boar` and `dehair_roe_deer`; `thong_*` for badger, bear, beaver, fox, hare and roe deer; `fur_hat_badger`, `fur_mitts_badger`; `hide_pit_liner_boar` and `hide_pit_liner_wolf`.
    The same steps are tested for other animals, so these are the same recipe with another pelt.
  - Repairs (7): `reedge_copper_chisel`, `reedge_copper_hoe`, `reedge_copper_knife`, `reedge_hand_axe`, `reedge_spade`, `repoint_improvised_stick`, `repoint_refined_stick`.
  - A second way to make a thing whose first way is tested (5): `bowstring_cord`, `bowstring_twine`, `gorge_line_twine`, `crushing_stone_basalt`, `crushing_stone_granite`.
  - Recipes whose own product no test names either (3): `pulley_block`, `unfired_large_crucible`, `unfired_sickle_mould`.
  - `break_clay_bowl`.
- **Items:** 41 of 650 are not.
  - Badger and bear pelts through their stages (9), which go with the recipes above.
  - Class tunics (8): carpenter, firekeeper, forager, miller, potter, smith and toolmaker tunics and the herder vest.
  - Cooked and dried foods (14): cooked and boiled cockles, crab, lobster and razor clams; cooked cep, chanterelle, false chanterelle and puffball; dried dulse and kelp.
  - Live fish (6): bream, eel, perch, roach, rudd and trout.
  - `dugout_canoe`, `pulley_block`, `unfired_large_crucible`, `unfired_sickle_mould`.

Nobody has chosen which of these get a test.

## How it was checked

- `agent_skills.py`: written, then `--check` reports 12 skills and nothing out of step.
  The Codex command line 0.180.0, in a scratch copy and not signed in, lists all twelve skills from `.agents/skills` in the prompt it builds (`codex debug prompt-input`).
  A signed-in Codex session choosing a skill by itself was not run.
- `test_gaps.py`: the short report, `--group`, `--where` and `--json` were run; the counts above are its output.
- `change_notes.py`: run with `--since 2026-12-25` (35 pull requests, save version 86 to 88) and, in a scratch copy with a made-up playtest tag, with its default start.
  No real playtest tag exists yet.
