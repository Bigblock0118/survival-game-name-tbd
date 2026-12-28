# Player and people models: painted, shaped, then rigged

Asked for by Block (2026-12-28): the player and the bands' people look rougher than they need to, because one noisy tile wraps every box, the face is made of stuck-on boxes, everything is equally matt, and the limbs are straight boxes with gaps where joints bend.
Block named two steps: a quick one on the body built in code, and a longer one with a rigged model.
Vintage Story and Hytale are named as the quality to reach, not a look to copy, and none of their files are used.
Every model stays blocky (Block, 2026-12-18), so shaping means chunky tapered boxes, not rounded ones.

## Step 1: painted and shaped, on the body built in code (first draft, pull request 1145)

Design in [character-look](../design/character-look.md) ("Drawing it").
It waits for Block's or Kyle's look at the pictures before it merges.

- Painted detail mapped to each part of the body and the clothes: shading under the brow, collar, armpits and belt, seams, stitched hems, worn and muddied edges.
- Eyes painted on the face, with a glint, that can blink (`PlayerFace.set_blink`); when a person blinks is decided by the band people's own work ("Bring camp NPCs to life").
- Its own shine for each material: cloth and fur matt, leather and skin a little less so, bone and eyes the most.
- Tapered limbs, chest and skirt, and joints that stay closed when they bend.
- Faint light round the edges, so a person stands out from dark forest.
- Shared meshes and materials: fourteen fully dressed people went from 1,386 meshes and 224 materials to 63 and 40, and from 99 draws a body to 88.

What it can't do: every part is stiff, so a raised thigh still comes through the skirt of a tunic, and a cloak doesn't bend with the back.

## Step 2: a rigged model (not started; question 114501, `docs/questions/q114500-rigged-people.md`)

One skinned body with clothing and hair layers on a `Skeleton3D`, made in Blockbench and loaded as `.glb`.

### What it gains

- Skirts, cloaks and sleeves bend with the body, and knees and elbows bend as one surface.
- A body becomes one skinned mesh and a few layers instead of some fifty stiff parts, so fewer draws a person; the skinning itself costs graphics time, which has to be measured on the Low preset.
- The shapes can be opened, looked at and changed in Blockbench instead of in code.

### What has to be carried over

- **Animations**: the walk, stances and actions turn eleven joints by name (`PlayerRig`, `ActionMotions`, `data/motions.json`, `data/motion_pack.json`).
  The bones take the same names and rest places, and one small helper sets bone poses where the code now turns pivots, so no motion is made again.
  `tools/animation/bake_motion_pack.gd` already retargets a 28-bone pack to these joints and keeps working.
- **Things on the body**: the held tool, off-hand, belt, pouches, baskets and bags hang on the joints now and move to `BoneAttachment3D` nodes.
- **Clothes**: each garment is a layer on the same bones, in cloth, fibre and leather, tinted by its dye as now; class tunics, mitts, hats and rain capes too.
- **The look**: male and female bodies, height, three builds, four jaws, noses and brows, eight hair styles, seven beards and face paint.
  Head pieces stay stiff parts on the head bone, so today's hair and beards can be kept.
- **First-person hands** are their own model (`FpHands`) and stay as they are.
- **Co-op and saves**: nothing changes, since only the look and the worn items are sent and saved, not the model.
- **Tests**: `smoke_player_look`, `smoke_character_look`, `smoke_people_paint`, `smoke_classes` and `smoke_motions` look parts up by node name and need the new names.

### Tools, and what has to be installed (tried 2026-12-28)

- **Nothing has to be installed to build it.**
  The web version of Blockbench (5.2.4) runs in a cloud container's browser: a test model of a thigh and shin on two bones with one looping animation was made there, exported as `.glb` with "Export Groups as Armature" on, and opened in Godot 4.8 as a `Skeleton3D` with both bones, its skin weights and its animation.
  That was a two-box test, not a person.
- **To open or change the models by hand**: Blockbench, free and open source (GPL), as the desktop app or at web.blockbench.net.
- **Blockbench MCP** (`jasonjgardner/blockbench-mcp-plugin`, GPL-3.0) lets an agent work in the open desktop editor.
  It is optional: it needs the desktop app running with the add-on loaded by its web address, and one of its tools runs any script it is given.
  Its mode without the editor reads, edits, checks and draws `.bbmodel` files but doesn't list `.glb` among its exports.
- Both are tools beside the game: only the `.bbmodel` source and the `.glb` go into the repository, with a provenance record.

### Order, if one body first is chosen

1. A man's body and the starting tunic as `.bbmodel` and `.glb`, painted from the same sheet as step 1.
2. A helper that poses the bones from today's motions, drawn beside the painted body: walking, sitting, chopping, with draws and frame time for fourteen people on Low.
3. Block or Kyle choose from the pictures and numbers whether the rest follows.
4. Then the woman's body, the garments in the order they are met, and the painted parts removed last.
