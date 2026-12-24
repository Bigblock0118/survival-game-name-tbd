# Falls and sprains (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Falls and sprains (Block put them first among the Stone Age suggestions, questions 330 and 2400, and asked for fall damage on 2026-12-23; `FallDamage`, `scripts/gameplay/fall_damage.gd`; questions 3290 to 3299).
- **What counts as a fall:** the drop from the highest point of the time in the air to where you land, on the ground or into water, but never more than the most you were above the ground under you meanwhile (Block, 2026-12-24: "spraining ankles and fall damage occurs too often").
  The player has no step-down snap, so running down a hill of half-block steps keeps you in the air, and before this a sprint down a 45 degree slope counted the whole hillside passed over as one fall (5 to 6 m, a sprain every time), walking down it 2.5 m, and a jump while running down a gentle slope 4 to 6 m.
  While in the air the player asks `FallDamage.ground_gap` each frame how far the ground under its feet is (the highest cell, piece or ice under its footprint, looked for down to `gap_look_m`, 24 m; nothing that close reads as no limit, so a long fall is never cut short), and `track` keeps the most of it ("gap"): the drop is the smaller of the height lost and that gap.
  Walking and sprinting down a 45 degree slope now count 1 to 2 m (no fall), and running off a cliff or a ledge still counts its whole height.
  The moving player (`Player`) follows it with `FallDamage.track` every physics frame: in the air means not on the ground, not in water, not on a rope ladder and not flying; a ladder or flying forgets the fall, and so does a jump of the position far beyond the speed (a respawn, a load, back to spawn).
  A fast fall down a tall cliff (the world is to be 320 blocks tall, question 3220) is still one fall, frame by frame.
  Drops under `report_min_m` (2 m) aren't reported at all: stepping down, a jump on flat ground.
- **Who works it out:** the player reports a landing with `GameAuthority.request_land(pid, drop_m, at)`, forwarded to the host for a co-op client (`ReplicaAuthority.FORWARDED`), and `FallDamage.land` works out the harm there from the host's own world and the player's load, so co-op clients get the same harm and only the host changes health.
  The landing place sent is used only when it is within 4 m of where the host last heard the player was.
