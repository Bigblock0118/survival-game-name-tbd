# M6 animation transitions (Block, 2026-12-23)

First draft on `codex/m6-animation-transitions`; not on main.
The approved voxel texture tiles, proportions, authored clip keys, gameplay timing, and network actions are unchanged.
First-person interrupted pivot and arm poses blend from their displayed transform into the next clip; arms ease to the actual held grip at each endpoint.
The hands use the same material shader as the player body and rebuild without losing their pose when skin or mitts change.
Third-person overlapping actions blend from the displayed rest-relative pose, and clothing or character appearance rebuilds retain joint pose, action phase, stance, facing, and emote.
The blend is render-only, up to 0.12 seconds or 20% of a motion, whichever is shorter.

Tests: Godot 4.8 `--only=smoke_motions,smoke_motion_pack,smoke_character_look`: 149 passed, 0 failed (one ObjectDB instance warning at shutdown; no smoke check failed).
New checks cover interruption at its first frame, grip and skin continuity, actual body material, body rebuild and new scale.
Full smoke shards and boot/walk gate still need to be green before merge.
Next: real first-person/third-person visual review in co-op while alternating tools, gathering, crafting, placing, and changing clothing/appearance; verify no hand or body pops.
