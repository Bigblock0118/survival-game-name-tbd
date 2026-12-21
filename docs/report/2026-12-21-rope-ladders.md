# 2026-12-21: rope ladders

Block's answer to question 1560 (rope gets haulers, pulleys, bridges and ladders); the first of three small pull requests (ladders, then bridges, then hoist pulleys).

## Built

- The rope ladder: a steps recipe (two ropes, ten sticks), pegged on firm ground at an edge and let down over it until it reaches the ground or its 4 m run out (`RopeLadders`, registered in `Systems`).
- Climbing (`Climbing`, from the player controller): walk into it to take hold, W up, S down, A and D across, Space lets go; up past the top steps you onto the ledge.
  Not with more than 25 kg carried or a hauler hitched.
- E at the top rolls it up again.
- Voxel art: the hung ladder (`LadderVoxels`), the rolled ladder's icon and ground model (`tools/items/rope_works_art.py`); preview `/mnt/project-files/previews/rope-works/rope_ladder_v1.png`.
- Crosshair box and right-click line (`LadderHints`); field guide page "Rope ladders".

## Tests

- New smoke step `smoke_rope_ladders`: the item and recipe, hanging (and three refusals), climbing up and over, down, holding still, letting go, the weight and hauler refusals, the model and hint, untying at the top only.
- `smoke_systems`: the "takes, take_up and redraw" check now covers the four systems moved into the registry; a new system sets only the flags it needs.

## Open

- Questions 1740 to 1745 (`docs/questions/q1740-rope-works.md`); 1740 (how the hoist works) is on a card to Block.
