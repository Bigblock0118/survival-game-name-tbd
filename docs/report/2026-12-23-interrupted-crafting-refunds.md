# M6: interrupted weaving and crafting audit (2026-12-23)

First draft on branch `codex/interrupted-crafting-refunds` (pull request PENDING), asked for by Block.
A weave checked for extras when starting, but its final crossing could be committed before the authority discovered that the remaining materials had been spent.
A refusal now happens before the crossing, practice or action timer changes; replenish the materials and the same crossing can complete the piece, paying the extras exactly once.
The tests cover an interrupted mat with one crossing left, missing ingredients, unchanged progress and skill, resupply and inability to complete twice.
The audit also exercised the existing hand assembly and no-free-items checks for failed actions, retained parts and tool wear; the wear rules and intentional costs stay as they are.
Already stuck completed weaves from an older build can still be taken apart and restarted; this branch prevents new stuck weaves rather than migrating their state.

Godot 4.8 targeted smoke: 210 passed, 0 failed (hand work, cordage, crafting choices, weaving and no-free-items).
No save format or network request changes.
Next: full CI and review, then uncoached progression testing.
