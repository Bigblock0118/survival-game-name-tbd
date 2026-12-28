# Seeing a spear thrown (2026-12-28)

Asked for by Block: "spear throwing needs animation".
Pull request 1082.

## What changed

There was a throw motion, but the spear left the inventory on the click, so it vanished from the hand before the arm moved and was never seen to fly.

- The arm now draws back, waits while right click is held, and throws on release (question 108201, answered by Block).
- The spear is seen flying to where it lands, in your own view and on co-op players.
- The throw's rules are unchanged.

Design: `docs/design/action-animations.md`, "Throwing by hand".

## Checks

`tests/smoke_throw.gd`.
The motion was recorded in the running game and Block said it looks good.

## Still open

Arrows and darts in flight are not drawn.
