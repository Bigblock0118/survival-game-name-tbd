# M6: building material recovery when a world write fails (2026-12-23)

First draft on branch `codex/building-recovery` (pull request PENDING), asked for by Block.
A chunk can refuse a new block state when its palette is full even after compaction; several building actions used materials regardless of the result.
Single cell and intact block placement and wall finishes now check the world change before removing their stock.
Multi-block shapes and beam runs check that all requested states fit in their chunks before taking any materials, including live micro-cell states.
Roof covering placement and dismantling check the state replacement before charging or refunding the covering; refusal leaves the building and covering data intact.
A full-palette regression fixture checks refusal of valid roof placement and dismantling and confirms that unused palette entries can still make room.
No change to recipes, building controls, balance or save format.

Focused Godot 4.8 smoke: 259 passed, 0 failed (early building, roof layers, building answers and joins, and no-free-items).
Next: full CI and review, including the Stone Age building progression playtest.
