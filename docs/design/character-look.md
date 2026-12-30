# Character customization (first draft)

Asked for by Block (2026-12-23): "we need to add character customization".
Block chose the look's contents (question 3200 b: the look plus height and build) and when it is set (question 3201 b: once per world, then locked).
Block asked for the creator to be "easy to understand and follow the style in place", and for more beards and hair styles, "especially a long shaggy beard" (2026-12-23).
Open questions: `docs/questions/q3200-character-look.md`.

## What a look is

- A player's look is kept in `players[pid]["look"]` (`PlayerLook`):
  - `skin` (0 to 5: Fair, Light, Medium, Olive, Brown, Dark) and `hair` (0 to 5: Black, Dark brown, Brown, Auburn, Blond, Grey);
  - `style`: `short`, `long`, `tied` (tied back), `cropped`, `shaggy`, `braids`, `topknot`, `shaved`, or `""` for the body's own;
  - `beard`: `none`, `stubble`, `moustache`, `goatee`, `short`, `full`, `shaggy` (the long shaggy beard);
  - `eyes` (0 to 3: Dark brown, Brown, Blue, Green);
  - `height` (0 to 4, Short to Tall, a scale of 0.94 to 1.06 on the whole body; 2 is the old height) and `build` (`slim`, `average`, `stocky`, how broad the body and limbs are).
- Face shapes (Block, question 3202): four brows (straight, heavy, arched, thin), four noses (straight, small, broad, hooked) and four jaws (average, square, long chin, pointed chin), each a layer of the rigged people (`head_<jaw>`, `nose_<nose>`, `brow_<brow>`); the short, full and shaggy beards have a cut of their own for a square jaw and for a long chin (`beard_full_square`).
  Preview: `/mnt/project-files/previews/player/customization/face_shapes_v1.png`.
- Height and build change play a little (Block, question 3203; `BodyBuild`, numbers in `data/classes.json` "body"): each height step from average reaches and sees from 4% further and higher or less, and gets hungry 2% faster or slower; stocky carries 8% more before a load slows it and is 5% hungrier, slim the reverse.
  Reach is read by the player's aim (`Player._update_target`) and the authority's reach checks (`_in_reach`, setting things down), the eye by the camera and `GameAuthority._eye`, carrying by `load_speed_factor`, hunger by `PlayerSurvival`.
  The creator spells it out under the Build row (`BodyBuild.lines`).
- The body (male or female, Block, Q62) stays in `players[pid]["body"]`; the creator sets it with the look.
- `PlayerLook.sanitize` cleans any look (numbers clamped, unknown names dropped); `PlayerLook.of(player)` folds the body in and fills the style from the body (short for male, long for female, the old hair).
- With no look the body keeps the old look: medium skin, brown hair, dark brown eyes, no beard, average height and build.
- Skin tones and hair colours are tints on the `surface.player_skin` and `surface.player_hair` layers: the target colour over the layer's mean colour, per channel, in linear light (`PlayerLook.skin_look`, `hair_look`).
  Stubble (the stubble beard and the shaved head) is the hair layer in a colour between the skin and the hair (`stubble_look`).

## Drawing it

- `PlayerModel.build(worn, mat, body, look)` swaps the `SKIN`, `HAIR` and `EYES` looks for the player's own wherever a part asks for them, so garments that show skin follow too.
- Height scales the whole model; build scales the hips' width and depth (so the torso, limbs and every garment follow) and scales the neck back, so the head keeps its size.
- **One skeleton, many layers** (Block, 2026-12-28; `PeopleRig`): the body, each garment, the head, nose, brows, hair and beard are skinned meshes on one `Skeleton3D` (`PlayerModel/rig`), so an elbow bends as one surface and a skirt follows the legs.
  The layers are in `assets/models/people/people_male.glb` and `people_female.glb`; hair, beards, shoes, mitts and the hat fit both bodies and are only in the male file; each body has its own heads and noses.
  They stay chunky and flat sided (Block, 2026-12-18: every model is blocky), and limbs, chest and skirt taper.
- **What is posed**: the joints are still the named pivots (`hips/torso/shoulder_l/elbow_l` and so on), so every motion, stance, held tool, belt and pack works on them.
  `PeopleSkeleton.follow` copies the joints' transforms onto the bones each frame after everything else has moved them; a person standing still costs only the comparison.
  Something outside the running tree that poses a body calls `follow` itself; `PeopleRig.posed` and `bounds` say where a layer's corners are, since a skinned mesh's own box is where it was modelled.
