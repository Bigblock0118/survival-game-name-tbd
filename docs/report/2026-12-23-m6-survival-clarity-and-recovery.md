# M6 stabilization: survival clarity and material recovery (2026-12-23)

Owner: Block.
Agent: Codex.
State: first draft on main (Codex's PR 551, merged through PR 559, which fixed a test pot missing its heat that failed smoke shard 4).

Block's priorities were survival explanations, crafting consumption, building placement and material recovery (high), then item loss from drying racks, vessels and other storage (medium).
This pass addresses concrete failures rather than changing balance, recipes or input controls.

## Changes

- The survival stage-change messages explain causes and actions, and the HUD keeps one next action visible after the message fades.
  The first reminder prioritizes stages that prevent sprinting, then the earlier warnings; existing smoke and breath warnings take precedence.
  Low health's explanation includes the needs preventing passive recovery, and health's crafting penalty is named alongside the others (unless a remedy eases it).
- Mixed wood returned from an abandoned workpiece keeps the exact species and condition of the portion that does not fit.
- A knife used from a bark pouch during hand assembly could wear out and drop no surviving handle when the inventory was full and the stick was too large for the pouch.
  The surviving part now goes into inventory if possible or falls at the player's feet, with feedback.
- Dismantling a beam run could silently discard part of a multi-timber stack when some, but not all, of it fit.
  The remaining timber now falls at the run.
- Taking cooked food from a pot or a hot-stone tub with no room now refuses explicitly; when only one portion fits the rest stays in the vessel.
  The drying rack's existing partial pickup path preserves the remaining bark and rack and now has regression coverage.
- No save format, co-op wire format, survival rates, fuel rates, recipe costs or tool wear rates changed.

## Checks

- Godot 4.8: 372 passed, 0 failed in the generated-world targeted smoke run (HUD, survival, boiling, hot stones, first day, clothing/tool racks, roofs, hand work, rope ladders and bridges, no-free-items placement and recovery), before the carried-tool follow-up.
- A focused authority harness reproduced the carried-tool bug with 28 passes and one failing assertion, then passed all 29 checks with the fix.
- The focused checks are also in the existing first-day and no-free-items smoke steps, including exact bundle recovery, partially full storage, and the broken-tool regression.
- Full CI and a live co-op playtest remain the next gates.
  Confirm that new players understand and act on the recovery reminder without coaching, particularly when several needs are low.

## Remaining scope

The pass does not establish item conservation across every recipe, placed system or storage type.
Continue auditing hoists, weirs, mills, machines and other multi-stack dismantle and transfer paths, including with another player interacting simultaneously.
The existing storage and fire work stays on its own threads.
