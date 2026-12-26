# Cordage, twine, rope and the spinning wheel

Block's request of 2026-12-21 ("spinning wheel, and more advanced cordage and string") and his answers to questions 1490 to 1493; first draft.
The spindle, thread and loom are in [spinning and weaving](spinning-and-weaving.md).

## Twisting cord by hand (question 1493)

- Every hand cord recipe is a weave recipe with `"twist": true` (`Twisting.is_twist`): `cordage` (nettle), `flax_cord`, `milkweed_cord`, `elm_bast_cord`, `bast_cord` (willow), `sinew_cord`, `grass_twine`, `twine` (from thread) and `rope` / `elm_bast_rope`.
- Each row of the recipe's `weave` is a strand (a ply) and each cell a turn: `X` is a twist (left click), `O` a wrap over the next strand (right click).
  A click in the wrong order is a mistake that costs quality, as in weaving (`max_mistakes`, `mistake_penalty` in the craft settings), and too many unpick the cord.
- They use the Spinning skill (`"skill": "spin"`, read by `Skills.kind_of`), not Weaving.
- It is worked by the weave code (`Workpieces.weave`, `request_craft_weave`, `CraftInWorld.weave_target`); only the words (`Twisting.words`: twist, wrap, turn, strand) and the model differ.
- `TwistModels` draws the strands lying side by side on the ground: loose wisps where nothing is twisted yet, a rod with a slanted band for a twist or a wrap, a tuck toward the next strand for a wrap, and red for a wrong turn; `HandWorkModels.weave_mesh` hands twist recipes to it.

## Strength (question 1491)

- An item's `cord` block in `data/items.json` gives its `plies` and `holds_kg`, while `cordage.ref_tensile` in `data/survival.json` gives the reference tensile (`Cords.ref_tensile()`); `fine` marks twine, `lash_log_mult` rope.
- `Cords.holds_kg(stack)` = `holds_kg` × fibre tensile / `cordage.ref_tensile` × (0.5 + quality / 100), shown on the item's details (`Cords.describe`, through `Units.mass`).
- `cordage` (2 plies, 30 kg) stays the general binding every recipe takes.
- `twine` (twine, 2 threads, 40 kg) makes snares, fishing nets, gorge lines and bowstrings (`snare_twine`, `fishing_net_twine`, `gorge_line_twine`, `bowstring_twine`).
  A snare, net or line tied from twine keeps `plies: 2` on its stack (the recipe's `state`, merged by `Crafting.output_stack`).
- `rope` (rope, 3 cords or 8 elm inner bark strips, 120 kg) lashes logs half as long again onto a pole drag sled or sledge (`lash_log_mult` 1.5, `Haulers`); the lashing keeps the rope stack (`lg["rope"]`) and gives it back when untied.
- A snare's cord snaps on a catch at `Traps.break_chance` × `Cords.break_mult` (half as often for each ply past one).

## Fibres (question 1492)

- New materials `flax` (tensile 82), `milkweed` (88) and `elm_bast` (78).
- Wild flax (meadows) and milkweed are generated plants (`data/plants.json`, `place_salt` 9900 and 10000) with voxel models for five stages (`tools/plants/plants_voxel.py`).
  They give `flax_stalks` and `milkweed_stalks` fresh; left on the ground they ret, and then they spin (2 a thread) or twist into cord; a dormant stand gives stalks already retted.
- Stripping an elm (the bark strip, `Gathering`) gives fresh `elm_bast` strips, which ret and twist into cord and rope but don't spin.
  A linden gives `linden_bast` the same way, a stronger fibre (tensile 86; `linden_bast_cord`, `linden_bast_rope`; `docs/design/wildwood.md`).

## The spinning wheel (question 1490)

- `spinning_wheel` ("Spinning wheel") is a steps recipe from planks: the first step is hewn with a metal edge (`"edge": "metal"`, a copper adze or axe, the same gate as the mills), then carved, framed with poles and given a cordage drive band.
- Set down, it is placed storage with `rack: "wheel"` (4 slots): fibre right-clicked on goes on the distaff, thread stays by it.
- Hold right click on it with an empty hand to turn it (`request_wheel_spin`, `SpinningWheels.turn`; within `reach_m` + 0.75 of the eye, a turn each `stroke_s`).
  Fibre on the distaff comes first, then carried fibre, then two threads (on the wheel or carried) to ply into twine.
  A thread takes `strokes` (4) turns, fewer than a drop spindle, and is better (`q_mult` 1.08); twine takes `ply_strokes` (3).
  Progress is in `players[pid].wheel_work` (saved with the player, like `spin_work`); the entity's `turns` counts turns so every player sees it go round.
- `SpinningWheelModel` draws it (`RackModels.build` for rack `wheel`): a voxel bench, legs, wheel post, spindle head and drive band, with the spoked wheel on a `Pivot` turned by `turns` and eased over each turn, the fibre bundle on the distaff and thread balls.
- In co-op `request_wheel_spin` is forwarded (`ReplicaAuthority.FORWARDED`, `NetSession` actions; remote players play the gather motion).

## Art

- Icons and ground models: `tools/items/cordage_art.py` (needs Block's `pottery_icons_voxel.py`); the wheel's ground model is its icon at the wheel's size, 1 by 2 ground spots.
- Plant models and far sprites: `tools/plants/plants_voxel.py`, `tools/plants/far_sprites.py`.
