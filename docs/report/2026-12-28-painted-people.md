# Painted and shaped people (2026-12-28)

Asked for by Block (2026-12-28): players and camp people looked like plain noisy boxes.
Pull request 1145; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

- **Faces**: shaded brow, cheeks and mouth, flat painted eyes with a glint that can blink, stubble and face paint on the skin; a small nose and brows stand out.
- **Clothes**: seams, stitched hems, folds, worn edges and mud painted for cloth, fibre and leather, each with its own place on one shared sheet.
- **Shapes**: limbs, chest and skirts taper, and elbows, knees and shoulders stay closed when they bend.
- **Shine**: fur and cloth 0.95, leather 0.72, skin 0.65, bone and eyes 0.35 (Block's numbers), hair 0.8, with a faint light round the edges.
- **First-person hands**: a fist with four fingers and a tapered forearm; the wrist join Block approved is unchanged.
- **Cost**, fourteen people fully dressed: 1,386 meshes to 63, 224 materials to 40, 99 draws a body to 88, 3.8 ms to 1.8 ms to build one.

Nothing changes in the save or in what co-op sends.

Checks changed on purpose: `smoke_character_look` and `smoke_classes` looked for box eyes, a stubble mesh and face paint boxes, which are painted now, and `smoke_fp_hands_join` measured the old one-box fist.
New: `tests/smoke_people_paint.gd`.

Known limit: a thigh raised high still comes through a tunic's skirt, since every part is stiff; the skeleton of the second step cures it (`docs/report/2026-12-28-people-on-a-skeleton.md`).
