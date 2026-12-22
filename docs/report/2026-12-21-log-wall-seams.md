# 2026-12-21: two looks for log wall seams

Branch `claude/log-wall-seams`, building Block's answer to question 1772 (b): a moss look and a daub look for the filled seams of a log wall, as for packed dry stone.

- `chinked_log_wall` became two block types: `moss_packed_log_wall` (2 sphagnum) and `clay_packed_log_wall` (1 daub), both insulation 0.7 as before.
  A save from before loads its packed log walls as moss-packed (`BlockRegistry.id_of_saved`), so no save version change.
- Textures `log_wall_moss` and `log_wall_clay` (generator `log_wall_packed_tex.py`, same logs as the bare wall) replace `log_wall_chinked`.
- Block asked for the moss to look aged ("it would lose the green color mostly once placed"), so the log wall moss is faded straw-brown and grey, and the moss-packed dry stone textures were re-made the same way (`dry_stone_packed_tex.py`).
- Previews: `previews/log-wall-seams/log_wall_seams_v2.png` (approved), `dry_stone_moss_aged_v1.png`.
- Tests: `smoke_early_building` checks each finish makes its own block, and that an old `chinked_log_wall` state loads as moss-packed.
