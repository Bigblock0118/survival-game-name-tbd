# Kyle's four picks: animal volume, far-off howls, worst stick first, plunge pools and mist (2026-12-20)

Asked for by Kyle (2026-12-20): build the four answers he gave on 2026-12-19 that needed code (questions 791, 793, 822 and 644).
Branch `claude/project-thread-t218pr`.
The four are small and touch different systems; they share a branch because Kyle asked for them together.

## What the player sees

- **Animals volume (question 791).** Options, Sound has an Animals slider, apart from Ambient, so a hunter can turn the wind down and still hear a deer bark.
- **Far-off howls (question 793).** On a night when wolves are about, a howl carries from far off now and then before any wolf is near, always from the same side that night, with the caption "Wolves howling far off".
  A lone howl on the first nights, a pack's chorus once packs come.
  It stops once a wolf is within earshot, whose own howls take over.
- **Worst stick first (question 822).** Putting a stick (or kindling, firewood, scraps) from a mixed bundle on a fire or a woodpile takes the one worst for carving, so the yew and hazel stay for tools.
  Laying a stick down to carve still takes the best one.
- **Plunge pools and mist (question 644).** The river bed at a waterfall's foot is scoured into a round pool 1.5 to 2.5 m deeper than the river (deeper under a higher fall), with a gravel bed.
  Mist rises off the pool and white spray is thrown up where the sheet lands.

## How it works

- `GameSettings`: a new row `sound/animals` (default 70, the Ambient default, so nothing gets louder or quieter by itself) and a bus `Animals` under Master; `AnimalSounds` plays on it, and the cave echo (`Ambience.apply_echo`) covers it too.
- `AnimalSounds.far_howl` (static rule) and `_far_howl` (the node): numbers in `data/sound.json` "animals" "far_howl", checked by `AnimalSounds.validate`.
  Client side like every animal sound, so it needs nothing from the host; each co-op player rolls their own.
- `Bundles.craft_values` (the measure `best_for_crafting` already used), `worst_for_crafting` and `worst_to_front`; `Fires.add` and `Woodpiles.add` call it before they take a piece.
- `WorldGenerator.plunge_extra` deepens the bed in `_column_data`; `VoxelWorld.fall_feet` lists each fall's foot; `FallMist` (client side) gives a fixed pool of emitters to the three nearest falls within 140 m, looking through the list twice a second.
- **Save version 39:** generated river beds change at waterfalls, so older saves are refused, as with every change to generated terrain.

## How it was tested

- New checks in `tests/smoke_options_sound.gd` (the slider and bus), `tests/smoke_animal_sounds.gd` (`_far_howls`), `tests/smoke_bundles.gd` (`_worst_first`) and `tests/smoke_basins.gd` (`_plunge_and_mist`).
- The mist and spray have not been looked at in a rendered game yet (the smoke test checks where and when they emit, not how they look).

## Left open

- Question 794 (new): how often and how loud the far-off howls are, and whether they should come from the side the wolves really come from.
- The mist doesn't drift with the wind or wet the player, and nothing freezes in winter.
- No field guide pictures were added; the three guide pages touched got a sentence each.
