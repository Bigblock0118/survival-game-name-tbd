# Trim pass: the game's own per-frame costs (2026-12-20)

Asked for by Block (thread "Reduce in-game lag"), while his High F10 run with the settings table is pending.
Branch `claude/trim-frame-costs`.

- Calm wild animals (idle, walking or bedded, not bleeding, not predators) more than 15 m from every player step ten times a second instead of every frame (`Animals.calm_unseen`, `CALM_NEAR_M`; question 902).
  Alarmed, fleeing, charging and hunting animals, and any animal within 15 m, still step every frame.
- HUD hotbar, basket, off-hand and belt slots redraw only when their stack, count or selection changes (`ItemSlot.show_stack`); the load bar's colour and the live minimap change only when what they show changes.
  These ran every frame before, which costs drawing work on a real graphics setup.
- Animal models that stand still skip their position, turn, size and lying updates (`EntityViews._process_step`).

Measured with the headless walk probe (4-core cloud CPU), standing at the start: the animals' step went from 1.46 to 0.60 ms a frame; after a walk, 0.90 to 0.48 ms.
The HUD and model changes save drawing time that the headless probe can't see; Block's next F10 run shows it under "HUD text" and "EntityViews".

Tests: new checks in `tests/smoke_review_answers.gd` (calm animals bank their time, alarmed ones and predators don't) and `tests/smoke_lag_pass.gd` (a slot redraws only on change).
Smoke 4,718 passed, 0 failed over 4 shards; boot test 0 failed.
