# Questions 117401 to 117414: lighting through the ages

Nothing here waits on an answer; issue #1222 is closed.

Raised by the lighting through the ages plan (T-0246; pull request 1174, `docs/roadmap/lighting.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

## Mechanics questions (for Block to decide)

117401. **Which lights arrive in which age:** how broad should the lighting progression be across Stone, Copper, Bronze and Iron?
      Options: (a) **full historical set**: Stone adds rushlights (+ simple holder); Copper adds tallow and beeswax candles, spouted oil lamps (clay/copper) and candlesticks; Bronze adds pierced clay lanterns, cast bronze oil lamps, bronze horn-paned lanterns and hanging rings; Iron adds iron rushnips, wall sconces/brackets, iron horn storm lanterns, cruisie (Betty) lamps and mine cressets/torch brackets; (b) **lean set**: rushlights (Stone), tallow & beeswax candles + spouted oil lamp (Copper), horn-paned bronze lantern (Bronze), iron storm lantern + wall sconce (Iron), skipping pierced clay lanterns, cruisies and rushnips; (c) **minimal tiers**: one candle (Copper), one oil lamp (Copper/Bronze) and one lantern (Bronze/Iron), upgrading only the frame metal per age.
      Recommended: (a), keeping each age's build order small (one pull request per tier or pair) so every existing material (`rushes`, `beeswax`, `linseed_oil`, `beech_nut_oil`, `aurochs_horn`, `bronze`, `wrought_iron`) earns a clear lighting role without clutter.
      **Answered by Block (2026-12-29, on a card): (a), the full historical set.**

117402. **Carrying lanterns while working:** how should a player carry a lit lantern without losing both hands?
      Options: (a) **off-hand only**, matching torches and fat lamps today (press F; frees the main hand for one-handed tools, not two-handed tools); (b) **belt/hip hook slot** (for lanterns only, freeing both hands for two-handed tools like axes, picks and bow drills, at a small carry weight); (c) **main hand, off-hand or belt hook**, with a lantern on the belt slightly dimmer or angled forward and swinging while running; (d) **ground/post/wall only** for heavy iron lanterns, while bronze lanterns fit in the off-hand.
      Recommended: (c) for lanterns (and off-hand only for open torches and candles, which would spill or burn clothing on a belt), so lanterns feel like a true upgrade over torches for mining, chopping and night work.
      **Answered by Block (2026-12-29, on a card): (c), a lantern goes in either hand or on the belt, a bit dimmer and swinging there; torches and candles stay off-hand.**

117403. **Mounting and hanging lights:** where can lights be placed besides on top of the ground or a block (`Lights.place`)?
      Options: (a) **ground, blocks and trail markers only** (current behavior, torches on cairns/marker sticks); (b) **add wall sconces and ceiling/beam hanging**, reusing the beam-hung cord pattern from `Smokehouses` (a hanging lantern falls if its beam breaks) and face-normal mounting for sconces on posts/walls; (c) **also allow hanging a lantern on ox carts** (`docs/design/draft-animals.md`) for night hauling; (d) **wall/post mounts only**, keeping ceilings unmounted for simpler building.
      Recommended: (c), built incrementally: beam-hanging and wall sconces first (reusing existing beam and face placement rules), then cart hooks as a follow-up tie-in.
      **Answered by Block (2026-12-29, on a card): (c), wall sconces and beam hanging first, then lantern hooks on ox carts.**

117404. **Candle making (dipping vs moulds):** how should tallow and beeswax candles be crafted?
      Options: (a) **dipping only** (a `thread` or retted nettle wick dipped repeatedly into melted `rendered_fat`/`tallow` or warm `beeswax` beside a fire; slow, authentic, one candle at a time); (b) **dipping for tallow, hand-rolling or dipping for beeswax** (beeswax sheets can be warmed and rolled round a wick faster than dipping, reflecting real beekeeping); (c) **dipping early, then clay/metal candle moulds in Bronze/Iron** (moulds make several candles per pour at higher speed and even quality, matching casting moulds in `Smelting`).
      Recommended: (c): dipping starts immediately in Copper with no new equipment, beeswax can roll or dip, and multi-cavity moulds in Bronze/Iron speed up household supply once you need lots of candles for lanterns and sconces.
      **Answered by Block (2026-12-29, on a card): (c), dipping by a fire in the Copper age, then clay or metal moulds in Bronze and Iron.**

117405. **Indoor smoke and soot from lights:** should open torches, rushlights and tallow lights affect indoor air like unvented fires (`Smokehouses.smoke_health_per_hour`)?
      Options: (a) **no gameplay smoke penalty** from held or placed lights (smoke stays visual only; only fires choke unvented sealed rooms); (b) **mild indoor smoke from torches and pitch lights only** in small sealed rooms with no chimney block, while rushlights, fat/oil lamps, candles and lanterns stay clean; (c) **tiered soot and air penalty**: pitch/bark/tallow torches add noticeable smoke, tallow candles/rushlights add a slight amount only when several burn in a tiny closed room, and beeswax candles, oil lamps and vented lanterns burn clean (giving `beeswax` and ventilation a clear gameplay reason); (d) **fuel-specific soot only as visual grime** on nearby walls/ceilings (no health loss).
      Recommended: (c), reusing `Smokehouses`'s existing sealed-room/chimney check so torches still belong outside and `beeswax` earns its premium indoors without punishing a single lamp in a cabin.
      **Answered by Block (2026-12-29, on a card): (c), it depends on the light: torches smoke a lot indoors, tallow candles and rushlights a little when crowded; beeswax, oil lamps and lanterns burn clean.**

117406. **Fuel compatibility and refuelling rules:** `Lights.is_fuel` currently hardcodes `fat_lamp`'s `fuels` array (`tallow`, `animal_fat`, `beeswax`, `blubber`, `shark_liver`), and `FoodLiquids.wants_lamp` accepts any liquid with `fuel_l` (`rendered_fat`, `linseed_oil`, `beech_nut_oil`). How should refuelling work for new lamps and lanterns?
      Options: (a) **keep one shared pool** where every refillable lamp/lantern takes any solid fat/wax or liquid oil; (b) **per-lamp `fuels` lists** (fix `Lights.is_fuel` to read the target item's own `fuels`): open fat dishes take fats/waxes/oils, spouted oil lamps and cruisies take liquids (`rendered_fat`, `linseed_oil`, `beech_nut_oil`) best (slower/smokier on raw `animal_fat`), and lanterns accept either a replaceable candle or an oil cup insert; (c) **strict separation**: oil lamps take liquids only, fat dishes take solid fats only, lanterns take candles only.
      Recommended: (b): it stays forgiving early on, fixes the hardcoded `fat_lamp` lookup, gives `linseed_oil` and `beech_nut_oil` a genuine payoff, and lets lanterns burn whichever fuel you have in surplus (candles or oil).
      **Answered by Block (2026-12-29, on a card): (b), each light has its own fuels: fat dishes take fats or oils, spouted and hanging iron lamps run best on oil, lanterns take a candle or an oil cup.**

117407. **Wind and rain behavior:** today `Weather.puts_out_light` puts out any exposed light when precipitation reaches `light_out_intensity` (`0.2`), and wind never extinguishes lights. How should weather affect new and old lights?
      Options: (a) **keep rain/snow rule only** for open lights, and make paned lanterns immune to rain/snow (still out underwater via `Lights.douse`); (b) **add wind snuffing for exposed open lights** (rushlights weakest, candles next, torches more resistant, spouted oil lamps resistant in light wind), with pierced clay lanterns shielding light rain/breeze and horn-paned lanterns immune to wind and heavy rain/snow; (c) **wind dims and flickers open lights** visually without putting them out, reserving extinguishment for rain, snow and water.
      Recommended: (b): it makes the jump from torch/candle to pierced clay lantern to horn-paned storm lantern tangible during storms and windy hills without adding random unfair snuffs in mild weather.
      **Answered by Block (2026-12-29, on a card): (b), wind snuffs weak flames: rushlights first, then candles, then torches; clay lanterns block a breeze, horn lanterns block wind and rain.**

117408. **Translucent lantern panes (`aurochs_horn` vs alternatives):** `aurochs_horn`'s first use is the drinking horn in Codex's T-0227. How should translucent lantern panes work before glassmaking exists?
      Options: (a) **second use of `aurochs_horn`** (boil/soak, split and flatten one horn into several translucent panes; drinking horn stays first use in T-0227); (b) **both `aurochs_horn` panes and cheaper oiled parchment/bladder panes** (bladder/parchment lasts less or dims more and leaks in heavy rain, while horn is weatherproof and durable until glass exists); (c) **wait for glassmaking**, leaving Bronze/Iron lanterns as open-cage or pierced-clay only until glass is added.
      Recommended: (b), or (a) if we want fewer items first: `aurochs_horn` as a second use gives wildwood hunting a major reward while keeping the drinking horn untouched, and oiled bladder/parchment offers an accessible fallback if players live far from the wildwood.
      **Answered by Block (2026-12-29, on a card): (b), horn panes plus cheaper oiled parchment or bladder panes, which are dimmer and leak in heavy rain.**

117409. **Lighting fires and other lights from candles and rushlights:** today any lit light can light laid tinder (`Lights.light_fire`) or another light, and set-down lights can be lit by a fire starter (`TorchLighting`). Should candles, rushlights and paned lanterns keep all of those rules?
      Options: (a) **yes, keep uniform rules** (every lit light can kindle tinder and light another light, and every set-down light accepts fire starters with tinder); (b) **require opening a paned lantern** to light a fire or take a flame (extra realistic click/state), while rushlights and candles kindle tinder directly like torches; (c) **candles and rushlights light other lights and tinder, while lanterns are for illumination only** (you can't shove a paned lantern straight onto kindling).
      Recommended: (a) for the first draft (simplest, matches `Lights` and `TorchLighting` with zero extra state), with an option to revisit lantern door toggling later if players want that immersion.
      **Answered by Block (2026-12-29, on a card): (a), the same rules as torches.**

117410. **Mounted lights and the shared shadow cap:** Block already answered question 480 (a) (2026-12-18; `docs/questions/q530-code-health-review.md`, first draft on main, pull request 1188): placed torches and lamps cast shadows, sharing `LightViews.MAX_SHADOWED = 2` nearest shadowed lights with held ones. Should mounted lanterns, sconces and candlesticks count toward that same cap of 2?
      Options: (a) **yes, all mounted lights share the same cap of 2** nearest shadowed lights with held and placed lights (simplest rule, same frame-time cost on the target hardware in `docs/roadmap/hardware-targets.md`); (b) **mounted lanterns and sconces share the cap, while candlesticks stay shadowless** (reserving shadows for brighter local lights); (c) **keep mounted lights shadowless** until profiled in dense lit rooms.
      Recommended: (a), keeping one consistent rule matching question 480 (a) and holding frame cost steady regardless of light count.
      **Answered by Block (2026-12-29, on a card): (a), mounted lights share the same limit of two shadowed lights.**

## Starting numbers (proposed tuning values — review once built)

These questions cover proposed starting numbers only (nothing is built yet).
Once implemented, tune them from playtests under Block's tuning-number rule (2026-12-24).

117411. **Proposed burn times and fuel yields:** are these starting game-hour durations reasonable relative to existing torches (1.0–3.0 h) and fat/clay lamps (1.5 h per fill, max 3.0–4.5 h)?
      Options: (a) **plan table as written**: rushlight 0.75–1.0 h, tallow candle 3.0–4.0 h, beeswax candle 5.0–6.0 h, spouted oil lamp 2.5 h/fill (max 5.0 h), bronze oil lamp 3.0 h/fill (max 6.0 h), iron cruisie 3.5 h/fill (max 7.0 h), iron cresset 2.0–4.0 h; (b) **shorter** (about 0.7× of (a), keeping fuel pressure higher); (c) **longer** (about 1.5× of (a), closer to Vintage Story's long-burning oil lamps and lanterns).
      Recommended: (a) as the first-draft baseline to playtest alongside the 28-day seasons and night length.
      Not built yet: the values of option (a) are what gets built.
      **As built until a playtest (Block's rule, 2026-12-24).**

117412. **Proposed brightness, range and flicker:** compared with existing `bark_torch` (8.0 m, energy 1.3, flicker 0.25) and `fat_lamp` (3.5 m, energy 0.7, flicker 0.08), are these starting light footprints right?
      Options: (a) **plan table as written**: rushlight 3.0 m / 0.55, tallow candle 4.5 m / 0.85, beeswax candle 5.0 m / 0.95, spouted oil lamp 5.0 m / 0.9, pierced clay lantern 4.5 m / 0.75, bronze oil lamp 5.5 m / 0.95, bronze horn lantern 6.5 m / 1.0, iron cruisie 5.5 m / 0.95, iron storm lantern 7.5 m / 1.15, iron cresset 8.5–9.5 m / 1.4 (flicker 0.06–0.08 for candles/lamps/lanterns, 0.2–0.25 for rushlights/cressets); (b) **narrower indoor gap** (keep horn lanterns closer to candles at 5.5–6.0 m so torches stay clearly brightest outdoors); (c) **brighter lanterns** (horn lantern 8.0 m, storm lantern 9.5 m so late-age lanterns match or beat torches).
      Recommended: (a): horn panes realistically diffuse and slightly dim a flame relative to a roaring pitch torch, while still lighting a wide, steady, weatherproof circle.
      Not built yet: the values of option (a) are what gets built.
      **As built until a playtest (Block's rule, 2026-12-24).**

117413. **Proposed recipe yields and weights:** starting material counts for crafting (to check against existing item weights and stack limits):
      Options: (a) **baseline yields**: 1 `aurochs_horn` → 4 thin lantern panes (enough for 1 small lantern); 1 `tallow` or `beeswax` → 2 candles (with `thread` wick); 1 `copper_sheet` (`bronze` or `wrought_iron`) + `copper_wire` + `copper_rivets` → 1 lantern frame (~1.0–1.5 kg finished); 1 `rushes` + fat dip → 1 rushlight (stackable, 0.05 kg); (b) **more frugal horn yield**: 1 `aurochs_horn` → 6 panes (cheaper lanterns if wildwood aurochs are scarce); (c) **heavier metal cost**: 2 sheets per storm lantern (~2.0 kg finished).
      Recommended: (a), pairing 1 horn = 1 lantern cleanly without trivializing the hunt.
      Not built yet: the values of option (a) are what gets built.
      **As built until a playtest (Block's rule, 2026-12-24).**

117414. **Proposed indoor smoke and wind-snuff thresholds** (only if Block picks smoke/wind mechanics in 117405 / 117407):
      Options: (a) **gentle thresholds**: indoor light smoke adds 0.25–0.5 health/h per unvented torch (vs 3.0 health/h for an unvented fire in `Smokehouses`) and 0.1/h per tallow candle (capped below fire smoke); wind snuff starts at `0.5` wind intensity for rushlights, `0.65` ("windy" in `data/climate.json`) for candles, and `0.85` for open torches; (b) **stricter** (wind snuffs rushlights at `0.35`, candles at `0.5`, torches at `0.7`; higher smoke penalty).
      Recommended: (a), matching the existing `windy: 0.65` threshold in `data/climate.json` so players can read when open flames are at risk.
      Not built yet: the values of option (a) are what gets built.
      **As built until a playtest (Block's rule, 2026-12-24).**
