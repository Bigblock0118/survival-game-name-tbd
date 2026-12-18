# Haulers: travois and sledge (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Haulers (M5 leftovers, first draft; Block: "both, one mechanic"): the pole travois and the plank sledge (models and icons from Block's hauling sled pack, `assets/models/haulers`) are placed storage whose item has `container.haul`; "Hitch up" in the open storage panel (`request_hitch`, `Haulers.toggle`) ties one to the player (`players[pid].hauling`, the entity's `hitched`), `Haulers.follow` (from `update_player_position`) drags it at `rope_m`, and `Haulers.speed_mult` (in `speed_factor`) slows you by load share and the ground under it (`ground_at`: trail, open, tall grass, rough).
  A jump of 3 m or more or deep water unhitches.
  While hauling, cordage right-clicked on a felled log lashes it on (`Haulers.lash`, the log entity kept under the hauler's `log`, at most `log_max_m`; weighed by `Haulers.log_kg` from length, radius, species density and condition; cordage on the hauler, or the open hauler panel's "Cut loose" button (`request_cut_loose`, `Haulers.cut_loose`; Kyle, question 402), cuts it loose; Block, question 151).
