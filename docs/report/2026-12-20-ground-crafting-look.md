# Ground crafting models and sizes (2026-12-20)

Block's playtest: "When doing ground crafting recipes, many models are missing like hides, scraped hides, chert changes drastically from world model to crafting, knapping and carving are too small."

What was wrong:

- Every stock item has a ground model (voxel boxes, a voxel stand-in or a pack model), but a workpiece laid down to work on ignored it and drew a placeholder shape by the item's `look.shape`.
  A hide's shape is "flake", so a 1.5 m hide being scraped showed as a 7 cm tile; tools being re-edged, cast heads, bark, clay and the rest showed boxes, rods and cones.
  The clay still to use beside a coil pot was a placeholder cone too.
- A knapping piece was one smooth lens-shaped mesh tinted with the stone's flat colour over the stone detail texture, so a cream-and-grey voxel chert stone became a flat purple-grey pancake when you chose what to make.
- Every pattern grid was squeezed into 42 cm on its longer side, so a stick being carved was 42 cm long with 3.5 cm cells, and knapping cells were 5 cm.

What changed:

- Steps and repair workpieces, and any stock before its recipe is chosen, are drawn as the stock lies on the ground: the same model, ground size and lie as the item (`EntityViews._stock_model`), and are as big to aim at (`WorkpieceModels.aabb`: a hide is over a metre across).
- Knapping and carving pieces are built of cubes in the voxel items' style (`WorkpieceModels.mesh`, one shared material per cube size).
  A knapping piece takes its stone's palettes, the ones its ground model was drawn from (`knap` in each stone's `by_material` entry of `chert_nodule` in `data/items.json`): pale rind where untouched, the stone inside around every struck cell, now and then a fresh scar; obsidian and vein quartz, which lie as lumps of their own stone, show their own colours throughout.
  Wood shows its species' bark, fresh pale wood where carved, and a split face on a billet or stave.
  Flakes and shavings are small cubes in the same mesh.
- Cells are a fixed size: 7 cm for stone, 6 cm for wood (the knapping blank 56 cm across, a stick 72 cm long, a billet 48 by 60 cm, a bow stave 96 cm).
  The piece stands up to 15 cm thick, so aiming now picks the first cell column the look ray meets instead of a cell on a flat plane; the aimed-cell box and the outline sit on the cubes.
- Cost: a rebuild after a strike is about 2 to 4 ms (it was about 1 ms); aiming is about 20 µs a frame (the cell heights are kept for the last few pieces).

Tests: `tests/smoke_craft_look.gd` checks the larger sizes, the shared material, the stone palettes against each stone's ground model, the pale cortex, split stock, aiming at a cell's top and past a taller cell, and a hide's aiming box; `tests/smoke_craft_world.gd` checks the outline against the new size.

Previews: `/mnt/project-files/previews/ground-crafting/` (before and after, the stone on the ground beside the same stone being worked).

Open: questions 1180 to 1182 (`docs/questions/q1180-ground-crafting-look.md`).
