# Water containers, carriers, liquids and boiling (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Water containers (M4): birch bark stitched with spruce-root lashing (roots are dug near spruces).
  Right-click water to fill one (1 l); right-click elsewhere to drink a sip from it (`WaterContainers`).
  Leaking depends on how a container is made (`leak_l_per_hour` per item): stitched bark leaks until sealed with spruce pitch, at any time (right-click with pitch, or an optional last crafting step; `Sealing`).
  Set a filled one on a fire's embers as a pot to boil raw food into its boiled version; open flame or boiling dry burns it (`Boiling`).
  Hot-stone boiling (`HotStones`): heat hammerstones or chert in a fire (each heating may crack one), set a 3 l bark tub of water down, and move hot stones into it with wooden tongs until it boils.
  Water carriers and liquids (asked for by Block, first draft; Block chose carriers, a trough and pouring): the birch-bark bucket (8 l, a vessel with a withy handle), the deerskin waterskin (12 l, carried) and the hollowed log trough (30 l vessel hewn from raw timber; item `lift_full: false`: it can't be dipped full in the hand or lifted while it holds anything).
  The bucket, trough and waterskin are built in Block's voxel style (`VesselModels`: boxes in `surface.pix_*` pixel textures; a set-down pail or trough shows its water at the level held, the same models lie on the ground and are held in the hand).
  Other set-down vessels with an `item.<id>` pack model (the paunch and rawhide boiling bags) use it through `EntityViews._pack_vessel`.
  `Liquids` moves liquid between containers: right-click a set-down vessel pours in, or draws out when yours is empty or it is full; Shift+right-click a vessel always draws (target `lay`), Shift+right-click elsewhere pours out.
  The litres stay in the stack's `water_l`; `liquid` names the kind (no key = water; kinds in `data/survival.json` hydration "liquids"); pond water keeps `unsafe`, mead is water with `brew_*` (`Liquids.kind` gives "mead"); two kinds never mix, and code that adds liquid uses `Liquids.add` / `transfer` (amounts dissolved in a liquid, `Liquids.SHARED_KEYS`: `sugar_l`, `broth_kcal`, split by litres when poured).
  The hollowed log pail (10 l, adze work; Block, question 253) is a heavier, tighter bucket.
  `Hollowing` (Block, question 252): a felled log thick and short enough, right-clicked with an adze where it lies, or charred with a smouldering ember or lit torch and scraped out with a scraper, flake or knife, becomes a set-down `dugout_trough` vessel (150 l) lying along it; progress on the log (`hollow`, `char_h`, `char_left`), numbers on the item's `hollow` block.
  Broth and rendered fat (Block, question 254; `FoodLiquids`): food with `broth_kcal` boiled in a pot or tub (`FoodLiquids.on_boiled`, from the three boiling loops) turns its water into `broth`, sipped for its `broth_kcal`; tallow or animal fat right-clicked onto a burning fire melts into a carried container that doesn't leak as `rendered_fat` (not drinkable), which right-clicked onto a fat lamp fuels it.
  A full tub right-clicked onto stream water is set in the shallows, where acorns (gathered under oaks) leach into acorn meal over 36 game hours; boiling leaches them in an hour.
  A stone mortar set on the ground grinds acorns (ground acorns leach faster) and dried cattail roots (flour) when pounded with a hammerstone (`Mortars`); flour and meal bake into flatbread or boil into gruel.
