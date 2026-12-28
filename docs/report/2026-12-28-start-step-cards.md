# Start steps that show what they need (2026-12-28)

Asked for by Block: outline what a step needs, put pictures and keys in the tips, and say more exactly where to look when a player is stuck.

- `StepNeeds`: each step's card and what it still needs from the world.
- `StepCard`: the card in the tips box; the step texts are now one short line each.
- `StepGuide`: the outlines and the stuck line.
- `EntityViews.drawn_model`: the mesh and places of a ground item, read for its outline.
- Option "Tip help (outlines and directions)", off by default; the step cards say where to switch it on (Block, 2026-12-28). The field guide page "Options and sound" says so too.
- No new `request_*`, no save format or generation change.
- Checks: `tests/smoke_step_guide.gd`.
- Steps 2 and 6 carry the hammerstone striking (pull request 1050) and the earth-wall or brush-wall shelter (pull request 1051); the shelter card shows both ways.
