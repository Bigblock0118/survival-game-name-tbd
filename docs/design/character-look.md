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
- Face shapes (Block, question 3202): four brows (straight, heavy, arched, thin), four noses (straight, small, broad, hooked) and four jaws (average, square, long chin, pointed chin), drawn by `PlayerFace` (`BROWS`, `NOSES`, `build_brows`, `build_nose`, `build_head`); a square jaw or long chin moves the beard pieces that sit on it (`PlayerHair.build`'s `jaw_out` and `chin_down`).
  Preview: `/mnt/project-files/previews/player/customization/face_shapes_v1.png`.
- Height and build change play a little (Block, question 3203; `BodyBuild`, numbers in `data/classes.json` "body"): each height step from average reaches and sees from 4% further and higher or less, and gets hungry 2% faster or slower; stocky carries 8% more before a load slows it and is 5% hungrier, slim the reverse.
  Reach is read by the player's aim (`Player._update_target`) and the authority's reach checks (`_in_reach`, setting things down), the eye by the camera and `GameAuthority._eye`, carrying by `load_speed_factor`, hunger by `PlayerSurvival`.
  The creator spells it out under the Build row (`BodyBuild.lines`).
- The body (male or female, Block, Q62) stays in `players[pid]["body"]`; the creator sets it with the look.
- `PlayerLook.sanitize` cleans any look (numbers clamped, unknown names dropped); `PlayerLook.of(player)` folds the body in and fills the style from the body (short for male, long for female, the old hair).
- With no look the body keeps the old look: medium skin, brown hair, dark brown eyes, no beard, average height and build.
- Skin tones and hair colours are tints on the `surface.player_skin` and `surface.player_hair` layers: the target colour over the layer's mean colour, per channel (`PlayerLook.skin_look`, `hair_look`).
  Stubble (the stubble beard and the shaved head) is the hair layer in a colour between the skin and the hair (`stubble_look`).

## Drawing it

- `PlayerModel.build(worn, mat, body, look)` swaps the `SKIN`, `HAIR` and `EYES` looks for the player's own wherever a part asks for them, so garments that show skin follow too.
- Height scales the whole model; build scales the hips' width and depth (so the torso, limbs and every garment follow) and scales the neck back, so the head keeps its size.
- **Shaped parts** (Block, 2026-12-28; pull request 1145): the body and garments are `PlayerMesh.part` stacks of rectangles, so an arm narrows to the wrist and a skirt flares, and `PlayerMesh.joint` puts an eight-sided pin through each elbow, knee and shoulder so a bend never opens a gap.
  They stay chunky and flat sided (Block, 2026-12-18: every model is blocky).
  Every part is stiff, so a thigh raised high still comes through a tunic's skirt; the rigged model that would cure it is question 114501.
- **Painted detail**: each part lies at its own place on `assets/textures/player/player_sheet.png` (128 texels a metre; `data/player_sheet.json` says where, `GameData.player_sheet`), a grey sheet where the middle grey changes nothing, lighter and darker shade the part.
  It holds the soft shadows, seams, stitches, worn edges and mud; the colour still comes from the garment's or skin's tile and tint, so dyes and skin tones need no sheet of their own.
  `tools/players/player_sheet_art.py` draws the sheet, the face picture and the layout; run it from the repository root after changing a part's size.
  Single light or dark texels read as noise on a body, so mud and wear are drawn in clumps.
- **Shader**: `player_surface.gdshader` (body and clothes) and `player_head.gdshader` (heads) share `player_surface.gdshaderinc`: the tile in the part's own space, the painted sheet, darker toward a part's foot, a faint light round the edge, and the material's shine (`PlayerModel.ROUGH`: fur and cloth 0.95, leather 0.72, skin 0.65, bone and eyes 0.35, Block's numbers; hair 0.8).
- **Face**: `PlayerFace.head_material` paints the eyes, the shading round them, the mouth, stubble and a class's face paint on the head from `player_face.png`; only the brows, nose and jaw stand out of it.
  `PlayerFace.set_blink(model, amount)` shuts the eyes (0 open, 1 shut) through a per-instance value, so it needs no material of its own.
- **Sharing**: `PlayerMesh.shared` keeps one mesh per shape and one material per look while anything on screen uses it, by weak references in `Engine` metadata.
- `PlayerHair.build` makes the hair and beard under the neck pivot, one merged mesh per part:
  - `hair` (every style), `long_hair` (long), `tail` (tied back: a bun, left off under a hat, a tail and a cord), `braids` (two braids down the back, tied off with cord) and `knot` (the top knot and its cord, left off under a hat);
  - shaggy hair is thick and uneven over the ears and down to the nape, ragged at the fringe, sides and back; shaved is a close stubble with a hairline;
  - `beard`: a moustache with drooping ends, a goatee, the short and full beards, and the long shaggy beard (full and thick, then hanging to the chest in ragged locks of uneven length); stubble is painted on the head, not a mesh.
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

- `tests/smoke_people_paint.gd` (the sheet and its layout, shared meshes and materials, closed joints, shine, blinking), `tests/smoke_character_look.gd` (looks, drawing, the lock, the profile and the creator), the face check in `tests/smoke_player_look.gd`, and the boot test (a new world opens the creator, Tab does nothing, Start closes it and play begins).
- Previews in `/mnt/project-files/previews/player/customization/`: `character_looks_v2.png` (heights, builds, eyes), `hair_and_beards_v1.png` (every style and beard), `creator_v2.png` (the creator in the game); shot scripts beside them, rendered with Vulkan on lavapipe.
  The painted people, before and after, are in `/mnt/project-files/previews/player/painted-people/`.

Since pull request 691 (Codex, Q3451), the paused solo creator lets the queued land and its generated entities use the same frame budget as play.
The clock, survival tick and autosave timers stay paused.
