# Stone tidal weirs

Asked for by Kyle (2026-12-24: "fish traps", with chum bait and fish ponds).
First draft on main (pull request 782, carried with 771 and 774; built on pull request 771).
Code: `scripts/gameplay/tidal_weirs.gd` (`TidalWeirs`), with small hooks in `Traps.step` and `DryStone.place`.
Numbers: `data/animals.json` `tidal_weirs`; open questions 4625 and 4626 (`docs/questions/q4620-fishing-chum-ponds-weirs.md`).

## Building one

- Dry stone (`DryStone`, rubble fitted with C) can be fitted on a submerged inland bed (92402), but at sea only on cells the tide has left (`Sea.at` and not `Sea.water_left`): a tidal weir is built at low water.
  The fitted cell replaces the bared sea water; at high water the sea stands round it.
- Bricks in mortar are still refused under any water.

## How it catches

- `TidalWeirs.arms(a, kind, pos)` counts the weir at a basket trap or net (`traps`) on the flats (`on_flats`: a sea column with at most `flats_m` of water over the bed at high tide).
  It collects the directions of sea columns within `radius_m` holding dry stone (whole blocks or cells, a block below to a block above the trap) and groups them into arms as a wattle weir's are (`Traps.arms_from`, shared with `Traps.arms_of`): `per_arm` columns within `arm_spread_deg`; two arms 30 to 150 degrees apart make a V.
- `TidalWeirs.catch_at(catch, n, h)`: in a game hour when the tide falls (`ebbing`: `Sea.tide_m` lower than a quarter hour before), the trap's catch chances get the sea fish in `catch` (flounder, herring, cod) added and are multiplied by `mult[0]` for one arm, `mult[1]` for a V.
  On the rising tide, or with no weir, the catch is unchanged.
- `Traps.step` works the arms out once a step and applies `catch_at` hour by hour, so a trap left for a day gets each ebb.
- The species still have to live there (`Traps.lives_here`), so a weir on fresh water does nothing, and the wild stock thins and grows back as for any trap (`WildStocks`).

## Not built

- Fish left lying in the pool behind the wall to gather by hand (question 4625).
- Stone weirs in rivers (question 4626).
