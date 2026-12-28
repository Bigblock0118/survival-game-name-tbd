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

## Step 2: the same people on a skeleton (partly built, branch `claude/rigged-people-1798486693`; question 114501, `docs/questions/q114500-rigged-people.md`)

The painted look of step 1 on one skinned body with clothing and hair layers on a `Skeleton3D`, made in Blockbench and loaded as `.glb`.
Design in [character-look](../design/character-look.md) ("Drawing it").

- Built on the branch: both bodies, every garment, class tunic, hat, shoe, mitt, head, hair style and beard as layers; skirts and cloaks that follow the legs; belts, packs and the map at the hip still stiff on the same joints.
- Every motion, stance and held tool works unchanged, because the joints they turn are still there and the bones copy them.
- Measured: a bare body went from 31 draws to 6, one in the starting clothes from 55 to 16, fully dressed from 88 to 41; building one took 1.7 ms and takes 0.7 ms; following the joints costs 0.10 ms a frame for fourteen people walking (cloud container, no graphics card).
- Not measured yet: the graphics card's own cost of the skinning, on a real card.
- What co-op sends and what is saved don't change, and first-person hands (`FpHands`) are their own model as before.
- Waiting on: Block's or Kyle's choice between this and the stiff painted bodies (question 114501).
- Next step: if chosen, it goes into pull request 1145's branch, so both steps go in together.

### Tools

- **Nothing has to be installed.**
  `tools/players/rig/make_people.js` runs the web version of Blockbench in a browser without a window, builds the two projects from `people_shapes.py` and exports the `.glb` files.
- **To open or change the models by hand**: `tools/players/rig/people_male.bbmodel` and `people_female.bbmodel` open in Blockbench, free and open source (GPL), as the desktop app or at web.blockbench.net.
- Blockbench is a tool beside the game: only its project files and the `.glb` go into the repository, with a provenance record.
