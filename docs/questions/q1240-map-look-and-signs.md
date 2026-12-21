# Questions 1240 to 1249: how maps look, bark in the off hand, map signs

Raised by Block's 2026-12-20 ask: "Early game maps need to be better visual quality, birch bark should be usable in the off hand, and players should be able to mark specific locations with name and small icons that match the styling."
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1240. **Which look should the maps use on the map screen and the minimap?** **Answered by Block, 2026-12-20: (a) carved lines** (`settings.look` "carved" in `data/maps.json`).
     The chunky pixel look stays in the code behind that setting (`look` "pixel"), unused.
     Options were: (a) carved lines: smooth cut-in shorelines, peaks and trees, like the concept art; (b) chunky pixel: the surface and lines drawn at low resolution and scaled up crisp, peaks, trees and ripples as pixel signs; (c) something else.
1241. **The bark map in the off hand:** built as a live minimap like the slab (marks itself as you walk, sight 32 m), while it still fades and cracks; this changes Block's own answer to question 74 (bark too brittle for the off hand).
     Options: (a) **a live minimap** (recommended: what "usable in the off hand" most likely means); (b) held there only to read (M), marked by hand.
     **Answered by Block (2026-12-21): (a), the bark map in the off hand is a live minimap (changes Block's earlier Q74 answer that bark was too brittle for the off hand).**
1242. **How many signs a page holds:** built as stone 4, bark 8, slab 16, bound 24 (`signs` per tier in `data/maps.json`).
     Options: (a) **as built** (recommended: the better map is the one worth labelling); (b) the same for every tier; (c) no limit.
     **Answered by Block (2026-12-21): (a), keep sign counts by tier (stone 4, bark 8, slab 16, bound 24).**
1243. **What marking a sign takes:** built as the same tool the map needs (a sharp edge, or a hammerstone on stone), or a daub of paint, carried; one click, no strokes.
     Options: (a) **as built** (recommended: quick, and still needs the means to mark); (b) a few strokes like marking the map (hold, like R); (c) free.
     **Answered by Block (2026-12-21): (a), keep one click with the map's marking tool or paint.**
1244. **The sign set:** built with 13 signs: camp, fire, water, fishing, game, food, wood, stone, cave, danger, cache, trap and meeting place (pixel rows in `data/maps.json`, so adding one is a data change).
     Options: (a) **as built** (recommended); (b) add others (say which: a hut, ochre, clay, a ford, a lookout).
     **Answered by Block (2026-12-21): (a), keep the 13 signs.**
