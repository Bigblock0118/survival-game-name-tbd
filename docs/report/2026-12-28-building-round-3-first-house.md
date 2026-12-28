# Building round 3, part A: the quickest first house (2026-12-28)

Branch `claude/project-thread-1owzwu`, pull request 1056. Agent: Claude Code, owner Block.

What changed:
- Guide page `earth_house` (new file `data/guide/earth_house.json`, first in the building chapter in `data/guide_layout.json`).
- `place_hint` on sod, dirt, log, mud-brick, wattle-and-daub, plank, cut-stone and brick blocks, shown on the right-click line (`PlaceGhost`, `ItemHints.rmb_place`).
- `Shapes.plan`: the refusal for a block over a gap tells the player to lay a beam.
- New smoke step `smoke_earth_house`.

Why: a probe of main showed an earth house is already a Solid shelter, but no text said so; Block builds little because it is hard to know what is needed.
Also built (question 105601, both): the rough log block (new block `rough_log_block`, shape `rough_log_stack` of nine stepped round logs, item, recipe from 3 raw timbers in the hands, icon, faces, ground model, guide text, step `smoke_rough_parts`) and a brush wall of six boughs only (start tip 6 and the guide text now say so).
Not changed: the save format; the start tips' other steps (pull request 1051).
Open: question 105602 (`docs/questions/q105600-building-round-3.md`).
