# Building round 3, part A: the quickest first house (2026-12-28)

Branch `claude/project-thread-1owzwu`, pull request 1056. Agent: Claude Code, owner Block.

What changed:
- Guide page `earth_house` (new file `data/guide/earth_house.json`, first in the building chapter in `data/guide_layout.json`).
- `place_hint` on sod, dirt, log, mud-brick, wattle-and-daub, plank, cut-stone and brick blocks, shown on the right-click line (`PlaceGhost`, `ItemHints.rmb_place`).
- `Shapes.plan`: the refusal for a block over a gap tells the player to lay a beam.
- New smoke step `smoke_earth_house`.

Why: a probe of main showed an earth house is already a Solid shelter, but no text said so; Block builds little because it is hard to know what is needed.
Not changed: the start tips and shelter hints (pull request 1051), the save format, any art.
Open: questions 105601 and 105602 (`docs/questions/q105600-building-round-3.md`).
