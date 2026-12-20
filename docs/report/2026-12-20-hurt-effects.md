# Getting hurt effects (2026-12-20)

Asked for by Kyle (2026-12-20): "we need to add getting hurt effects".
Branch `claude/project-thread-69mqow`.

## What changed

- New `HurtEffects` (`scripts/ui/hurt_effects.gd` and its shader): a red screen-rim flash on a hit, scaled by the health lost, and a dark red rim that beats with a heartbeat below 25 health.
- `Player.flinch`: the view jolts down and tilts for a moment on a hit, with a synthesized thud (`ActionFeedback` sounds `hurt` and `heartbeat`, on the Effects bus).
- Knockback (Kyle's follow-up): a bite or goring throws you a little away from the animal and a burn throws you out of the fire (`Knockback`, the authority's `player_pushed` signal, `Player.knockback`, sent to co-op clients by `NetSession`).
- `main` steps it every frame from the local player's health and resets it on load and respawn.
- Numbers in `data/survival.json` "hurt_look".
- Field guide: the health page says what the flash and heartbeat mean.
- No save change; only a view, so co-op clients get it from their synced health.

## How it was tested

- New smoke step `test_hurt_effects`: slow harm never flashes, a 12 health bite is one hit, the flash fades, healing, sleep and a reset are no hits, burn steps are hits, the heartbeat quickens and the rim goes once healthy; knockback points away from the source, grows with the hit and caps, a wolf's bite pushes you away from it, and a cave-in from above doesn't push.
- `smoke_fire_burns`: a burn throws you out of the fire with a hop.
- Full smoke test and boot test (results in the pull request).
- Not rendered: the look of the rim and the sound have not been seen or heard yet.

## Open

Questions 1110 to 1113 (`docs/questions/q1110-hurt-effects.md`).
