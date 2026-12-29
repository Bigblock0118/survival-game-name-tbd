# Player and people models: painted, shaped, then rigged

Asked for by Block (2026-12-28): the player and the bands' people look rougher than they need to, because one noisy tile wraps every box, the face is made of stuck-on boxes, everything is equally matt, and the limbs are straight boxes with gaps where joints bend.
Block named two steps: a quick one on the body built in code, and a longer one with a rigged model.
Vintage Story and Hytale are named as the quality to reach, not a look to copy, and none of their files are used.
Every model stays blocky (Block, 2026-12-18), so shaping means chunky tapered boxes, not rounded ones.

## Step 1: painted and shaped, on the body built in code (first draft on main (pull request 1145), its shapes since moved to step 2)

Design in [character-look](../design/character-look.md) ("Drawing it").
Block said yes to the look (2026-12-28: "The new version looks best").

- Painted detail mapped to each part of the body and the clothes: shading under the brow, collar, armpits and belt, seams, stitched hems, worn and muddied edges.
- Eyes painted on the face, with a glint, that can blink (`PlayerFace.set_blink`); when a person blinks is decided by the band people's own work ("Bring camp NPCs to life").
- Its own shine for each material: cloth and fur matt, leather and skin a little less so, bone and eyes the most.
- Tapered limbs, chest and skirt, and joints that stay closed when they bend.
- Faint light round the edges, so a person stands out from dark forest.
- Shared meshes and materials: fourteen fully dressed people went from 1,386 meshes and 224 materials to 63 and 40, and from 99 draws a body to 88.

What it couldn't do, and step 2 cures: every part was stiff, so a raised thigh came through the skirt of a tunic, and a cloak didn't bend with the back.

## Step 2: the same people on a skeleton (first draft on main (pull request 1145); chosen by Block, question 114501, `docs/questions/q114500-rigged-people.md`)

The painted look of step 1 on one skinned body with clothing and hair layers on a `Skeleton3D`, made in Blockbench and loaded as `.glb`.
Design in [character-look](../design/character-look.md) ("Drawing it").

- Built: both bodies, every garment, class tunic, hat, shoe, mitt, head, hair style and beard as layers, Kyle's padded tunic and hide armour among them; skirts and cloaks that follow the legs; belts, packs and the map at the hip still stiff on the same joints.
- Every motion, stance and held tool works unchanged, because the joints they turn are still there and the bones copy them.
- Measured: a bare body went from 31 draws to 6, one in the starting clothes from 55 to 16, fully dressed from 88 to 41; building one took 1.7 ms and takes 0.7 ms; following the joints costs 0.10 ms a frame for fourteen people walking (cloud container, no graphics card).
- Not measured yet: the graphics card's own cost of the skinning, on a real card.
- What co-op sends and what is saved don't change, and first-person hands (`FpHands`) are their own model as before.
- Next step: an F10 run beside a camp on a real graphics card.

## Faces that don't look like dolls (first draft on main (pull request 1180))

Asked for by Block (2026-12-28: "we need to improve the faces more they look too much like dolls").
Two tries came first: one with wrinkles, cheekbones and a shaped nose (Block: "the faces are to realistic"), and a plainer one ("closer but still looks wrong, use vintage story as reference").

- Built, with Vintage Story as the reference for the look only (Block, 2026-12-28; none of its files): a plain box of a head, eyes, brows, a small block of a nose, a bar for a mouth, plain skin, and hair in square tufts with a stepped fringe.
- Then, asked for by Block (2026-12-28: "eyes are too big/defined, the heads look out of proportion"): eyes about half the size with no outline, lighter brows, and a head fitted to the body, narrower and a little lower.
- Asked for by Block (2026-12-28): "an overall dreary industrial feel to the basic design style", since much of the art was brighter and more cheerful than the game should be; here that is drained colours and soot on people and their clothes.
  Decided by Block on a card (2026-12-28), of three levels shown: "B, grim and sooty", drained and sooty but with hides, fibres and dyes still told apart.
  Decided by Block on a card (2026-12-28), of four head sizes: "3, smaller all round", about a tenth shorter and a fifth narrower.
- Part 1 of Block's face brief (2026-12-28, "gritty, weathered industrial survival style"), paint and shading only: warmer fair skin, eyes closer together with duller whites and no shine, flat planes for brow, cheekbones and jaw, calmer and rougher skin, a shorter mouth, and face paint as smudges.
  Block on part 1 (2026-12-28): "Strip out the overly realistic portrait anatomy"; so its planes, furrows and lips are gone again, for clean matt skin, heavy-lidded tired eyes, straight relaxed brows, a plain block of a nose, a flat mouth and a fringe in chunkier locks.
  Block picked eyes with muted off-white corners on a card (2026-12-28), then sent a reference sheet with every feature on a grid of cells: larger eyes and brows, a short forehead and nose, a wider flat mouth and warmer skin.
  Built to that sheet's Style B, one muted corner on each eye's outer side.
  Decided by Block after seeing the sheet's darker, deep-set Style C beside it (2026-12-28): "lets stick to style b if kyle doesnt like it ill have him try to improve them".
- Asked for by Block (2026-12-28): "most male npcs should have facial hair"; built, about four in five of a band's men (question 118001), in new worlds and camps not met yet.
  The earlier brief's part 2 (a brow ridge, a tapered jaw, a thicker join of neck and collar) is replaced by this one and not built.
  Its narrower head is already in, from Block's pick above.
- The Wanderer's ash mark moved from under the eyes, where it read as eye bags, to a faint smudge on the cheeks.
- Every choice in the character creator (brows, noses, jaws, hair, beards, colours) is still there, and saved looks don't change.

### Tools

- **Nothing has to be installed.**
  `tools/players/rig/make_people.js` runs the web version of Blockbench in a browser without a window, builds the two projects from `people_shapes.py` and exports the `.glb` files.
- **To open or change the models by hand**: `tools/players/rig/people_male.bbmodel` and `people_female.bbmodel` open in Blockbench, free and open source (GPL), as the desktop app or at web.blockbench.net.
- Blockbench is a tool beside the game: only its project files and the `.glb` go into the repository, with a provenance record.
