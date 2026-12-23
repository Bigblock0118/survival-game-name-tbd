# Mortars and mills: keep spoiled stock recoverable (Block)

First draft in [PR #609](https://github.com/Bigblock0118/survival-game-name-tbd/pull/609) on branch `codex/grinder-spoilage-guard` (Block, 2026-12-23 material-loss audit).
The existing curing pass can turn food in a loaded mill or mortar into rotten food with no grinding recipe.
Previously both grinders could attempt to look up a missing `grinds_into` key after decrementing the input count.
The powered mill now stops grinding a non-grindable load without spending stock or work; the hand mortar refuses before accepting the swing or wearing the hammerstone.
The rotten food stays in the hopper or hollow and can be taken out with E; fresh food cannot be added until the blocked load is removed.
The two target hints and loading refusal use the same missing-recipe reason instead of offering grinding.
The shared spoilage helper announces a changed stack even when the grinder makes no output, so the updated stock reaches observers and peers.
Existing spoilage, power/clutch rules, rates, items, save format, generated terrain and authority requests are unchanged.
The regression checks in `smoke_mills` drive actual placing, curing, powering, grinding and collection; they also check resumed fresh-grain processing and change notifications.
Validation on Godot 4.8 stable: 366 focused smoke checks passed, zero failed (mills, power, pounding and generation fingerprint), including actual spoilage, safe collection, resumed grinding and the entity-changed signal.
The save-version 63 generation golden is unchanged; JSON keys and question numbers passed.
The Godot 4.8 automated boot test finished with zero failed checks and zero script errors.
GitHub lint and Windows export passed for the implementation commit.
Next: full CI, independent review and later playtest.
