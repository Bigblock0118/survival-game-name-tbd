# Questions 107301 to 107399

Raised by the plan for the next iron forge steps — forge welding, steeled edges, quenching and tempering (asked for by Block, question 99806 (a), 2026-12-27; pull request 1073, `docs/roadmap/iron-forge.md`).
Nothing in these steps is built yet.
Each question stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

## Forge welding (step 3)

107301. **Should forge welding require a flux?**
      Early smiths sprinkled clean silica sand (`sand`, already in `data/items.json`) onto hot faces so scale melted into fluid slag and squeezed out sideways.
      Options: (a) **require a pinch of `sand` (flux) for every weld**, refusing or warning without it; (b) allow dry welding at a higher failure chance or quality loss, with `sand` making the weld clean and reliable; (c) no flux item needed — welding only checks the forge heat and blow timing.
      Recommended: (a): `sand` is already abundant in the world and turns an abstract "hot hit" into a real smithing step.

107302. **Should forge welding have a scarfing and light-tap "set the weld" stage?**
      Options: (a) **scarf the faces, sprinkle flux, set the weld with a few light centre-outward taps, then finish with normal forging blows** (reusing `Workpieces` staged recipes); (b) a single fluxed welding-heat hit fuses the pieces without a separate tap stage; (c) keep it a plain staged recipe beside a blown forge with no timing distinction between light and heavy blows.
      Recommended: (a): it stays inside the existing `Workpieces` stage system while giving welding its own feel distinct from drawing out a bar.

107303. **What should go wrong when a weld is struck too cold, poorly fluxed, or too hot?**
      `IronHeat` already records `cold_flaws` (below 850 °C) and `burnt` (above 1350 °C) as quality penalties on `wrought_iron`.
      Options: (a) **cold or unfluxed blows create a hidden cold-shut seam that weakens the item (and can delaminate or break faster in heavy use), while burning scraps the piece**; (b) both stay quality penalties like `IronHeat.flaw_q` and `IronHeat.burn_q`, never scrapping the piece; (c) cold blows only stall progress and add a normal flaw, with no hidden seam or scrap.
      Recommended: (b) for a forgiving first pass or (a) for stronger realism: (a) matches how cold shuts and burnt iron really fail, though scrapping whole welded heads can feel harsh before tuning.

107304. **Which iron goods should forge welding unlock first?**
      `smith_tongs` already crafts from two iron or bronze bars and a rivet, and `iron_anvil` already lists beating six blooms together at white heat as a placeholder.
      Options: (a) **welded iron smith's tongs (no rivet needed), longer/heavy iron bars joined from two bars, and linked iron chain**; (b) tongs, longer bars, and repairing broken or worn iron bars/tools by welding on fresh stock; (c) (a) plus wiring the existing six-bloom `iron_anvil` recipe through the real forge-welding rules right away.
      Recommended: (c): it keeps the existing `iron_anvil` recipe honest while adding the iconic welded items (tongs, long bars, chain).

107305. **Should the mill's trip hammer take part in forge welding?**
      `Machines` (`trip_hammer`) already beats blooms into bars and draws bars into sheet when a blown forge stands within 2.2 m (`trip_m`).
      Options: (a) **the trip hammer consolidates blooms and draws already-set piled bars, while delicate weld-setting and small joints stay on the hand anvil**; (b) no trip hammer on welded recipes at all — hand forge only; (c) the trip hammer handles both setting and drawing welded iron whenever a blown forge is beside it.
      Recommended: (a): it matches how real water-powered tilt hammers were used without making hand anvil welding obsolete.

## Steeled edges (step 4)

