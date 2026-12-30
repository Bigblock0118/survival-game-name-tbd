# Questions 3100 to 3109: fen and bog

Nothing here waits on an answer; issue #1227 is closed.

Raised by the fen and bog biome (started by Kyle, 2026-12-23; `docs/roadmap/fen-and-bog.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3100. **Is the look right?** (previews: the plants in each stage, the ground, a wide view in summer, autumn and winter)
      Options:
      (a) Yes, as shown.
      (b) Yes, with changes (say which).
      (c) Start the look again.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (a), the look is right, as shown.**
3101. **Where should fens and bogs form?**
      Options:
      (a) On flat low ground round lakes and on basin floors beyond the first map: small ones are all fen, the larger ones have a raised bog in the middle (recommended: the basins' lakes already give the places, and it matches how real bogs grow out of fens).
      (b) Fen and bog as two separate places, each on its own ground.
      (c) Only round lakes, as a wider form of today's marsh ring.
      **Answered by Kyle (2026-12-23, on a card): (a), round lakes and on basin floors; small ones all fen, the larger ones with a raised bog in the middle.**
3102. **How big and how common?**
      Options:
      (a) Most 60 to 150 m across, a few up to 400 m, about one basin floor in three north of the start and fewer south (recommended: big enough to need a way across or round, not so common that they block travel).
      (b) Small and common: a patch at most lakes.
      (c) Rare and very large: a day's walk to cross.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (a), most 60 to 150 m across, a few up to 400 m, about one basin floor in three north of the start and fewer south.**
3103. **Should bog pools have dark, peat-stained water?**
      Options:
      (a) Yes: dark brown water in fen and bog pools, unsafe like pond water (recommended: it reads as bog at once; it needs a tint the water can take per place).
      (b) No: the same water as every pond.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (a), yes, dark peat water, unsafe like pond water.** Not built yet.
3104. **What do the new plants give?**
      Options:
      (a) Cranberries: a sour food from autumn through winter that keeps well; bog myrtle leaves: a flavouring for mead and, once biting flies exist, a repellent; sedge: thatch and bedding like tall grass; bogbean nothing yet (recommended).
      (b) Cranberries only; the rest are look only for now.
      (c) Also a cranberry dye and a bog myrtle yellow dye from the first draft.
      **Answered by Kyle (2026-12-23, on a card): (a), cranberries, bog myrtle leaves and sedge; bogbean nothing yet.**
      Built on the branch: `cranberries` (a food that keeps), `bog_myrtle_leaves` (no use built yet), sedge gives cut grass, bogbean is `look_only`.
3105. **When does bog iron come in?**
      Options:
      (a) Place the ore under the fen now and leave smelting to the iron age (recommended: worlds made now have it when iron arrives, with no second change to generation).
      (b) Add the ore with the iron age.
      **Answered by Block (2026-12-27): (a), the ore placed now, while Kyle is away ("we are building them now kyle is waiting on a credit reset to go back to working on this project"); as its own bog iron ore and block, picked on a card ("Its own bog iron ore").**
      Built in pull request 995 (`docs/roadmap/iron-ore-and-slate.md`).
3106. **Bog oak (old blackened trunks in the peat)?**
      Options:
      (a) Later (recommended).
      (b) Now, as a rare find when digging peat: a hard, dark wood.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (b), bog oak now, as a rare find when digging peat.** Not built yet.
3107. **Can the dead bog pines be felled?**
      Options:
      (a) Yes: a small trunk of dry wood, ready to burn (recommended: a reason to go out on the bog, and dry fuel in a wet place).
      (b) Look only.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (a), yes, the dead bog pines can be felled for dry wood.** Not built yet.
3108. **What lies down as a trackway on bog ground?** (the trackway itself is decided, question 2504)
      Options:
      (a) Pen hurdles and planks laid flat (recommended: both exist).
      (b) Also bundles of brushwood, the cheapest and shortest-lived.
      Not answered yet.
      **Answered by Block (2026-12-24, on a card): (b), brushwood bundles can be laid as a trackway too.** Not built yet.
3109. **How does the bog moss ground fit the limit on generated ground blocks?**
      Ground that generation writes, and every half block, must be among the first 64 block states (`BlockRegistry.IDENTITY_MAX`).
      After the moor (4, pull request 535) and the wildwood (2) one is free.
      Options:
      (a) Bog moss as one full block with no half block: bogs are flat, and their edges step down on peat or grass half blocks (recommended: it takes the last free state and keeps the moss carpet).
      (b) No new ground block: the raised bog's ground is the moor's peat, with the moss shown only by bog moss plants.
      (c) Ask Block to raise the limit (it shifts every later block state, and is under "Leave alone").
      **Answered by Kyle (2026-12-23, on a card): (a), a moss block, flat only.**
      Built on the branch: `bog_moss` sits right after the moor's `peat_half`, with no half block.
