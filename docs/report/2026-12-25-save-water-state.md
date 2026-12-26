# Water and dam work kept through save and load (2026-12-25)

Asked for by Block, 2026-12-25 ("yes" to fixing the save bug Grok found in its review, vault task T-0165), knowing older worlds won't load.

- The columns waiting to be looked at for a new dam (`dam_checks`) are saved with the world and read back with the same strict column parse as the pools (`Dams.checks_to_save`, `checks_from_save`).
- Edited blocks whose water hadn't been looked at yet (the waiting queue and the world's edit log) are saved as they are (`WaterFlow.pending_to_save`, `pending_from_save`), so a dam closed or a trench dug just before a save fills and pools after the load instead of being forgotten. Saving only reads: an earlier draft looked at them during the save, which changed the world's state while saving and broke a water check in shard 1.
- A load (F9 too) drops what the world before it was still doing: the edits it had waiting (replaced by the saved ones), the beaver ponds being filled by that world's pool ids (`dam_settling`), and the last lightning minute; and it gives back the water of every pool standing before it (`Dams.clear_pools`), so a pool made after the save leaves no water surface or spill behind.
- The hour lightning last started a fire is saved (`Lightning.to_save`), so a load doesn't let a second strike fire that hour.
- The comments on drop spindle and great wheel progress said it was never saved; it is saved with the player, and the comments and design files now say so.
- Not changed: the F6 weather hold and god mode stay unsaved, as built.
- Save version: main's next number, because the authority's save gains `flow_pending`, `dam_checks` and `lightning`.
- Checks: `tests/smoke_save_water_state.gd` (step `smoke_save_water_state`).
