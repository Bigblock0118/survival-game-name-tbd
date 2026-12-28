# Kinds of forest (Kyle, 2026-12-28)

Asked for by Kyle: "maybe we should add dif wood forest like oak and the others", "keep it ralistike".

- Outside the first 1024 m map the ground now decides which forest stands where: oak, birch, pine, spruce, ash and elm, and yew woods; spruce, pine, birch and larch woods in the taiga; beech woods and linden woods in the wildwood; alders along the water (`Woodlands`, `docs/design/woodlands.md`).
- The number of trees and their places are the same except in the wildwood, where its spacing goes with the new species; no terrain, water or model changed.
- The edges of the wildwood, the mixed forest and the taiga swing up to 1,200 m further out instead of running straight.
- The Surroundings panel names the forest, and the field guide has a page.
- The save version is bumped (to 116, on main 115) because the seed generates other trees: old worlds are refused.

Older checks changed on purpose:

- The wildwood, mixed forest and taiga checks look 1,200 m further out for "all of it", past the edges' bays.
- The taiga's order of trees (spruce, pine, birch, larch) is counted over 2,000 places instead of in one region, which can now be mostly one wood.
- The wildwood check leaves out birches on its hills, which keep woods of their own.
- The floodplain check allows alders off the plain outside the first map if they stand by water.
