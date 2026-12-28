# PvP: players hurting each other

Asked for by Kyle (2026-12-28). First draft; all of it may change.
Plan and open questions: `docs/roadmap/m6-pvp.md`, questions 102101 to 102104.

- `Pvp` (`scripts/gameplay/pvp.gd`) holds it all; the switch is authority metadata (`Pvp.META`), saved with the world as "pvp" in the authority's save (`Pvp.to_save`, `from_save`), so a save from before has no key and loads with it off (no save version change), and a new world starts with it off.
- The Co-op panel (`CoopPanel`) has the box "Players can hurt each other (PvP)", which calls `GameAuthority.set_pvp` and tells every player when it changes (`Pvp.switch`).
  It is not a `request_*`: like the F6 Jimbo switch it is the host's alone, `ReplicaAuthority.set_pvp` refuses it on a client and it is never forwarded; a joined player sees the host's choice greyed.
  Clients get it through NetSync's shared state key `rules` and the welcome snapshot's `pvp`.
- A player is hit as a box `body_width_m` wide and `body_height_m` tall, times their build (`BodyBuild.reach_mult`), feet at their position (`Pvp.body_box`); `Pvp.find` gives the nearest other player on a line, skipping out players (one life).
- A strike or spear thrust along the look line (`Thrust.thrust`) takes the player when one is nearer than any animal on the line (or the ground), with `aim_slack_m` of slack; `Player._wants_line_strike` asks `Pvp.find` too, so a blow at a player in front of a block is a strike, not a dig.
- A throw or shot (`Hunting._fly`) takes a player nearer than the animal it would meet, with the throw's own hit chance (a player moving at `moving_mps` or faster counts as running).
- `Pvp.hit`: the blow's animal damage (tool, quality, class, the Jimbo debuff) times `damage_mult` comes off health (`Survival.hurt`, so god mode takes none), wakes a sleeper, throws them back from the attacker (`Knockback`, so the hit mark shows), and both are told; at 0 health `PlayerSurvival.die` with the cause `player:<name>`, which the death screen shows as "<name> (another player)" (`PlayerSurvival.cause_text`).
- Numbers: `data/survival.json` "pvp", checked by `Pvp.validate`.
- Field guide page: `pvp` in the Other people chapter (`data/guide/pvp.json`).
- Tests: `tests/smoke_pvp.gd`.
