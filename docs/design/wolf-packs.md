# How wolves hunt a player

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Asked for by Kyle (2026-12-28): wolves that plan, surround you and back off. Every other animal keeps its own code ([animals](animals-hunting-traps.md)).
- `WolfPacks` (`scripts/gameplay/wolf_packs.gd`) takes over from `Animals._step_wolf` once a wild wolf has a player within its `sense_m`; hours, leaving at dawn, spawning, hunting deer (`Predators`) and `Animals._move` are as before.
- **The plan.** A pack shares one plan, made again every `plan_s`: the player it is after, a ring of places round them (one a wolf, the first behind their back), whether it still follows or has closed in, and whose turn it is to strike.
  It is kept in the authority's meta by the pack's `herd` id and never saved; a loaded pack makes a new one.
- **Tactics**, one a wolf, in `tac` on the entity, first match first:
  - `wait`: a lit fire within `fire_fear_m` of the player or the wolf keeps it at the edge of the light, spread round it.
  - `back`: springs away to `back_m` for `back_s` after a bite, a hit that didn't drive it off, or a rush the player turned to face.
  - `strike`: rushes in and bites once. One wolf of the pack at a time, the one the player looks at least; also a wolf whose pup was grabbed, or one with someone inside its bite.
  - `shadow`: follows at `shadow_m` for `shadow_s`, spreading out.
  - `surround`: holds its place on the ring at `groups.circle_m`, facing in. The ring follows the player's back only at `ring_turn_dps`, so turning round sharply does face the wolf that was behind.
- While a player faces every wolf that could strike, none does, until `bold_s` have passed; so a lone wolf hangs back from someone who keeps looking at it, and dares in the end.
- A player who runs (`running_mps`), sleeps or is under `weak_health` gets no waiting.
- The pack leaves when its leader is beaten off (as before) or when half of the most it has been (`pack_n`) are dead or beaten off.
- The crosshair says what a wolf is doing ("following you", "circling", "rushing in", "backing off", "waiting beyond the firelight").
- Co-op: host only, like every animal step; clients see the wolves move and get `tac` with the entity. No save version change.
- Numbers: `data/animals.json` `wolf_pack`, checked at startup by `WolfPacks.validate`; question 109601.
- **LimboAI was tried and left out (Kyle asked for the trial and then chose our own code for now, 2026-12-28).** What was measured and why: [the report](../report/2026-12-28-smarter-wolves.md).
- Checks: `tests/smoke_wolf_packs.gd`.
