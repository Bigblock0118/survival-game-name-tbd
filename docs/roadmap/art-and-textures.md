# Art and textures

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Art** (moved from the status table in `ROADMAP.md`, 2026-12-18): Every block, standing tree (bark, leaves and needles, varied natural shapes), fallen log, stump (bark and end grain), built piece (fire pit, rack, woodpile, vessel, workpiece), item on the ground, held item, every wild plant and the batch 1 wildlife (hare, grouse, trout, wolf) textured, and every current item has an icon. Tall grass art: with the tall grass work. Plant growth stages: two looks per stage for every plant, four tall grass clump shapes (asked for by Block)

## Plan

- **Provenance records (asked for by Block and Kyle, 2026-12-26; first draft on main, pull request 915, carried from Kyle's pull request 902):** each pull request that adds or changes art or sound carries a short public record of how it was made and its third-party sources, in [docs/release/provenance/](../release/provenance/README.md); maker, plan and approvals stay in the private vault, since Block wants the public repository to carry as little as possible (shortened in pull request 929, approved by Block, 2026-12-26; it matches his first ask, a record of the creation method and third-party sources with the rest kept in the vault).

- **Resolution (decided by Block):** 64×64 textures, one per 1 m block face. A 0.5 m cell shows its quarter of the texture.
- **How they're drawn (decided by Block):** a texture array (one image per layer) sampled with world-position UVs, so cells and whole blocks line up seamlessly.
- **Block faces redrawn from shapes (asked for by Block, 2026-12-28; first draft on main (pull request 1154)):** Block's three rules (macro shapes first, hue-shifted shadows, readable at 1, 10 and 40 m) are in `docs/texture_style.md`.
  Every new picture carries height in its alpha channel.
  Block picked Material Maker for every block face (decided by Block, 2026-12-28, question 115401); its sources go in `tools/materials/`.
  The first set is redone in it (dirt, subsoil, gravel, granite, limestone, the dry stone walls and the planks), with plain edges so faces can still turn.
  Block OK'd the look of the first set (2026-12-28).
  The natural ground faces (grass, litter, heath, moss, peat, sand, clay, mud, loose heaps, tilled soil and trails) are redrawn too (pull request 1278; Block OK'd the in-game pictures, 2026-12-28).
  The rock and ore faces (sandstone, shale, slate, basalt, obsidian, chalk, flint, chert, weathered limestone, coal, the ores, the crusts and the rubble) are redrawn too (pull request 1295; Block OK'd the in-game pictures, 2026-12-29).
  The wood, plant and built faces and the framed walls are redrawn too, with the used wear on them and on the plank block and dry stone walls (pull request 1313; Block OK'd the in-game pictures, 2026-12-29).
- **Art mood: dreary industrial (asked for by Block, 2026-12-28; first draft of the guide on main (pull request 1200)):** soot, wear and muted colours from the first day, two looks (clear days, and darker drained overcast fall and winter days), with fire and things you need to spot keeping their colour ([art_mood.md](../art_mood.md), questions 120001 to 120006).
  Redrawn textures keep about today's colours and made things get soot and wear; only dreary weather drains the colour (decided by Block, question 120005).
  On block faces made things look used, not sooty: dirt in the joints, stains and scratches at about today's brightness (picked by Block, 2026-12-29).
  The light and weather part is a first draft on main ([dreary-days.md](../design/dreary-days.md)); the textures are redrawn (above).
  Menus and models are done too (pull request 1324): sootier menu and field guide art, a dull brass, darker ink, small text 2 px larger, plainer labels, and the used wear on made things (Block OK'd the mock-up pictures and picked the used level, 2026-12-29; questions 132401 to 132402).
- **One shade per material (asked for by Kyle, 2026-12-21; built):** neighbouring blocks of one textured material are drawn at the same brightness.
  The mesher used to give every block (and every 0.5 m cell) a random brightness tint of 0.93 to 1.05, which showed as a patchwork of light and dark squares on open grass and dirt.
  Textured faces now carry only the face shade; variety comes from the texture's look variants, which only rearrange detail.
  Untextured faces (flat material colour) keep the tint.
  It's still one material and one draw call per chunk.
  Blocks with no art keep their flat colour, so art can be added a few blocks at a time.
- **Style guide (written by Block):** `docs/texture_style.md` is the baseline for all block textures: clean stylized realism, flat neutral lighting, seamless tiling, variants that only rearrange detail, matching related faces, subdued olive grass and warm brown dirt.
- **Who makes it (decided by Block):** Block handed the texture work to Claude.
  The first set is generated procedurally (no licensing concerns) and approved by Block from preview sheets.
- **Order (asked for by Block):** first slice (built: grass top and side, dirt, granite, loose dirt, granite rubble, cut sod and cut dirt, and a chert item icon), then the rest of the blocks currently in the game (built and approved by Block: bedrock, limestone with a bedded side, chert, sand, gravel, clay and their loose and rubble forms; water stays as it is), then trees, plants and other objects in the world (built: bark for oak, birch, pine and spruce, pine and spruce crowns, and a cut-out nettle sprite; Block asked for them to be styled on the real species: grey fissured oak, papery silver birch, flaky Scots pine, scaly Norway spruce).
  Tall grass art belongs to the tall grass work.
- **Trees (decided by Block):** every tree is in leaf or needle (this replaces the bare early-spring oak and birch), and trees grow in natural ways, each one noticeably different.
  Built: species shapes (spruce spire of drooping tiers, Scots pine with a long bare trunk and flat-topped crown, oak with a short trunk, spreading limbs and broad crown, slender birch with a narrow crown, sometimes in a clump of stems), varied per tree by its id (limb count, proportions, lopsided crowns, forked oaks), and the tree's recorded lean (the one felling uses) now shows.
  Crowns are not solid shapes (Block: perfect spheres look wrong): leaf and needle clumps are cut-out leaf cards round a small dark core, and spruce whorls are rings of drooping branch cards.
- **Tree shapes from reference photos (asked for by Kyle, 2026-12-16; built):** every species was reworked against Wikimedia Commons photos of the real tree, and Kyle approved the look before it went to Block.
  Shapes live in `TreeModels` (`scripts/entities/tree_models.gd`): each tree is a crooked branching skeleton (limbs bend, wander and taper, with a root flare at the foot) plus a crown shell of leaf clumps over it, shaded darker low and inside and lighter on top and outside.
  Pedunculate oak: a short bole splitting low into crooked limbs under a broad, lumpy dome.
  Silver birch: a white stem with a dark, rugged foot (`bark.birch_base`) and a narrow, airy oval crown of hanging twigs.
  Scots pine: grey-brown plated bark low down, fox-orange flakes higher up (`bark.pine_upper`); most grow as in a stand (tall clean trunk with dead stubs, dense oval crown on the top half), about a third as open-grown trees (a few big climbing limbs, a broad bushy crown).
  Norway spruce: a dense, wide cone nearly to the ground, each whorl with a ring of shorter in-between branches below it.
  Wych elm: a fork into big climbing, arching limbs under a broad, billowing crown.
  Yew: a solid, dark, rounded cone on a fluted trunk, its skirt hanging low.
  Each tree's instance data is cached, so felling one no longer rebuilds the whole forest (about 45 ms instead of 160 ms on the test map); the forest draws about 5.5 million triangles instead of 3.2 million.
  Every number is a first-draft choice, open to change.
- **Trees made of voxels (asked for by Kyle, 2026-12-28; first draft on main (pull request 1085)):** every species in its natural shape, built of 10 cm voxels ("dont make the trees square just make them for voxels"; Kyle picked 10 cm cells everywhere over 20 cm leaves from pictures).
  This changes Block's 2026-12-19 choice to go back from 20 cm voxel birches and oaks to the pack models; Block's view of the new ones, passed on by Kyle, is "way better good job".
  Kyle tried it on a real graphics card (RX 5600 XT, 2026-12-28): "the game runs fine", and asked for branches inside the trees, trunks that narrow evenly and trees that come in sooner; all three are in the same pull request.
  Next step: Kyle looks at those three on a graphics card, from a main build (Block, 2026-12-28: finished drafts don't wait for that try) (`docs/design/voxel-trees.md`).
  - **De-limbing a felled tree (Kyle's idea, 2026-12-28: "make note to de limb the tree ?"; noted for later, not decided how and not built):** a felled tree keeps its branches, and they are chopped off before the trunk is used.
    What the game has now is close to it but not the same: felling drops a few loose sticks where the crown landed (`Gathering.crown_sticks`), the crown sinks away and a bare log is left, and E on that log with a blade lops up to 4 boughs (`Boughs`).
    De-limbing would build on those two rather than add a third way.
    The voxel trees already keep trunk, branches and leaves as separate parts of each model, so the branches can be shown and taken away on their own.
    How it would work is question 108503.
- **Trees move in the wind (asked for by Block, 2026-12-28; first draft on main with the overlapping hand-overs):** trunks bend above 3 m and leaves stir, driven by the same wind as the grass, near and far (`docs/design/voxel-trees.md`).
- **Tree look trial (asked for by Block, 2026-12-28; partly built, branch `claude/project-thread-owsnbq`, pull request 1158):** one oak and one spruce are tried first and shown beside grass, dirt and a person at dawn, noon and dusk, before any other species changes.
  Block's audit suggests rounded crown light, sun through the leaves, a darker trunk foot, noise in place of the dot grid, and handing over to the far view at about 45 to 55 m.
  The audit also asks for one muted woodland palette across all 15 species, shaped apart by warmth and outline (not changed yet).
  Block also asked to try painted leaf cards (2026-12-28, question 115802): a card oak and spruce were built to compare.
  Block then chose to build them: "build card trees with current design style make them look natural in our world" (Block, 2026-12-28).
  Redrawn in the blocks' 64 pixels a metre and muted colours, with the game's own bark pictures, root flare and the dreary light (first draft on branch `claude/project-thread-owsnbq`, pull request 1158; in pictures only).
  Block then chose them: "go with card trees" (Block, 2026-12-28).
  Then "build all trees in the card style" (Block, 2026-12-28): all 15 species are built (pull request 1158), merged on Block's go-ahead of 2026-12-29; Kyle has not answered #1294, and what is next is in [card-trees](card-trees.md).
  Card trees replace Kyle's voxel trees, which the tree files still hold, and depart from Block's blocky voxel art rule of 2026-12-18.
  Built as shader settings that are off in the game (`docs/design/voxel-trees.md`); next step: an answer on the far view (#1294).
  The hand-over distance is not changed: a light copy is 20,000 to 72,000 triangles, so it needs a cheaper copy or a frame-time run first.
  A speed audit Block pasted (2026-12-28) was checked for its tree claims (`docs/report/2026-12-28-tree-speed-claims.md`): its oak and birch model sizes and its lost LODs don't touch the block trees the game draws, but tree shadows are a large share of their triangles.
  Suggested, not decided: a third, much lighter block-tree copy, used for tree shadows and then for a far hand-over further out.
  Next step: a look on a graphics card, with its frame time.
- **Old textures refreshed by Kyle with ChatGPT art (2026-12-24, asked for by Kyle):** the legacy item icons and voxel ground models are PR 705; the tree bark, leaf and needle, leaf cards (20 files; end grain is PR 731's) are on branch `claude/project-thread-uecmuj`.
  Still to refresh, in order from the old-textures list: soil, grass, rock and mineral blocks, animal coats and surfaces, flat plant sprites; baked far views of pine, spruce, elm and yew need `tools/trees/bake_built_impostors.gd` run again.
- **Brighter spring leaves (asked for by Kyle, 2026-12-17; later):** the leaf art is darker than fresh early-spring foliage, which the reference photos show as a light yellow-green.
  Brighten the broadleaf greens (oak, birch, elm) for spring in a later pass, not in the tree-shape rework.
  This changes Block's leaf card art, so agree the look with Block first.
- **Icons, logs and built pieces (built):** every item has a painted inventory icon; fallen logs and stumps have bark and end grain; fire pits (stone ring, ash bed, charred wood, tinder), drying racks, woodpiles, bark tubs and pots, stone mortars (worn hollow, coarse or ground meal in it), bark food boxes (lid, cord bands, pitch seam when sealed), storage pits (overlapping bark sheets or a cut-grass mat, wrapped food on it) and workpieces are textured; items lying on the ground keep their colour over a stone, wood, fibre or soft detail texture.
- **New items ship with textures (decided by Block):** once every current item is textured, each new item, placed piece or world object is designed with its textures (inventory icon, and its look in the world) in the same pull request that adds it.
  The smoke test already fails when an item has no icon.
- **Held tools (asked for by Block):** the first-person held view (in `ActionFeedback`) now uses the same textures: wood, bark, stone and chert parts sized in metres, every hand tool built from joined, distinct parts in `HeldModels` (asked for by Block: tools more refined, parts connected and distinct): bark-on or peeled shafts, carved and fire-hardened points, knapped biface heads with flake scars, heads set through the haft with pitch and lashing, a flake knife in a bound handle, split-stick tongs bound at the hinge, a bow drill with its cord round the spindle.
  Any other item is held as its ground shape over its detail texture.
  Block chose to texture the built pieces first, then the held view.
  Better held models are still open; animation is below.
- **Next art (decided by Block):** once the tools and items are done and Block is happy with their models, add a basic character model, then design the look of the wildlife that has been implemented.
  Block then chose wildlife first (2026-12-16); the character body moved to the HUD and equipment screen work (`PlayerModel`).
- **Seeing a spear thrown (asked for by Block, 2026-12-28: "spear throwing needs animation"):** the arm draws back while right click is held, the spear leaves on release and is seen flying to where it lands, for you and for co-op players (`docs/design/action-animations.md`); first draft on main (pull request 1082), motion OK'd by Block on a preview, 2026-12-28.
  Holding right click keeps the throw drawn back and letting go throws (decided by Block, question 108201).
  Arrows and darts in flight are not part of it.

- **Action animations (asked for by Block, 2026-12-17; first draft, branch `claude/project-thread-twa88t`):** every player action has a motion, in first person (the held tool's pivot in `ActionFeedback`) and in third person on `PlayerModel` (what co-op players see, `RemotePlayers.act` from `NetSession.acted`).
  Keyframes are data in `data/motions.json` (validated by `GameData`), sampled by `ActionMotions`: 18 motions (chop, strike, dig, scoop, hand scoop, till, knap, cut, fire drill, bow drill saw, stab, throw, shoot, gather, place, eat, drink, mark a map).
  A motion is picked from the result's action, then the held item, its tool form, then what kind of thing the player did; it stretches to the swing's time within its own limits.
  Third-person keys turn joints from their rest pose, can move the hips (crouching at the fire drill) and turn the tool in the hand (`held`).
  Eating and drinking are now sent to other players too.
  Preview shown to Block before wiring: `previews/animations/motions_preview_v1.gif` in the project files.
  Every pose and timing is a first draft, open to tuning in the data file.
  **Crafting behind the panel (decided by Block, question 177):** each strike, cut, assembly step or crossing plays the held tool's motion in your own view; since the crafting window went (Block, question 782) all of it happens in the world, and a crossing or coil plays the hands' gather motion (`player._do_work_cell`).
  **Other players' stances (decided by Block, question 176: walk, run, swim and idle, plus crouch and sit):** `PlayerRig` gives co-op bodies a walk-to-run cycle from their speed, a slow breath standing still, a face-down swim stroke in water deeper than the chest, sitting down after standing still 3 s within 3 m of a burning or glowing fire, and a crouch for 2.5 s after each strike at a workpiece; action motions play over the stance (the arms knap while the legs stay crouched).
  The game has no crouch key, so crouching is shown only while working.
  Numbers in `data/motions.json` "stances".
  **First-person hands (decided by Block, question 175: option b):** `FpHands` draws your right fist and forearm round the held item, and the left hand up the shaft of a two-handed tool (both edges of a two-handed map), as boxes in the body's style, in skin or in the fur of worn mitts; they hang under the tool's pivot, so they move with every motion.
  An empty hand is drawn as the bare hand.
  Numbers in `data/motions.json` "fp_hands" (branch `claude/fp-hands`).
  The off-hand slot's item is still drawn without an arm (option c, not chosen).
- **Weight in swings and crafting (asked for by Block, 2026-12-28, from a set of animation notes on timing and feel):** built in steps, one pull request each.
  Hit timing, first draft on main (pull request 1152): a swing's sounds and chips land at the motion's impact, a short stop and a view kick on solid contact, and hand-made strikes speed up into the blow ([action animations](../design/action-animations.md)).
  Still to build, in order: first-person breathing, walk bob, look sway and a tool raise; new crafting motions and seamless loops; third-person and co-op crafting poses.
- **Block's motion pack v03 (sent by Block, 2026-12-18; first draft, branch `claude/project-thread-oe9g7s`):** six authored clips (axe chop, digging stick, knapping, fire drill, spear throw, eat; Godot GLB libraries on a 28-bone humanoid, first and third person, with the v03 axe fix: the axe held rigidly at the right grip) replace the hand-made `chop`, `dig`, `knap`, `drill`, `throw` and `eat`.
  The game keeps its own box body and first-person hands, so the clips are **baked onto them** rather than played on a skinned skeleton: `tools/animation/bake_motion_pack.gd` (run headless; the pack's source files are in `tools/animation/pack_v03/`) retargets each bone's turn from the pack's rest pose (its T-pose with the arms let down) onto `PlayerModel`'s joints, puts the tool holder (`held`) where the pack's `RightGrip` holds the tool (the pack's axe is the same model as the tool pack's, so the grip lines up), and in first person moves the tool's pivot to the pack's grip under its camera, the forearms toward the pack's shoulders and the left fist to the pack's left grip (`FpHands.aim`).
  It writes `data/motion_pack.json` (quaternion keys, thinned where linear interpolation is within 0.8 degrees), whose motions replace `data/motions.json`'s of the same name (`GameData`); baked motions slerp between keys instead of easing (`ActionMotions.is_baked`, `fp_arms`).
  Each clip eases in from the game's rest pose and back over a tenth of its length, lands at the pack's event (axe `chop_impact` at 0.86 s of 1.6 s, and so on) and plays at its own length or down to half of it when the action is quicker.
  Chopping, digging, the fire drill and throwing move the legs too; eating and knapping leave the legs to the co-op stance (crouched while knapping).
  The other 12 motions stay hand-made.
  Preview: `previews/animations/pack_v03/` in the project files.
  Questions 470 to 473 are answered (Block, 2026-12-18; see `docs/questions/q470-block-motion-pack-v03.md`); the FOV setting and future authored clips are separate work.
- **Player visual polish (asked for by Block, 2026-12-22; first draft on main, pull request 511, carried on from Codex's PR 500):** keep the existing chunky voxel character proportions, clothing and rig, and improve the natural skin, hair, fibre, hide and fur textures at the existing 64×64 resolution.
  Ease visual locomotion stance changes, add restrained walk/run weight shift and torso counter-turn, and smooth the approved eat-clip forearm correction (question 473).
  Block approved the six raw 64×64 texture tiles (skin, hair, fibre, hide, fur and cord) on 2026-12-22; the exact previewed tiles now replace the runtime assets on this branch ([before/after](../previews/player/player-textures-before-after.png)).
  Block merged it on 2026-12-23; next: tune it after his next co-op playtest if the motion or the textures look off in the game.
  Follow-up first draft on main (Block, 2026-12-23; pull request 596): blend interrupted action poses in both views and preserve remote pose on appearance rebuild; hand materials match the approved player texture style.
  Next: visual check on a real first-person and co-op playtest.
- **Hands between swings (asked for by Block, 2026-12-28, part of the animation notes on weight and feel):** breathing, a walking bob, a lag behind a turn and a raise for a new item, first draft on main, pull request 1152 ([action animations](../design/action-animations.md)).
- **Hands working a piece (asked for by Block, 2026-12-28, same notes; spec approved by Block):** both hands come up to the piece, each stroke makes the step's own gesture and the piece jolts, first draft on main, pull request 1182 ([action animations](../design/action-animations.md)).
- **Held jobs that flow, and the lift of a finished craft (asked for by Block, 2026-12-28, same notes; spec approved by Block):** grinding, the great wheel and hauling a line have their own motions, held motions loop instead of restarting each stroke, and what you made is lifted in your hands. First draft on main (pull request 1281; Block liked the before and after clip, `previews/held-motions/`).
- **Friends seen working (asked for by Block, 2026-12-28, same notes; spec approved by Block):** other players kneel, scrape, hammer and grind at their work and lean toward where they look, first draft on main, pull request 1297 ([action animations](../design/action-animations.md)).
- **Wildlife (first draft):** `AnimalModels` builds the hare, grouse, brown trout and wolf from boxes in real metres (chunky shapes in the spirit of Vintage Story's animals, asked for by Block), textured with fur, feather and skin layers (`surface.fur_hare`, `fur_wolf`, `feathers_grouse`, `skin_trout`).
  An `AnimalRig` swings the legs (bounding hare, trotting wolf, stepping grouse), bobs the head, flicks the ears and beats the fish's tail from how fast the animal moves, and looks about when idle; render clock only, no game state.
  Carcasses lie on their side, show bare flesh (`surface.flesh`) once skinned or plucked, shrink once gutted and turn dull green-grey as they spoil.
  Proportions and colours are a first draft, open to change.
- **Art status, for whoever picks it up next (2026-12-16):**
  - Done and on main: every block, tree, log and stump, plant, built piece (including the mortar and food stores), item on the ground, held tool and item icon; wildlife models for the hare, grouse, brown trout and wolf (box style asked for by Block in PR 61, darker carcass flesh).
  - M4.1 follow-up (asked for by Block): traps are textured (snare noose, deadfall stone on a figure-4, woven-withy fish trap with `surface.weave`, gorge line) and show a catch as its carcass model; drying-rack pieces are drawn as what they are (split fish, meat strips, root and nettle bundles, pelts and hides, darker when dried, browner when smoked); the mallet, club, throwing stick, wooden spear, leister, scraper and grass brush have held models.
    Kept beehives are textured too: the log hive in its own bark, the bark hive a rolled birch-bark tube with a seam, both with a birch-bark lid lashed with spruce root, and bees about the entrance of an occupied hive.
    Batch 4 art (asked for by Block, 2026-12-17): held models for the stone-tipped spear, bow, spear-thrower, bone awl, bone needle, pressure flaker, chert flake, mussel shell and pyrite, and textured fishing nets and pit covers.
  - Player body (asked for by Block, 2026-12-17): `PlayerModel` is now built from boxes like the wildlife, in a Vintage Story-like style (cube head, box torso, limbs, hands and feet), and every worn item (fibre clothes, fur cloak, foot wraps, mitts, baskets, pack frame, belts) is drawn as boxes too.
    Joint pivots and node names are unchanged, so poses, the equipment screen and co-op players work as before.
    New worn items should keep the box style.
  - Restyle from Block's reference sheets (asked for by Block, 2026-12-18; first draft, branch `claude/project-thread-4qq81o`): the body and clothes follow three reference pictures Block sent.
    A bigger cube head with block eyes, nose and ears, a hair cap with a fringe and locks before the ears; crisp chunky texels (new `surface.player_skin`, `_hair`, `_fibre`, `_hide`, `_fur` and `_cord` layers from the generator `player_pixel.py`, read with nearest filtering by `scripts/player/player_surface.gdshader`, one texel about 1.5 cm).
    Fur is shaggy: rings and fringes of tufts merged into one mesh per piece (`PlayerModel._merged`, `_fringe`, `_tuft_ring`).
    Tunics have a flared hem, a neck slit and sleeve hems (the leather tunic laced across the slit); leggings are loose with bands below the knee and at the ankle; the cord belt is knotted at the front with two hanging ends; fur mitts have leather bracers bound with cord; fur foot wraps have a leather band, cross lacing and a shaggy fur cuff; moccasins and fibre wraps are cross-laced; the fur hat has a cord band; the pack frame has three lashed rungs, a leather bag and a bedroll.
    **The fur cloak closes with a carved bone toggle on its neck thong (decided by Block, 2026-12-18: chosen instead of the reference's cross pendant).** Joints and node names are unchanged.
    Preview: `previews/player/restyle/player_restyle_v1.png` in the project files.
  - Clay colour (asked for by Block, 2026-12-17): clay is grey: the clay and loose clay blocks, the raw clay icon and their flat colours.
  - Chert colour (asked for by Block, 2026-12-17): chert has a slight red shading: the chert rock and rubble blocks, the chert, nodule, core and flake icons, the stone heads on chert tool icons, held chert heads (`HeldModels.CHERT`) and the flat and ground colours.
  - M6 playtest art (asked for by Block, 2026-12-17, from his playtest notes):
    - Tall grass uses Block's tall grass pack (sparse, meadow, dense and seeded clumps; rebuilt as voxel scenes `voxel:grass.tall_grass_<kind>`, question 702).
      Each grass shape in `data/plants.json` names its `mesh`, and full seeding stands draw `seeded_mesh` instead.
      Clumps sit centred on their block and turn by quarter turns only, so they stay inside it.
      `TallGrassView.pack_mesh` rebuilds each one with both sides wound to face front, with upward-leaning normals and the colours pulled a little toward the style guide's olive.
      The old drawn blades had shown their backs black.
      Grass is now about 0.9 m tall (`height_m`), the height the pack was made at; the drawn blades remain as a fallback.
    - Thick trunks (radius 0.2 to 0.45 m since question 91): every segment of a trunk carries the trunk's base radius (custom data alpha), so `entity_textured.gdshader` wraps them all with the same number of bark tiles.
      The bark follows world direction and height, so it runs on across joints and the root flare instead of restarting at each segment.
      Trunk segments taper less (top 0.9) and overlap at bends, so thick trunks show no steps or notches.
      A trunk span that would taper more than that is cut into pieces that each taper at most 8%, so no trunk steps in part way up.
      The Scots pine's grey, plated lower bark gives way to its orange upper bark over a ragged band a metre or two high (`TreeModels.blend_bark`; the shader blends the two barks in uneven tongues, the plates holding on longer than the cracks), not at a hard line (asked for by Kyle, 2026-12-18).
      The filler leaf clumps that round out a crown (`TreeModels.shell`) had no branch reaching them, so some floated; each now gets a twig from the nearest wood already drawn (`TreeModels.twig_to`, no random numbers, so every tree keeps its shape; asked for by Kyle, 2026-12-18).
    - Foliage and bark (Block's six-species tree pack v03): the leaf cards and crown textures of all six species (oak, birch, elm, pine, spruce, yew; spruce as its drooping spray) are rebuilt from the pack's shoot atlases at 64 px, toned a little toward the game's subdued greens (yew darker, as in life).
      The oak, elm and spruce trunk bark comes from the pack's new bark.
      The pack's full tree models (70,000 to 113,000 triangles each) are near-detail models and too heavy for a whole forest, so trees stay built by `TreeModels`.
      See question 142.
    - Birch and oak near the player (Block's birch and oak fix pack v04, Block's choice on question 142): within 25 m (`EntityViews.TREE_MODEL_M`) every birch and oak is the pack's model (full detail within 12 m, its lighter version beyond; `tree.<species>` in `data/textures.json` "models", `assets/models/trees`, all parts merged by `ModelMeshes.merged`), sized to the tree's height, turned by its id and leaned.
      Wild bee trees stay built so their hollow shows.
      Each model is about 66,000 to 170,000 triangles, so Block should check the frame rate in a dense birch or oak wood; `TREE_MODEL_M` can be lowered if needed.
    - Trees keep their look at every distance (asked for by Block, 2026-12-18: "trees shouldn't change as you get closer"; first draft, branch `claude/tree-same-look`): birches and oaks used to swap from the built tree to the pack model at 25 m.
      Now they are the pack tree at every distance: beyond 25 m a baked far view of the pack model (16 views, `tools/trees/bake_impostors.gd`), handing over to the lighter model and then the full one by a dithered fade instead of a swap.
      Pine, spruce, elm and yew are built at every distance and never changed.
      If the other four species get pack models (question 142), they need far views baked the same way.
    - Grass and plants fade in instead of popping (asked for by Block, 2026-12-19: "another fix we need to add is the grass and plant pop in currently instead of a smooth transition"; first draft, branch `claude/project-thread-w6gezx`, report `docs/report/2026-12-19-grass-plant-fade.md`).
      Tall grass used to appear a 16 m chunk column at a time, in a blocky outline anywhere from 36 to about 70 m out; it now reaches the same distance all round and each clump rises and dithers in between 34 and 46 m (about the same number of clumps drawn as before: a clump is 1,800 to 5,000 triangles).
      Plants and ground items with a near model used to swap with their sprite or shape at 40 m (and up to 6 m late, when the camera had moved); they now hand over by the trees' dithered fade, each at its own distance, and sprites and shapes thin out before the view distance instead of ending with their 64 m tile.
      Look only: nothing in the save or the rules changes.
      Open: the distances, trees and ground at the view distance (questions 890 to 892).
      **Decided (Block, 2026-12-20, Q890):** tall grass thins from 34 m and is gone by 46 m (as built).
      **Decided (Block, 2026-12-20, Q891):** trees and the ground keep their tile and chunk edges at the view distance for now; revisit if they pop in play.
      **Decided (Block, 2026-12-20, Q892):** a plant part way faded in keeps the ordered dither (as built).
    - Tools (Block's primitive tool pack v01): the 32 tools in it (digging sticks, spade, hand axe and hafted axe, knife, flake, mallet, club, throwing stick, spears, bow, arrow, dart, spear-thrower, leister, harpoon, scrapers, grass brush, awl, needle, flakers, hammers, pyrite, mussel shell, tongs, fire drill and bow drill kits) use its icons (at 64 px) and its models as held models (`HeldModels.PACK`, `assets/models/tools`; their textures stay as the pack made them while question 140 is open).
      Chert in both is given the game's slight red.
      The built models stay as the fallback when a pack file is missing.
    - Foraged food (Block's foraged food pack v01): the 17 foraged foods and resources (beeswax, honeycomb, beetle grubs raw and roasted, bird's eggs raw, boiled and roasted, crayfish, mussels and snails raw, boiled and cooked, the mussel shell) use its icons at 64 px and lie on the ground as its models (`item.<id>` in `data/textures.json` "models", `assets/models/foraged`).
      The mussel shell keeps the tool pack's icon and held model.
      The pack's group pickups are enlarged for readability (a crayfish is about 0.4 m long).
    - Fire (Block's fireplace and smoke pack v01): a fire is drawn from the pack's campfire models (`FireModels`; rebuilt as voxel scenes `voxel:fire.<stage>` with the same parts, question 702), keeping only the parts that fit its state: a laid fire with kindling and fuel shows the pack's lay, a fire on its fuel or embers its charred logs and glowing ember bed, a burned-out pit its cold ash and charcoal; smaller lays are still drawn stick by stick so you see what you laid.
      Flames are the pack's 4×4 flipbook on camera-facing cards (`fire_flame.gdshader` kind 3), smoke is particle puffs from its four smoke sprites, and a fire on its fuel spits sparks.
      The fire's light is unchanged.
      Not used yet: the stone hearth models (no hearth item exists; proposed to Block) and the pack's fire icons (fires have no item).
    - Haulers (Block's hauling sled pack v01): the pole travois and the plank sledge use the pack's models (turned to face the puller) and icons; the sledge keeps its own 2 m traces in place of the pack's short tow rope, and a load shows at the pack's cargo point.
      The pack's sample stone cargo is not used.
    - Water carriers (Block, 2026-12-18: his voxel water containers reference, "use those, not the rounded ones"; the rounded models of his birds, fish and containers pack v01 are not used): the birch-bark pail, log trough and waterskin are built from boxes in chunky pixel textures like the animals (`VesselModels`, `scripts/entities/vessel_models.gd`; `surface.pix_birch`, `_wood`, `_leather`, `_water` from the generator's `vessel_pix.py`).
      A set-down pail or trough shows its water at the level it holds (white when boiling), ground items use the same model as one mesh (`VesselModels.mesh`, paths `built:<id>` in `EntityViews._model_mmi`) and the hand holds them by the handle or neck (`HeldModels`).
      Icons are rendered from the models.
      The pack's 14 animals are not used: Block compared them with the box animals side by side and kept the chunky box animals (decided by Block, 2026-12-18).
    - Items, sheets 01-06 (Block's finished item sheets, 2026-12-18; made from the placeholder sheets he was sent): 82 items have his model and icon (`assets/models/items/<id>.glb`, `item.<id>` in `data/textures.json`, icons scaled to 64 px): torches, fat lamp, hives, honeyed foods, propolis, every pelt, hide, fur, rawhide and leather stage, the fur and leather clothes, belts and pouches, bone, sinew, fat, marrow, tallow, antler, tusk, incisor, hooves, fish skin, glue, bladder and stomach pieces, castoreum, down and the down bedroll.
      Models made standing (torches, the cloak, tunic and leggings, antler pieces, points and incisors) lie flat on the ground (`"lie"`: lift in metres).
      The torches, fat lamp and incisor chisel are also held from the pack (`held.<id>` with `"grip"`, the hand's height up the model; `HeldModels` adds the torch's `flame_at` at its top), torches stuck in the ground and the lamp set down use the same model, kept hives are his hives (`EntityViews._pack_hive`, with bees at them), and the paunch and rawhide boiling bags set down are his bags.
      Worn clothes on the player keep the box look (his clothes are static, not fitted).
      Sheets 15 (construction) and 16 (baskets, timber, clothing), 30 more items (2026-12-18): rafter pole, thatch bundle, bark shingles, the wattle and bark wall panels, both doors, the shutter, stake, pen hurdle, drive fence, woven mat, chimney block, leaf litter, spruce resin, the grass, withy and storage baskets, wooden wedge, plank, split-plank box, raised cache, the rough fibre starting clothes, pack frame, stick, raw timber, wooden post and hewn beam.
      Panels, doors, shutter, stake, hurdle, fence, post, the pack frame and the fibre tunic and leggings lie flat on the ground.
      Placed storage with a pack model (the three baskets, the box, the pack frame and the raised cache) is drawn from it at the pack's own size (`EntityViews._pack_storage`; the raised cache shows a bundle on its platform while it holds anything, `RAISED_CACHE_DECK`).
      Placed building pieces use his models too (Block, question 500, 2026-12-18: models for walls, doors and fences): the wattle and bark wall panels, both doors, the shutter, the chimney block, pen hurdles and drive fences name their model with `model` in `data/blocks.json`; the mesher leaves those states out and lists them, and `ChunkRenderer` draws them per chunk as MultiMeshes (`PieceModels`: centred, flush against the far face or swung open on the hinge, turned to the facing; a door's upper half is drawn by its lower half's model).
      Collision, raycasts, sealing and support still use the block shapes.
      Beams, rafters and roof coverings stay block shapes, since their runs and slopes vary.
      Sheets 07-10, 12-14 and 17 (120 items in Block's manifest): Block asked Claude to make them (2026-12-18) following the style rules, hand-built in the style of his sheet 12 ground picture; icons and ground models come from the art generator's `items_sheets_voxel.py` (ground models through `VoxelItems`, like sheet 11).
      Waiting on Block's review of the previews (previews/item-sheets/ in the project files).
    - **Every model and texture is blocky voxel (decided by Block, 2026-12-18):** "All models and textures should be using a blocky voxel style"; some art packs were sent without checking the style.
      An audit of every `.glb` on main (share of each model's surface that is flat box faces) found only sheets 15 and 16 (30 models) fully blocky; sheets 01-06 (82), the primitive tool pack (32), the farming (30), foraged (17), fireplace (4), sled (2), tall grass (4) and birch and oak (4) models are smooth or rounded.
      The list is `previews/art-audit/smooth_models_2026-12-18.md` in the project files.
      **How (decided by Block, question 580):** automatic conversion was tried and dropped (too fine at 32 cells across, details lost at 16 and 12).
      Models are hand-built in the style of Block's sheet 12 ground models: flat clean tones, thin parts one cell thick, cord bands and flake scars.
      Done: the 32 primitive tool pack tools, in the hand and lying on the ground (generator `tools_voxel.py`, `assets/models/voxelized.json`).
      Done (asked for by Block, 2026-12-18 22:44 UTC; first draft, branch `claude/project-thread-kezgxs`): sheets 01-06 (76 items), the foraged-food pack (16 items) and the farming pack's items (9, plus the held wooden hoe), with new icons, from the art generator's `items_packs_voxel.py`.
      Ground items are box models (`VoxelItems`); torches, the fat lamp, the incisor chisel and the hoe are cells in their pack model's frame (`voxelized.json`), so their grip and flame stay where they were; placed hives and bags draw the same box model.
      Previews: `previews/pack-voxel/` in the project files.
      **Delete the replaced smooth files (decided by Block, 2026-12-19, question 700; done, branch `claude/project-thread-kezgxs`):** the 104 `.glb` files of sheets 01-06, the foraged-food pack and the farming pack's items, with their `.import` files, are removed, and the `held.<id>` entries that still name them (held torches, fat lamp, incisor chisel, hoe) point at the voxel models instead.
      **Wild barley and einkorn plants (decided by Block, 2026-12-19, question 701; done, branch `claude/project-thread-kezgxs`):** the farming pack's 20 growth-stage models are hand-built in the same voxel style (two variants per stage), shown to Block as previews first.
      **The last smooth packs (decided by Block, 2026-12-19, question 702; done, branch `claude/project-thread-kezgxs`):** all four groups go voxel: the campfire stages (4), travois and sledge (2), tall grass clumps (4) and pack birch and oak (4), with previews first; trees and tall grass are done in step with the threads that own them.
      They are voxel scenes (art generator `scenes_voxel.py` -> `assets/models/voxel_scenes.json`) in their pack model's frame, with its part names and marker points, so fire stages, cargo points and clump sizes work as before.
      Previews: `previews/pack-voxel/scenes_before_after_v3.png` in the project files; Block: "implement these" (2026-12-19).
      The smooth crop, campfire, hauler and tall grass files are deleted; the birch and oak `.glb` files stay (Block, 2026-12-19: "dont delete the trees yet").
      **Trees stay the pack models (decided by Block, 2026-12-19 04:09 UTC: "use the last tree models"):** after the voxel birch and oak went in (PR 275), they are drawn from the v04 pack models again, with their old far views; the voxel trees stay in `voxel_scenes.json`, unused.
      Block's sheet 11 reference (2026-12-18: unfired and fired pottery, potsherd, grog, lidded bark box, bark water container, the four maps, the cattail roots, each with its shape on the ground) is the target look for those items.
    - **Ground items match their voxel icons (asked for by Block, 2026-12-18; first draft, branch `claude/project-thread-wjeas5`):** items whose approved voxel icon had no model lay on the ground as plain shapes.
      They now lie as the same box model (`VoxelItems`, `assets/models/voxel_items.json`, written by the art generator's `export_voxel_items.py` from the icon generators and `sheet11_voxel.py`): the pottery extras, goat and sheep hides, kid, lamb, wool, manure, compost and the compost bin, paints, malachite powder, shale slab, rain capes, clothes and tool racks, log pail and dugout trough, and Block's sheet 11 items (53 in all).
      Faces are crisp square pixels from `voxel_pixel.gdshader` (no texture file), about 16 across a piece like the icons.
      Crushed ore, picked ore and fireclay, the last plain shapes on the copper path, followed (copper path polish, asked for by Block, 2026-12-18): new icons and ground models from the art generator's `copper_ground_voxel.py`, built with the sheet builders so they sit beside copper ore, malachite grains and clay.
      Tools on the ground lie flat as their hand-built voxel models (question 580).
    - **Last non-voxel item art (asked for by Kyle, 2026-12-19: "look for any textures that are not voxel based for items ... gen new models keeping the same art style"; first draft, branch `claude/project-thread-hiqsch`):** an audit of every item's icon, ground look and held look found three gaps.
      The 32 pack tool icons were still renders of the smooth pack models (their models went voxel under question 580): they are rendered from the voxel cells.
      The held ground axe, ground adze and panning dish were smooth built models: they are voxel cells made from their ground models, checked against the chop motion in first person (asked for by Kyle, 2026-12-19: "make sure the animations work").
      The items lying on the ground as plain shapes (the cloth and spinning items, the loom, travois and sledge) are left to Block's ground items work (question 950 and on), which covers them.
      Previews: `voxel-items/` in the project files.
      **Decided (Block, 2026-12-20, Q960):** the 32 smooth tool pack `.glb` files, the mussel shell `.glb` and `HeldModels.pack_model`'s `.glb` fallback stay for now, unused.
    - **A better club model and texture (asked for by Kyle, 2026-12-20: "add notes for better club texture" ... "or model"; notes only, not built yet):** the club (`club` in `data/items.json`, a seasoned oak `improvised` tool) looks like a plank, not a club.
      Now: its voxel cells (`club` in `assets/models/voxelized.json`, from the art generator's `tools_voxel.py`) are a straight square rod 7 × 6 cells (about 14 × 12 cm) across and 34 cells long, with a head that is the same width as the grip.
      It has three flat tan tones laid in evenly spaced bands, so it reads as a striped post, with no bark, no grain, no knots and no end grain.
      The icon (`assets/textures/items/club.png`) shows the same flat bar lying sideways.
      The old smooth held model it replaced (`HeldModels` "club") had the right idea: a hardwood branch thickening into a root knob, bark left on the grip, peeled wood on the shaft.
      Suggested target (a suggestion, not yet agreed; questions 1080 to 1083): a thin grip about 4 cells across that swells along its length into a lumpy head about twice as wide, made from a branch with its root knob, in the sheet 12 style (flat clean tones, one cell for thin parts).
      Bark tones on the grip, paler peeled or scraped wood toward the head, a few darker knot cells and a lighter end-grain face on the head instead of even stripes.
      The icon, the held model and the model lying on the ground all change together, and the held model is checked against the strike motion in first person, like the voxel items pass.
      New art is shown to Kyle and Block as previews before it goes in.
      **Decided (Block, 2026-12-21, questions 1080 to 1083):** a carved club with a smooth even taper and a rounded head, bark on the grip and peeled wood on the head, one oak look whatever the wood, and the throwing stick and the mallet get the same pass so all three match.
      Preview shown to Block (`club-tools/` in the project files) and approved ("those are good", 2026-12-21); built: the three voxel models and icons are in (`tools/items/club_tools_voxel.py`, branch `claude/project-thread-ooiaz7`).
      **Decided (Block, 2026-12-20, Q962):** the voxel tools' chert is warmed to the game's slight red (`HeldModels.CHERT_RED`), so it matches chert elsewhere (on main in PR 295).
    - **Sphagnum moss as a moss cushion (asked for by Kyle, 2026-12-20: "sphagnum moss looks like long grass it should have its own model"; first draft, branch `claude/project-thread-4vn1u5`):** sphagnum was a crossed sprite, the same shape as the grasses and rushes beside it.
      Near the camera it is now a low voxel cushion in the plant-model way (`plant.sphagnum_mature` in `data/textures.json` models): a lumpy hummock about half a metre across and up to its 0.15 m height, topped with little two-by-two groups of moss heads.
      It follows real bog moss: one look is green and yellow-green (like S. palustre), the other mixes wine red and rose heads with green (like S. capillifolium), over brownish stems and peat at the foot.
      A picked patch is drawn low and grows back to full height, as its sprite did; beyond 40 m the sprite still shows.
      Previews: `sphagnum/` in the project files.
    - **Wild plants easy to tell apart (asked for by Block, 2026-12-20: "Plants need distinct clear visuals to make them identifiable"; done, branch `claude/project-thread-ays8ww`, report `docs/report/2026-12-20-plant-looks.md`):** the eleven wild plants that were only painted sprites (nettle, ramps, dandelion, plantain, yarrow, mullein, rushes, reeds, cattail, hazel coppice, willow) read as more grass and went black a few metres off.
      **Decided (Block, 2026-12-20, on the preview card):** every stage of each gets two voxel looks with the real plant's shape and key colour (`tools/plants/plants_voxel.py`), and far plant sprites keep their colour and shape (shader fix).
      Previews: `plant-looks/` in the project files.
      Open: questions 1150 to 1152 (grass around low plants, grass seed heads like ripe grain, far sprites redrawn from the models).
    - **A better mullein (asked for by Kyle, 2026-12-28: "needs better model"; built on branch `claude/project-thread-7nt90u` (pull request 1105); Kyle on the previews, 2026-12-28: "better"):** the flowering plant read as a square post with yellow squares on it.
      It is now a rosette of separate broad woolly leaves, leaves clasping the stem and shrinking up to a tapering bud spike set with five-cell yellow flowers; in seed it is a rough brown club on a dry stalk with limp leaves.
      Looks only: heights, stages and what it gives are unchanged. Previews: `mullein/` in the project files.
    - **Far plant sprites, grass seed heads and far trees (asked for by Block, 2026-12-21, questions 1122, 1151, 1152; previews shown and "Build all three" chosen; built, branch `claude/project-thread-3sr0jy`, report `docs/report/2026-12-21-far-plant-tree-art.md`):**
      Far plant sprites are baked from each voxel model, two per stage, so near and far match (`tools/plants/far_sprites.py`; each sprite is a square frame the size of its model, `sprite_frames` in `data/far_art.json`).
      Tall grass seed heads are purple-brown and feathery, so ripe grain is the only gold in a meadow.
      Pine, spruce, elm and yew are drawn from their parts within 60 m and as baked far views beyond (`tools/trees/bake_built_impostors.gd`, `far_trees` in `data/far_art.json`): 330 trees past 55 m went from about 1,070,000 triangles to 660.
      **Decided (Block, 2026-12-21, on the previews card):** all three go in, the trees with a 60 m hand-over.
      Dotted crowns at the hand-over (Block's F10 run, 2026-12-26): the far views' spring brightness, parts fading by their tree and the dither's texture reads were fixed and the band narrowed to 6 m (pull request 885, merged on Block's word before his look on a graphics card, 2026-12-26: "can we merge that now and go back to it if it needs testing").
      With the voxel trees the dots came back larger (the far view was brighter than the model and a different shape): the hand-overs now overlap and the far view's light matches (asked for by Block, 2026-12-28; first draft on main with the wind below, `docs/design/voxel-trees.md`).
      Still to check on a real graphics card: the dots left in the last 2 m before the far view; if they still bother, the options are an instant swap (no dots, a small jump) or handing over further out (costs frame time).
      Open: questions 1421 to 1423 (spring shoots on far evergreens, ripe grain colour, far sprite brightness).
      **Answered (Block, 2026-12-21):** question 1422 (b), ripe grain a little more golden; built on main after Block approved the previews (`tools/plants/golden_grain.py` recolours the four ripe cereal models, `scenes_voxel.py` carries the same colours, the ripe far sprites are re-baked).
      Still smooth, not items: some placed pieces are built from round parts in code (traps, sap spouts, racks' poles, the placed loom, rope on the haulers, fire stones; question 961).
      **Decided (Block, 2026-12-20, Q961):** placed pieces built from round parts are rebuilt in the voxel style, a group at a time, with previews shown to Block first.
      Built (both questions) on main, each group shown to Block on its preview first (`voxel-pieces/` in the project files): traps, sap taps, rack and loom frames, the haulers' traces, loads and lashed logs, the fire's lay, tinder, sticks, stones, coals and pot packing, and stores and work pieces (placed baskets and sacks, pit bundles, the drying rack, mortar, compost bin and pit liner).
      The voxel tools' chert is grey times `CHERT_RED` at full strength, icons re-rendered.
      **Decided (Block, 2026-12-21, Q1030):** sap bores and scars go on the drawn trunk's surface, not at the tree's radius; built (`TreeBark`, `SapViews`) on main.
      **Decided (Block, 2026-12-21, Q1031):** leave the unused round-part fallbacks as they are.
    - **Young animals have their own look (asked for by Block, 2026-12-18; first draft, same branch):** young were the adult model shrunk, so a duckling had the drake's green head, a piglet tusks and a lamb horns.
      Now ducklings and goslings are down-covered chicks (dark brown and yellow, olive-yellow) with big heads and dark bills, piglets are striped with no crest or tusks and a short snout, kids show horn buds and lambs no horns, both with big heads on long legs, and wolf pups are darker with a big head, short muzzle, big paws and a short tail (`AnimalModels`, `ctx["young"]` from `Husbandry.is_young`).
      Carcasses first kept the adult look; since Kyle's ask (2026-12-20) a young one's carcass keeps its young look and size, so a killed piglet isn't a full-grown boar's body.
    - Terrain: Block's terrain albedo pack (bedrock, limestone top and side, chert rock and rubble, both sands, gravel, clay, and the loose sand, gravel, clay and limestone rubble) replaces those 13 block textures at 64 px.
      The pack's large soft blotches are toned down so a repeat per block doesn't read as a grid.
      Block's later colours are kept: chert slightly red, clay grey.
  - Knapping and carving look (asked for by Block, 2026-12-17: "Knapping and carving systems need to be improved visually"; first draft, previews shown to Block): on the craft panel the stock is drawn in its own material (`CraftLook`: the stone or wood detail art tinted by the item colour, as one piece with chamfered corners and a bevelled rim), knapped edges show flake scars and untouched nodule edges a pale cortex, carved edges show fresh pale wood and the rest bark, the outline to keep is a dashed gold line, stock to remove is shaded, risk is an amber or red rim, flaws are hairline cracks, and each strike throws chips or shavings.
    Knapping and carving also happen where the piece lies (Block chose "both": work it in the world and push the look further): once a recipe is chosen with E, aiming at the piece picks a cell (`WorkpieceModels.cell_at`), the player draws it as a box (white to strike, amber or red by risk, gold on the outline, dim when it can't be struck) and left click strikes it through `request_craft_strike` with chips and a sound; stock outside the outline is darker on the piece itself.
    The panel still picks the recipe, places the outline and can strike too.
    In the world a pattern workpiece is one shaped piece (`WorkpieceModels`: a lens-shaped, flat-faceted biface for stone, a rounded barked stick for wood, thickest inside and thin at the rim) with the struck-off flakes or shavings lying round it, in place of a cube per cell.
    **Ground crafting models (Block's playtest, 2026-12-20: "many models are missing like hides, scraped hides, chert changes drastically from world model to crafting, knapping and carving are too small"; branch `claude/project-thread-09ztx3`):** the shaped piece is now built of cubes in its stone's or wood's own colours (the knapping stone's ground palettes, `knap` in `data/items.json`), its cells are larger (7 cm stone, 6 cm wood), and every other workpiece draws its stock's ground model instead of a placeholder shape (hides, scraped hides, all steps and repair work, the clay beside a coil pot).
    Size and what an assembly shows were questions 1180 to 1182 (`docs/questions/q1180-ground-crafting-look.md`), answered by Block on 2026-12-21: keep the sizes, and draw the parts already taken beside the stock during assembly (built, branch `claude/project-thread-ooiaz7`).
    Status: built; full smoke and boot tests pass; before/after previews shown to Block (`/mnt/project-files/previews/ground-crafting/`); waiting on review and questions 1180 to 1182.
    **Knapped stone easier to read (Block, 2026-12-25, after playing the build from main b2bbe186: "Knapping voxels are to unclear some voxels look gone when they aren't"):** first draft on main (pull request 871): stone cells still there stand at least two cubes tall, the stone's edge cubes are drawn lighter, stone waste is no longer darker, and the flakes are smaller, thinner and lie outside the blank (`docs/design/crafting.md`).
    Block approved the before and after pictures (2026-12-25: "Good"; `/mnt/project-files/previews/knapping-readable/`).
    Looks only.
  - Water look (asked for by Block, 2026-12-18: "Improve water textures"; first draft, previews shown to Block): water is tinted by its depth (clear and green-brown in the shallows, dark blue-green further out; the mesher writes each top corner's depth and bank share into the water UVs, `ChunkMesher._water_corner`), ripples are drifting gradient noise that follows the current, a broken foam line laps the banks, fast water gets foam streaks along the current, and white water churns wherever the surface steps down a block (the flow map's blue channel, `ChunkRenderer.white_water`) and streams down falling faces.
    Dams (thread "Build world generation phase 2", branch `claude/worldgen-dams`) feed it through the column flow data, `VoxelWorld.flow_changed` (rebuilds the flow map) and `VoxelWorld.spill_at` (extra white water at a spill or wheel race), both read only if present.
    Looks only.
  - Felling look (asked for by Block, 2026-12-18: "Felling tree visuals need improvement"; Block chose the whole moment; first draft, previews shown to Block): a tree being chopped shows each side's cut on the bark as a notch mouth (pale floor, shaded roof) that grows with the cuts, the back cut as a dark kerf creeping round the trunk, and wood chips on the cut sides (`FellingViews.cut_mesh`, `chips_mesh`; fitted to the trunk as drawn, built polygons or an art-pack model, `trunk_profile` / `model_profile`).
    When it is felled the whole tree, crown and all, turns on its hinge, gathering speed like a real stem (`FellingViews.fall_angle`, sped up by `FALL_RATE`), bounces, raises dust and leaves, and its crown sinks away while the log appears (`EntityViews._start_fall`, `_step_falls`; an art-pack tree falls without what lies below the cut, `keep_above`).
    Stumps have low root flares, hinge splinters and chips, logs broken-off limb stubs.
    Looks only.
    Not built: a thud sound.
  - Animal look (asked for by Block, 2026-12-18: "Use these as reference to improve all the animals", with a 14-picture reference sheet; first draft, previews shown to Block): every species is rebuilt in the references' chunky pixel style: its own pixel coat (`surface.coat_<species>`, bigger pixels on bigger animals), markings as boxes (fox bib and black socks, wolf pale socks, mallard green head, white ring and blue speculum, boar crest, snout disc and tusks, beaver incisors, deer bibs and rump patches, perch bars and red fins, trout and pike spots, grouse brow and fanned tail), a segmented eel.
    Carcasses, skinned carcasses and young use the same models.
    Not built: a hen mallard look and seasonal coats.
  - Farming art pack (made by Block, farming_assets_v01, 2026-12-17): his 3D models replace the generated farming art.
    Wild einkorn and barley draw as his crop models (young, mature, ripe, two clumps each) within 40 m of the camera, the full-detail meshes within 14 m and his lighter LOD1 meshes beyond, then the old sprites; the nine farming items lying on the ground use his item models near the camera; the held wooden hoe is his model; his tilled soil albedo and ten icons are scaled down to 64 px.
    Models are listed in `data/textures.json` "models" (`BlockTextures.model`, loaded by `ModelMeshes`, drawn by `EntityViews` in one MultiMesh per model file).
    His normal and roughness maps aren't used (blocks are albedo only).
    Built on `claude/m5-farming-art`.
    Open: question 140 (texture size of model packs), and big sown fields haven't been profiled on the minimum spec yet.
  - Ground items (asked for by Block, 2026-12-19: "A lot of items are either hard to see or still need texture when placed on the ground", naming bones and grass; first draft, previews shown to Block): every item now lies on the ground as a model.
    The last 62 that were one-colour shapes (copper tools, moulds and castings, furnace parts, crucible, fireclay pot and bricks, cloth and spinning items, antler pick, stone maul, sluice) are voxel box models built from their icons' boxes (art generator `ground_missing_voxel.py`), and a travois or sledge set down as an item is its voxel hauler model.
    Small things are drawn larger on the ground only (`GroundLook`: up to 1.6x under 12 cm, easing to life size at 60 cm), tall grass where something lies is drawn pressed flat (`TallGrassView`), and fresh cut grass is paler than the turf with pale cut ends.
    Block chose both the size boost and the pressed grass (decided by Block, 2026-12-19, questions 950 and 951).
    Built on `claude/project-thread-o1hqt3`; open: cloth item sizes on the ground (question 952).
    **Decided (Block, 2026-12-20, Q952):** cloth and spinning items lie on the ground at their real sizes (as built).
  - Partly done: none in this area.
  - Next: each new species needs an `AnimalModels` entry (a `_<species>` builder, a `LOOK` row and `has_model`; the smoke test fails without one), in the same box style.
    Species already planned by Block: pike, perch, eel, ducks, geese, beaver, red and roe deer, boar, fox.
    Each new item or placed piece ships with its art (Block's rule).
  - How the art is made: Python generators (numpy and PIL) render at 256 px and scale down to 64 (`texlib.py`, `surf.py`, `plants.py`, `icons.py`, `animals.py` and others), kept outside the repo; ask Block for them.
    Previews are rendered headless under Xvfb with a throwaway SceneTree script copied into the project as `_shot.gd` and deleted afterwards (never commit it or its `.uid`).
- **Placed piece colours (Block, 2026-12-21):** placed voxel pieces drew about twice as pale as ground items; fixed so they match the flat-colour ground items (a double sRGB conversion in `VoxelShapes.mesh`, `MillViews`, `DriveViews` and `WorkpieceModels._toned`).
  Branch `claude/project-thread-xz16um`, previews approved by Block (`/mnt/project-files/previews/placed-colour/`, Q1580 answered: match the flat-colour ground items); cell ground items and haulers dimmed to match too (Block, Q1581).
- **Flint look (Block, 2026-12-22: "flint textures need to be fixed"; built, branch `claude/project-thread-5gxk5w`):** flint tools had been drawn in a flat, cold blue-grey that read as slate.
  **Decided (Block, 2026-12-22):** flint is black glass with its facets kept (chosen from four looks in `/mnt/project-files/previews/flint/`), which agrees with Kyle's black flint (PR 436, the same day).
  Tools knapped from flint go along a dark-to-light ramp (`look.ramp` in `data/materials.json`, `StoneLooks.tone`); the nodule and core icons and ground models were redrawn near-black with ripple rings on the broken face; the knapping piece, guide picture and guide text match.
  Block approved the built look in the game and the field guide picture ("that art is good", 2026-12-22).
  Question 1940: first draft on main (pull request 690).
  The broken faces of chert, flint, obsidian and quartzite show ripple rings. Question 1941 remains open for the lighting pass on pale stones and sky fill.
- **Chert and flint told apart (Block, 2026-12-22: "chert stone and flint need different models"; built, branch `claude/project-thread-nlgilh`):** both stones had been the same knobbly nodule in the same cream rind, so on the ground only the small broken end told them apart.
  The chert stone is now a flat block broken out of its bed, tan-skinned, warm grey-brown and banded where it is broken, and the chert core takes the same warm banded tones; flint keeps the nodule Block approved; flakes and tools already differed (warm chert, black flint).
  Previews: `/mnt/project-files/previews/chert-flint/`; Block approved the look (2026-12-22).
- **Wild plants (built):** ramps, cattail and dandelion sprites join nettle, and each species has a `height_m` in `data/plants.json`.
- Open questions: see 18–20 under "Open questions".

## Item names

- **Name check (asked for by Block, 2026-12-21; pull request 390):** uncommon, regional or ambiguous names are listed with plain suggestions in `docs/report/2026-12-21-item-name-check.md`, grouped as questions 1780 to 1793 (`docs/questions/q1780-item-names.md`), all answered.
  The renames are built on main (pull request 408, `docs/report/2026-12-21-item-renames.md`): display names only (item, block and plant IDs stay, so saves keep loading), with the guide, recipes, design pages and name checks in the tests updated.
  Earlier renames of this kind: the knapping stone and the charcoal mound.
  **Decided (Block, 2026-12-21, question 1780):** only "Leister (fish spear)" is renamed, to "Fish spear"; the other handle and tool words stay.
  **Decided (Block, 2026-12-21, question 1781):** Withies becomes "Willow rods" and Pole travois becomes "Pole drag sled"; Block's own building words (wattle, daub, cob, boughs, pole upright, tamping rammer) stay.
  **Decided (Block, 2026-12-21, question 1783):** Einkorn wheat, Bog moss (sphagnum), Hazel thicket, Grey goose, Mallard duck, Wild leek (ramps) and Plantain weed.
  **Decided (Block, 2026-12-21, question 1782):** Copper ingot (was Copper cake), Crushed pottery (grog), Hoof fungus and Fungus tinder (were Horse-hoof fungus and Amadou); Fireclay tuyere, Potsherd and Stone mortar stay.
  **Decided (Block, 2026-12-21, question 1787):** the stone and ground names all stay (Chert, Pyrite nodule, Malachite, Sod, Stalagmite and the rest).
  **Decided (Block, 2026-12-21, question 1791):** "chinked" goes, because it resembles a slur; the word is "packed": Packed log wall, Moss-packed and Clay-packed dry stone, "Pack the gaps".
  **Decided (Block, 2026-12-21, question 1790):** Rawhide strip (was thong), chipped (was pecked) and unfired clay (was greenware); dehair, leach, smudge, riffles and burnish stay; temper becomes filler (the clay additive; temper also means hardening metal).
  **Decided (Block, 2026-12-21, question 1784):** Porridge (was Gruels), Stomach boiling bag, Comb with bee grubs, Bee glue (propolis), Beaver musk (scent lure), Soft feathers (down) and Feather bedroll; Fur mitts and Acorn grits stay.
  **Decided (Block, 2026-12-21, question 1785):** Spinning wheel (was Great wheel), Twine (was Plied twine), Rope (was Laid rope), inner bark (was bast) and "soaked and dried (retted)"; Cordage, whorl and warp-weighted stay with a guide gloss.
  **Decided (Block, 2026-12-21, question 1786):** Drive shaft (was Line shaft) and Rope-making frame (was Rope walk jack); the rest stay.
  **Decided (Block, 2026-12-21, question 1789):** British spellings stay; names put the plain word first with the old word in brackets.
  **Decided (Block, 2026-12-21, question 1792):** "winnowing" goes: Grain-tossing basket, toss, Tossed.
  **Decided (Block, 2026-12-21, question 1793):** Roughed-out adze head becomes "Rough adze head".
- **Wording review (asked for by Block, 2026-12-23; on main, pull request 524):** every name and line the player reads (recipes, hints, HUD, menus, options, field guide) checked for jargon, one thing with two names, spelling, units written as words and over-long text, in `docs/report/2026-12-23-wording-review.md`.
  The changes are grouped as questions 2700 to 2710 (`docs/questions/q2700-wording-review.md`), all answered by Block on 2026-12-23.
  Each group Block approves is applied as its own commit, display text only (IDs stay).
  **Decided (Block, 2026-12-23, question 2700):** the missed 2026-12-21 renames are finished (chip for peck, crushed pottery for grog alone, ingots for cakes, Rope-making frame, rafter, bog moss, wild leek, rough and fitted digging sticks), but "ret" and "retted" stay in running text.
  **Decided (Block, 2026-12-23, question 2701):** one name for one thing, with the bark container item renamed "Bark pot".
  **Decided (Block, 2026-12-23, question 2702):** crafting jargon becomes plain words (material for stock, strands for plies, load for charge, pours for lots, Dead and dry for "Dead, sound", piece for a half-block cell outside the crafting grid, and the rest in the report), while knap, weft and warp stay with a short note the first time each appears.
  **Decided (Block, 2026-12-23, question 2703):** the machine and building words (breastshot, helve, battens, "flush" and the rest) stay as they are.
  **Decided (Block, 2026-12-23, question 2704):** keys spelled out ("Hold left click", "Right click"), percentages instead of multipliers, pitch named low, even or steep.
  **Decided (Block, 2026-12-23, question 2705):** guide distances use the unit tags so the US setting applies, and lines with litres or horsepower are reworded without a number.
  **Decided (Block, 2026-12-23, question 2706):** guide lines that describe the game as it was ("later in M4.1", flour later, sent back to the start, the one limestone hill) are brought up to date.
  **Decided (Block, 2026-12-23, question 2707):** the co-op network words stay but come after plain words ("Let my router open the way in for players (UPnP)"), with one guide line on public IP and port forwarding.
  **Decided (Block, 2026-12-23, question 2708):** every graphics option has a one-line tooltip, the hard option labels are reworded, and "MSAA" and "F6 debug" are no longer shown (F6 still opens the debug menu, listed in F1).
  **Decided (Block, 2026-12-23, question 2709):** the small spelling and style slips are fixed (draught, feeds, potsherds, three odd sentences).
  **Decided (Block, 2026-12-23, question 2710):** the two longest guide pages are split (Lighting a fire and Keeping a fire; Shafts, gears and belts and Machines), the inventory and Join help keep only their first lines, and recipe names keep their parts in brackets.
