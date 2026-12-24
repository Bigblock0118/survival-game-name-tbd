# Lighting the updraft kiln (2026-12-24)

Block, while playing: "i cant seem to light a pit kiln".
Branch `claude/project-thread-inasru`; questions 4310 and 4311 (`docs/questions/q4310-kiln-lighting.md`).

## What was checked

- Driven headless through the player's own requests (`request_place`, `request_swing`): a sealed kiln, a kiln loaded with pots and limestone, an old ruined kiln (`OldSites` "kiln_ring", with ash) finished brick by brick, and a pit firing with pots packed in grass.
  In dry weather every one of them takes tinder, sticks and wood, lights with a fire drill held on it, and reaches its wood (stage "fuel") after about 25 game minutes.
- Aiming (the kiln's box), reach, the hold-left-mouse timing and the ash limit were all fine.

## What was wrong

- Rain put a kiln's fire out: `Weather.rain_on_fire` spared a complete clay oven (Block, question 2253) but not a kiln, and a kiln's dome is an entity, not blocks, so its firebox counted as open sky.
  On tinder and kindling a fire goes out after 0.2 hours of full rain (`small_fire_out_h`), about 12 game minutes, before the wood catches: lit in the rain, a kiln always went out, and a shower during its 3 hour firing put it out too.
- Holding a fire drill at a cold pit or kiln with nothing laid, the target box gave no lighting line at all.

## What changed

- A sealed kiln keeps the rain off its fire, as the oven does (`Weather.covers_fire`).
- Holding a fire starter at a cold pit with no tinder, the target box says "Light it: lay tinder first (right-click a tinder bundle), then sticks" ("in the firebox" for a kiln).
- At a laid fire in the open with rain or snow falling on it, the box's text warns that it will go out before the wood catches (`Weather.falls_on_fire`).

## Tests

- `tests/smoke_kiln.gd` (step `smoke_kiln`) gains a round that lights the kiln the player's way: the box's tinder line, tinder, sticks and wood right-clicked on, a fire drill held until it lights, then an hour of rain that puts out an open fire beside it but not the kiln's.
- `tests/golden/target_hints.txt`: two fire lines (a cold pit with a fire drill or pyrite held) gained the new lighting line.
