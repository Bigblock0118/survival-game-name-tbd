# 2026-12-21: spinning wheel and better cordage

Asked for by Block ("spinning wheel, and more advanced cordage and string"); built to his answers to questions 1490 to 1493 on branch `claude/project-thread-pazmdo` (PR 368).

- Cord is twisted by hand turn by turn (left click twists, right click wraps), with mistakes that cost quality, for every hand cord recipe (`Twisting`, `TwistModels`).
- New items: plied twine, laid rope, flax stalks, milkweed stalks, elm bast and the great wheel.
- New plants: wild flax and milkweed (generated; save version 44, since they shift generated entity ids).
- Cord strength (`Cords`): what a cord holds is shown on its details; twine snares snap half as often; rope lashes logs half as long again.
- The great wheel (`SpinningWheels`, `SpinningWheelModel`): copper tools to make, hold right click with an empty hand to spin thread (4 turns) or ply twine (3 turns); works in co-op (`request_wheel_spin`).
- Thread now also twists into twine, so the loom takes thread that is woven on it (`Looms.woven_on_loom`).

## Tests

- New smoke step `smoke_cordage` (87 checks); `smoke_spinning`, `smoke_plant_looks`, `test_m2_crafting` and the cordage checks in `smoke_test.gd` updated for twisting.
- Full smoke in 4 local shards passed, the boot test finished and the walk test had no failures (worst frame 77.9 ms).

## Art

Previews for Block in `/mnt/project-files/previews/cordage/`: the icons, the fibre plants by stage, the great wheel in game and twisting on the ground.
In game the wheel, like the tool rack beside it and other placed voxel pieces, looks paler than its colours; noted for Block.
