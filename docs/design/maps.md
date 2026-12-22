# Maps (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Maps (asked for by Block, first draft): four Stone Age tiers in `data/maps.json` (crude stone, birch bark, wooden slab, bound wooden map).
  A map's pages live on its stack (`map`): each page is anchored where first marked, sized by quality, with a grid of what the ground was (open, forest, water, rock, height), when each square was marked (bark fades), marks (fires, storage, traps) and every player's last arrow (`seen`, by player id, in their colour).
  Hold R with a map in hand to mark it (`Maps.stroke`, needs a marking tool and the off-hand free); M reads it (`MapPanel`, `MapCanvas`); the wooden slab in the off-hand marks itself as you walk and shows as a minimap (`Maps.step_live`, `HUD.set_minimap`).
  The bound map's four pages turn by hand.
  Sight and strokes scale with tier (Block).
  Stone and bark maps wear with age (`wear`, settled lazily from the stack's `worn_h`; `q_made` is the quality to restore) and Shift+R touches them up (`Maps.touch_stroke`); the slab and bound maps don't age but lose `death_q_loss` for good when you die carrying them (`Maps.on_death`).
  The slab and bound maps also draw worn trails (`trails` record, `Maps._record_trails` from `Trails` wear into the page's `tr`; Block, Q72).
  Held models: `MapModels` (through `HeldModels`), also drawn in the left hand from the off-hand.
- **The birch bark map in the off hand (asked for by Block, 2026-12-20, changing his question 74 answer):** it is no longer two-handed and is `live`, so held in the off-hand it marks itself as you walk and shows as a minimap like the slab; it still fades and cracks with age (question 1241).
  Since 2026-12-22 that is the map slot, not the off-hand (below).
- **The map slot (asked for by Block, 2026-12-22: "minimap capable maps should go in a designated map slot instead of the off hand and will stay with you when you die"):** `map:0` (`Inventory.MAP_SLOT`) holds one `live` map (birch bark or wooden slab) and nothing else; the off-hand refuses such a map and points to the slot.
  The map there marks itself as you walk (`Maps.step_live`) and is the minimap (`Maps.minimap_view`), with both hands free, so two-handed work stays open.
  F with a minimap map in hand puts it in the slot (swapping out the one there, `Hands._to_map_slot`); shift-click and drags move it in and out; a minimap map picked up or made goes in the empty slot first.
  M reads the map in hand, else the one in the slot; signs are marked on it from the map screen, and Shift+R with no map in hand touches it up.
  It stays with you when you die, and a wooden slab there still loses its `death_q_loss` (decided by Block, 2026-12-22, question 2140; `settings.slot_death_loss`).
  It marks two signs by itself (`Maps.mark_auto`, `settings.auto_signs`): "Where I fell" (the `fell` sign, `auto_only`, not offered on the map screen) when you die, and "My camp" when you make camp (`HomeCamp.make`); one of each per player, the new one replacing the last, only on the page already marked there, and not counted against the page's sign cap.
  An old bark map lies at the first abandoned camp (and others by chance) and is marked round the camp when first carried (`Maps.fill_found`, see `docs/design/progression-aids.md`); a next-step hint points to making a first bark map (`ProgressHints.map_hint`).
  Co-op: moves in and out of the slot use the forwarded `request_move` and `request_quick_move`, and the slot travels in the player dict like the rest of the inventory.
  The map in the slot hangs on a cord at the outside of the right hip, behind the belt's right loop, with or without a belt: on the Tab view body and on other players in co-op (`PlayerModel._hip_map`, `hip_map_id`; Block, question 2145).
- **How a page is drawn (asked for by Block, 2026-12-20: early maps should look better):** `MapCanvas` paints the page on its material, `MapSurface` (a rounded slab of speckled, pitted stone with a crack; a bark sheet with torn ends, lenticels and a curled corner; a carved board with grain round a knot and a cord through a hole; boards lashed to a pole spine), after `docs/concepts/map_tiers_stone_age.jpg`.
  Marks are cut in: a dark groove with a pale lip below and right of it.
  Water is traced as a shoreline (marching squares on a half-square lattice, `_draw_water`) with ripples inside; hills draw as peaks where the ground tops out (`_summit`) and a few between, ochre on their shaded side on maps with ochre, hatched otherwise; forest as pictograph trees (fir or leafy); bare rock as pebbles; worn trails dashed.
  The canvas has two layers: the ground (surface and terrain) redraws only when what the page shows changes (`MapCanvas._key`), the top (signs, names, arrows) on every view, so a live minimap's moving arrow doesn't redraw the land.
  Arrows are leaf-shaped flint points in each player's colour.
  `pixel` > 1 is the chunky look: the ground drawn that many times smaller in a `SubViewport` and scaled up crisp, with peaks, trees, ripples and pebbles as pixel signs (`GLYPHS`) on a full-size layer; which look the game uses is `settings.look` in `data/maps.json` (`carved` or `pixel`, with `pixel_screen` and `pixel_minimap`; `MapCanvas.look_pixel`), carved (decided by Block, 2026-12-20, question 1240).
- **Signs (asked for by Block, 2026-12-20):** small pixel pictures (`MapSigns`, rows in `data/maps.json` "signs": # ink, o accent, . bare, with a pale outline) for camp, fire, water, fishing, game, food, wood, stone, cave, danger, cache, trap and meeting place.
  The marks a map records itself (fires, storage, traps, woodpiles) draw with the same signs.
  On the map screen (M) a click on the page sets a spot (an ochre cross), the sign row below the map picks the sign and a name (24 letters), and "Mark it" calls `request_map_sign` (`Maps.add_sign`); a click on a sign picks it to change or scrape off, a right-click scrapes it off (`request_map_unsign`, `Maps.remove_sign`).
  Signs live on the page (`signs`: x, z, icon, name, by, t), so they are saved with the map item in the world's save and seen by anyone who reads that map; both requests are forwarded for co-op clients.
  Marking one needs the tool the map needs (or a daub of paint) and a marked page; a tier's `signs` caps a page (stone 4, bark 8, slab 16, bound 24; question 1242).
  Signs on bark fade with its other marks (`fade_days`), and a touch-up refreshes those still there.
