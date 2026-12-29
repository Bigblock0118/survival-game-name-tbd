# Pigments and painting (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Pigments and painting (M5 leftovers, first draft; Block chose painted marks): burned wood leaves charcoal in a fire's ashes (`char`, `char_per_kg`; E on the cold pit, `Paint.take_charcoal`); ochre or charcoal powder worked into fat makes paint (items with `paint`: colour name and colour); paint right-clicked onto an uncovered face of a whole solid block daubs one of `Paint.MARKS` (C picks; target `mark`), kept in per-block data `paint` ({face index: [mark, colour]}) and drawn by `PaintViews` from `assets/textures/paint/marks.png`.
  Water paint (Block, question 155): powder with `water_paint` right-clicked at water or with water carried makes paint whose item `paint` has `water`; its marks are [mark, colour, hours] and fade and wash off by `Paint.strength(world, b, face, mark, now)` (clock and weather, no stored state); `PaintViews` takes the clock (`setup(world, clock)`) and draws them alpha-blended.
  Fat paint is ground by hand on a flat stone, and a streaky batch leaves a fainter mark, [mark, colour, -1, strength] ([pitch and paint](pitch-and-paint.md)).
  Berry pulp is a water paint too (crimson and purple; Block, questions 1463 and 1497; `docs/design/juicing.md`).
  Paint uses (question 156): `Maps.marking_tool` falls back to a carried paint (`Paint.carried`, a daub per update, `use_daub`); paint onto a tool, garment or hide on the ground sets the stack's `tint` (`Paint.tint`; `Inventory.label` and `same_kind` read it); a scraper or carving edge right-clicked on a painted face removes it (`Paint.scrape`; a bare face keeps `paint` as {}).

## Copied paintings (Q2523, first draft on main, pull request 693, Codex)

C cycles through ordinary marks and then cave scenes recorded in this player's journal.
Aim at the lower left of a two-by-two wall.
The authority checks the journal, reach and all four faces before consuming one daub.
The existing mark string identifies the scene and quarter, so each face can fade or be scraped on its own.
Block kept the draft's one daub a scene (2026-12-26), aim at the lower left of an upright wall and scraping one quarter at a time (2026-12-24), on cards (questions 4000 to 4002).
