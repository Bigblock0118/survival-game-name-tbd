# The painted people on a skeleton (2026-12-28)

Asked for and chosen by Block (2026-12-28, question 114501) as the longer step after the painted and shaped people (`docs/report/2026-12-28-painted-people.md`).
Pull request 1145; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

- **Same look**: the painted faces, clothes and shapes are the ones of the first step, now as skinned layers on one skeleton.
- **Skirts and cloaks follow the legs**: a raised thigh lifts the front of a tunic, a leg behind pushes out the back, and a person who sits keeps the back of the skirt and the cloak hanging behind.
- **Elbows and knees** bend as one surface, so the fillers of the first step are gone.
- **Fewer draws**: a fully dressed person takes 41 instead of 88, one in the starting clothes 16 instead of 55.
- **Kyle's padded tunic and hide armour** (`docs/design/weapons.md`) are layers too, drawn after Kyle's boxes: the quilting, plates, laces, shoulder pieces and rope belt are where they were.
- **Source**: the bodies and layers are Blockbench projects in `tools/players/rig`, built and exported by a script.

Nothing changes in the save or in what co-op sends.

Checks changed on purpose: `_test_player_model`, the wear slot and leather checks in `tests/smoke_test.gd`, `smoke_player_look`, `smoke_character_look`, `smoke_classes`, `smoke_rain_gear` and `smoke_people_paint` looked for the old stiff parts by node name and look for the layers now; the check that a shared mesh goes with its last user is made on materials, since the layers' meshes are kept.
New checks: every face points outward, no corner of a limb or garment parts when the joints bend far, a skirt's front lifts and its back hangs when the thighs are raised, and every garment, face and hair style is in the models with a look on each surface.

Known limit: in the deepest bends (a deep crouch, drilling and sawing) the underside of a thigh meets the hanging back of a skirt; none of it shows from outside in the pictures taken.
