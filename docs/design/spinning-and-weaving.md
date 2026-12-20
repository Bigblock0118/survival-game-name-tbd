# Spinning and weaving cloth

Question 332, Block's answers to questions 570-573; first draft.

- `Spinning`: hold right click with a `drop_spindle` (item `spindle`: `stroke_s`, `strokes`, `wear`) and the first carried fibre with a `spin` block (`per`, `material`, `condition`, `needs`: nettle stalks must be retted) is spun a turn at a time (`request_spin`; progress in `players[pid].spin_work`, not saved; walking allowed, off-hand must be free) into `thread` (role `yarn`, material nettle, willow_bast or wool; Spinning skill).
- `Looms`: the `warp_loom` is placed storage with container `rack: "loom"` (keeps spare thread).
  Thread right-clicked onto one with no cloth on it (`Looms.wants`/`warp`) is laid as a workpiece on surface `loom` (`Workpieces.surface_at`; the workpiece keeps `loom`, and thread laid anywhere else is refused, `Looms.loom_only`), and E on the loom opens the pick list for it; the cloth is woven where its workpiece lies, flat on the ground in front of the loom, like any weave (questions 781 and 1001).
  `Looms.sync` keeps the loom entity's `web` (`share`, `mat`) for `RackModels.loom`; anything that removes or advances a loom workpiece calls `Looms.on_removed`.
- Cloth garments (`cloth_tunic`, `cloth_leggings`, `cloth_cloak`), the `cloth_blanket` bedding block, the `cloth_pouch` (belt) and the `cloth_sack` (back) take their fibre as parts.
  Clothing `by_material` (`comfort_mult`, `wet_keep`, `rain_shed`) is applied by `Clothing.numbers` (warmth and `Weather.rain_shed`), cloth is never treatable, and `PlayerModel.cloth_look` colours them by fibre.
- Icons from `icons_cloth_voxel.py` with Block's other generators.
