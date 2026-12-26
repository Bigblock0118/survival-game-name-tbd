# Items never hide a lit fire (2026-12-24)

Finding 26 of the Stone Age playtest on Block's PC: the F6 building kit fell onto a lit fire, the fire was hidden under the pile, and walking into it burned the player from 100 to 78 health.
Block chose on a card that items may not land on a lit fire ("Block it"): they slide off.

- `FireClear` (new helper, `scripts/gameplay/fire_clear.gd`): `fire_under` finds a lit campfire (tinder, kindling, fuel or embers; not a wild fire) within `drop_clear_m` of a point across the ground and within 1 m of its height; `off_fire` moves the point out to just past that on the side it landed (toward the player when it landed in the middle), up to three times for fires side by side.
- `GameAuthority._spawn_item` runs every dropped or spawned item through `off_fire`, so the overflow of a full inventory, things that fall out of a fire's work, butchery and every other drop land beside a lit fire instead of on it.
- Q (`GroundSpots.set_down` and its target-box check `refusal`): aimed at a lit fire, the aim moves off it far enough that the ground spot it falls in is clear; `_fit` never offers a spot within `drop_clear_m` of a lit fire; when nothing fits beside it, the refusal says "Not on the lit fire: set it down clear of the flames."
- A fire that is out keeps what lands on it, and wild fires still burn what lies in them, as before.
- `drop_clear_m` is 0.8 m in `data/fire.json` (the burn radius is 0.55 m), a tuning number as built until a playtest.

No save data changes, so the save version stays.

Tests: new step `smoke_fire_clear` (`tests/smoke_fire_clear.gd`).
