# Old work sites that teach a technique (current design)

Decided by Block (question 2212, 2026-12-22: all four kinds); first draft on main (pull request 578); open questions 3400 to 3406 (`docs/questions/q3400-old-work-sites.md`).

- `OldSites` (`scripts/world/old_sites.gd`; numbers, loot and texts in `data/discovery.json` "old_sites") leaves a few places where earlier people did a job, each showing a later step on the way to metal.
- Four kinds, each its own page in the field guide ("Old work sites"):
  - `charcoal_mound`: a fallen-in charcoal clamp, a ring of dirt blocks (with gaps) round a burnt hollow with charcoal and wood ash lying in it; teaches the charcoal mound (`charcoal_clamp` page).
  - `adit`: a tunnel two blocks high and up to five deep cut into a rocky hillside, with a cold fire pit at its mouth, a worn-out antler pick and charcoal inside, sometimes a stone maul; teaches fire-setting and mining (`mining`).
  - `slag_heap`: a heap of dark basalt rubble two blocks high in the middle, an old hearth beside it, potsherds of broken crucibles, charcoal, sometimes a bit of picked ore or a copper bead; teaches smelting (`smelting`).
    There is no slag item (Block, question 658).
  - `kiln_ring`: a cold fire pit with the first courses of an updraft kiln still standing (4 bricks, `Kiln` stage one: the firebox walls), fallen fireclay bricks and potsherds round it; teaches the updraft kiln (`kiln`) and can be built on brick by brick.
- Placement (`OldSites.place_region`, called from `WorldGenerator._finish_job` after the camps):
  - each region rolls once per kind against its `chance`, from the seed, then searches on the generator's column data (no chunk is filled);
  - open-ground kinds try up to `tries` places: one level over their footprint, grass or dirt, 8 to 90 m from water, clear of trees, `spacing_m` from the other old sites of its region and `camp_m` from its camps (only the region's own count, so a region comes out the same whichever regions were made before it);
  - an adit starts from the region's rock outcrops and goes ring by ring outward for a column whose neighbour rises at least two blocks, with rock (and a roof) for at least `min_depth` blocks behind it, and no cave in the way.
- A site holds its standing blocks as a list; `OldSites.stamp` (from `VoxelWorld._finish_fill`) lays them as each chunk column fills, as generator output (no edit is recorded), filling a half-height block under a heap level.
  An adit's cells are air cut out of rock; a mound's earth is `dirt` (a fresh world holds no loose material, which `smoke_test` checks).
- What lies about is generated entities with the region's, after the camps' (no existing id moves; save version 51).
- Sites are in the world's meta (`OldSites.sites_of`), not saved: the same seed finds them again.
- For playtesting (Block, question 3404 c), larger guaranteed stacks in `data/discovery.json` leave more fuel, ash, sherds and loose bricks without changing tool wear, bonus rolls or the standing kiln.
- Walking within `find_m` (7 m) of one (`OldSites.step`, from `Journal.step`) writes "old_site:KIND" in the journal once, which reads "Came upon an old charcoal mound, fallen in (charcoal mounds), day 3" with the link to the guide page, and says what was done there in one message.
  The next-step hints are unchanged (question 3401).
- **On the map (Block, question 3401 c: "also mark the site on a map you carry"):** while you stand within `find_m` of a site, every map you carry (hand, hotbar, pack, off-hand or map slot; `Maps.carried`) whose marked page covers it gets the site's sign, once (`Maps.mark_place`, keyed by the site's place, `OldSites.site_key`), and one message says so ("You mark the old charcoal mound on your birch bark map.").
  The sign is `old_site` in `data/maps.json` (a crumbling wall, `auto_only`, so it isn't offered on the map screen), named by the kind's `map_name` in `data/discovery.json`.
  Like the other signs a map marks itself ("auto"), it doesn't count against the page's sign cap, fades on bark with the page's other marks, and can be scraped off by hand.
  A blank map, or a self-paging map with no page laid there yet, marks nothing until it has; a map you bring later marks the site when you walk up to it again (the journal line comes only the first time).
  It runs on the host in the survival step, and the map travels with the inventory, so co-op clients need no new forwarded call.
  No save change: the sign is one more entry in the page's `signs`.
- Smoke checks: `tests/smoke_old_sites.gd` (all four kinds in the test world, spacing, blocks laid, loot on open floor, the adit a clear tunnel, the pick worn out, the kiln's firebox, journal and guide links; a carried map marks a site once, a blank map doesn't, the sign is off the cap, a second map and a second site).
