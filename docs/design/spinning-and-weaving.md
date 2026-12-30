# Spinning and weaving cloth

Question 332, Block's answers to questions 570-573; first draft.

- `Spinning`: hold right click with a `drop_spindle` (item `spindle`: `stroke_s`, `strokes`, `wear`) and the first carried fibre with a `spin` block (`per`, `material`, `condition`, `needs`: nettle stalks must be retted) is spun a turn at a time (`request_spin`; progress in `players[pid].spin_work`, saved with the player, so a half-spun thread carries on after a load; walking allowed, off-hand must be free) into `thread` (role `yarn`, material nettle, willow_bast or wool; Spinning skill).
- `Looms`: the `warp_loom` is placed storage with container `rack: "loom"` (keeps spare thread).
  Thread right-clicked onto one with no cloth on it (`Looms.wants`/`warp`) is laid as a workpiece on surface `loom` (`Workpieces.surface_at`; the workpiece keeps `loom`, and since thread also twists into twine anywhere, the loom asks `Looms.woven_on_loom`, any recipe for it with a `loom` surface; `Looms.loom_only` still says whether the loom is its only recipe), and E on the loom opens the pick list for it; the cloth is woven on the loom's own upright web, aimed on its face from the loom's front (asked for by Block, 2026-12-21, question 1001; before that it lay flat on the ground in front of the loom, questions 781 and 1000).
  The workpiece keeps the loom's facing (`loom_yaw`, set in `Looms.spot` and `Workpieces.place`); `HandWorkModels.web_frame` stands its mat on the warp plane (leaning back with the uprights, rows running down from the beam, `LOOM_WEB_TOP` to `LOOM_WEB_BOTTOM`, cell size fitted to the web), and aiming, the row marks, the crossing box and the mesh all go through that frame, so a flat mat and the web share the code; its aiming box stands 6 cm proud of the loom's across the cloth so the cloth is picked, not the frame.
  Cloth warped before this (no `loom_yaw`) stays a flat mat.
  `Looms.sync` keeps the loom entity's `web` (`share`, `mat`, `up`) for `RackModels.loom`, which draws no cloth of its own when `up` is set; anything that removes or advances a loom workpiece calls `Looms.on_removed`.
- Letting go for a moment at the mark on the bar makes the thread even; without it the thread is a little weaker (`SpinRhythm`, [work stations by hand](stations-by-hand.md)).
- The spinning wheel (`SpinningWheels`, hand-turned, after copper tools) spins thread faster and better than the spindle and plies two threads into twine; flax and milkweed stalks spin too (2 a thread).
  See [cordage, twine, rope and the spinning wheel](cordage.md).
- The iron-age treadle spinning wheel (`treadle_wheel`, `rack: "treadle_wheel"`, Block's answer 1562 (a), pull request 1318, carrying 1178) reuses `SpinningWheels` and `Spinning` with no second spinning system.
  It adds `iron_flyer` (forged hot from 1 wrought iron bar via `forge_iron_flyer`, refusing copper and bronze) and builds a compact Saxony-style voxel wheel (`SpinningWheelModel.build_treadle`) with a turning spoked flywheel (`Pivot`) and rocking foot treadle (`Treadle`), spinning the same fibres faster and finer (`stroke_s` 0.30, `strokes` 3, `ply_strokes` 2, `q_mult` 1.15).
  Target box lines under the crosshair live in `StorageHints.fill` and `StorageHints.rmb_put`.
- Cloth garments (`cloth_tunic`, `cloth_leggings`, `cloth_cloak`), the `cloth_blanket` bedding block, the `cloth_pouch` (belt) and the `cloth_sack` (back) take their fibre as parts.
  Clothing `by_material` (`comfort_mult`, `wet_keep`, `rain_shed`) is applied by `Clothing.numbers` (warmth and `Weather.rain_shed`), cloth is never treatable, and `PlayerModel.cloth_look` colours them by fibre.
- Hold right click to see the fraction of the current thread or twine on the shared progress bar. Changing slots or looking away from the wheel hides its progress.
- Taking up a loom returns the warp thread when the frame fits. The rack returns spare thread through normal storage pickup. Weaving takes the remaining thread only at completion.
- Icons from `icons_cloth_voxel.py` with Block's other generators.
