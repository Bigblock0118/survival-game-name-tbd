# Antler awls and needles (2026-12-21)

Asked for by Block (question 1311, answered 2026-12-21: option c, antler awls and needles are clearly better). Block then asked for separate names for the antler versions (question 1450) and for both quality and speed (question 1451).
Built on branch `claude/project-thread-smto5p`, from main.

- **Antler awl and eyed antler needle:** new items `antler_awl` ("Antler awl") and `antler_needle` ("Eyed antler needle"), made from an antler blank by the recipes `antler_awl` (whittled and ground to a point) and `antler_needle` (ground round and fine, then eyed with a flake).
  Each has its own icon and ground model (`tools/items/antler_working_art.py`); the held models reuse the bone awl and eyed needle for now.
  The bone-splinter items and recipes (`bone_awl`, `bone_needle`) stay.
- **Quality and durability:** antler is tougher than bone (toughness 85 against 60), so an antler tool scores 67.5 quality against 57.5 for bone; durability is about 25% higher (awl 101 against 81, needle 67 against 54).
- **Stitch speed:** the antler awl's `tool` block sets stitch speed 0.75 (bone 0.6) and the antler needle's 1.5 (bone 1.2), about 25% faster.
- **Field guide:** the "Bone and antler" page says an antler is tougher and names the two antler recipes and their speed.
- **For a look:** the eye of the antler needle is a small dark ring in the icon. Preview: `/mnt/project-files/previews/antler/antler_awl_needle_v1.png`.

No save format change (new items and recipes only), so `SaveSystem.VERSION` is unchanged.

Tests: `tests/smoke_antler_working.gd` (both antler recipes worked in the world and keep antler, the splinter route still exists, quality, durability and stitch speed higher than bone).
