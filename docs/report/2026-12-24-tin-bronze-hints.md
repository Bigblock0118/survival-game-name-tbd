# Hints, goals, thoughts and journal lines for tin and bronze (2026-12-24)

Asked for by Block (2026-12-24: "go through these and implement what we can now"), from the gaps the spawn-to-bronze path page (`docs/roadmap/spawn-to-bronze-path.md`) found.
Owner: Block.

## What changed

- The tips box ladder (`ProgressHints.STEPS`) goes on after the first casting: `tin`, `furnace`, `bronze`, `bronze_tools`.
  Each is done by carrying what it or a later step makes, like the earlier steps.
  `facts` has a new `bronze` flag (`ProgressHints.bronze_carried`) because a bronze casting is a copper item whose first part is bronze, which the item ids alone can't show.
- The goals list (Tab) asks for a water container, a snare and warm clothes after the shelter, and for tin, a shaft-furnace smelt and a bronze casting after the first casting.
- Inspect thoughts for heather, tin sand, tin stone, the furnace parts, tin ingots and pieces and the large crucible (`data/discovery.json`).
- Journal lines for the first casting, the first tin and the first bronze (`casting`, `tin_smelted`, `bronze`; `Smelting.pour`, `ShaftFurnace`).
- Guide: a "Tin and bronze" paragraph on "Tool stages and progression", a granite moor line on "Where to find things" and "The wider land".

## Not changed

- The target hint helpers, the Copilot tasks T-0123 and T-0124, and every number in the game.
- No new hint for food or water: they come as goals only, because a hint ladder step would have to guess what the player is short of.
  A hunger or thirst hint would be new scope.
- No save version change.

## Tested

- `smoke_hints`, `smoke_journal`, `smoke_bronze` and `smoke_tin_smelting` with the new checks; the four smoke shards.
