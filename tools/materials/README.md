# Block faces made in Material Maker

Block picked [Material Maker](https://github.com/RodZill4/material-maker) 1.8 for every block face (2026-12-28, question 115401).
Each face has its own graph here, and the graph is the source: change it in Material Maker, export it, pack it.
A comment box in each graph says what its main nodes do.

1. Open a `.ptex` file in Material Maker and change it.
   The colour of a face is the `colorize` node near the end, and the height goes to the material's depth input.
2. Export it with the target `Godot/Godot 4 Standard` into any folder.
   Without a screen, or to export many at once, `export.gd` does it through Material Maker's source (its header says how).
3. From the repository root, put the exports into the game: `python3 -I tools/materials/pack.py EXPORT_DIR assets/textures/blocks NAME...`

`pack.py` scales each face to 64 pixels and puts the height in the alpha channel.
Over the made faces (its `WORN` list and the dry stone walls) it also lays the "used" wear of `wear.py`: dirt in the joints, stains, specks, runs and rubbed spots (Block, 2026-12-29).
The graphs draw those faces clean, so a change of wear is one edit there and a repack.
It packs `joint_clay` and `joint_moss` between the stones of each dry stone wall, and lays `dirt_1` under the grass, forest floor, heath, trail and packed earth sides.
A wall needs its own export and both joints in the same folder.

Faces the game turns and mirrors per block (dirt, subsoil, gravel, granite, limestone top) keep their outer 2 pixels plain; the window masks in their graphs do that.
`bricks_uneven3` lays the wall courses because `skewed_uneven_bricks` leaves a join at the left and right edges of the face.

The ground faces and the path drawings come out of the same packer; a path's `_diag` graph is its drawing for a path running diagonally, so change both together.
Don't run the older scripts in `tools/ground/` over a face drawn here: they would paint over it.
The sinter block's sides have no graph: the packer lays a lip of the sinter crust over dirt for them.
The framed walls have no graphs either: after changing the daub, the plank block top or the beam side, run `python3 tools/items/timber_frame_art.py --faces`, then `python3 tools/items/wood_frame_art.py` to recolour them for each wood.

After changing a plank, log or rough log block face, run `python3 tools/items/wood_block_art.py`, which makes the grey `wood_*` pictures that each wood tints.
After changing the limestone side, run `python3 tools/caves/speleothem_texture.py assets/textures/blocks/limestone_side.png assets/textures/blocks/speleothem.png`.
