# Questions 261 to 265

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by birch sap tapping:

261. **Sap that sits:** answered by Block (2026-12-18): **it ferments into a mild birch wine** in a sealed container over a few days, the way honey water turns into mead.
     Built (first draft: sap keeps `sap_h`, its litre-weighted age, and turns into the liquid `birch_wine` after `ferment_hours` in a container that doesn't leak; `SapTaps.ferment`, `ferment_all` from `cure_now`; PR 181).
262. **How much sap makes syrup:** answered by Block (2026-12-18): **keep it realistic:** one portion per 2.5 l of sap.
263. **Seasons for sap:** answered by Block (2026-12-18): **early spring only:** about four weeks when real birch sap rises, weaker on cold nights.
     Built (first draft: `SapTaps.season_mult(hours, lat)`, a window round the spring thaw with ramps times a cold factor from the air temperature, summed hourly in `gain_l`; always 1 in a fixed climate; PR 181).
264. **Using birch syrup:** answered by Block (2026-12-18): **sweeten flatbread first:** an `alt` on the honey flatbread recipes.
     Built (birch syrup is a stage `alt` on both honey flatbread recipes; PR 181).
265. **Tapping and the tree:** answered by Block (2026-12-18): **a scar mark:** a healed bore leaves a scar on the trunk (taps don't weaken the tree).
     Built (first draft: a pulled spout leaves an entry in the tree's `tap_scars`, drawn by `SapViews`, and the next bore goes round the trunk; PR 181).
