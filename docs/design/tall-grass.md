# Tall grass (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Tall grass (asked for by Block, first draft): numbers in `data/plants.json`, rules in `TallGrass`, drawn by `TallGrassView`.
  It grows on exposed grass blocks in wide swaths with small clumps and gaps inside them (about 70% on average, Kyle, question 460; from near bare with lone tufts on single blocks to thick; `fine_m`, `fine_swing`; Block, 2026-12-18), each clump sized and placed on its block by `TallGrass.fill_at` (full-size and centred on every grass block, so neighbours meet: Kyle's choice, agreed by Block, question 461), in four clump shapes with seed heads on some full stands (Block's tall grass pack clumps rebuilt as voxel scenes, `voxel:grass.tall_grass_<kind>` named by each shape's `mesh` and drawn by `TallGrassView.voxel_mesh`, question 702, about 0.9 m tall) and is not an entity: only pulled stands are saved, in the authority's `grass` state.
  E on the grass block pulls it by hand into fresh cut grass (a held flake or knife cuts it for more, `cut`; Block, Q22); a pulled stand grows back over game time, slower each time it is pulled early, and dies back to dirt after too many (`overuse`, the grass state's `strain`; Block, Q21).
  Grass is thinner under generated tree crowns and thicker by water (`TallGrass.site_density`; Block, Q24).
  Cut grass makes grass twine (cordage with a grass part) and tinder bundles.
- Tall grass where something lies is drawn pressed flat (asked for by Block, 2026-12-19: things dropped in the grass couldn't be seen; decided by Block, question 951): `TallGrassView` draws a stand with an item on its block at `GroundLook.GRASS_FLAT` (18%) of its height, and it stands back up when the item is picked up.
  Each drawn column keeps a hash of the ids of the items in it, compared every `EDIT_CHECK_SECONDS`; a change redraws the column without scanning it again.
- A wild plant's block grows no tall grass (asked for by Kyle, 2026-12-20: plants came up inside the grass clumps, which grow on about 70% of grass blocks), nor does the block of a thing set up on the ground (`TallGrass.CLEARS`: a lit or laid fire but not a wild one, storage, racks, traps, woodpiles, mortars, compost bins, hives, hot-stone pits, workpieces).
  `TallGrass.cleared_at` says one stands on the block, so `at_block` finds no stand there to pull, and `TallGrassView` leaves the stand out; the column's item hash also covers these, so a plant that spreads in, or a thing set up or taken away, redraws the column.
  The grass comes back when it is gone.
- Placing on tall grass is refused until it is pulled or cut (decided by Kyle, 2026-12-20): `PlaceUses.route` asks `TallGrass.placing_blocked`, which refuses a fire's tinder, a trap, a placeable store, a rack, a woodpile, a mortar, a compost bin, a hive, a hot-stone pit liner or a building piece (`Shapes`) where the ground under it carries a stand grown past `min_growth`.
  Items set down still press it flat (below); placed blocks and cells cover the grass block, which ends its stand.
  Fire spread and lightning still read the grass from the block alone (`stand_y`).
- Detail levels (the performance patch, asked for by Kyle, 2026-12-20: the clumps within 46 m were about 15 million triangles, two thirds of what the graphics card drew).
  A voxel clump is 1,800 to 5,100 triangles of 3 cm cubes; further off it is drawn as a lighter copy built from the same cells (`TallGrassView.voxel_mesh_coarse`): cubes twice the size from 11 to 13 m (460 to 750 triangles), four times from 23 to 26 m (about 200), each cube the mean colour of its cells and flat runs of faces drawn as one quad (`LOD_CUBES`, `LOD_NEAR_M`, `LOD_FAR_M`).
  Each chunk column has a MultiMesh per clump shape and level, all given the same clumps as one buffer; the shader draws a clump at one level by its own distance (moved up to `LOD_JITTER_M`, 2 m, either way) and hands over through `fade_dither.gdshaderinc`'s ramps, so between two levels every pixel is drawn once and no ring shows.
  What saves the work: a level no clump of a column can be drawn at is hidden whole, each frame from the camera's distance to the column (`_show_levels`, `column_reach`, `levels_between`).
  A clump shape that isn't a voxel scene has no lighter copies and is drawn as before.
  Open: the distances (question 1120).
- Grass comes in smoothly at the edge (asked for by Block, 2026-12-19: it popped in a 16 m square at a time).
  `TallGrassView` draws every chunk column with a point within `DRAW_M` (46 m: every column the fade can show, 34 to 41 of them where 37 were drawn before) of the player (`columns_within`), so the grass reaches the same distance all round, and keeps a drawn column until all of it is past `KEEP_M` (54 m).
  The shader (`grass_sway.gdshaderinc`) brings each clump in between `FADE_FROM_M` and `FADE_TO_M` of the camera (34 to 46 m, the material's `grass_fade`): the clump rises out of the ground and fills in by an ordered dither, each clump at its own distance within the band, so the edge is a ragged scatter of clumps and not a line.
  A column found late (a new game, a respawn, running fast) comes in over `APPEAR_SECONDS` (0.6 s) the same way, through the shader's per-node `appear`.
  Open: the distances (question 890).
