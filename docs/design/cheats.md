# Allow debug / cheats

The testing tools are behind a switch per world (asked for by Block, 2026-12-28), off unless someone turns it on.

- **Where it is kept:** `cheats` in the world's `world.cfg` (`SaveSlots`), not in the save, so it needs no save version.
  A world made before the switch has it off.
- **Turning it on:** tick "Allow debug / cheats" on New game, or Esc → Allow debug / cheats in the world.
  In co-op only the host can change it; clients get the host's through the shared state `rules` and the welcome snapshot.
- **Running `main.tscn` without the start screen** (the editor, the boot test) has no world, so it is on there.
- **Off means** (`Cheats`): F6 doesn't open the debug menu, Shift+T skips no time, V doesn't fly, and the F6 jumps do nothing.
  Turning it off also turns off god mode, the stand-in warmth, a held weather, the Calm Seas prank and the co-op debug tools.
  Jimbo stays as the world saved it (question 2901).
  A player left in the air (the switch turned off, or a save made while flying) comes down without fall damage.
- **A joined player** (`ClientDebug.refusal`): with the switch off the host refuses every `debug_*` call and `give_test_kit`, before the per-game "let joined players use the debug tools" tick is looked at.
  The host also puts back a joined player who flies (`FlightGuard`): one who rises more than 2.6 m above where something last held them, or stays over 2 s in the air without dropping.
  Ground within 1.5 m under the feet, placed things, water, ladders, canoes, treadwheels and land the host hasn't made all count as holding them.
  A client says where it stands, so this stops flying, not every altered client.
- **Still on either way:** F1 to F5, F8, F9 and F10 (the benchmark is how testers report performance).

The authority's own `debug_*` methods don't ask; a new key, button or console that reaches them asks `Cheats.is_on` first.
