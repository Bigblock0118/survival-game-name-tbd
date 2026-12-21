# Antler awls and needles (2026-12-21)

Asked for by Block (question 1311, answered 2026-12-21: option c, antler awls and needles are clearly better).
Built on branch `claude/project-thread-smto5p`, from main.

- **Antler awl and antler needle:** `antler_awl` (an antler blank whittled and ground into a point) and `antler_needle` (an antler blank ground round and fine, then eyed with a flake) make the same `bone_awl` and `bone_needle` items, the part keeping its antler material.
  The splinter recipes (`bone_awl`, `bone_needle`) stay.
- **Numbers:** antler is tougher than bone (toughness 85 against 60), so a bone tool made of it scores 67.5 quality against 57.5 for bone (awl and needle alike); durability is about 25% higher (awl 101 against 81, needle 67 against 54).
  The stitch speed is the tool form's, so it is the same as bone.
  No material or form numbers changed.
- **Field guide:** the "Bone and antler" page says an antler is tougher than bone and names the two new recipes.
- **Open:** the name of the antler versions and any stitch speed bonus are questions 1450 and 1451 (`docs/questions/q1450-antler-awls.md`).

No save format change (new recipes only), so `SaveSystem.VERSION` is unchanged.

Tests: `tests/smoke_antler_working.gd` (both recipes worked in the world and keeping antler, the splinter route still exists, quality and durability higher than bone).
