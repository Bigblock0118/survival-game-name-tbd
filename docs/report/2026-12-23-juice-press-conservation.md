# Juice press: keep output and interrupted processing stock (Block)

First draft in [PR #608](https://github.com/Bigblock0118/survival-game-name-tbd/pull/608) on branch `codex/juice-press-conservation` (Block, 2026-12-23, material-loss audit).
Before turning the crank, check that the full liquid output fits and that the existing liquid still matches the recipe; juice can have become wine while mash waits.
A refusal keeps the basket, crank work, pulp, liquid amount, type and age unchanged.
After drawing off the existing liquid, the pressing resumes without lost work, and a pressing that fits exactly is still allowed.
Returning unpressed mash gives inventory what fits and drops only its genuine remainder, preserving the stack state and preventing a partly successful collection from duplicating it.
The crank and draw hints share the host's refusals, including lidded, mismatched and full carried containers.
No recipe or balance numbers, save format, art, generation, or co-op request changes.
The general water-carrier and preservation pass in PR 600 is separate; no files it changes were edited.
Regression checks in `smoke_juicing` exercise the actual authority requests, including blocked, resumed and exactly fitting pressings, a fermented trough, and partial collection by one player with the leftover picked up by another.
Validation on Godot 4.8 stable: focused smoke (systems, juicing, press seeds, flax uses and generation fingerprint) passed 275 checks with zero failures; the save-version 63 generation golden remains unchanged.
JSON keys and question numbers passed.
The automated boot test on Godot 4.8 stable finished with zero failed checks and zero script errors.
Next: full CI, independent review, then the deferred playtest.