- **How high it counts:** each kilogram carried over `load_free_kg` (10 kg) adds `load_per_kg` (0.6%) to the height (the plan's "by height and load"), and the water you land in takes `water_m_per_m` (6 m) of fall off for each metre of depth, at most `water_max_m` (18 m): two metres of water take a 10 m fall entirely, a very high fall into a lake still hurts.
  The water is the whole column under the landing, its top down to its bed (`FallDamage.water_below`).
- **Soft landings (Block, question 3292):** the host reads lying snow at the landing (1 m of effective fall per 30 cm, capped at 1 m), or bedding, bough or thatch roof/cap collision surfaces under the feet (0.5 m).
  These are initial tuning values in `data/survival.json`; the strongest cushion counts once, not added to water or other soft surfaces.
  Both damage and sprain duration use the reduced height, and the landing message names the cushion.
- **Harm:** `harm_m`, a table of [height it counts as, health lost] read between its rows and on past the last: nothing up to 3.5 m (walking off three blocks, jumping off two), about 4 at 4 m, 14 at 5 m, 27 at 6 m, 48 at 8 m, 70 at 10 m and 100 (death from full health) at about 13 m.
  A fall that takes the last of your health kills at once, cause "fall" ("You died of a fall", with its own tip on the death screen).
  Otherwise the player is told "Hurt by a fall of 6.0 m (health 73)." (lengths through `Units`), and the hurt look (red flash, flinch, thud; `HurtEffects`) plays as for any quick harm.
  Water that saved a fall that would have hurt says "The water broke your fall."
- **Sprains:** from `sprain_from_m` (5 m) the ankle may sprain: `sprain_chance` by the same height (half the time at 5 m, rising to every time from 8 m), rolled by the host from the player, the landing place and the game minute (`FallDamage.sprain_roll`).
  A sprain lasts `sprain_h` game hours by the same height (about 3 h at 5 m, 8 h at 6 m, 18 h at 8 m, 36 h at 10 m; at most `sprain_max_h`, 48 h), worse for higher falls (Block, question 3290); a second fall keeps the longer of the two.
  Harm from 3.5 m, sprains from 5 m and the chance are the recommended answer to question 4050, built while Block chooses; the first draft hurt from 3 m and sprained every fall from 4 m.
  Broken bones are not built (question 3290: a later step, with a splint).
  The limp is a stage in `Survival._effects` (`FallDamage.effect`): no sprinting, and speed from `limp_mild_speed` (85%) with `limp_mild_h` (3 h) or fewer left down to `limp_bad_speed` (55%) with `limp_bad_h` (24 h) or more, so it eases as it heals.
  Only time heals it (Block, question 3291): `FallDamage.step`, from `Survival.step`, counts the hours down in game time and says "Your ankle has healed" at the end; willow bark and the other remedies leave it alone, though they give back the health a fall costs as for any harm.
  Kept in the vitals as `sprain_h` (an optional key, so the save version didn't change).
  The HUD shows a "Sprained ankle" badge with the speed and the hours left (`HudStatus`).
- **Landing:** the landing thud is the footsteps' landing sound (`Footsteps`, louder and lower the further the fall), and the view dips by `dip_per_m` for each metre over half the report height, at most `dip_max_m` (0.4 m), and rises back (`FallDamage.dip_m`).
- Numbers in `data/survival.json` "falls", checked at startup (`FallDamage.validate`); field guide page "Falls and sprains" (Survival chapter).
- Checks in `tests/smoke_fall_damage.gd`.
- **Animals falling, and herds driven over an edge** (Block, question 3293: the same table, and herds can be driven over an edge; `AnimalFalls`, `scripts/gameplay/animal_falls.gd`; numbers in `data/animals.json` "falls"; first draft on main (pull request 654)).
  - A land animal's step down of more than `edge_m` (a walkable step, 1.05 m) is an edge, and an animal walking, grazing or fleeing at ease turns along it as before (`Animals.path_end`).
  - Panic takes one over (`AnimalFalls.goes_over`): a lone animal fleeing with its threat within `press_m` (12 m) leaps down a bank no higher than `leap_m` (3 m, no harm by the table); one fleeing in a herd of at least `herd_min` (2) living members with its threat within `press_m` runs straight on over an edge of any height; and once one of a herd has gone over, the rest of the herd that is fleeing follow it over for `follow_s` (6 real seconds), the hunter further back or not.
    Fish, the flying birds (`fliers`: grouse, duck, goose), kept animals and young ones never go over.
  - The fleeing animal's flight goal (`Animals.flee_goal`) takes a way over such an edge as a clear run, so a herd runs straight away from a hunter close behind it, over an edge that lies that way; drive fences still turn the kinds they turn, so fence arms keep a herd from turning aside.
    `Animals._flee` asks `AnimalFalls.try_over` before each step: a straight step that is an edge it goes over starts the fall.
  - The fall: state "fall", carrying its running speed and dropping under `gravity` (stopped straight down by a face), stepped by `AnimalFalls.step` at the top of `Animals.step`; something that scares it in the air only lengthens its scare.
    Its drop counts as a player's would with no load (`FallDamage.effective_m`; water under it softens it the same way, but snow, bedding and soft roofs don't: those cushions are the players' only, question 3292), and the players' table gives its harm as a share of 100 health: `FallDamage.harm_for` x the species' hp / 100 x `harm_mult`, so 6 m takes about a quarter of any animal's health and about 13 m or more kills any.
  - One that dies becomes a carcass where it landed ("killed in a fall"), a kill in the journal and the wild stocks for the player who drove it (the nearest player within twice `press_m` when it, or the first of its herd, went over: "driven_by").
    One that lives is hurt (its hurt cry plays, and it runs slower hurt, as `Wounds.speed_mult` does for any hurt animal) and runs on while still scared.
    One that lands in water swims at `swim_mult` of its walking speed to the nearest dry ground it can climb onto within `swim_m` ("swim_to"), or drowns when there is none.
  - Kept on the animal as optional keys ("fall_top", "fall_v", "driven_by", "swim_to", "over_h", "last_fall_m"), so the save version didn't change.
  - Checks in `tests/smoke_animal_falls.gd` (a pit dug beside a flat site).
- Not built yet: broken bones.
