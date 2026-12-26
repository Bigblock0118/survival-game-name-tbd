# Mushrooms and food poisoning (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change (chosen by Block, 2026-12-22, from the Vintage Story comparison; questions 2020 to 2024 in `docs/questions/q2020-mushrooms-and-poisoning.md`). When a branch changes this system, it updates this file in the same pull request.

## Mushrooms (`Mushrooms`, `scripts/gameplay/mushrooms.gd`)

- Eight kinds in four look-alike pairs (Block, question 2020), each a wild plant species in `data/plants.json` with `fungus: true`:
  field mushroom (`meadow`) and death cap (`under_oak`); chanterelle and false chanterelle (`forest`); cep and fly agaric (`under_birch`, a new `where`: within 3 blocks of a birch, `GenPlacement._plant_site`); morel (`valley`) and false morel (`forest`).
- Two more kinds on the meadow with no look-alike (Block, questions 2029 and 3860): the puffball ("White ball mushroom", safe raw or cooked) and the parasol ("Tall scaly-capped mushroom", safe only cooked: raw it is a small `gut` dose), both from mid summer into autumn.
- A stand is a small group of fruiting bodies with two stages: `hidden` (no months) and `fruiting` (its months: morels in early and mid spring, chanterelles from early summer, the rest from mid or late summer into autumn).
  `hidden_stage` names the stage in which the stand shows nothing: `EntityViews` skips it, `player._update_target` can't aim at it, and E finds nothing to take (`gives_stage: fruiting`).
  A picked stand is hidden until it comes up again after `regrow_days` while its season lasts.
- Look names (Block, question 2022): each raw and cooked item carries `mushroom` `{kind, look, study}` in `data/items.json`, and each stand a `look_name`.
  `ItemDefs.item_name` and the target box (`Mushrooms.stand_name`) show the look ("Pale gilled mushroom") until the viewing player knows the kind.
  What a player knows is `players[pid]["fungi"]` ({kind: true}), kept through death; `main` passes the local player's set to `Mushrooms.set_viewer` every frame (Engine meta `fungi_view`), and with no viewer set (tests, tools) names are true.
  Messages the host sends one player use `Mushrooms.name_for(a, pid, item)`.
- Learning: I (inspect) at nothing while holding an unknown raw mushroom studies it (`request_study_mushroom`, forwarded in co-op): the player reads its `study` text and knows the kind; a cooked one can't be studied.
  Eating a safe kind teaches it at once; eating a poisonous one teaches it when its sickness starts (a `learn` event from `FoodPoisoning.step`).
- Teaching in co-op (Block, question 2026): after a study by a player who knows the kind (they knew it, or have just learned it), every other awake player within the skill teaching distance (`data/discovery.json` "teaching" `near_m`) who doesn't know it learns it too and reads its study text (`Mushrooms.teach_near`).
- Drying (Block, question 2025): a raw cep, chanterelle or morel hangs on a drying rack and dries (`dries_into`, `dry_h`) into `cep_dried`, `chanterelle_dried` or `morel_dried`, which keep for months and boil back into the cooked kind; a dried morel still upsets the stomach eaten dry.
  Every raw mushroom goes to the rack (`DryingRacks.hangs`), but the rack takes one only once the player knows its kind (`Mushrooms.rack_refusal`; the right-click hint says the same from the viewer's knowledge), so it never tells a look-alike from its pair; a known kind that doesn't dry is refused with a plain "only ceps, chanterelles and morels dry" (`Mushrooms.RACK_ONLY_THREE`), never advice to eat it, since many such kinds are poisonous.
  A dried mushroom (`mushroom.dried`) can't be studied, like a cooked one.
- Tall grass over hidden stands (Block, question 2028): while a stand shows nothing, it doesn't take its block from the tall grass (`TallGrass.clears(e, hours)`) and the grass round it doesn't give way to it (`gives_way_to`); when the mushrooms come up the block clears as for any plant.
- Cooking (Block, question 2023): every kind roasts (`cooks_into`) or boils (`boils_into`) into `<kind>_cooked`; a cooked death cap keeps its full dose, cooked fly agaric (0.3) and false morel (0.25) are milder, a raw morel upsets the stomach and a cooked one is safe.
- Art: stands are voxel models from `tools/plants/plants_voxel.py` (one `fruiting` look in two variants per kind, cells of 8 mm) with far sprites from `tools/plants/far_sprites.py`; picked items lie on their side so the gills, ring and foot show (`tools/items/mushrooms_art.py`, icons and ground models).
  Previews: project files `previews/mushrooms/`.
  The puffball and parasol stands (`tools/plants/meadow_mushroom_models.py`, plugged into `plants_voxel.build`) and their picked, cooked and the dried items (`tools/items/meadow_mushrooms_art.py`, ground models in `assets/models/voxel_items_fungi.json`) are drawn in the 6 mm style of Codex's redrawn mushrooms (pull request 630); preview `previews/mushrooms/meadow_and_dried_v1.png`.
- Field guide: "Mushrooms" in "Food and storage" with the look-alike picture (`{img:mushroom_lookalikes}`, `tools/guide/guide_art3.py`), source lines, and inspect thoughts that never tell one of a pair from the other.

## Food poisoning (`FoodPoisoning`, `scripts/gameplay/food_poisoning.gd`)

- One illness system for everything eaten or drunk that makes you ill (Block, question 2024).
  Each cause starts a course `{k, d, t, p}` in the vitals' `ill` list: its kind, dose, game hours since it began and the last phase announced.
- Kinds are in `data/survival.json` "poisoning" "kinds": nothing shows for `onset_h`, then each phase runs for `h` hours, costing `health`, `water` and `kcal` per hour times the dose; `vomit` empties the stomach as the phase starts; `quiet` is a phase with no symptoms.
  - `gut` (raw shellfish, snails, raw elderberries through their `raw_risk` health, false chanterelles, raw morels), `spoiled` (spoiled food unboiled, dose = the share spoiled, tuned to the old `health_loss` and `kcal_loss`), `pond_water` (`UnsafeWater.sip`; one at a time), `amatoxin` (death cap: about 8 hours of nothing, 16 of violent sickness, 16 of false recovery, then 48 of failing that costs about 120 health at dose 1, so one cap kills, Block, question 2021), `muscimol` (fly agaric, within the hour) and `gyromitrin` (false morel).
- While a course has symptoms health doesn't recover (`Survival.step`), and the HUD shows its badge (`HudStatus`).
- Fly agaric's phase has `sway` (Block, question 2027): while it lasts the view sways and blurs a little (`FoodPoisoning.sway`, coming on over `sway_in_h` and wearing off over `sway_out_h`).
  `DizzyView` (a CanvasLayer under the HUD, built in `WorldStart.surroundings`) reads only the local player's vitals: the camera rolls and nods (`Player.set_sway`) and the world is softened by a small blur and a faint drifting second image (`dizzy_view.gdshader`); nothing is drawn while the player isn't dizzy.
- Charcoal powder (`remedy` `binds`): swallowed before a course's sickness starts it multiplies the dose by its kind's `charcoal` (0.5), once; it also settles a running upset stomach (`settles`) within `settles_h`.
  Right-click swallows it while the stomach is upset or has food in it, so swallowing it never tells whether a meal was bad (`Remedies.wants`).
- A save from before this kept a pond-water upset as `gut_h`; it carries on as a `pond_water` course (`SaveSystem.VERSION` 45).
