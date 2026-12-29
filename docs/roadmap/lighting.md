# Lighting through the ages (plan)

Asked for by Block (`later-ages.md`: "Lighting through the ages: after M5's torches, candles, lanterns and other light sources used in history, changing with each age").
This is a plan, not built yet: this pull request changes docs only (no code, no data, no save version, no new art).
Current lighting as built is in [docs/design/lights.md](../design/lights.md) and `scripts/gameplay/lights.gd`.
World sky, moon and shadow rendering are in [world-lighting.md](world-lighting.md).

## What exists today on `main`

The game currently has four torches and two open fat lamps, all sharing `Lights` (`scripts/gameplay/lights.gd`), `TorchLighting` (`scripts/gameplay/torch_lighting.gd`), `LightViews` (`scripts/entities/light_views.gd`) and a `light` block in `data/items.json`.

| Item ID | Name | Stage | Kind | Burn / Fuel (`h`) | Range (`m`) | Energy | Weight (`kg`) |
|---|---|---|---|---|---|---|---|
| `bark_torch` | Rolled bark torch | improvised | torch | 1.0 | 8.0 | 1.3 | 0.15 |
| `mullein_torch` | Mullein torch | basic | torch | 1.5 | 8.5 | 1.4 | 0.2 |
| `pitch_torch` | Pitch torch | basic | torch | 2.0 | 9.0 | 1.5 | 0.3 |
| `tallow_torch` | Tallow torch | basic | torch | 3.0 | 9.0 | 1.4 | 0.35 |
| `fat_lamp` | Fat lamp | basic | lamp | 1.5 per piece, max 3.0 | 3.5 | 0.7 | 0.8 |
| `clay_lamp` | Clay lamp | basic | lamp | 1.5 per piece, max 4.5 | 3.5 | 0.75 | 0.35 |

Existing lighting fuels on `main`:

- **Solid fuels (`Lights.is_fuel`):** `tallow` (rendered fat), `animal_fat`, `beeswax`, `blubber` and `shark_liver`.
- **Liquid fuels (`data/survival.json` `hydration.liquids`, poured by `FoodLiquids.wants_lamp` at `fuel_l: 0.1` per lamp `fuel_h`):** `rendered_fat` (melted from `tallow` or `animal_fat` beside a fire), `linseed_oil` (pressed from `flax_seed` in `JuicePress`) and `beech_nut_oil` (pressed from `beech_nuts` in `JuicePress`).
- **Bee products:** eating or crushing `honeycomb` leaves `beeswax`, gathered from wild oak nests (`BeeNests`) and kept hives (`log_hive`, `bark_hive`, `clay_tube_hive`).
- **Materials already on `main` for future lights:** `rushes`, `nettle_stalks`, `thread`, `cordage`, `mullein_stalk`, `birch_bark`, `spruce_pitch`, `clay`, `sand`, `limestone_rubble`, `aurochs_horn` (from joining an aurochs in the wildwood), and metal stock (`copper_cake` with `arsenical_copper` and `bronze` variants; `copper_bar`, `copper_sheet`, `copper_wire`, `copper_nails`, `copper_rivets` with `arsenical_copper`, `bronze` and `wrought_iron` variants).
- **Not on `main` yet:** clear window or blown `glass` (no glass item or glassblowing system exists yet), and industrial fuels (coal gas, kerosene/paraffin).

Note on `aurochs_horn`: its first use is the drinking horn in Codex's T-0227.
Splitting, soaking, boiling and flattening a horn into translucent lantern panes is proposed here as a **second use** of `aurochs_horn`, not a replacement for the drinking horn.

## Historical lights by age

Historically, household and workshop lighting shifted with materials, containers and metallurgy rather than jumping straight to bright lanterns:

- **Stone Age (Stages 0–2):** open flame torches (bark rolls, dried mullein dipped in fat/pitch, resin/pitch and tallow torches), simple pecked stone or pinched clay fat lamps with a fibre wick, and **rushlights** (soft rush stalks peeled on most sides so a thin strip of pith holds a ribbon of rendered fat).
  Rushlights burned dim and steep (about 45°) and were far cheaper than candles for everyday indoor light.
