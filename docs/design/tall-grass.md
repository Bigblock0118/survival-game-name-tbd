# Tall grass (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Tall grass (asked for by Block, first draft): numbers in `data/plants.json`, rules in `TallGrass`, drawn by `TallGrassView`.
  It grows on exposed grass blocks in wide swaths with small clumps and gaps inside them (about 70% on average, Kyle, question 460; from near bare with lone tufts on single blocks to thick; `fine_m`, `fine_swing`; Block, 2026-12-18), each stand filling its block (`TallGrass.fill_at`: full-size and centred on every grass block, so neighbours meet: Kyle's choice, agreed by Block, question 461; since 2026-12-20 a stand is drawn as scattered tufts over that block, below, which needs Kyle too: question 1193), in four clump shapes with seed heads on some full stands (Block's tall grass pack clumps rebuilt as voxel scenes, `voxel:grass.tall_grass_<kind>` named by each shape's `mesh`, question 702, about 0.9 m tall) and is not an entity: only pulled stands are saved, in the authority's `grass` state.
  E on the grass block pulls it by hand into fresh cut grass (a held flake or knife cuts it for more, `cut`; Block, Q22; a sickle cuts it and the stands on either side in one stroke, `Reaping`, question 2040); a pulled stand grows back over game time, slower each time it is pulled early, and dies back to dirt after too many (`overuse`, the grass state's `strain`; Block, Q21).
  Grass is thinner under generated tree crowns and thicker by water (`TallGrass.site_density`; Block, Q24).
  Cut grass makes grass twine (cordage with a grass part) and tinder bundles.
- A stand is drawn as a few scattered tufts, not one clump (asked for by Block, 2026-12-20: "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted", then "the placement is too uniform", then "We need some more sparse areas, as well as another transition from one block to the next"; and its effect on graphics kept minimal).
  One clump in the middle of every block read as one plant per square, a grid, however the clump itself was shaped.
  `GrassTufts.pieces` cuts each voxel clump into its model's `tufts` pieces (2 or 3; equal shares of its cells by direction, each fanned round by quarter turns and drawn in so it reads as a small clump, a blade the cut left hanging given a stem or dropped), and `TallGrassView` draws a stand as 1 to `most` (3) of them.
  The tufts stand on a scatter of spots that ignores the block grid (`GrassTufts.scatter`: a 13 m tile that wraps, 3 spots a block, each set where it is furthest from the spots already on its block and the eight round it, so a block's first spot is already an even scatter and no two tufts crowd across a block edge), each turned any way, with its own height, width and lean.
  A tuft's foot stays on its own block (`edge_m`), so pulling a block's stand takes exactly the tufts on it; its blades may lean over the next block where that is open ground, and keep `wall_m` back from a side that isn't (`TallGrassView.open_beside`, which never fills a column).
  How full a stand is drawn is `TallGrass.thick_at`: one short, narrow tuft where few blocks carry a stand, three tall ones where most do (`thick_share`, `count_curve`, `thin_height`, `thin_width`), and thin even in thick swaths inside sparse stretches about 12 m across over about 30% of the land (`sparse_m`, `sparse_share`, `sparse_keep`), eased in over a few blocks (`sparse_soft`).
  So grass steps down from tall and thick through short and thin to bare ground, and the look carries across block borders; heights also swing in patches 9 m wide and per tuft (`TallGrass.height_at`, `height_jitter`).
  On a full seeding stand every second tuft is a seeded one (`seeded_every`), hidden while the stand grows back.
  Seed heads are purple-brown with feathery side sprays, not straw gold (Block, question 1151, 2026-12-21), so ripe wild grain is the only gold in a meadow; the distant tufts' tint follows from the cells.
  Which blocks carry a stand, what a pull gives and how it regrows are unchanged: only the drawing changed.
  Cost, measured at six spots of the test world against the whole clumps before: 15% fewer draw calls and 16% fewer triangles drawn, lower at every spot.
  Tussock and short turf are one clump at two heights and now share one MultiMesh; each chunk column draws a shape as one of the tufts its clump was cut into; the furthest detail level draws only a stand's first `far_most` (2) tufts.
  The scan lays every tuft out once into one buffer per clump shape; a redraw (a stand pulled, growing back, pressed flat or cleared) copies a buffer only when a stand in it changed and rewrites just that stand's tufts.
  Open: questions 1270 to 1273, and 1193 for Kyle (the tufts stand off the block's middle).
- Tall grass where something lies is drawn pressed flat (asked for by Block, 2026-12-19: things dropped in the grass couldn't be seen; decided by Block, question 951): `TallGrassView` draws a stand with an item on its block at `GroundLook.GRASS_FLAT` (18%) of its height, and it stands back up when the item is picked up.
  Each drawn column keeps a hash of the ids of the items in it, compared every `EDIT_CHECK_SECONDS`; a change redraws the column without scanning it again.
- A wild plant's block grows no tall grass (asked for by Kyle, 2026-12-20: plants came up inside the grass clumps, which grow on about 70% of grass blocks), nor does the block of a thing set up on the ground (`TallGrass.CLEARS`: a lit or laid fire but not a wild one, storage, racks, traps, woodpiles, mortars, compost bins, hives, hot-stone pits, workpieces).
  `TallGrass.cleared_at` says one stands on the block, so `at_block` finds no stand there to pull, and `TallGrassView` leaves the stand out; the column's item hash also covers these, so a plant that spreads in, or a thing set up or taken away, redraws the column.
  The grass comes back when it is gone.
- Placing on tall grass is refused until it is pulled or cut (decided by Kyle, 2026-12-20): `PlaceUses.route` asks `TallGrass.placing_blocked`, which refuses a fire's tinder, a trap, a placeable store, a rack, a woodpile, a mortar, a compost bin, a hive, a hot-stone pit liner or a building piece (`Shapes`) where the ground under it carries a stand grown past `min_growth`.
  Items set down still press it flat (below); placed blocks and cells cover the grass block, which ends its stand.
  Fire spread and lightning still read the grass from the block alone (`stand_y`).
- Detail levels (the performance patch, asked for by Kyle, 2026-12-20: the clumps within 46 m were about 15 million triangles, two thirds of what the graphics card drew).
  A voxel clump is 1,800 to 5,100 triangles of 3 cm cubes (a tuft cut from one 860 to 2,200); further off it is drawn as a lighter copy built from the same cells (`TallGrassView.cells_mesh_coarse`): cubes twice the size from 11 to 13 m (460 to 750 triangles a clump, 240 to 290 a tuft), four times from 23 to 26 m (about 200 a clump, 90 to 130 a tuft), each cube the mean colour of its cells and flat runs of faces drawn as one quad (`LOD_CUBES`, `LOD_NEAR_M`, `LOD_FAR_M`); from 30 to 34 m a whole stand is one distant tuft (`LOD_DISTANT_M`, below).
  The Graphics option "Full grass detail to" (6 or 12 m; Low 6, Medium and High 12; Block, question 1711, 2026-12-21) moves the first two hand-overs nearer at 6 m: half-size cubes from 5 to 7 m and quarter-size from 11.5 to 13 m (`LOD_LIGHT_NEAR_M`, `LOD_LIGHT_FAR_M`), the distant tufts where they were; on Low it cut the grass triangles of a view by 33 to 39 %, and only the grass at the player's feet is drawn whole.
  Code reads the bands in use through `TallGrassView.lod_bands` (Engine metadata, set by `set_detail` when the option changes), never the `LOD_NEAR_M` and `LOD_FAR_M` constants.
  Each chunk column near the player has a MultiMesh per clump shape and level, all given the same tufts as one buffer (the furthest level a shorter one: a stand's first tufts); the shader draws a clump at one level by its own distance (moved up to `LOD_JITTER_M`, 2 m, either way) and hands over through `fade_dither.gdshaderinc`'s ramps, so between two levels every pixel is drawn once and no ring shows.
  What saves the work: a level no clump of a column can be drawn at is hidden whole, each frame from the camera's distance to the column (`_show_levels`, `column_reach`, `levels_between`).
  Since 2026-12-21 a level is also sent only the part of its column it can draw ("Sending less to the graphics card", below).
  A clump shape that isn't a voxel scene has no lighter copies and is drawn as before.
  Open: the distances (question 1120).
- Grass far off (asked for by Block, 2026-12-20: "Can we render distant grass more without hurting fps").
  Grass is drawn out to 92 m (`DRAW_M`), twice the 46 m it reached, for fewer draw calls than it took at 46 m and fewer triangles than the whole clumps took before the tufts.
  Past `LOD_DISTANT_M` (30 to 34 m) a stand is one distant tuft (`TallGrassView.make_distant_mesh`): three square blades leaning apart, 24 triangles, one mesh for every clump shape, sized to the stand (as tall as its first tuft, wider for each tuft more, `DISTANT_FILL`) and coloured as its clump (`shape_tints`: the lightest cells of the clump's upper part, so a seeding stand stays straw yellow from far off), on its first tuft's spot.
  The distant tufts of 3 by 3 chunk columns share one MultiMesh (a 48 m tile, `DISTANT_TILE`, `_flush_tiles`; 2 by 2 until the 128 m reach, below), so the far grass of about 130 columns is about 21 draw calls.
  Only a column with a point within `NEAR_M` (40 m) has its tufts laid out and its own nodes (kept until `NEAR_KEEP_M`, 48 m); a column further off is scanned for its stands alone, a row at a time (`TallGrass.row_stands` over `VoxelWorld.surface_row`, which a smoke check holds to `stand_y`, `local_density` and `site_density` block by block), and laid out from the stands the scan kept when the player comes near.
  Until a column's tufts are laid out its distant tufts are drawn at every distance (colour alpha 0 on the instance; 1 once they hand over to the laid-out ones), so there is never a gap; a new tile waits for all its columns in reach and comes in as one over `APPEAR_SECONDS`.
  A far column whose ground no one has made yet is not scanned (reading it would make it on the main thread): it waits until the world has it, except within 46 m, where the ground is always there.
  The reach follows the view distance (`reach_for`: 16 m inside it, never under `MIN_REACH_M`, 24 m, since Low draws grass to 24 m; ground within `SURE_GROUND_M`, 46 m, is always made, so it is read without waiting), so a short view distance draws no grass past the ground.
  The frame step does less than before while standing (26 against 90 microseconds here): the columns to draw are found again only when the player has moved 1 m, the levels shown only when the camera has moved 0.5 m, and columns are looked at for changes a few a frame in turn (a near one every 0.5 s, a far one every 3 s).
  The Grass distance option (Graphics; decided by Block, 2026-12-21, question 1274) pulls the reach in to 70 or 46 m for a weaker card, or pushes it out to 128 m (added by Kyle, 2026-12-21; below) (`GameSettings` `grass_m`; `reach_for(view, grass)` takes the smaller of the two; `wanted_reach`): the columns past it are let go and the shader's edge moves with it.
  It is the player's own setting, so in co-op each player draws grass to their own distance.
  The High and Medium presets use 92 m and Low 24 m (Block, question 1611, 2026-12-21: about three quarters of Low's grass triangles go and the grass near the player looks the same), and the F10 settings sweep tries 70, 46 and 24 m.
  The option also has an Off step: `reach_for` gives 0, no column is wanted and every drawn one is let go.
  The tufts thin out over the last `fade_band(reach)` metres of the reach, `FADE_BAND_M` (16 m) from 40 m up and 0.4 of the reach below that, so Low's 24 m isn't thinned from 8 m out.
  Open: the hand-over distance (question 1275).
- Thinner far grass and a 128 m reach (asked for by Kyle, 2026-12-21: "what are things we can do to make the grass load farther but not tank performance"; he picked no shadows on far grass, a dithered edge, small see-through edges and thinning with distance).
  The first three were already so: no tall grass casts a shadow, the edge comes in by a dither (below), and grass is solid cubes and flat-coloured blades with no see-through texture.
  Thinning is new: past `THIN_M.x` (40 m) fewer and fewer of the distant tufts are drawn, down to `THIN_KEEP` (a quarter) at `THIN_M.y` (128 m), and the ones kept are drawn wider (by the share kept to the power `THIN_WIDEN`), so a far meadow looks as full.
  Each stand has a thinning number from its own block (`TallGrassView.thin_number`), carried in its distant tuft's colour alpha; the shader (`grass_thin` in `grass_sway.gdshaderinc`) draws a stand where the share kept at its distance is above its number, and shrinks it away over `THIN_SOFT` of the share, so stands go one by one as the camera backs off and none pops.
  A tile keeps its tufts in `THIN_STEPS` (16) runs by thinning number, lowest first (`_thin_sorted`, kept with each column until it is drawn again), and its MultiMesh is told to draw only the first of them that its nearest point can show (`tile_sent`, `visible_instance_count`, set in `_show_levels`), so the tufts the shader would fold away are never sent.
  The Grass distance option gained 128 m (`MAX_DRAW_M`); 92 m stays the default and the High preset's value, so nothing changes for a player who doesn't choose it.
  Tiles grew from 2 by 2 to 3 by 3 columns so the further reach costs no more draw calls.
  Measured at six spots on High (headless count of what is sent, all round the player): at 92 m, 1,212 grass draw calls where there were 1,321 and 24.7 million triangles where there were 24.9; at 128 m, 1,290 draw calls and 25.9 million triangles, so 39% more reach for 2% fewer draw calls and 4% more triangles than 92 m cost before.
  Not measured on a real graphics card yet: Kyle's F10 run at 92 m and 128 m is owed.
  Open: the numbers and whether High should use 128 m (questions 1630 to 1632).
- Grass distance out to 256 m for fast cards (asked for by Kyle, 2026-12-22: "for higher end cards we should make the grass spawn out farther").
  The Grass distance option gained 160, 192 and 256 m (`MAX_DRAW_M` is 256 m); 92 m stays the default and the High preset's value, and no preset uses the new choices.
  Past `THIN_M.y` (128 m) the distant tufts keep the `THIN_KEEP` share, so each step out adds a ring of tufts at a quarter of the stands.
  The reach still stays `VIEW_MARGIN_M` inside the view distance (`reach_for`), so 192 m needs a 208 m view and 256 m a 272 m view; on Medium's 160 m view every choice past 128 m gives 144 m.
  Measured headless at three spots on High (distant and detail-level MultiMeshes shown, their sent tufts times triangles, all round the player):

  | Grass distance | Draw calls | Tufts sent | Triangles | Columns drawn |
  |---|---|---|---|---|
  | 92 m | 194 | 26,300 | 3.11 M | 140 |
  | 128 m | 205 | 34,200 | 3.33 M | 240 |
  | 160 m | 221 | 40,000 | 3.46 M | 360 |
  | 192 m | 241 | 45,400 | 3.60 M | 507 |
  | 256 m | 285 | 58,400 | 3.92 M | 877 |

  The near grass is most of the triangles, so 256 m costs 26% more grass triangles and 47% more grass draw calls than 92 m, and about 90 MB more main memory for the columns kept.
  Walking (the walk test on High, 4-core CI machine), the grass step took 2.0 ms a frame on average at 256 m against 1.3 ms at 92 m, its worst frame 15 ms against 7, and the test passed: going over every drawn column when the camera moves grows with the columns.
  Not measured on a real graphics card yet (question 1634).
- Sending less to the graphics card (asked for by Block, 2026-12-21: grass was the biggest triangle load in the census).
  Measured at six spots on a 160 m view: 1.25 million grass triangles were drawn, but 5.41 million (13.7 million vertices) were sent, because each detail level's MultiMesh held every tuft of its 16 m column and the shader folded away the tufts drawn at another level only after the card had worked on them.
  The distant tufts were 0.26 million of what was drawn, so a lighter far version would have saved little; grass casts no shadows, so there is no shadow pass to pay for.
  A column's tufts are now laid out cell by cell (`CELLS` by `CELLS` squares of 4 m, `cell_of`, `cell_order`; the buffer holds one cell's tufts after another, `base_at` and `far_at` say where each begins), and each level's node holds only the cells some tuft can be drawn in at that level (`cell_masks`, the per-cell form of `levels_between`; `cells_slice`; `_show_cells`).
  As the camera moves, a few columns a frame are looked at again against `CELLS_BUDGET_US` (50 microseconds; a column the camera has moved `CELLS_FORCE_M` from is done whatever the budget), and a node is filled again only when a cell it needs is missing or it holds more than a few it no longer needs (`CELLS_SPARE`, `CELLS_SPARE_NEAR`), with the cells just ahead filled in the same go (`CELLS_AHEAD_M`), so walking refills a node about once a metre and not every step (`_step_cells`).
  The full-detail tuft meshes share their corners (`shared_corners`: four vertices a face, not six).
  Result at the same six spots: 3.35 million triangles sent (38% fewer) and 6.7 million vertices (51% fewer), the same 1.25 million drawn, and five views compared with main differ in no pixel; the cell step adds about 60 microseconds to a walking frame on the 4-core test machine and nothing standing still.
  Tried and dropped: merging same-coloured faces of the full-detail tufts into larger quads (a third fewer triangles near the player) showed one-pixel lines at blade edges, because the wind bends a tuft by its height squared and a long quad bends differently from the small ones it replaces.
  Measured on a real graphics card: Block's F10 benchmark on his PC (2026-12-21, High, i7-12700F and RTX 4070, main with this in) counted 6.4 million triangles a frame and 5.5 ms of graphics card time, against 12.3 million and 10.1 ms in his High run the day before.
  That run also had the baked far views of the built trees, so the two savings aren't told apart.
  The frame rate didn't rise (about 38 a second on High both days): his frame is held by the main thread's draw step (20 ms, 5 of it the renderer's own), which follows the view distance, not the triangle count.
  The grass distance costs next to nothing there: 25.8 ms a frame at 92 m, 25.8 at 70 m and 25.3 at 46 m; the grass's own step took 0.8 ms a frame (0.6 the day before).
  Open: moving the hand-overs nearer, which would change the picture (question 1380).
- Tone (asked for by Block, 2026-12-21: "tall grass needs to be darker so the color matches the grass block better").
  Every grass colour is multiplied by `tone` (red, green, blue; `data/plants.json`, `TallGrassView.tone`, the shader's `grass_tone`), near tufts and distant tufts alike, before the season's colours.
  Measured with the game's renderer and light, the grass was 1.6 to 2 times as light as the grass block under it in sun, shade, cloud and low morning sun, near and far, so one number fits every light; 0.6 leaves it about a tenth lighter than the ground on screen.
  Colours must be judged with the game's own renderer: the Compatibility renderer (`opengl3`) drew the grass block much lighter than the game does, and tall grass looked darker than the ground there.
  Decided by Block (2026-12-21, question 1385): 0.6, a touch lighter than the ground.
- Grass gives way round low plants (decided by Block, 2026-12-21, question 1150: a dandelion, plantain or ramps in grass up to 0.9 m tall could only be seen from a step or two away).
  On the eight blocks round a low plant a stand is drawn at `give_way.height` of its height and `give_way.width` of its width, with at most `give_way.tufts` of its tufts (0.45, 0.85 and 1 in `data/plants.json`); its distant tuft is lowered the same way.
  A low plant is a plant entity whose species' `height_m` is at most `give_way.below_m` (0.6 m: `TallGrass.gives_way_to`), so mullein, grain, reeds and cattails leave the grass alone.
  Looks only: the stands are all there to pull or cut at their full yield, and they still burn and slow a walker.
  A column looks at the plants within a block of it too (`_things_by`), so the grass gives way across a chunk column's edge, and it is drawn again when such a plant comes or goes.
  Open: what counts and how strongly (question 1381).
- Grass comes in smoothly at the edge (asked for by Block, 2026-12-19: it popped in a 16 m square at a time).
  `TallGrassView` draws every chunk column with a point within `DRAW_M` (92 m since the distant tufts, above; 46 m before) of the player (`columns_within`), so the grass reaches the same distance all round, and keeps a drawn column until all of it is 8 m past that.
  The shader (`grass_sway.gdshaderinc`) brings each clump in over the last 16 m of the reach (`FADE_FROM_M` to `FADE_TO_M` of the camera, 76 to 92 m, the material's `grass_fade`, set from the reach): the clump rises out of the ground and fills in by an ordered dither, each clump at its own distance within the band, so the edge is a ragged scatter of clumps and not a line.
  A column found late (a new game, a respawn, running fast) comes in over `APPEAR_SECONDS` (0.6 s) the same way, through the shader's per-node `appear`.
  Question 890's answer (keep 34 to 46 m) held until Block asked for more reach at no frame cost (2026-12-20); the reach is open again as question 1274.
