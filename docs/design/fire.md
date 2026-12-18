# Fire (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Fire (M4, first draft): numbers in `data/fire.json`, rules in `Fires`.
  Lay a tinder bundle on the ground, add sticks (kindling) and raw timber (fuel), and light it by holding LMB with a fire drill or bow drill.
  Stages: laid → tinder → kindling → fuel → embers → out.
  Lighting never fails by chance: damp tinder, a poor drill or cold, tired hands only add strokes.
  Only dry wood (seasoned or deadwood) catches from tinder or kindling, and green wood can't make a drill; dead fallen logs give dry wood from day 1.
  Burn time and heat come from the wood's species and condition.
  A fire warms players through `warmth_sources` and roasts food.
  Firewood and raw timber are fuel; split kindling and dry wood scraps get it going faster than whole sticks, and dry scraps are tinder.
  Splitting and kindling are swings at wood lying on the ground (`Firewood`).
  A digging stick laid on embers fire-hardens (more durability) in about 10 game minutes and chars if left too long (`FireHardening`).
  Amadou (from horse-hoof fungus on birches) catches an ember from a lit fire and carries it for a few game hours, to light laid tinder without a drill (`Embers`).
  A pyrite nodule (dug at the foot of the limestone hill) struck with carried flint or chert lights very dry tinder in fewer strokes than a drill, or any tinder when amadou is carried to catch the sparks (`Sparks`).
  Chert buried under a bare fire pit, with a fire burned over it and left to cool, comes out heat-treated: it knaps more cleanly (`HeatTreating`).
  A burned-out fire leaves a fire pit; ash builds up and chokes the fire at 2 kg until a wooden spade scoops it out as wood ash.
  Fires are drawn from Block's fireplace pack (`FireModels`: the campfire model's parts that fit the stage, flipbook flames, smoke puff and spark particles); the light stays in `EntityViews._fire_mesh`.
  Fire spread (asked for by Kyle, first draft): `FireSpread` (data/fire.json "spread"), stepped from `Fires.step_all` each game minute; only what "spread" lists can burn (Kyle): tall grass, the listed block types, woodpiles, wood and fibre items, standing trees.
  A campfire in its pit never spreads (Kyle); a lit torch right-clicked on a flammable thing (Shift for tall grass) sets it alight (`FireSpread.torch`, before `Lights` in `request_place`).
  A wild fire (a fire entity with `wild`, `key`, `at`/`target`, `flame_m`, drawn as flames only by `EntityViews._wild_fire_mesh`) lights them by a seeded roll from catch, dryness (season x `Weather.ground_wet`, none in rain or snow; `fixed_dryness` in a fixed climate), distance and wind (further downwind); at embers it burns out (`burn_out`: grass counts as pulled and grows back faster, burned columns kept in the grass state's `burned` give a tilled plot ash fertility, `FireSpread.ash_fert` in `Farming.till`; pieces and roof coverings go, a tree leaves a `burned` stump), put out ("out", by rain or a water container right-clicked on it, `FireSpread.douse`) it leaves the thing.
  Laying a fire flattens the stand under it.
  Standing in one hurts; animals run from one (`FireSpread.animal_flees` in `Animals.step`).
  `GameAuthority.fire_spread` (tests turn it off like `wildlife`; `tests/smoke_fire_spread.gd` turns it on).
