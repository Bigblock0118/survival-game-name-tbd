# Questions 3430 to 3419: river floodplains

Nothing here waits on an answer; issue #1229 is closed.

Raised by building the floodplain (`docs/design/floodplain.md`, `docs/roadmap/floodplain.md`; Block's biome list number 6, started by Kyle on 2026-12-23).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.
Where the first draft had to pick something to be built at all, it took the recommended option; that is a builder's choice, not a decision.

3430. **How wide and how common should floodplains be?**
      Built: about 70 m either side of a basin river where the land is low, on about two thirds of a river's length; none in the first map.
      Options: (a) as built (recommended: easy to find along any big river, still not everywhere); (b) wider (100 m or more) but rarer; (c) only on the lowest reaches near lakes and the sea.
      **Answered by Block (2026-12-24, on a card): (a), as built: about 70 m either side of a basin river, where the land is low.** As built.
3431. **Should silt have its own ground block?**
      Built: no new block; the plain is grass over deep soil and only the soil traits know it is silt.
      Only one generated block slot is left under `BlockRegistry.IDENTITY_MAX` once the moor and wildwood merge, and the bog may want it.
      Options: (a) no block (recommended until Block raises the limit); (b) a silt block under the grass, shown where you dig; (c) a silt ground with its own look on top (needs the slot or a higher limit, a "Leave alone" change).
      **Answered by Block (2026-12-24, on a card): (a), no silt block for now.** The plain stays grass over deep soil. Not built as a change.
3432. **Should floodplains flood in spring?**
      Not built: Block's question 166 keeps water levels fixed through the year.
      Options: (a) no floods (as built); (b) shallow water over the lowest plain for a few days after the spring thaw, renewing the silt's nutrients (recommended later, with the sea's tides as the first moving water); (c) floods after heavy rain too.
      **Answered by Block (2026-12-24, on a card): (a), no floods, as built.** Water levels stay fixed through the year, as question 166 says.
3433. **How should alder look in autumn?**
      Built: oak's late, dull brown turn (season code 2), so no shader change; real alders drop their leaves late, mostly still green.
      Options: (a) as built (recommended); (b) its own code, leaves falling green.
      **Answered by Block (2026-12-24, on a card): (a), as built: late, dull brown turn, no shader change.** As built.
3434. **Should alder wood last longer under water?**
      When asked: weirs, stakes and posts were thought not to keep their wood's species; a placed hurdle keeps its whole stack, stakes' wood included, so it can.
      Options: (a) alder (and oak) stakes and weirs wear more slowly in water (recommended: alder's real use, piles and trackways); (b) leave it.
      **Answered by Block (2026-12-24, on a card): (a), alder and oak stakes and weirs wear more slowly in water.** First draft on main (pull request 795): a weir hurdle on oak or alder stakes wears at half the rate (`Weirs.wood_mult`; questions 5100 and 5101 follow from it).
3435. **Should reed beds grow round the oxbows?**
      Built: cattails come up in their shallows like any pond's; reeds and rushes grow only round the listed ponds and lakes.
      Options: (a) reeds and rushes round oxbows too (recommended); (b) leave it.
      **Answered by Block (2026-12-26, on a card): (a), reeds and rushes grow round oxbows too, as well as the listed ponds and lakes. First draft on main (Codex's pull request 967, carried as pull request CARRYPR).**
      **Answered by Block (2026-12-24, on a card): (a), reeds and rushes grow round oxbows too.**
3436. **Should meadowsweet flavour mead?**
      Not built: it is only a remedy now, milder than willow bark.
      Options: (a) a meadowsweet mead (its old name, "meadwort"), stirred into the must (recommended); (b) only a remedy.
      **Answered by Block (2026-12-26, on a card): (a), a meadowsweet mead ("meadwort") stirred into the must; meadowsweet stays a remedy too. First draft on main (pull request 965).**
3437. **Should the floodplain bring mosquitoes (Block's listed hazard)?**
      Not built.
      Options: (a) in summer near still water at dusk, small bites that cost a little rest, kept off by smoke (recommended later); (b) none.
      **Answered by Block (2026-12-24, on a card): (b), no mosquitoes.** Nothing to build.
3438. **Should eels and pike live in the oxbows?**
      Not checked: fish spawning may only use rivers and the listed ponds.
      Options: (a) yes, pike and eels in oxbows (recommended); (b) leave it.
      **Answered by Block (2026-12-24, on a card): (a), yes, pike and eels in the oxbows.**
