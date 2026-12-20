# Fire (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Fire (M4, first draft): numbers in `data/fire.json`, rules in `Fires`.
  Lay a tinder bundle on the ground, add sticks (kindling) and raw timber (fuel), and light it by holding LMB with a fire drill or bow drill.
  Stages: laid → tinder → kindling → fuel → embers → out.
  Lighting never fails by chance: damp tinder, a poor drill or cold, tired hands only add strokes.
  Only dry wood (seasoned or deadwood) catches from tinder, and green wood can't make a drill; dead fallen logs give dry wood from day 1.
  Green or punky wood laid on burning kindling catches once the kindling has burned `damp_catch_mult` (2) times `catch_minutes` (Block, 2026-12-19: fires failed on wood moisture; `Fires.damp_catch_minutes`), and burns cool; it never catches from tinder or embers alone.
  Thick dry sticks count as fuel once the fire is going (decided by Block, 2026-12-19, question 761): a stick is kindling on tinder or on new kindling, but a dry one put on kindling that has burned `catch_minutes`, or on a fire already on fuel, burns as fuel (`data/fire.json` `fuel_once_going`, `Fires.stick_fuel` and `Fires.going` in `_catch`), so a fire fed only sticks reaches the fuel stage and full heat; each still lasts only as long as its weight gives (minutes).
  Two dry sticks make a fire drill (`fire_drill_sticks`: the hearth board split from the second stick with a flake; Block, 2026-12-19), so the first fire needs no axe; the raw timber recipe stays.
  A fire drill lasts 600 strokes at quality 50 (bow drill 1,200), about 15 fires with fresh birch bark (Block, 2026-12-19: drills wore out after a fire or two).
  Mullein leaves rub into a tinder bundle of mullein down (material `mullein`, 90% dry fresh).
  `Fires.hours_left` is the wood a lit fire has, burning and laid on it (the first-night hints read it).
  Burn time and heat come from the wood's species and condition.
  A fire warms players through `warmth_sources` and roasts food.
  A player feels its heat at `felt_mult` (2) times the air warmth `Fires.warmth_at` gives (`Fires.felt_warmth`, used by `Fires.warmth_for`; asked for by Block, 2026-12-20: radiant heat warms a body far more than the air); food, racks and rooms use the air warmth.
  Firewood and raw timber are fuel; split kindling and dry wood scraps get it going faster than whole sticks, and dry scraps are tinder.
  Splitting and kindling are swings at wood lying on the ground (`Firewood`).
  A digging stick laid on embers fire-hardens (more durability) in about 10 game minutes and chars if left too long (`FireHardening`).
  Amadou (from horse-hoof fungus on birches) catches an ember from a lit fire and carries it for a few game hours, to light laid tinder without a drill (`Embers`).
  A pyrite nodule (dug at the foot of the limestone hill) struck with carried flint or chert lights very dry tinder in fewer strokes than a drill, or any tinder when amadou is carried to catch the sparks (`Sparks`).
  Chert, flint or quartzite buried under a bare fire pit, with a fire burned over it and left to cool, comes out heat-treated: it knaps more cleanly (`HeatTreating`); quartz, basalt and obsidian gain nothing and aren't buried (Block's new knappable stones, 2026-12-20).
  A burned-out fire leaves a fire pit; ash builds up and chokes the fire at 2 kg until a wooden spade scoops it out as wood ash.
  Fires are drawn from Block's fireplace pack, rebuilt as voxel scenes (`FireModels`, `voxel:fire.<stage>`, question 702: the campfire model's parts that fit the stage, flipbook flames, smoke puff and spark particles); the light stays in `EntityViews._fire_mesh`.
  Fire spread (asked for by Kyle, first draft): `FireSpread` (data/fire.json "spread"), stepped from `Fires.step_all` each game minute; only what "spread" lists can burn (Kyle): tall grass, the listed block types, woodpiles, wood and fibre items, standing trees.
  A campfire in its pit never spreads (Kyle); a lit torch right-clicked on a flammable thing (Shift for tall grass) sets it alight (`FireSpread.torch`, before `Lights` in `request_place`).
  A wild fire (a fire entity with `wild`, `key`, `at`/`target`, `flame_m`, drawn as flames only by `EntityViews._wild_fire_mesh`) lights them by a seeded roll from catch, dryness (season x `Weather.ground_wet`, none in rain or snow; `fixed_dryness` in a fixed climate), distance and wind (further downwind); at embers it burns out (`burn_out`: grass counts as pulled and grows back faster, burned columns kept in the grass state's `burned` give a tilled plot ash fertility, `FireSpread.ash_fert` in `Farming.till`; pieces and roof coverings go, a tree leaves a `burned` stump), put out ("out", by rain or a water container right-clicked on it, `FireSpread.douse`) it leaves the thing.
  Wind-blown embers (asked for by Block, 2026-12-20, question 1132; first draft): in a wind of at least `embers.min_wind` (0.4) strength, a burning tree, woodpile or built piece throws embers downwind (`FireEmbers.throw`, rolled from `FireSpread._spread_from` in the same seeded job), up to `per_hour` (6) a game hour at full wind times its kind's mult (tree 1, woodpile 0.6, built piece 0.5).
  Each lands `min_m` (3 m) to `max_m` (12 m) times the wind downwind, a little to either side, and lights the flammable thing nearest where it lands (grass, a piece or roof up to 6 m over the ground, a woodpile or dropped wood; not a tree) with chance its catch times the dryness there, so a fire can jump a cleared gap.
  Players within 40 m are told, at most once every 10 game minutes; grass fires and campfires never throw embers.
  Laying a fire flattens the stand under it.
  Standing in one burns you (`FireBurns`, below); animals run from one (`FireSpread.animal_flees` in `Animals.step`, which reads the wild fires from `FireSpread.wild_fires`, a list kept until an entity is added or removed, `EntityManager.adds_removes`).
  Which block states can burn is a table by state (`FireSpread.flammable_states`), so the search round each burning spot doesn't look up every block by name (code review, 2026-12-18).
  Each game minute's spread rolls run as a job over the following frames (Block, question 732): `FireSpread.step_all` clears spent fires and queues the burning ones; `FireSpread.work` (from `GameAuthority.tick`) rolls them in the same order with the same seeded rolls for up to `BUDGET_US` a frame; the next minute and `SaveSystem.snapshot` `finish` what is left first; the smoke test's setup sets no budget (`set_budget_us(a, 0)`) so its checks see a minute's spread at once.
  Burning grass never lasts long enough to fire-set rock, so `Mining.fire_set` skips grass fires.
- Burns (asked for by Kyle, 2026-12-20, first draft): `FireBurns.hurt_players`, stepped from `Fires.step_all` each game minute (after spread, whether spread is on or not, never while `survival_frozen`), burns every player whose feet stand in a lit fire.
  A campfire counts within `burns.radius_m` across the ground and from `below_m` under its base to `above_m` over it, at `burns.per_hour` for its stage; a wild fire within `spread.hurt_m` (and 1.5 m up or down) at the fuel rate; both times the fire's heat (`heat_v` over `ref_heat_value`, clamped like `Fires.warmth_at`); the hottest fire under you counts (`FireBurns.rate_for`).
  It marks the vitals (`FireBurns.MARK`); `Survival.step` reads and clears the mark, skips healing that minute and names a death at 0 health "burns" instead of "illness".
  The first minute in a fire tells the player (`in_fire` on the player) and wakes a sleeper.
  `FireSpread.hurt_players` forwards to it; the old `spread.hurt_per_hour` is gone.
- Asking whether a fire is near (lit, one to work beside, open flames, its warmth or its light) goes through `Fires.fire_near`, `fires_near`, `warmth_near` and `light_within` with the stage sets `Fires.LIT`, `WORKING`, `FLAMING` (code review, 2026-12-18); see `docs/design/near-checks.md`.
  `GameAuthority.fire_spread` (tests turn it off like `wildlife`; `tests/smoke_fire_spread.gd` turns it on).
- Brick hearths and wearing pots (Block, question 633; first-draft numbers in `data/fire.json` "brick_hearth" and "pot_wear").
  A `fireclay_brick` lays as `fireclay_paving`; `BrickHearths.is_paving` counts it with shale paving everywhere a hearth or a paved floor is read (`Fires.on_hearth`, `Fires.lay_new`, `Shelters.room_at`).
  A fire laid on bricks also gets `brick_hearth`: its embers last `embers_mult` as long (`BrickHearths.embers_mult`, instead of `hearth_embers_mult`), and pots fired on it get `level_add` heat and `crack_mult` times the crack chance.
  A fireproof pot over flames (kindling or fuel, not embers) counts `flame_h` on its stack (`FirePots.wear`, from `Boiling._step_fired`); at its item's `flame_life_h` (clay pot 150 h, fireclay pot 600 h; hard-fired x1.25, soft-fired x0.6) it cracks and is lost with what was in it, and from 25% its line says "fire-worn" (`FirePots.tag`).
