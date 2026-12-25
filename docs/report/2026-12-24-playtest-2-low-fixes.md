# Low findings of the second Stone Age playtest (2026-12-24)

Asked for by Block (2026-12-24: "Make fixes for the issues found"), from the second Stone Age playtest on Block's PC (main 832c8cf).
Owner: Block.
The three medium findings were fixed in pull request 855, finding 4 there too, and finding 9 (debug items dropped on a fire) by pull request 850; this branch takes the low findings still open.

## What changed

- **E at a fire with a crucible (finding 5).** The target box said "Inspect", but E lifts a cool crucible out (`Interactions` asks `Smelting.interact` before the fire's own E).
  It now reads "Lift the crucible out" below `lift_c`, and "Inspect (the crucible lifts out once it cools)" above it (`FireHints.fill`).
- **Hold E on a bare pit (finding 6).** `TakeUp.holds` offers hold E on a fire only while it has wood, tinder or food on it, or is a kiln or oven, so a bare pit no longer shows "Take back all the wood and tinder"; a tap of E still takes pots out of the pit.
- **The tin mix after more copper (finding 7).** Each copper piece loaded after tin says the mix as it will be once melted (`Smelting.tin_note`): the line when the tin went in counted only the copper already there ("1 part tin to 1 of copper").
  The mix words themselves are `alloy.mix` in `data/metal.json`, unchanged: 1 part tin to 5 (17% tin) is past "a hard bronze, on the brittle side" (15%), so "too much tin: hard but brittle" is as built.
- **A fire too cool to melt (finding 8).** A burning fire whose crucible can't reach the melt's heat without the bellows says so in the inspect text and the target box, with the heat needed: "This fire can't get the crucible hot enough to melt the copper (1085 °C): add charcoal, or pump the bellows." (`Smelting.too_cool`, from `target_c` with no blast).
- **F6 menu size and place (finding 10).** Every page counts toward its size (`use_hidden_tabs_for_min_size`) and it never opens smaller than the last time (`DebugMenu._open_size`), so its buttons stay put between tabs and openings.
- **F6 spawns in the playtest log (finding 11, first half).** A new `debug` event: an item spawned with its count, the test kit or building kit, or a time skip in game hours, so first held items can be told from ones found by play.
  The repeated hints (finding 11, second half) are as designed: a hint is written again after another one has shown (`docs/design/playtest-log.md`), so that is unchanged.
- **F6 item search order (finding 13).** Closest matches first: the whole name or id, then a whole word, then a word's start, then anywhere (`ItemCategories.match_rank`); "tin" now lists the tin items before "Antler tine".
- **Losing heat badge (recheck of the first playtest's finding 2).** It says "get dry" only when the player is wet or in water (`PlayerSurvival.cold_causes`, which the badges already took).

## Not changed

- Finding 12 (the right arm stayed in the drill pose for a while) couldn't be reproduced headless, and pull request 855's held-action stop may have changed it; to watch in the next playtest.
- Day 1 cold by mid-morning (first playtest finding 1) is a tuning number, the FPS at the stream has Grok's audit plan, and finding 26 of the first playtest is in another thread.
- No numbers, data or save data change, so the save version stays.

## Tests

- `tests/smoke_playtest_2_fixes.gd` has a new `_low_findings` part: the crucible E lines cool and hot, no hold E on a bare pit, the too-cool note on wood and none on charcoal, the tin note, the Losing heat line dry and wet, the search order for "tin", and the log's `debug` kind.
- `tests/smoke_take_up.gd`: an unlit fire with wood on it still offers hold E, and a bare pit no longer does (changed on purpose).
- `tests/golden/target_hints.txt`: the 44 "fire out" lines (a bare pit with each held item) change, all losing the hold E line, on purpose.
  On Windows the 44 "woodpile two" lines read differently from the Linux golden even on main, so those were left as main has them.
