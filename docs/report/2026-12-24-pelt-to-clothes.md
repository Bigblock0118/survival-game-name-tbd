# Pelt to clothes: gaps fixed (2026-12-24)

Grok walked the way from a killed animal's pelt to warm clothes on paper (vault task T-0058); Claude Code checked each gap against `main` (vault task T-0069) and fixed the ones that were text or hint bugs.

- **No hint ever pointed at hides.** Fixed: `ProgressHints.pelt_hint` (ids `pelt_scrape`, `pelt_tan`, `pelt_smoke`), after the first fire, before the first map hint and the road's next step. Block kept it as built (question 4532).
- **Butchery never wrote the journal.** Fixed: `Butchery.swing` notes each thing it gives as found (`Journal.found`), so a first pelt, brains or sinew is written down and the journal's "could become" line points at scraping.
- **A hare can't make the cloak the guide names.** Block chose to build one (question 4530): six tanned hare furs and 3 cordage lace a hare-skin cloak (`fur_cloak_hare`), keeping three quarters of a fur cloak's warmth; the Clothing page names the furs each cloak takes.
- **The drying rack's guide text left out hides.** It now says a scraped pelt dries into rawhide on it and a brain-tanned one smokes into fur or leather beside a fire, and that wet clothes dry on it.
- **The brain-tan text said brains from the same kind of animal.** Any brains work in the recipes; the Hides page now says so. It also names goat and aurochs hides as dehaired for leather, and the leather item text no longer says only wolf.
- **Bark tanning isn't built.** Oak-bark tanning in a lidded soaking jar is pull request 672 (questions 3900 to 3909), not yet merged when this was checked; nothing to do here.
- **Nothing points a cold player at clothes.** Block chose (question 4531) a hint the first time the player is cold in starting clothes after building a shelter: `ProgressHints.cold_hint` (`cold_clothes`).

Tested: new checks in `tests/smoke_hints.gd` (pelt hints) and `tests/smoke_journal.gd` (skinning writes the journal); the four smoke shards locally.
