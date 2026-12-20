# HUD, field guide, player model and equipment (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- HUD (pass asked for by Block, first draft): exact numbers on every meter (Kyle, Q5); meters at their normal stage fade back.
  Status badges under the meters come from `HudStatus.badges` (losing heat, warmth sources, heavy load, low nutrients).
  The meters and status badges are worked out five times a second (`main.HUD_SLOW_S`, 0.2 s), not every frame: their warmth sums and text cost about 2 ms a frame (the stutter pass, asked for by Block, 2026-12-19; question 901 asks whether that beat is right).
  The crosshair, the target lines, the held item and everything else on the HUD still follow every frame, and a direct `main._update_hud()` refreshes all of it.
  F1 help is the `HELP` text split into pages at `## ` lines.
  Getting hurt (asked for by Kyle, 2026-12-20, first draft): `HurtEffects` (a full-screen `Control` over the HUD, under its panels, drawn by `hurt_effects.gdshader`) watches the local player's health each frame (`main._process`, not while paused) and never changes it, so co-op clients get it from the synced vitals.
  Health lost faster than `leak_per_s`, adding up to `min_drop`, is a hit: the rim flashes red (`flash_for`, fading over `fade_s`) and `hurt` makes `Player.flinch` jolt the camera (`kick_deg`, a pitch-down and random roll settling over `kick_s`) and play the synthesized `hurt` thud.
  Below `low_health` the rim stays dark red and pulses with `heartbeat` (the synthesized `heartbeat` sound, `beat_s` apart).
  Health going up (healing, respawn), harm while asleep, and a load or respawn (`reset`) are never hits; numbers are in `data/survival.json` "hurt_look".
  Knockback (Kyle, 2026-12-20): `Knockback.push_from` (called by `Animals.bite` with the animal's position and by `FireBurns.hurt_players` with the hottest fire, `FireBurns.hottest_at`) emits the authority's `player_pushed(pid, push)` with `push_for`: flat away from the source at `push_min` plus `push_per_health` per health lost (at most `push_max`) plus a `push_up` hop.
  The host's own player takes it through main (`Player.knockback` adds it to the body's velocity and lifts it off the floor); a client's arrives by `NetSession.host_pushed` / `_h_pushed`, so the client's own body moves, as positions are the client's.
  The field guide (G, `GuideBook`, `GuidePanel`, a parchment book: `UiStyle.paper_theme`) has a written page per system plus generated recipe and item pages; its search needs every word, ranks titles first and highlights the words on the page (Ctrl+F or /).
  Hovering an item in the inventory shows its uses under the details (`ItemUses`, asked for by Block: what it's for, recipes it goes into, the written guide pages naming it and its own page, as links); a click opens the guide there (`InventoryPanel.guide_requested`) and closing the guide returns to the inventory.
  The guide's item page ends with the same "Read more" pages.
  Uses out in the world, not in a recipe (smelted, washed, cast in a mould, pit-fired, ground, burned for smelting heat, built into a furnace), show as a "Leads to:" line on the item page and in the inventory details (`WorldUses`, from the game data; copper path polish, asked for by Block, 2026-12-18).
  An item page's "Best materials" lists only materials the item can really be: ones its default condition applies to, scoring at least `GuideBook.BEST_MIN_Q`, and those its sources give (traced through its recipe stock, the greenware it is fired from, an item's `material`, or a part's optional `materials` list such as the sandstone slab's).
  The player body is `PlayerModel.build(worn)` (boxes in metres in a Vintage Story-like style, asked for by Block; joint pivots, faces +Z; worn items drawn per slot as boxes).
  Its look follows Block's 2026-12-18 reference sheets (first draft): a big cube head with block features, crisp texels from the `surface.player_*` layers through `player_surface.gdshader` (nearest filtering; `PlayerModel.body_material`, and `material` for those layers), shaggy fur as tufts merged into one mesh per piece (`_merged`, `_fringe`, `_tuft_ring`), and layered hems, cuffs, lacing, bracers and a bone toggle on the fur cloak (Block).
  New worn items keep this style.
  Wear slots (first draft): the inventory's `worn` area holds eight slots in `Inventory.WORN_SLOTS` order (`worn:N`; the back stays `back:0`), kept out of `Inventory.AREAS` so crafting never uses worn items; worn stacks reach `Survival.comfort_c` through `Clothing.comfort_shift` (survival step ctx `worn`, HUD and badges).
  A new player wears rough fibre starting clothes (items with `starting`; a very small warmth, never wear out).
  Worn clothes never drop on death.
  Worn clothing and the worn back container wear by game hours worn (`GearWear`, item `durability` in hours for anything with `wear`); clothing keeps less warmth as it wears thin (`Clothing.condition_mult`), slows you by `clothing.mobility` (`speed_factor`), and a broken container spills its contents.
  `Survival.comfort_c(v, worn)` takes `null` as "in the starting clothes"; `body.comfort_c` is the naked comfort temperature.
  Tab shows the worn slots in `EquipmentView` around a turnable `PlayerModel` with a male or female body (`players[pid].body`, `request_set_body`) and the clothing totals.
  The off-hand slot (`offhand:0`) shows beside the back slot in the inventory panel.
  A worn belt (cord or leather) has 2–3 loops (`belt:N`, `Belt`), each holding one tool; X swaps the held item with the next hung tool; hung tools show at the hips, drop on death and spill when the belt wears out.
  A pouch (bark, woven grass or leather, item `pouch`; Block, question 45) hangs on a loop too: its slots are `pouch:N` (`Belt.pouch_slots`), in `Inventory.addresses`, for small items only; it wears while hung (`GearWear`) and X skips it.
  Item icons are cached by `BlockTextures.icon` (a texture only loaded inside `_draw()` is freed straight after).
  The F6 item list is grouped and searchable (`ItemCategories`) and gives a building kit (`test_kit.building`).
  Esc → Options... → Accessibility's HUD size scales the whole interface (`UiScale`, `user://settings.cfg`).
  On a window taller than 1080 pixels it also grows with the window's height (`UiScale.screen_factor`), unless "Bigger HUD on big screens" is off; HUD width (Full screen, 21:9, 16:9) keeps the clock, meters, messages, minimap, tips and captions inside a centred box on wider screens (`GameSettings.hud_inset`, placed in `HUD._process`).
  Text size, just below it, scales only the text (`TextSize`, the option `accessibility/text_size`, 75-150%; asked for by Block, 2026-12-19).
  `UiStyle`'s Themes take their default size from `TextSize.theme_size`, and a Control's own size (`add_theme_font_size_override`, also `normal_font_size` and the other RichTextLabel sizes) is kept as its base and shown at base × text size: `TextSize.watch` scales Controls as they enter the tree and `TextSize.apply` rescales every one (3D branches skipped).
  New UI sets its sizes that way and gets text size for free; text drawn with `draw_string` (slot counts and key hints, the emote wheel, map notes, the weave grid) keeps its size so it can't spill out of its fixed box, and follows HUD size only.
