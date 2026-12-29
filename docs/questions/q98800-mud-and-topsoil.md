# Questions 98801 to 98807: mud and topsoil over subsoil

Nothing here waits on an answer; issue #1274 is closed.

Raised by the plan in `docs/roadmap/mud-and-topsoil.md` (pull request 988; item 5 of the six terrain additions Block approved on 2026-12-27).
Answered questions stay, marked answered, so their numbers are never reused.
Where the first draft had to pick something to be built at all, it took the recommended option; that is a builder's choice, not a decision.

98801. **What should subsoil mean to play?**
       **Answered by Block, 2026-12-27: (a), its own item, poor to farm, and an alternative base for cob, daub and mud bricks (card).**
       Today every soil column is turf on the same dirt all the way down.
       The proposal puts a paler, stonier, clay-rich subsoil under the dark topsoil, so digging shows layers.
       Options: (a) **its own item, poor to farm, and an alternative base for cob, daub and mud bricks** (recommended: it gives the layers a reason and matches how cob was really made; subsoil is poorer than clay, so the recipes take more of it); (b) dug up as plain dirt, but bare subsoil is poor to farm; (c) looks only: dug up as dirt and farmed the same.
98802. **How should mud underfoot behave?**
       **Answered by Block, 2026-12-27: (a), soft like the bog: it slows and tires you and refuses buildings (card).**
       Mud is wet, fine earth on the beds and shores of still water and on estuary flats.
       Options: (a) **soft like the bog: it slows and tires you and refuses buildings** (recommended: the same rule as the bog, decided by Block in question 2504 (a), so players learn one rule); (b) it slows you but you can build on it; (c) it only takes deep prints (the footprints already know mud).
98803. **Where should mud form?**
       **Answered by Block, 2026-12-27: (a), the beds of still water, muddy low shores of ponds and lakes, and estuary flats at river and stream mouths (card).**
       Options: (a) **the beds of still water, muddy low shores of ponds and lakes, and estuary flats where a river or stream meets the sea** (recommended); (b) only estuary flats and fen lake beds, so ponds keep their clay and sand; (c) also the banks of every river and stream.
98804. **Does a bare subsoil plot farm worse than topsoil?**
       Built (the recommended reading of question 98801): subsoil can be tilled, but its own traits apply, not the topsoil's: low nutrients, hard to break, slow to drain.
       Digging the topsoil off and tilling what is left gives a poor plot until it is fed.
       Options: (a) as built; (b) subsoil can't be tilled at all.
       Only matters if question 98801 is (a) or (b).
       **Answered by Block (2026-12-29, on a card): (a), it can be tilled but farms poorly, as built.**
98805. **How is the subsoil layer laid?**
       Built: the lowest soil block of a column with soil three or more blocks deep is subsoil, unless it is a floodplain's deep silt, which stays topsoil all the way down; thin hill soil (one or two blocks) has none.
       A typical flat column is therefore turf, dirt, subsoil over rock.
       Thickness and depth are tuning numbers (`WorldGenerator.SUBSOIL_FROM` in code).
       **As built until a playtest (Block's rule, 2026-12-24).**
98806. **How far from a river or stream mouth does an estuary's mud reach?**
       Built: estuary mud lies on the sea's shallows (high-water depth 1.5 m or less) and on the beach strip within 60 m of a river or stream, thinning to nothing at the edge; numbers in `data/soil.json` "mud".
       **As built until a playtest (Block's rule, 2026-12-24).**
98807. **Soil numbers for mud and subsoil.**
       Built: mud nutrients 0.65, moisture 0.95, drainage 0.05, hardness 0.2; subsoil nutrients 0.2, moisture 0.5, drainage 0.35, hardness 0.7 (`data/soil.json` "grounds").
       **As built until a playtest (Block's rule, 2026-12-24).**