107306. **Where should steel come from?**
      `data/materials.json` has `wrought_iron` (slightly above `bronze`, question 98705) and no `steel` yet; `Bloomery` yields only uniform `iron_bloom`.
      Options: (a) **both bloomery sorting (chance of steely patches) and clay-packed carburising** (wrought iron sealed with charcoal, bone or leather in a clay pack and fired for hours to make steel bits); (b) clay-packed carburising only, so steel is reliably earned by fuel and time rather than RNG; (c) bloomery sorting and piling (faggoting) only — no clay-pack carburising yet; (d) direct case hardening of a finished wrought-iron tool head in clay and charcoal.
      Recommended: (b) or (a): clay-packed carburising gives players a clear, controllable process reusing `clay` and `charcoal`/`charcoal_powder`; adding occasional steely blooms on top rewards sorting if desired.

107307. **How should a steeled tool edge be built?**
      Options: (a) **forge-weld a small steel bit onto a tough wrought-iron tool body** (so scarce steel goes far and axes/picks keep shock-absorbing bodies); (b) pile/faggot an entire bar of steel and forge whole tool heads from steel; (c) case-harden the outer skin of a finished iron tool head (simpler, wears back to soft iron faster on resharpening).
      Recommended: (a): it ties step 3 (forge welding) straight into step 4 and makes scarce steel meaningfully stretched across a workshop of tools.

107308. **How should steel behave in the forge compared with wrought iron?**
      `Smelting.target_c` reaches 1370 °C (plain blast), 1470 °C (pot bellows or wooden fan) and 1550 °C (iron fan); `IronHeat.burn_c` is 1350 °C for wrought iron.
      Options: (a) **lower welding and burning heats than wrought iron, plus decarburising (carbon burning back out toward soft iron) if left too long in an oxidizing blast**; (b) lower welding and burning heats on `IronHeat` only, with no decarburising timer; (c) keep the same heat thresholds as wrought iron.
      Recommended: (b): a tighter heat window gives steel a distinct feel on the existing `IronHeat` system without an invisible carbon-loss penalty before playtesting.

107309. **How should a player tell steel or steely iron apart from soft wrought iron?**
      Every hidden value in the game needs a way to observe it (`ROADMAP.md` vision pillar).
      Options: (a) **both an observable test (nick-and-snap grain check or file/stone bite) and a spark/label readout once tested**; (b) distinct spark colour/density when ground or heated in the forge, plus the item name once consolidated; (c) straightforward item name and tooltip label (`Steel bit`, `Steely bloom`) with no extra testing step.
      Recommended: (a) for bloom-sorted iron or (c) if steel comes strictly from deterministic carburising packs.

## Quenching and tempering (step 5)

107310. **Which quench media should be available?**
      The game already has water, `brine` (`Salt` / `SaltSprings`), `linseed_oil` (`WoodFinish`), and `tallow` / `animal_fat` (`FoodLiquids`).
      Options: (a) **water, brine, and oil/fat** — trading speed/depth of hardening against warp and crack risk (brine fastest/riskiest, water standard, oil/fat gentlest); (b) water and brine only (no rendered fat or seed oil quench); (c) water only for the first draft.
      Recommended: (a): all three liquids already exist in the codebase, so wiring a three-curve lookup lets players pick oil for prized knives and brine for deep-hardening heavy stock.

107311. **What container should act as a quench trough?**
      The game already has `dugout_trough`, `log_trough`, `bark_tub`, `water_jar`, `soaking_jar` and `storage_jar`.
      Options: (a) **any placed trough or tub filled with a quench liquid** (reusing `dugout_trough`, `log_trough`, `bark_tub` or `soaking_jar`); (b) a dedicated smith's quench tub item placed beside the forge and anvil; (c) either a filled trough/tub or a nearby stream/pond (water quench only).
      Recommended: (a): it reuses existing placed containers and avoids inventing another tub item before playtesting.

107312. **Can a quench crack or warp the piece?**
      Options: (a) **yes: quenching too hot, or using brine/water on thin high-carbon edges, can ping and crack/ruin the piece** (audible cue + visible crack on the edge); (b) bad quenches add flaws and warp/quality loss only — they never destroy a forged tool head; (c) no crack or warp risk; the medium only affects hardness and edge retention.
      Recommended: (a) only if crack odds stay modest and clearly signposted by heat and medium; otherwise (b) keeps frustration low while preserving the choice between brine, water and oil.