- **Copper Age (Stage 3):** **tallow dip candles** (twisted thread or fibre dipped repeatedly into melted tallow), **beeswax candles** (cleaner, brighter, steadier, with far less smoke and smell), **spouted oil lamps** (clay dish with a pinched nozzle or hammered copper saucer burning plant or animal oil), and simple clay or copper candle holders and wall dishes.
- **Bronze Age (Stage 4):** **cast bronze oil lamps** (tougher than clay, with handle and optional cap), **pierced clay lanterns** (cheap draft shield before horn panes), **horn-paned bronze lanterns** (sheet-bronze frame, wire bail, rivets, translucent shaved horn panes that stop wind and rain), and bronze candlesticks or beam-hung rings.
- **Iron Age (Stage 5):** **forged iron rush-holders** (scissor-jaw rushnips on a wooden or stone base), **wrought-iron wall sconces and brackets**, **iron storm lanterns** (rugged forged cage with hinged door and `aurochs_horn` panes for heavy weather, mining and carts), **cruisie / Betty grease lamps** (two-tier forged hanging lamp with a drip tray feeding back into the oil bowl), and **iron cressets / mine torch brackets** (supporting deeper underground work in later mining).
- **Later / Industry (out of scope here):** blown **glass-paned lanterns** once glassmaking exists, then coal gas, paraffin/kerosene lamps with glass chimneys, and electric light (`later-ages.md`).

## Proposed lights and comparison

All numbers below for unbuilt lights are **proposed starting values**, not decided; tuning numbers are kept in their own open questions and would be reviewed in playtests once built.
Existing Stone Age items are included for comparison.

| Age (Stage) | Light | Status | Materials / Fuel | Burn time (proposed `h`) | Range / Energy (proposed) | Wind & rain behavior | Smoke / Soot (proposed) |
|---|---|---|---|---|---|---|---|
| Stone (0) | Rolled bark torch (`bark_torch`) | On `main` | 2 `birch_bark`, 1 stick | 1.0 | 8.0 m / 1.3 | Out in rain/snow (`0.2`+) or water | High indoors (not enforced yet) |
| Stone (1) | Mullein torch (`mullein_torch`) | On `main` | `mullein_stalk`, fat or pitch | 1.5 | 8.5 m / 1.4 | Out in rain/snow or water | High indoors |
| Stone (1) | Pitch torch (`pitch_torch`) | On `main` | stick, bark/nettle, 2 `spruce_pitch` | 2.0 | 9.0 m / 1.5 | Out in rain/snow or water | Very high, sooty |
| Stone (1) | Tallow torch (`tallow_torch`) | On `main` | stick, nettle, 2 `tallow` | 3.0 | 9.0 m / 1.4 | Out in rain/snow or water | High |
| Stone (1–2) | Fat lamp (`fat_lamp`) | On `main` | `limestone_rubble`, nettle wick / solid fat or oil | 1.5 per fill (max 3.0) | 3.5 m / 0.7 | Out in rain/snow or water | Low |
| Stone (1–2) | Clay lamp (`clay_lamp`) | On `main` | `clay` (fired) / solid fat or oil | 1.5 per fill (max 4.5) | 3.5 m / 0.75 | Out in rain/snow or water | Low |
| Stone (1–2) | **Rushlight** (with simple rush-holder) | Proposed | peeled `rushes`, dipped in `rendered_fat`/`tallow`/`animal_fat` | 0.75–1.0 | 3.0 m / 0.55 | Out quickly in open rain/wind | Low–medium |
| Copper (3) | **Tallow candle** | Proposed | `thread` or nettle wick, `tallow` / `rendered_fat` | 3.0–4.0 | 4.5 m / 0.85 | Out in rain/snow or strong wind | Medium (greasy soot) |
| Copper (3) | **Beeswax candle** | Proposed | `thread` wick, `beeswax` | 5.0–6.0 | 5.0 m / 0.95 | Out in rain/snow or strong wind | Very low (clean) |
| Copper (3) | **Spouted oil lamp** (clay or copper) | Proposed | fired `clay` or `copper_sheet`, wick / `linseed_oil`, `beech_nut_oil`, `rendered_fat`, `blubber`, `shark_liver` | 2.5 per fill (max 5.0) | 5.0 m / 0.9 | Out in rain/snow; sheltered under roof | Low (oil cleaner than fat) |
| Copper (3) | **Candlestick / wall dish** | Proposed | fired `clay` or `copper_sheet` (holds 1 candle) | Uses candle's | Uses candle's | Same as held candle | Same as held candle |
| Bronze (4) | **Pierced clay lantern** | Proposed | fired `clay`, holds small candle or oil cup | Uses fuel's | 4.5 m / 0.75 (patterned) | Resists light rain & breeze; fails in heavy rain/water | Low |
| Bronze (4) | **Bronze oil lamp** | Proposed | cast `bronze`, spouted bowl with handle | 3.0 per fill (max 6.0) | 5.5 m / 0.95 | Out in heavy rain/snow; tougher than clay | Low |
| Bronze (4) | **Bronze horn lantern** | Proposed | `copper_sheet` (`bronze`), `copper_wire`, `copper_rivets`, `aurochs_horn` panes (2nd use after T-0227) / candle or oil | Uses candle or oil | 6.5 m / 1.0 (warm, diffused) | Rain- & wind-proof; out only underwater | Very low (vented cap) |
| Bronze (4) | **Bronze candlestick / hanging ring** | Proposed | cast `bronze` + `copper_wire` (`bronze`) | Uses candles' | Up to 6.5 m (multi-candle) | Indoors / under cover | Sum of candles |
| Iron (5) | **Iron rushnip (rush-holder)** | Proposed | forged `wrought_iron` bar/rivet on wood block | Uses rushlight | 3.0 m / 0.55 | Indoors / under cover | Low–medium |
| Iron (5) | **Iron wall sconce / bracket** | Proposed | forged `wrought_iron` (`copper_bar`/`copper_sheet`) | Uses torch, candle or lamp | Uses light's | Same as mounted light | Same as mounted light |
| Iron (5) | **Iron horn storm lantern** | Proposed | forged `wrought_iron` frame, hinged door, `aurochs_horn` panes / candle or oil | Uses candle or oil | 7.5 m / 1.15 | Storm-proof (wind, heavy rain/snow); out only underwater | Very low |
| Iron (5) | **Iron cruisie (Betty lamp)** | Proposed | forged `wrought_iron` pan + drip dish + hook / oils or fats | 3.5 per fill (max 7.0) | 5.5 m / 0.95 | Out in heavy rain; hangs well in workshops | Low–medium |
| Iron (5) | **Iron cresset / mine torch bracket** | Proposed | forged `wrought_iron` cage or bracket / torch, pitch or fatwood | 2.0–4.0 | 8.5–9.5 m / 1.4 | Out only in heavy rain / water | High (needs chimney/shaft) |
| Later | **Glass-paned lantern** | Future | waits on glassmaking (`glass` not in game yet) | Uses candle or oil | 8.5–9.0 m / 1.3 (crisp) | Storm-proof; out only underwater | Very low |

