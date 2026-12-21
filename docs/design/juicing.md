# Berry juice and berry wine (`Juicing`)

Asked for by Block (2026-12-21: "add juicing, threshing and crushing"); Block chose mash, then strain (question 1495).
Threshing and crushing are their own branch and design file (`docs/design/pounding.md`).

- Raspberries and blackberries grind in the mortar into `berry_mash`, and elderberries into `elderberry_mash` (`grinds_into`, `grind_takes` 4: four handfuls make one mash).
  Mills don't take berries: their `grinds` list in `data/survival.json` "mills" names only grain, acorns and cattail roots.
- `Juicing` (`scripts/gameplay/juicing.gd`) strains mash: a mash item has `strains_into` `{"liquid", "litres", "pulp", "unsafe"}`.
  Right-clicking mash onto a set-down vessel (`request_place`, `PlaceUses` before the hot-stone food line) squeezes one mash through the best strainer the player carries into the vessel's liquid, and gives the pulp back (dropped at the feet when there's no room).
  The strainers and the share of `litres` each lets through are in `data/survival.json` "juicing" "strainers" (cloth 1.0, grass basket 0.7); with neither carried it refuses.
  It refuses a lidded vessel, one with food or stones in it, a full one and one holding another liquid.
- The juices are liquids in hydration "liquids": `berry_juice` and `elderberry_juice` (drinkable, `kcal_per_l` read by `Liquids.sip_kcal`), with `ferments_into` (`berry_wine`) and `ferment_h`.
  The stack keeps the hour the juice was pressed in `juice_h`, mixed by litres when juice is added or poured (`Liquids.AGE_KEYS`, which also holds birch sap's `sap_h`).
- `Juicing.ferment` (`ferment_all` from the authority's curing pass, after `SapTaps.ferment_all`): juice that has stood `ferment_h` in a container that doesn't leak (`Sealing.leaks`) becomes `berry_wine`, in carried containers, set-down vessels and placed storage.
  Berry wine has `sour_h` and sours into vinegar when left open (`Souring`, unchanged).
- Elderberry juice is pressed with the stack's `unsafe` flag: a sip upsets the stomach like pond water (`UnsafeWater.sip`), and boiling clears it (`UnsafeWater.on_boil`).
  `Liquids.name_of` adds "(raw: boil it)" to any non-water liquid with `unsafe`.
  Raw elderberry juice that ferments keeps the flag.
- Pulp: `berry_pulp` is a little food; `elderberry_pulp` is not food; both go in compost (`data/soil.json`).
- Looks: icons and ground models for the mash and pulp from `tools/items/juicing_art.py`; the juice is a liquid in the vessel like any other and has no look of its own.
- Hints: `VesselHints.rmb_tub` gives the squeeze line or why not; `WorldUses` gives the mash's Leads-to line.
- Co-op: no new `request_*`; straining is a `request_place` on the vessel entity, which syncs.
- Tests: `tests/smoke_juicing.gd` (step `smoke_juicing`).
