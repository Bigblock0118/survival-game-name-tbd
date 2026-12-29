# Fighting people, the ash-marked bandits and band raids (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.
Asked for by Kyle (2026-12-28: "we need some type of enemy's to make the game hard", "maybe bandits"), built on Block's answers to questions 2265 and 2270 to 2275 (`docs/roadmap/settlements-and-trade.md`).
The plan and the lore are in `docs/roadmap/bandits.md`; its questions are 103401 to 103499 (`docs/questions/q103400-bandits.md`).
Numbers are in `data/fighting.json`, read and checked by `Fighters` (`Fighters.validate`, called by `GameData`).

## Fighting (`Fighters`, `scripts/gameplay/fighters.gd`)

- Every person is a fighter: a band's people (entity type `person`, `Settlements`) and the ash-marked (type `bandit`, `Bandits`); `Fighters.TYPES` lists both.
- A strike along the look line (`Thrust.find`), a throw or a shot (`Hunting._fly`) asks `Fighters.on_line` for a person nearer than any animal.
  One already fighting, and every bandit, gets the animals' aim slack; a calm band person only the look line itself, so a near miss at a wolf never hits the trader beside it.
  `Hunting.land_strike` and `_fly` send a hit person to `Fighters.struck` with the blow's own damage (tool, quality, class, Jimbo), as for an animal; no new `request_*` is needed, so co-op clients strike through `request_thrust`, `request_throw` and the shot as before.
