# Antler working: burin, groove and splinter, bone fishhooks (2026-12-21)

Asked for by Block (2026-12-21: "antler working"); from his 2026-12-16 plan in `docs/roadmap/m4-1-fish-and-small-game.md` ("Bone and antler working").
Branch `claude/project-thread-lro9ls`.

The soft hammer, tines, pressure flaker, antler pick, barbed point and harpoon were already built (M4.1 leftovers and mining).
What the plan still lacked was the groove-and-splinter technique and the hooks.

- **Burin:** knapped from a sharp flake (strike a spall off its end; an optional pressure-flake step, x1.08).
  A new tool form `burin` gives the craft action `groove`, which counts as Carving.
- **Antler blanks:** with a burin, an antler is grooved and splintered into 3 antler blanks and a tine.
- **Bone fishhooks:** a blank or a bone splinter is grooved, whittled and ground into 2 hooks.
  Tied to cordage a hook is a bone hook and line, a water trap that catches 1.25 times as much as a gorge (a copper hook is 1.5 times).
- **Barbed points:** a blank also gives 2 barbed points, needing the burin; the tine route still works with a flake.
- **Art:** icons and ground models in the chunky voxel style (`tools/items/antler_working_art.py`, from the art generator's renderer), a field guide picture (`groove_splinter`, `tools/guide/guide_art10.py`) and a rewritten "Bone and antler" guide page with item hints.
  Previews: `/mnt/project-files/previews/antler/`.
- **Inspect thoughts:** a flake carried with a hammer and bone, an antler with a burin, and a splinter with a burin each say what could be done.

No save format change (new items and recipes only), so `SaveSystem.VERSION` is unchanged.
New craft action `groove` needs no new `request_*`, so nothing changes for co-op.

Tests: `tests/smoke_antler_working.gd` (data, tool and skill wiring, every recipe worked through in the world, a flake can't groove, icons and ground models).
Open questions 1310 to 1315 are in `docs/questions/q1310-antler-working.md`.
