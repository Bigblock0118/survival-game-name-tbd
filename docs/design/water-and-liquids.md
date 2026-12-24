# Water containers, carriers, liquids and boiling (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Water containers (M4): birch bark stitched with spruce-root lashing (roots are dug near spruces).
  Right-click water to fill one (1 l); right-click elsewhere to drink a sip from it (`WaterContainers`).
  A leak spills the liquid and its proportional dissolved contents; a container that leaks empty clears the liquid and its age keys.
  Leaking depends on how a container is made (`leak_l_per_hour` per item): stitched bark leaks until sealed with spruce pitch, at any time (right-click with pitch, or an optional last crafting step; `Sealing`).
  Set a filled one on a fire's embers as a pot to boil raw food into its boiled version; open flame or boiling dry burns it (`Boiling`).
  Two or more different foods boiled together in a fired clay pot become a stew instead (`Stews`, see [One-pot stews](stews.md)); a clay pot on a fire shows its water, broth or stew in its neck (`PotContents`).
  Hot-stone boiling (`HotStones`): heat hammerstones or chert in a fire (each heating may crack one), set a 3 l bark tub of water down, and move hot stones into it with wooden tongs until it boils.
  Taking boiled food from a pot or tub reports when nothing fits or when some cooked portions stay behind; a full inventory is a refusal, not a different interaction.
  Water carriers and liquids (asked for by Block, first draft; Block chose carriers, a trough and pouring): the birch-bark bucket (8 l, a vessel with a withy handle), the deerskin waterskin (12 l, carried) and the hollowed log trough (30 l vessel hewn from raw timber; item `lift_full: false`: it can't be dipped full in the hand or lifted while it holds anything).
  The bucket, trough and waterskin are built in Block's voxel style (`VesselModels`: boxes in `surface.pix_*` pixel textures; a set-down pail or trough shows its water at the level held, the same models lie on the ground and are held in the hand).
  Other set-down vessels with an `item.<id>` pack model (the stomach and rawhide boiling bags) use it through `EntityViews._pack_vessel`.
  `Liquids` moves liquid between containers: right-click a set-down vessel pours in, or draws out when yours is empty or it is full; Shift+right-click a vessel always draws (target `lay`), Shift+right-click elsewhere pours out.
  The litres stay in the stack's `water_l`; `liquid` names the kind (no key = water; kinds in `data/survival.json` hydration "liquids"); pond water keeps `unsafe`, mead is water with `brew_*` (`Liquids.kind` gives "mead"); two kinds never mix, and code that adds liquid uses `Liquids.add` / `transfer` (amounts dissolved in a liquid, `Liquids.SHARED_KEYS`: `sugar_l`, `broth_kcal`, split by litres when poured).
  Souring (Block, questions 445 and 610; `Souring`, stepped in the authority's curing pass): a liquid with `sour_h` in hydration "liquids" (mead once fermented, birch wine) counts hours in an open-mouthed container in the stack's `air_h` (carried, in set-down vessels and in placed storage), and at `sour_h` turns into its `sours_into` (`vinegar`, a sour drink).
  Berry juice and berry wine (`Juicing`, `docs/design/juicing.md`): mash strained into a set-down vessel; juice ferments by its `juice_h`, berry wine sours like birch wine.
  A container is closed when it has a `lid` (`Pottery.close_jar`) or its item is `stoppered` (waterskin, bladder flask); pitch on the seams doesn't close the mouth.
  Lifting the lid (Block, question 611; `JarLids`): nothing is drunk, filled or poured from a lidded jar (`JarLids.refuse`); E with it in hand and nothing aimed at (`Interactions.route`, kind "") lifts the lid into the inventory and restores the jar's own `sealed` from before (`lid_seal_was`), so mead or wine in it sours until the lid is right-clicked back on.
  Vinegar pickles food (Block, question 612): see `Pickling` in [Spoilage, health and food storage](spoilage-and-health.md).
  `air_h` is poured along by litres (`Liquids.transfer`) and cleared when a container is emptied or a new comb starts a brew; a container's line says "(open to the air: it will sour)" or "(open: turning sour)".
  The hollowed log pail (10 l, adze work; Block, question 253) is a heavier, tighter bucket.
  `Hollowing` (Block, question 252): a felled log thick and short enough, right-clicked with an adze where it lies, or charred with a smouldering ember or lit torch and scraped out with a scraper, flake or knife, becomes a set-down `dugout_trough` vessel (150 l) lying along it; progress on the log (`hollow`, `char_h`, `char_left`), numbers on the item's `hollow` block.
  Broth and rendered fat (Block, question 254; `FoodLiquids`): food with `broth_kcal` boiled in a pot or tub (`FoodLiquids.on_boiled`, from the three boiling loops) turns its water into `broth`, sipped for its `broth_kcal`; tallow or animal fat right-clicked onto a burning fire melts into a carried container that doesn't leak as `rendered_fat` (not drinkable), which right-clicked onto a fat lamp fuels it.
  Broth (Block, Q450) ages through the temperature-dependent `Dairy` keeping pass, in carried, dropped, placed and stored containers.
  At 48 reference-temperature game hours it becomes non-drinkable `spoiled_broth`; reboiling before it goes off resets its age, and the age is shared by litres on a pour.
  The rendered fat melting action refuses closed vessels or ones without enough room for a whole piece.
  Less than one piece (`melt_l`) stays liquid even after cooling, including any remainder after whole pieces set.
  On `codex/fat-map-451-454` (Q451), fat sets after one game hour away from lit fires within 3 m (`set_h` and `warm_m` in survival.json). Whole pieces go into the carrier's pack or onto the ground, leaving fractional pours in the vessel. Cooling time travels with a pour, weighted by volume. Older containers start with zero cooling time.
  A full tub right-clicked onto stream water is set in the shallows, where acorns (gathered under oaks) leach into acorn meal over 36 game hours; boiling leaches them in an hour.
  A stone mortar set on the ground grinds acorns (ground acorns leach faster) and dried cattail roots (flour) when pounded with a hammerstone (`Mortars`); flour and meal bake into flatbread or boil into porridge.
