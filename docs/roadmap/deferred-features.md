# Deferred features (wanted, no milestone yet)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

- **Dugout canoe (decided by Block):** a log hollowed with fire and an adze, for crossing water and fishing deeper.
  Waits until world generation has larger bodies of water (decided by Block); world generation phase 1 adds a river and ponds (see "World generation, phase 1").
  The Pesse canoe from the Netherlands (about 8040–7510 BC) is a hollowed Scots pine log about 3 m long ([Wikipedia](https://en.wikipedia.org/wiki/Pesse_canoe)).
  It is paddled in deep water, carrying one player and a small load (decided by Block, question 3531, 2026-12-23).
  First draft on main (pull request 658): a log over 3 m and up to 5 m hollowed where it lies, hitched and dragged to the water, "Get in" from its panel, a carved paddle for full speed (`docs/design/canoes.md`).
  Fishing deeper from it (Block, question 3565 (b); Kyle, question 4955): a hand line let down from the canoe, first draft on main (pull request 793), now part of [fishing with a line](../design/line-fishing.md).
  Block widened it to the bank as well, with a fight with the fish (2026-12-29; not built, [hand-work.md](hand-work.md)).
  Open: questions 3560 to 3566 (log sizes, paddle, getting in and out, moving on land, tipping over, fishing from it, load size).
  At sea it rides the waves, and a big wave from the side throws the paddler out (Kyle, 2026-12-23; question 3564 answered in part; first draft on main (pull request 643)).
- **Maps:** now designed by Block (see "Maps" under "Tool stages"); still without a milestone (question 49).
- **Food preparation and cleanliness:** now designed by Block (see "Food cleanliness" under "Tool stages"); placed in M5 by Block (2026-12-17; question 53).
- **Storage and preservation:** dedicated smokehouses take smoking further; Block placed them in M5 as rooms with a firebox and chimney (see "Shelter classes" under M5).
  Smoking over a campfire comes earlier, in the Stone Age (see "Spoilage and preservation" under "Tool stages"), and cellars moved to M5 building (decided by Block).
  Preservation stacks with container quality and preparation.
- **Clothing:** leather, fibre and cloth made into wearables.
  Insulation, durability and mobility come from material quality and crafting care.
  Clothing works with shelter and fire for body temperature.
  Includes rainproof or water-resistant layers that slow how fast rain wets you.
  Basic hide and fur clothing comes earlier, with hide work in M4.1, and its wear slots are decided (see "Hide work" under "Tool stages"); fibre and cloth, layers and rainproofing stay deferred.
  How condition and mobility work is decided by Block (see "Equipment depth" under "HUD and equipment screen"); when is question 57.
- **Full seasons and latitude-based climates:** placed by Block with world generation phase 2 (see "Seasons and latitude climates" under world generation phase 1, "Later phases").
  Seasons are built (first draft); latitude climates come with the endless map.
- **Weather (first draft built with seasons; see "Seasons and weather, built").** Rain wets you slowly over time, not all at once like water (decided by Kyle after the M3 playtest); rainproof or water-resistant clothing slows it.
  Rain puts out fires (decided by Block).
  Drying wood and bark need a place out of the rain (decided by Block; see "Drying" under M4 Fire).
- **Chiseling (decided by Block):** carving placed blocks into finer shapes.
  A goal, not needed now.
  It needs a finer grid than the 0.5 m cells, so it's a large rework: propose it before building it.
  When: planned only after the first outside playtest (Block, 2026-12-28, on a card: "After the outside playtest"), since it changes how blocks are stored, drawn and saved.
  Only player-chiselled blocks get the finer step, never world generation (Block, question 1626).