Notes on roles:

- **Torches** stay the brightest mobile open-air flame across the Stone Age and remain useful later for lighting fires, cairns and outdoor yards, at the cost of shorter burn time, high smoke and rain vulnerability.
- **Rushlights and candles** fill the cheap indoor/home niche: steady, low flicker, longer-lasting than torches, and far cleaner with `beeswax` than with `tallow`.
- **Spouted oil lamps and cruisies** give a repeatable liquid-fuel light that puts `linseed_oil`, `beech_nut_oil`, `rendered_fat`, `blubber` and `shark_liver` to full use.
- **Horn-paned lanterns** are the big reliability jump in Bronze and Iron: weather-safe light for night rain, storms, carts and deep mines without needing glassblowing yet.

## Reusing existing systems

A future implementation can build on systems already on `main` rather than inventing parallel light engines:

- **`Lights` (`scripts/gameplay/lights.gd`):** keeps the clock-derived stack state (`lit`, `burn_h`, `lit_at`), snuffing with C (`request_snuff`), relighting from fires or lit lights, fire lighting from lit flames, and `Lights.burn_out` in the curing pass.
  Minor cleanup noted for implementation time: `Lights.is_fuel` currently checks only `GameData.item("fat_lamp")` instead of the target lamp's own `fuels` array; generalizing that lets later lamps accept only oils, only candles, or any compatible fuel.
- **`LightViews` (`scripts/entities/light_views.gd`):** reuses the `flame_at` anchor and flicker tween (`amp` is `0.25` for torches and `0.08` for lamps; candles and paned lanterns fit the steady lamp range).
  **Shadows cap:** `LightViews.MAX_SHADOWED` stays `2` nearest lights on `HOLDER_LAYERS` under the Graphics option "Firelight shadows", keeping frame cost within the Minimum and Recommended hardware targets ([hardware-targets.md](hardware-targets.md)).
  Per Block's answer to question 480 (a) (2026-12-18; `docs/questions/q530-code-health-review.md`, first draft on main, pull request 1188), placed torches and lamps **do** cast shadows, sharing that cap of 2 nearest shadowed lights with held ones.