- A person has `hp` (100, a player's health, question 2271).
  Struck, they turn on the player (`fight: "fight"`, `foe`), and below `flee_share` (35%) they break off and run (`flee`).
  Killed, they drop their weapon at `weapon_q`, and anything they carried (a bandit's own things and what it took, a raider's take).
- In a fight a person runs in short legs, `plan_s` (0.4 s) at `run_mps` (4.4 m/s): each leg is one entity change of the same walk (`pos`, `to`, `t0`, `t1`) that `PeopleViews` eases along on every machine, turning up to 90 degrees each way round what blocks them, never through ground.
- Within reach of their weapon (`max_reach_m` at most) and with a clear line, they strike every swing of the weapon times `swing_mult` (1.8): `Hunting.damage` for the weapon at `weapon_q` times `damage_mult`, less what a raised shield and worn armour take (`Guard.take`, the weapons pack, pull request 1084), with knockback, waking a sleeper; the blow is drawn with the weapon's motion (`swing_h`, `swing`).
- They fight to drive a player off, not to kill (question 2273): at `yield_health` (25) they let the player be (`yielded`), and a bandit robs them first; a player who strikes again after that is fought to the death (`kill`).
  A death to them is any death (causes `bandit` and `person`, with their words and tips on the death screen; question 2275).
- A fighter who can't reach their foe for `give_up_s` (a shut door, deep water) gives up; one who flees calms after `flee_s`.
- Runs on the host only, from `GameAuthority.tick` with the people switch (`Fighters.step`, its own `FrameTimes` line), which also rolls for bandits and raids; tests keep the switch off unless they ask.
- The target box shows what they are doing and how hurt they look (`Fighters.state_words`); fighting people show "Strike" instead of "Trade", and the trade window is refused while they fight.

## A band's people (`Settlements.struck`, `killed`, `may_chase`)

- Striking one of a band's people costs `standing_hit_h` (12 hours) of that player's goodwill with the band (theirs alone, not shared), and every one of its people about the camp turns on them, each with the weapon of their role (`band.weapons`: hunters spears, elders throwing sticks, the rest clubs).
- They chase only within `chase_m` (45 m) of their fire, then walk back to their work.
- Killed, a person stays dead (`dead` in the band's record, never drawn again) and the band's standing with the killer falls to the lowest (`-cap`).

## The ash-marked (`Bandits`, `scripts/gameplay/bandits.gd`)

- Every `check_s` (5 s) the host rolls `chance_per_h` (3.5% a game hour, times `season_mult`: 1.8 in winter, 0.8 in summer) for one player out in the wilds: never before game day `from_day` (3), never within `band_keep_m` (150 m) of a band camp, only on land; one group at a time in a world.
- A group of `group` (2 to 3) shows up `spawn_m` (50 m) off on land already made, with a line on screen (the warning), and follows at `follow_m` (28 m) for `follow_s` (30 s), then a whistle and they attack (`follow` state, `Bandits.follow_step`).
  A player who reaches a band camp's reach is let go.
- Each carries a weapon (`weapons`: clubs, a spear, a throwing stick) and maybe a thing or two of their own (`loot`), and wears hides with a wolf-fur cloak (`wear`) on the player body with a look of their own.
- Striking one turns the whole group on the striker.
- A player beaten to `yield_health` is robbed (`Bandits.rob`) of the `take_stacks` (3) stacks from hotbar, pack, pouch and off-hand that a band would give most for (`Settlements.unit_worth`), and the group leaves; gone once `despawn_m` (120 m) from every player.
- F6 has "Bring the ash-marked (bandits) now" (`Bandits.debug_come`, asked for by Kyle, 2026-12-28, to test them): a group comes at once whatever the day, or a line says why not (a band's camp too near, no land around).
- Looked at up close (within 3 m), a bandit or a fighting person drops the crosshair box low, as a woven workpiece does, so it doesn't hide their face (`Fighters.box_low`; from the try on Kyle's graphics card, 2026-12-28).
- Not yet: the ash on their faces (their look waits for Kyle's preview), bands rewarding players who drive them off (question 103406).

## Camps of the ash-marked (`BanditCamps`, `scripts/gameplay/bandit_camps.gd`)

- Asked for by Kyle (2026-12-28): rare camps about the world, each with a stash that may hold good things.
- Each `cell_m` (512 m) square has one with `chance` (10%; Kyle: "make sure bandit camps are rare"), from the world seed; nothing is made until a player is within `lay_m` (180 m) of its spot and the land there is made, so walking costs only a few hashes every `check_s` (4 s).
  A spot on water, within `band_keep_m` of a band camp or within `keep_from_start` of the start is no camp.
- Round the fire (`BanditCamps._build`; Kyle, 2026-12-28: better than the bands' camps, the same 2 or 3 people): a lean-to as an old camp's, open to the fire, on the first of the four ways that fits; a ring of drive fence `fence_r` (7) blocks out with a `gate_deg` gap toward the lookout's post `lookout_out` (11 m) out on the far side; a bracken bed for each of them; a raised cache (`cache_item`, stocked from `cache`), a tool rack (`tool_rack`) and a clothes rack (`clothes_rack`) of stolen things; and goods lying about (`lying`).
  The pieces are laid with the real block edits after the land is made, so they are saved like a player's and taken down like any piece; the camp keeps `tree_clear_m` (8 m) from trees, and a fence post never goes where a trunk stands.
  The first guard keeps the lookout's post, watching `lookout_m` (35 m) round it, and whistles the camp up; the others watch `guard_m` round the fire.
- About `river_share` (40%) of the camps keep watch over a river crossing instead (Kyle, 2026-12-28): from `river_tries` seeded points the camp steps down the generator's distance to water (`VoxelWorld.wdist`) to `bank_m` (4 m) from it, and takes a bank where flowing water (`flow_at`) is at most `ford_m` (14 m) across with land beyond; only on land already made, and if none is found the camp goes on open ground as the others do.
  It reads only the generator's column data, so it follows whatever rivers the generator makes (rivers were being joined to the sea on another branch at the time).
- A camp is a cold fire pit (`bandit_camp` on the fire entity) and a coiled grass storage basket beside it (`stash_item`), stocked from the `stash` tiers: each tier rolls its chance, then picks some of its goods without repeats (common, good, rare).
- Its record (`a.settlements["bandit_camps"][cell]`: pos, fire, stash, guards left, group, out, cleared) is saved with the bands' records, so no save format change.
- The guards (2 or 3, `guards`) are bandit entities with `camp` set, made at the fire while a player is within `wake_m` (90 m) and put away when every player is far (what they took goes into the stash); they don't count as the one roaming group.
  They keep watch (`guard`) and the whole camp sets on a player within `guard_m` (22 m), chasing only within `chase_m` (60 m) of their fire; calmed, or after robbing a player, they walk back to the fire and keep watch again, and what they took goes into the stash.
- A guard killed, or fled out of sight, is one fewer; when none are left the camp is cleared for good and says so (`BanditCamps.lost_guard`; question 103408 is open on whether they come back).
- F6 has "Make a bandit camp near me" (`BanditCamps.debug_make`, about `debug_m` off) and "To the nearest bandit camp" (Kyle, 2026-12-28; `BanditCamps.nearest_target`, `lay_now`, `lookout`): a jump to the nearest camp still kept, laid out or not, landing on land beyond `guard_m`; host only.

## Keeping pace with the player (`BanditPace`, `scripts/gameplay/bandit_pace.gd`)

- `step_of(a, pid)`: the highest `data/fighting.json` "pace" step whose `made_any` holds an item `TechTree.made` says the player made; `highest_near(a, p, m)` for the players within `m`.
- `kit(rng, step)` rolls one bandit's gear: the step, or one below by `below_chance`; a weapon from the step's list, armour from its `[item, chance]` pairs, quality `fight.weapon_q + q_per_step * step`. `dress(e, kit)` puts it on the entity (`weapon`, `q`, `step`, `armour`), the armour also in its `wear` slot of `worn` so `PeopleViews` draws it.
- `Fighters.struck` takes `armour_share(e)` off a player's blow (capped by `guard.armour_most`, as a player's); `_try_strike` and `_dies` use `weapon_q(e)`; a killed bandit drops its armour too.
- `Bandits.come` dresses a group at the step of the player it comes for; `BanditCamps.lay_out` saves the camp's `step` (the highest near it); `_guards_out` first calls `BanditCamps.grow(a, r, step)`, which sets out one `camp_store` of the step's `camp_goods` for each step climbed (ids kept in the record's `grown`) and raises `step`, so each step's goods come once.
- Saved: `step` and `grown` in the camp record (in `settlements`, saved whole) and the new keys on bandit entities; old saves read them with defaults (no version bump).

## Band raids (`BandRaids`, `scripts/gameplay/band_raids.gd`)

- Every `check_s` (10 s) each band with a record looks for a cause (question 2270): a player whose standing with it is at or below `standing_below_h` (-10), or a hungry season (`hungry_seasons`, winter, with under `hungry_food_h` hours of food in its stores) while a player's stores within `reach_m` (400 m) of its fire hold `plenty_food` (12) portions.
- It warns first (`rec.raid`, a line on screen about a broken spear by the stores) and comes `warn_h` (18 game hours) later, once a player is within `near_m` (30 m) of the stores, waking a sleeper; nobody near, no raid (question 2272).
  A gift or a fair trade that lifts the standing, or the hunger ending, calls it off; at most one raid a season (`raided_sn`).
- Up to `raiders` (3) of the band's living people, never the elder, come from the band's side (`person` entities with `raid` set, left out of the camp's own people in `Settlements.step`): they make for the stores, fight a player within `defend_m` (5 m) to drive them off (killing only one who keeps fighting, question 2273), take the `take_stacks` (4) stacks a band values most, and go home, where what they took joins the band's stores.
- No standing is lost by fighting raiders off beyond what a blow costs (question 2274 is about players raiding a band, which is not built yet).

## Save and co-op

- No save format change: fighters are entities (their fight state in their own keys) and the bands' records keep `dead`, `raid` and `raided_sn` as new keys; a save from before loads as it was.
- The host runs every fight, as it runs wolves (question 2275); clients see fighters through the entity updates and draw them with `PeopleViews`.

## Fixes from the review of pull request 1034 (2026-12-29)

- A player a band's person or a camp's guards beat down is remembered (`spared` on the person, `spared` on the camp record): the guards don't set on them again while they keep clear, and striking one again makes them fight to kill.
- A killing blow turns the rest of the group (or the camp's guards) on the killer, as a wound does, so another player's shot in co-op draws them off.
- A roaming group fighting a player gives up when the player reaches a band's camp, as it does while following.
- What a guard brings home that the stash can't hold (full, or carried off) is dropped by the fire, never lost.
- A warned band raid that finds nobody free to come waits instead of being spent; calm people out at the camp leave their work to come.
- Strikes and shots meet a person where they are now, not anywhere along their walking leg; a camp of people draws its living members, past the dead and the raiders, up to the usual number.
- The camp search takes the waiting cells near players in turn (by the game minute), so a cell that must wait never holds up the others; the ground under a camp's pieces is saved with them.
