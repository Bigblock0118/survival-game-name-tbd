# Healing remedies (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Healing remedies (asked for by Block, first draft; "remedies only", no injuries): items with a `remedy` block in `data/items.json` (`heal` over `minutes` game minutes, `eases_h`, `settles_h`) are used by holding right click like food (`RightClick.eats`, `request_eat` hands them to `PlayerSurvival.use_remedy`).
  `Remedies` keeps `mend`/`mend_rate` (health still to come, at most `max_mend`) and `eased_h` in the vitals and steps them from `Survival.step`; while eased, `Remedies.acting_health_stage` drops the Unwell and Sick stage effects (never Gravely ill).
  Quick leaves (yarrow, plantain: new wild plants) heal a little in a game minute (1-2 real seconds); the moss dressing and resin salve heal more over 20-30 game minutes (30 s to 1 min; Block).
  Meadowsweet tops from the flood meadows ease aches for less time than willow bark, and boil into a longer-easing tea (`docs/design/floodplain.md`).
  Willow bark (from cut willows) eases aches, and boils (`boils_into`) into willow bark tea, which eases longer and is a drink (remedy `water`; Block, question 271); herbs don't wilt (Block, question 272); charcoal powder is swallowed only while the stomach is upset or has food in it (`Remedies.wants`), and swallowed before a poisoning's sickness starts it halves the dose (`binds`, `FoodPoisoning.charcoal`; Block, question 2021).
  Health lost in a fall heals with them like any other harm, but no remedy heals a sprained ankle (Block, question 3291; `docs/design/falls.md`).
  HUD badges "Mending" and "Aches eased"; numbers in `data/survival.json` "remedies".