- **`Weather` and water:** `Weather.puts_out_light` and `Weather.rain_on_lights` (threshold `light_out_intensity: 0.2` in `data/climate.json`) already douse exposed lights in rain and snow; an optional `sheltered` / `weather_proof` flag on a light's `light` block lets pierced-clay and horn-paned lanterns ignore light rain or all rain/snow while `Lights.douse` still extinguishes them underwater.
- **`TorchLighting` (`scripts/gameplay/torch_lighting.gd`):** set-down torches and lamps can already be lit with a fire drill, bow drill or pyrite nodule and tinder.
  The same path can light set-down candles, oil lamps and opened lanterns.
- **Liquid fuel pipeline (`FoodLiquids.wants_lamp`):** any liquid in `data/survival.json` with `fuel_l` (`rendered_fat`, `linseed_oil`, `beech_nut_oil`) already pours straight into set-down lamps (`fuel_h` per `fuel_l`), so spouted oil lamps, bronze lamps and iron cruisies get liquid oil refuelling for free.
- **Bees and horn:** `beeswax` already exists from wild nests (`BeeNests`) and kept hives (`log_hive`, `bark_hive`, `clay_tube_hive`), and `aurochs_horn` already drops from wildwood aurochs (second use after Codex's T-0227 drinking horn).
- **Placed things, trail markers and hanging cords:** `PlacedThings.is_free` handles ground placement, `TrailMarkers` already lets torches sit in cairns and marker sticks (extendable to lanterns if desired), and `Smokehouses`'s beam-hung cordage pattern shows how hanging lanterns or chandelier rings can attach to overhead beams and fall when the beam is removed.
- **Indoor smoke:** `Smokehouses` already models unhealthy smoke in unvented sealed rooms (`smoke_health_per_hour: 3.0`); if Block wants indoor light smoke, torches and tallow lights could contribute a scaled fraction of that rate without a new hazard system.

## Dependencies and constraints

- **T-0227 (drinking horn):** `aurochs_horn`'s first use is Codex's drinking horn; a horn-paned lantern is strictly a second use of the same raw item.
- **No save version bump needed for planning:** adding optional keys read with defaults later also avoids a bump unless an entity's saved shape changes incompatibly.
- **Art and provenance:** no new models, textures or icons are included in this plan; each light item added later needs its own voxel part file (not the shared `assets/models/voxel_items.json`), preview approval by Block, and provenance record.
- **Later ties:** ox carts (`docs/design/draft-animals.md`) could carry a hanging lantern for night hauling, and deep mines (`later-ages.md`) could require wind-safe/bracketed lights once mine air and water are built.
- **Glassmaking:** glass-paned lanterns wait on a future glassblowing/window-glass system.

## Decisions (Block, 2026-12-29)

Not built yet.
Where these differ from the text above, these stand.

- **Which lights (117401):** the full historical set.
- **Carrying a lantern (117402):** in either hand or on the belt, a bit dimmer and swinging on the belt; torches and candles stay off-hand.
- **Mounting and hanging (117403):** wall sconces and beam hanging first, then lantern hooks on ox carts.
- **Candles (117404):** dipped by a fire in the Copper age, then clay or metal moulds in Bronze and Iron.
- **Indoor smoke (117405):** depends on the light; torches smoke a lot indoors, tallow candles and rushlights a little when crowded; beeswax, oil lamps and lanterns burn clean.
- **Fuels (117406):** each light has its own; fat dishes take fats or oils, spouted and hanging iron lamps run best on oil, lanterns take a candle or an oil cup.
- **Wind and rain (117407):** wind snuffs weak flames, rushlights first, then candles, then torches; clay lanterns block a breeze, horn lanterns block wind and rain.
- **Lantern panes (117408):** aurochs horn, plus cheaper oiled parchment or bladder panes that are dimmer and leak in heavy rain.
- **Lighting fires (117409):** candles, rushlights and lanterns follow the same rules as torches.
- **Shadows (117410):** mounted lights share the same limit of two shadowed lights with held and set-down ones.

## Open questions

Questions 117401 to 117414 are in [docs/questions/q117400-lighting.md](../questions/q117400-lighting.md).
None waits on an answer; the starting numbers (117411 to 117414) are tuned from playtests once built.