107313. **Should the player be able to edge-quench (dip just the cutting edge)?**
      Options: (a) **yes: offer edge-quench (keeping the spine tough and running residual heat into the edge to temper) alongside full-piece quench**; (b) full-piece quench only, followed by a separate gentle reheat to temper; (c) treat tool heads as edge-quenched automatically when dipped, still requiring a manual temper pass.
      Recommended: (b) first, or (a) if the residual-heat temper animation is clearly readable on the HUD; separate quench then temper is easier to pause, teach and playtest.

107314. **How should a player read temper colours (200–320 °C)?**
      `IronGlow` and `data/metal.json` `smelting.glow` both start at dull red (550 °C), so there is no visual or text readout for pale straw, bronze/brown, purple or blue oxide films yet.
      Options: (a) **both an oxide colour band tint on the scrubbed piece and a clear word + temperature readout in the target box/HUD** (accessible and readable in any lighting); (b) target-box/HUD text readout only (extending `FireHeat.colour_words` / `IronHeat.describe`); (c) visual colour band on the 3D piece only, with no text hint.
      Recommended: (a): real smiths rely on seeing straw → brown → purple → blue on bright metal, and pairing it with text keeps it playable for colourblind players and under dim forge light.

107315. **What happens if tempering is skipped or pushed past blue?**
      Options: (a) **skipped temper leaves glass-hard steel that chips/wears sharply on impact; pushing past blue softens it to grey until re-hardened and re-tempered**; (b) both are gentler quality/durability multipliers with no sudden chipping break; (c) quenching automatically stops at the tool's best temper colour.
      Recommended: (a): being able to re-harden an over-tempered blade teaches the loop without punishing a mistake permanently.

## Starting numbers (before anything is built)

107316. **Starting numbers for forge welding (not built yet)?**
      If built with flux, scarfing and `IronHeat`: welding window ~1,250–1,350 °C for wrought iron and ~1,150–1,250 °C for steel; burn threshold `burn_c` 1,350 °C for wrought iron (`data/metal.json`) and ~1,275 °C for steel; 1 `sand` per weld; 3–4 light set taps before heavy blows; cold-shut flaw penalty starting at `IronHeat.flaw_q` (2 quality) or double on delamination.
      Not yet built, so these are starting numbers only (to revisit after the first draft and a playtest).

107317. **Starting numbers for steeling and carburising (not built yet)?**
      Clay pack soak of ~8–12 game hours at red-orange (~850–950 °C) turning 1 wrought-iron bar plus `charcoal` / `charcoal_powder` into 1–2 small steel bits (or ~15–25% chance of steely-iron yield per `Bloomery` smelt if sorting is chosen).
      Starting `steel` material target in `data/materials.json`: hardness ~70–75, toughness ~65–70, edge retention ~92–100 (against `wrought_iron` 55 / 80 / 76 and `bronze` 50 / 70 / 70), so a steeled tool blends tough iron body with a keen edge.
      Not yet built, so these are starting numbers only.

107318. **Starting numbers for quenching and tempering (not built yet)?**
      Hardening heat ~750–850 °C (cherry red in `smelting.glow`); starting crack chance on overheated or thin edges ~15% brine, ~6% water, ~1% oil/fat (much lower when quenched inside the hardening band); temper colour targets: pale straw ~200–220 °C (knives, chisels, scrapers), bronze/brown ~240 °C (general blades), purple ~260–280 °C (axes, adzes, heavy chisels), blue ~290–320 °C (saws, springs).
      Reheat pace slow enough to give roughly 5–10 real seconds per colour band so the player can dip cleanly without guessing.
      Not yet built, so these are starting numbers only.
