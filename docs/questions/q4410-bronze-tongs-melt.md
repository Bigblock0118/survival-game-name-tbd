# Questions 4410 to 4419

Raised by bronze step 7, better tongs and more controlled smelting (`docs/roadmap/later-ages.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4410. **What makes the bronze-age tongs better?**
      Before step 7 there were wooden tongs and copper-jawed tongs (bronze-jawed when cast in bronze); the heat wore them 8 and 1 a pour, any tongs lifted any crucible, and hot forging used no tongs.
      Options were: (a) **riveted bronze smith's tongs, forged from 2 bars and a rivet: hot forging takes fewer blows, pours hardly wear them, and only metal tongs lift the large crucible** (recommended); (b) no new item, the bronze-jawed tongs wear half as much as copper ones; (c) the same new tongs as (a), but hot forging can't be done at all without metal tongs.
      **Answered by Block (2026-12-24, on a card): (a).**
      Block then asked for them to look like modern blacksmith tongs (2026-12-24: "make them more like modern blacksmith tongs") and OK'd the redraw ("those look good").
      Built with first draft numbers: a hot forging stage takes half its blows with the tongs carried (`metal.json` `smith_tongs` `forge_blows`), a pour wears them 0.5 (against 1 for copper-jawed and 8 for wooden tongs), and a crucible holding more than 2.5 kg (the large crucible) needs copper-jawed, bronze-jawed or smith's tongs.
      The second bar the recipe uses is counted by item, so a copper bar passes there; only the first bar is checked for bronze.

4411. **How do smelters control the melt before pouring?**
      Before step 7 any molten pour cast the same, whatever its heat.
      Options were: (a) pour heat matters: casts come out best poured well above the melting point, just molten they misrun, far too hot they come out gassy, and the crucible's line says which (recommended); (b) copper smelted from ore carries dross that a stick skims off before the pour, for a better casting; (c) **both**.
      **Answered by Block (2026-12-24, on a card): (c).**
      Built with first draft numbers (`metal.json` smelting `pour_heat` and `dross`): best from 100 to 250 °C over the melt; a plain charcoal fire melts copper about 65 °C over, a bowl furnace about 155, and the bellows push far past, so the smelter stops pumping and lets it settle; unskimmed dross costs a casting up to 15% of its quality.
      Only ore smelted in the crucible leaves dross: native copper, ingots, bars, sheet and the shaft furnace's cakes are clean (the shaft lets its slag run off).