- **Cloth over the legs** hangs on five more bones (`PeopleSkeleton.DRAPES`): a skirt's front goes up with a raised thigh and hangs while the leg is behind, its back does the reverse, and a cloak's back goes with whichever leg is further behind, so a person who sits keeps the skirt down behind them.
- **What an item puts on**: `PeopleClothes.layers_of(item, material)` (class tunics in `ClassClothes`) lists layers with a look for each slot, a slot being the material name of one surface (`cloth`, `band`, `cord`, `bone`), so one mesh serves every fibre, hide and dye.
- **Stiff things** (belts and what hangs from them, packs, the map at the hip) are still boxes under their joint, built in `PlayerModel`.
- **Changing or adding a shape**: edit `tools/players/rig/people_shapes.py` (sizes, where each face lies on the sheet, which bones each corner follows), then run `python3 tools/players/rig/people_shapes.py` and `node tools/players/rig/make_people.js`, which builds the two Blockbench projects (`people_male.bbmodel`, `people_female.bbmodel`) in the web version of Blockbench and exports the `.glb` files; it needs only the internet and Playwright's browser.
  A shape changed by hand in Blockbench is exported with `node tools/players/rig/make_people.js --export`, but the next run of the shapes script draws over it, so put a lasting change in the script.
- **Painted detail**: each part lies at its own place on `assets/textures/player/player_sheet.png` (128 texels a metre; `data/player_sheet.json` says where, `GameData.player_sheet`), a grey sheet where the middle grey changes nothing, lighter and darker shade the part.
  It holds the soft shadows, seams, stitches, worn edges and mud; the colour still comes from the garment's or skin's tile and tint, so dyes and skin tones need no sheet of their own.
  `tools/players/player_sheet_art.py` draws the sheet, the face picture and the layout; run it from the repository root after changing a part's size.
  Single light or dark texels read as noise on a body, so mud and wear are drawn in clumps.
