# Guard trade selections (2026-12-23, Block)

**Status:** First draft on branch `codex/guard-trade-selection` (pull request 655), awaiting Claude Code review and CI.

## Why

The settlement trade window stored only inventory addresses and store indices with amounts, and the host received the same bare references.
If a player moved items, another player removed a store row, or a season replaced stock, the UI could silently offer or ask for different goods under the same index, or leave one side of the offer as a gift.
Clicking a row also immediately freed the emitting button during the signal, which Godot reported as an error and potential crash.
A same-kind gift could be merged into the band's stock before the requested piece was taken, changing the quality of what was actually exchanged after the room and balance checks.

## First draft

- Capture both sides' row keys from the rendered rows, using the existing `Storage.selection_key` convention.
- If any selected row changes, clear both sides with an explanation; an unrelated stock change leaves the offer intact.
- Recheck before dispatch and require the same keys on the host after seasonal catch-up and before altering any trade goods, inventory or goodwill.
- Remove the agreed store pieces before adding gifts and insert the same pieces in the same order as the room trial.
- Detach obsolete rows immediately and queue them for deletion instead of freeing a button during its own signal.
- Co-op protocol is 6 rather than 5 because the trade entries now contain an additional required snapshot key; the save format and version are unchanged.
- No change to trade worth, goodwill rates, inventory rules, seasonal stock or settlement design.

## Verification

- Isolated Godot 4.8 regression: 2 passed and 6 failed on main, with Godot reporting the freed-button errors.
- After the fix and five additional checks: 13 passed, 0 failed, no script or engine errors.
- Checks include actual trade button selection, competing players, a replaced inventory slot and same-item material change, stale clicks, unchanged unrelated stock, legacy requests and same-kind quality preservation.
- JSON key and question-number checks passed.
- Targeted Godot smoke test (`smoke_settlements,smoke_coop_invite`): 155 passed, 0 failed, exit 0.
- Standalone boot test passed the HUD meter-refresh check (9 of 30 frames, within its expected range); benchmark portion still running when this report was updated.
- Initial GDScript lint CI passed; full smoke and final checks remain CI gates.
