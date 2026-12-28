# Iron tools and building fittings (pull request 1087)

Plan: `docs/roadmap/iron-forge.md`.
Block chose what comes in the set on a card (2026-12-28: "Full set, forged from bars").

108701. **What do iron brackets and strap fittings do in building?**
      (a) Two brackets in the off hand let a level beam span about a third further, and strap fittings band a plank door or shutter into a better one.
      (b) Both only make better plank doors and shutters; beam spans stay as they are.
      (c) They are made and stored, and do nothing until a later building round.
      Recommended: (a): iron then changes what you can build, not only a quality number.
      **Answered by Block on a card (2026-12-28): (a), longer beams and banded doors, as built.**

108702. **How far do brackets stretch a beam, and how many does it take?**
      Built: two brackets, and the beam's limit multiplied by 1.35 (`data/materials.json` "beams" `brackets`, `bracket_span_mult`).
      An oak beam that holds about 5 m then holds about 6.7 m, a real gain that still ends short of the longest timber.
      **As built until a playtest (Block's rule, 2026-12-24).**

108703. **How much better are the iron hoe and the iron-shod spade?**
      Built: the iron hoe tills at 1.3 against copper's 0.8; the iron-shod spade lasts 1400 against the wooden spade's 500, loosens 1.4 and scoops 1.8 against 1.0 and 1.5, and cuts sod in 8 swings against 10 (`data/items.json`, `data/items/iron_tools.json`).
      **As built until a playtest (Block's rule, 2026-12-24).**

108704. **How much metal do the fittings take, and how much is a banded door worth?**
      Built: one bar makes two brackets and one sheet a set of strap fittings; a banded door or shutter gets a quality bonus of 1.09, or 1.1 hung on strap hinges too, against 1.05 and 1.08 nailed.
      **As built until a playtest (Block's rule, 2026-12-24).**
