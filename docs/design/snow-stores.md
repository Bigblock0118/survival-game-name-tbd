# Snow stores (current design)

Snow laid up in winter keeps food cold (`ColdStores`, `scripts/gameplay/cold_stores.gd`; Block, question 4303 (a) and question 108001; first draft).

- While snow lies at least `min_lying_cm` deep outside (`Snow.depth_cm` at the store's latitude and the ground height above it), a right click with bare hands or a wooden spade packs a load into a lined storage pit, or round a box, basket or jar standing in a cellar.
  Racks, haulers, boats and the raised cache take none, and neither does a store above ground or in a store room that is no cellar.
  Holding anything else, or Shift, the right click does what it did before, so a spade can still be stored.
- A load is `hand_kg`, or `spade_kg` with a spade (which wears a little), one every `pack_s` seconds, and each store takes `max_kg`.
  No item is made or used: lying snow is not taken away.
- A store with snow keeps at most `snow_c` (`Storage.keep_air_c`, so milk in it sours slower too) and is damp (`DampStores`), except a sealed box or a lidded jar.
- The snow melts `melt_kg_per_deg_h` for each degree above 0 the store would be at without it (`Storage.open_air_c`), so it holds through a frost, goes slowly in spring and fast in summer.
  A full pit packed as winter ends lasts about into midsummer.
- In a cellar the snow round any one store cools every store in the room, the loads add up and they melt together (`ColdStores.pool_kg`); the size of the room makes no difference (question 108003).
- State is `snow_kg` on the storage entity, absent when there is none, so older saves load unchanged.
  Taking a store up or lifting it leaves its snow behind.
- The target box says how much snow there is and about how many days it has at today's warmth, and the right-click line offers to pack more.
- A pit shows a bank of snow round its bundles, and a box or jar a bank round its foot, in four heights (`StoreVoxels.snow_bank`).
- Co-op: packing goes through `request_place`, and the entity carries the state to clients.

Numbers are in `data/survival.json` "spoilage" "snow_store".