- **Shader**: `player_surface.gdshader` (body and clothes) and `player_head.gdshader` (heads) share `player_surface.gdshaderinc`: the tile laid along the sheet (`rigged`) or projected on a stiff part, the painted sheet, darker toward a part's foot, a faint light round the edge, and the material's shine (`PlayerModel.ROUGH`: fur and cloth 0.95, leather 0.72, bone 0.35, Block's numbers; skin 0.88, raised from 0.65 by Block, 2026-12-28; hair 0.8); the light round the edge is 0.3, and 0.1 on skin (`PlayerModel.RIM`).
- **Face**: plain and blocky, all eyes and brows (Block, 2026-12-28: the first faces "look too much like dolls", the second try was "to realistic", the third "closer but still looks wrong, use vintage story as reference").
  Vintage Story is the reference for the look only: proportions, how much a face carries and how hair sits, seen in public screenshots; every shape and texel is this repository's own.
  The head is a plain box, which only the chosen jaw changes at its foot; the nose is a plain block (`NOSES` in `people_shapes.py`), each brow two thick blocks, straight or a little weary and never angled inward, and the ears lie flat (in the `nose_<nose>` layer).
  The face is laid out in cells two texels square, 18 rows of them, from a reference sheet Block sent (2026-12-28, its Style B; `head()` in `player_sheet_art.py`): hair to row 3, forehead rows 4 and 5, brows row 6, the lid's shadow row 7, eyes rows 8 and 9, a tired shade row 10, the nose rows 9 to 11 with its shadow in row 12, the mouth row 13.
  Each eye is two cells of iris, nearly black under the lid and the iris's own colour below, with one muted grey corner on the outer side only, dimmer in darker skin; there is no pupil, glint or wet shine.
  The skin is clean and matt, with soft shading only: under the hair, down the sides and at the foot of the jaw, whose corners are cut a little; no lines, planes or lips (Block, 2026-12-28: "Strip out the overly realistic portrait anatomy").
  The mouth is a flat line six cells wide in darker skin, darker at its ends, over a shadow on the chin.
  Face paint is rubbed on: strongest in the middle, fading at its edges, with the skin's shading showing through.
  The head is drawn on a box 36 texels a side and then fitted to the body with everything worn on it (`HEAD_FIT` in `people_shapes.py`), narrower and a little lower, since it looked "out of proportion" (Block, 2026-12-28).
  Skin and hair are cells of two texels on the sheet, with only part of their tile showing over the plain colour (`PlayerModel.TILE_SHARE`).
  A woman's face (`head_f` on the sheet, the lower half of `player_face.png`) is the same with calmer skin.
  `PlayerFace.head_material` paints the eyes, stubble and a class's face paint on the head; the short, full and shaggy beards have stubble under them too, so no bare skin shows between their locks.
  `PlayerFace.set_blink(model, amount)` shuts the eyes (0 open, 1 shut) through a per-instance value, so it needs no material of its own.
- **Sharing**: everyone wears the same layer meshes (kept on the scene tree for the session, `PeopleRig.layers`), and `PlayerMesh.shared` keeps one material per look and one mesh per stiff box while anything on screen uses it, by weak references in `Engine` metadata.
  A bare body is 6 draws, one in the starting clothes 16 and a fully dressed one 41 (31, 55 and 88 with the stiff parts of pull request 1145's first step).
- **Dreary, not cheerful** (Block, 2026-12-28): `grim` in `player_surface.gdshaderinc` drains and darkens what a person is made of, clothes and hair by 0.45 and skin by 0.18 so faces stay warm (`PlayerModel.GRIM`), and `soot` in `player_sheet_art.py` rubs dirt into the sheet in clumps of three texels, most at hands, feet and hems (`SOOT`, `GRIME`).
  Clothes keep enough colour to tell hides, fibres and dyes apart.
- **Hair and beards** are built of straight blocks in tufts (`strands` on the sheet), with a fringe of seven wide locks (`FRINGE`), long at the temples: a layer for each style (`hair_short`, `hair_braids`, ...) and beard (`beard_full`, ...); a bun or top knot is left off under a hat (`hair_tied_hat`, `hair_topknot_hat`), and stubble is painted on the head, not a mesh.
- Every face of the head, hair and beard sits clear of the others' planes, or they flicker; `smoke_player_look`'s face check runs over every body, style and beard, with and without the fur hat.
- The model carries `get_meta("look")`, `PlayerLook.key(look)`; `RemotePlayers` and `EquipmentView` redraw when the key changes.
- Your first-person hands are drawn in your skin tone (`FpHands.look_of(inv, skin)`).

## Choosing it: the character creator

- `CharacterCreator` opens over the HUD the first time a player is in a world: a new world, a first co-op join, or a save from before looks (`PlayerLook.needs_choice`; `main.gd` after opening a world and after joining).
  It doesn't open for a one-life world that is over or a player who is out.
- While it is open the player can't move and main ignores the game's keys; a game on your own waits (the tree is paused), a co-op world goes on.
- While it is open the mouse is free for its buttons: start-up asks `main.mouse_for_play()`, which is visible while the creator is up, and the creator keeps the mouse visible each frame (Kyle, 2026-12-23: start-up's last line captured the mouse after the creator opened, so nothing on it could be clicked).
- Layout (in the leather panel of the inventory, `HUD.panel_style`, with the heading font): the heading "Your character", one line saying the look stays for the rest of the world, the body in its starting clothes on the left (drag to turn), and the choices on the right (`LookPicker`):
  - **Figure**: Body (Male, Female), Height (arrows, with the name and the height through `Units.length`), Build (Slim, Average, Stocky);
  - **Face and hair**: Skin, Hair and Eyes as colour swatches with the chosen colour's name, Style and Beard as buttons.
  Every choice is shown at once, the chosen one pressed, and the body redraws on each click.
- **Random look** picks every choice at random; **Start** chooses the look through `GameAuthority.request_set_look(pid, look)` (the body with it) and closes.
- After that the look is locked for that world: `request_set_look` and `request_set_body` are refused ("Your look was chosen when you came into this world.").
- The creator starts from the last look chosen, kept in `user://settings.cfg` (section `character`, `PlayerLook.profile_body`, `profile_look`, `set_profile`), never in a save; Start keeps the new one there.
- `request_set_look` is in `ReplicaAuthority.FORWARDED`, so a co-op client's choice reaches the host.
- The look is saved with the player and sent to co-op clients with the rest of the player dict (`NetSync.player_lite`), so no save version change was needed: an older save simply has no `look`, and its player chooses one the next time the world is played.

## Tests and art

- `tests/smoke_people_paint.gd` (the sheet and its layout, every layer and look there, shared meshes and materials, closed joints, skirts that follow the legs, shine, blinking), `tests/smoke_character_look.gd` (looks, drawing, the lock, the profile and the creator), the face check in `tests/smoke_player_look.gd`, and the boot test (a new world opens the creator, Tab does nothing, Start closes it and play begins).
- Previews in `/mnt/project-files/previews/player/customization/`: `character_looks_v2.png` (heights, builds, eyes), `hair_and_beards_v1.png` (every style and beard), `creator_v2.png` (the creator in the game); shot scripts beside them, rendered with Vulkan on lavapipe.
  The painted people, before and after, are in `/mnt/project-files/previews/player/painted-people/`.

Since pull request 691 (Codex, Q3451), the paused solo creator lets the queued land and its generated entities use the same frame budget as play.
The clock, survival tick and autosave timers stay paused.
