# Falls and sprains (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Falls and sprains (Block put them first among the Stone Age suggestions, questions 330 and 2400, and asked for fall damage on 2026-12-23; `FallDamage`, `scripts/gameplay/fall_damage.gd`; questions 3290 to 3299).
- **What counts as a fall:** the drop from the highest point of the time in the air to where you land, on the ground or into water.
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
- **Harm:** `harm_m`, a table of [height it counts as, health lost] read between its rows and on past the last: nothing up to 3 m (walking off three blocks, jumping off one and a half), about 8 at 4 m, 27 at 6 m, 48 at 8 m, 70 at 10 m and 100 (death from full health) at about 13 m.
  A fall that takes the last of your health kills at once, cause "fall" ("You died of a fall", with its own tip on the death screen).
  Otherwise the player is told "Hurt by a fall of 6.0 m (health 73)." (lengths through `Units`), and the hurt look (red flash, flinch, thud; `HurtEffects`) plays as for any quick harm.
  Water that saved a fall that would have hurt says "The water broke your fall."
- **Sprains:** from `sprain_from_m` (4 m) the ankle sprains for `sprain_h` game hours by the same height (about 3 h at 4 m, 8 h at 6 m, 18 h at 8 m, 36 h at 10 m; at most `sprain_max_h`, 48 h), worse for higher falls (Block, question 3290); a second fall keeps the longer of the two.
  Broken bones are not built (question 3290: a later step, with a splint).
  The limp is a stage in `Survival._effects` (`FallDamage.effect`): no sprinting, and speed from `limp_mild_speed` (85%) with `limp_mild_h` (3 h) or fewer left down to `limp_bad_speed` (55%) with `limp_bad_h` (24 h) or more, so it eases as it heals.
  Only time heals it (Block, question 3291): `FallDamage.step`, from `Survival.step`, counts the hours down in game time and says "Your ankle has healed" at the end; willow bark and the other remedies leave it alone, though they give back the health a fall costs as for any harm.
  Kept in the vitals as `sprain_h` (an optional key, so the save version didn't change).
  The HUD shows a "Sprained ankle" badge with the speed and the hours left (`HudStatus`).
- **Landing:** the landing thud is the footsteps' landing sound (`Footsteps`, louder and lower the further the fall), and the view dips by `dip_per_m` for each metre over half the report height, at most `dip_max_m` (0.4 m), and rises back (`FallDamage.dip_m`).
- Numbers in `data/survival.json` "falls", checked at startup (`FallDamage.validate`); field guide page "Falls and sprains" (Survival chapter).
- Checks in `tests/smoke_fall_damage.gd`.
- Not built yet: animals falling and herds driven over an edge (question 3293, decided by Block: a step after falls have been played), broken bones.
