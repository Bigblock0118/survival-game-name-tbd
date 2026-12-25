# Co-op and save guards (2026-12-25)

Decided by Block, 2026-12-25, before outside players join co-op games (pull request 865).

- Joined players' F6 debug calls (test kit, items, skip hours, refill, weather, god mode) are refused by the host unless the host ticks "Let joined players use the debug tools" on the F6 Player page (`ClientDebug`); the switch is off each time hosting starts and is never saved.
- A peer that has joined is not joined again by a second hello.
- Pools behind dams read their saved columns, flows and spills only in the text form `Dams.to_save` writes; other entries are left out.
- No save version change: the saved form is the same.
- Checks: `tests/smoke_net_guards.gd` (step `smoke_net_guards`).
