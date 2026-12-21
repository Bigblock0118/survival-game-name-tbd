# Survival meters (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Survival (M3): meters live per player in the authority and step in fixed game-minute steps; numbers live in `data/survival.json`.
  The tick catches a long jump up for `GameAuthority.SURVIVE_BUDGET_US` a frame (`PlayerSurvival.step_all(a, budget_us)`: a time skip's 48 hours is 2,880 steps, over a second in one frame; asked for by Kyle, 2026-12-20); `survive_now()` with no budget does it all at once (tests), and both end with the same meters.
  Fire and shelter warm players through `GameAuthority.warmth_sources`.
  Below the temperature you need you cool by `cool_per_c_hour` for each degree short; above it you warm back by `warm_per_hour` plus `warm_per_c_hour` for each degree over, up to `warm_max_per_hour` (Block, 2026-12-20: a fire's warmth felt too small), so a big fire close by brings you back faster.
  Water wets you in proportion to its depth where you stand (soaked at chest height).
  Standing in a lit fire burns you (`FireBurns`, see `docs/design/fire.md`): no healing while you burn, and a death at 0 health is "burns" (Kyle, 2026-12-20).
  Death drops everything carried where you died and respawns you on your camp's bed, if you made camp and it still stands, else at the spawn point (`HomeCamp`, see `docs/design/camp-respawn.md`; Block, 2026-12-20).
  One life only (`OneLife`, asked for by Block, 2026-12-21, question 1062): New game has a switch "One life only"; in such a world the first death ends it.
  The state is `GameAuthority.one_life` (`{"on", "ended": {pid, name, cause, hours, lived_h}}`), saved with the authority state under `one_life` and read back as an ordinary world when a save has none, so the save version didn't change.
  `PlayerSurvival.die` still drops your things and respawns you, then `OneLife.on_death` records the end before `player_died` goes out, so the death screen shows the end: "You died" (or "The world has ended" for the other players in co-op, naming who died), the time lived, and only Main menu.
  Once ended, `main` marks the world's `world.cfg` (`SaveSlots.mark_ended`) so the start screen can't load or continue it, and makes no more saves; while it is still going Load last save (F9, the death screen's button, the Older saves list) is refused (`OneLife.reload_refusal`).
  In co-op any player's death ends it for everyone: `_h_died` carries the state to the dying client and `NetSync` mirrors `one_life` to the rest (`main._check_one_life_end` opens their end screen); questions 1390 to 1392.
  A death screen (`DeathScreen`, asked for by Kyle, 2026-12-20) covers the respawn: what killed you, how long that life lasted (`last_life_h`, counted from `life_start_h`), which way and how far your things lie from where you wake, a tip for that cause, and Get up / Load last save / Main menu; playing alone the world waits while it is up.
  Energy burn was lowered after the M6 playtest (50 kcal an hour resting, 45 more working), and again by Block on 2026-12-19 (35 resting, 30 more working, 30 more shivering).
  Easing the early game (Block, 2026-12-19, "the realistic digestion set"): a new game starts with a full belly (3,000 kcal), the stomach empties at 30 bulk an hour (a full meal in about 3 game hours, like a real stomach), so raw cattail roots alone can cover a working hour, nutrient groups fade at 0.4 an hour, and "Hungry" starts below 1,200 kcal.
  A food stage with `heals` (Hungry) doesn't stop health recovering; Very hungry and Starving do (`Survival.step`).
  Cattail roots and everything made from them carry about 1⅔ times their old energy (raw root 100 kcal).
  Food comes from foraging (M4: wild plants in `data/plants.json`, gathered with E, regrowing over game days) and from F6.
  Exhaustion (the `fatigue` section of `data/survival.json`, kept in vitals `awake` as hours awake) is what the player sees: the HUD meter, the stages (Mildly exhausted from 16 h, Exhausted from 24 h, Severely exhausted from 36 h), the field guide and the messages say "exhaustion", never "tiredness" or "rest" (asked for by Block, 2026-12-20).
  The HUD's Exhaustion bar fills as it builds toward collapse at 48 h.
  Six hours asleep on the bare ground clear any amount of exhaustion (Block, 2026-12-20): an hour asleep takes away the hours awake you lay down with (vitals `sleep_from`, at least `full_rest_floor_h`, 16) divided by `full_rest_hours` (6), times a better bed's `bed_rest` (`Survival.rest_per_hour`).
  A sleep cut short keeps what it cleared; lying down again sets a new pace from what is left, never slower than a 16-hour day's, so a sleep broken off from heavy exhaustion takes somewhat longer in all (from 30 h, broken at 3 h: 3 + 5.6 h).
