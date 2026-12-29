# Camps as respawn points (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- A camp is a bedding piece (`Shapes.is_bedding`) with a fire pit (any `fire` entity, lit or not) within `camp_radius_m` across the ground and `camp_fire_up_m` up or down, and something that covers (`Shelters.roofed`) within `camp_roof_m` blocks above the bed or the other end of a bed-sized piece (Block chose fire, bed and cover on a card, 2026-12-20).
  Numbers in `data/survival.json` "respawn"; `HomeCamp.missing` lists what a bed still needs, and runs on co-op clients too for the crosshair box.
- Hold E on bedding (`Player._step_bed_hold`, `TakeUp.HOLD_S`) calls `GameAuthority.request_make_camp(pid, block)` → `HomeCamp.make`: in reach, all three present, then `players[pid]["camp"] = {"bed", "pos", "made_h"}`.
  A tap of E still lies down on it (`PlayerSurvival.sleep_in_bed`); on bedding the tap acts when E comes up.
  Forwarded for co-op clients (`ReplicaAuthority.FORWARDED`, a `Vector3i`).
- One camp per player: a new one replaces the old.
  The camp rides on the player dictionary, so it is saved and sent to clients with no save format change (an old save simply has no camp).
- Death (`PlayerSurvival.die`): `HomeCamp.respawn_at` wakes the player on the bed's lie point while the camp still passes, sets `players[pid]["woke_at_camp"]`, else forgets the camp, wakes them at `spawn` and says what was missing.
- The death screen says "You wake on your bed at camp" (`DeathScreen.texts` `camp`; `HomeCamp.woke_at`; on a co-op client `main._on_respawned` refreshes it, since the wake spot arrives after the death).
  The Tab screen's Shelter and camp column ends with the camp line (`HomeCamp.status_text`).
- `HomeCamp` is not `Camps`: `Camps` places the abandoned camps of world generation, which pass the same check when they have all three.
