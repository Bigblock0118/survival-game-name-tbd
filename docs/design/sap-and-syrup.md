# Birch sap and syrup (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Birch sap and syrup (asked for by Block, first draft): `SapTaps` (`scripts/gameplay/sap_taps.gd`; numbers in `data/items.json` `sap_spout` "tap" and `birch_syrup` "from_sap").
  A `sap_spout` (carved from a stick) right-clicked onto a standing birch with a `bore_with` tool carried (awl, flake, knife) sets the tree's `tap` (`h`, `spout` stack); a liquid container right-clicked onto it hangs there (`tap.vessel`, `last_h`) and gains sap lazily (`SapTaps.gain_l`, `settle` when looked at or taken; `season_mult` is the seasons hook) until `run_hours` after tapping.
  E (`SapTaps.interact`, before bees and fungus in `request_interact`) takes the vessel, then the spout; `Felling.chop` calls `SapTaps.on_felled`.
  Sap is the liquid `birch_sap` (`Liquids`, drinkable, `kcal_per_l` read by `Liquids.sip_kcal`) in `water_l`, with `sugar_l` (litres of sap's worth of syrup; `Liquids.transfer` carries it, `Liquids.empty` clears it).
  Boiling sap (`Boiling.step`, `_step_fired`, `HotStones.step_all`) goes through `SapTaps.boil_down`: water boils off down to the syrup, which becomes `birch_syrup` portions in the pot's or tub's `food` (boiled), and the vessel is left empty; a bark pot left empty that way doesn't burn.
  Sap right-clicked onto a fire's pot of sap tops it up (`SapTaps.pour_into_pot`).
  `SapViews` (a node from main) draws the spout and the hanging container.
  No new `request_*`.
  Block's 2026-12-18 answers: sap runs only round the spring thaw and weaker in the cold (`SapTaps.season_mult(hours, lat)`, tap `season` and `cold`, summed hourly in `gain_l`; the tap keeps its `lat`; always 1 in a fixed climate); sap carries `sap_h` (litre-weighted age) and ferments into the liquid `birch_wine` after `ferment_hours` in a container that doesn't leak (`SapTaps.ferment`, `ferment_all` from `cure_now`); a pulled spout leaves `tap_scars` (angles; the tap's `ang` places the next bore round the trunk, `bore_pos`), drawn by `SapViews`; birch syrup is an `alt` on the honey flatbread recipes.
