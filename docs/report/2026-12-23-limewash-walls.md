# Limewashing cob and packed dry stone (Block, question 2036)

First draft in [PR #606](https://github.com/Bigblock0118/survival-game-name-tbd/pull/606) on branch `codex/limewash-walls`, extending the existing building and clean-room system.
Right-click one brushful of limewash onto an aimed cob or clay-packed dry stone cell, including all six existing stone types.
The white finish reuses the existing approved limewash texture and leaves strength, insulation, roof support and material recovery unchanged.
Roof placement and support checks accept fully occupied mixed wall blocks, so coating just one cell cannot invalidate a previously complete cob or dry stone wall; incomplete cell walls remain ineligible.
Cell finishing now consumes the brushful or packing material only after a successful world edit, and the right-click hint names the limewash action rather than packing joints.
`LimeWash.face_share` counts the visible washed half-metre squares of mixed cell walls from the room side, so coating the opposite side behind an unwashed wall does not count toward the clean-room effect.
The existing storage and raider multipliers and balance numbers stay as Block approved.
The field guide tells the player how to limewash the new surfaces.
Seven named block states are saved by name in the existing chunk palette; no generated terrain or save format changes.
Tests extend `smoke_lime` with each new type, reach and repeat refusals, original rubble recovery, texture, roof support, named palette round-trip, and a mixed cob/stone room.
Validation on Godot 4.8 stable: final focused smoke (`smoke_guide`, `smoke_wall_blocks`, `smoke_kiln`, `smoke_lime`, `smoke_gen_fingerprint`) passed 294 checks with zero failures, including 13 additional mixed-wall support checks.
Generation matched the existing save-version 63 golden without regenerating it.
The boot test before the final roof support refinement passed with zero failed checks and zero script errors; JSON data keys and question-number checks passed.
GitHub lint passed on the implementation commit; full CI and independent review remain pending.
Next: review and later playtest for balance.
