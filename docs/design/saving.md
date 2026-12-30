# Saving and loading (current design)

This is how the game works right now: an early draft that may change.
When a save's version changes, see [save versions](save-versions.md).

- A save is written beside the old one and swapped in only once it is whole (`SaveSystem.save_game`): `SaveCheck.written_whole` reads the file's own list of block lengths after it is closed, since a compressed file is only written then and a full disk showed no error before (2026-12-28).
  What moves older saves along waits for the new one (`before_swap`), and a one-life world's folder is closed only once its last save worked; until then every later save tries it again (`OneLife.close_world`; Block, 2026-12-28).
  So if the disk can't be written at all and the game is closed, that world opens from the last save before the death.
- A load looks at the whole save first (`SaveCheck.refusal`, in `SaveSystem.apply_snapshot`): a missing or broken part is refused before the land, the things or the players change.
  It looks at the shape only: chunks, things with their id, kind and place, players with their place, vitals and what they carry.
  That includes each player's inventory: a list of slots that holds anything but items, or an off-hand, map or back with no slot, is refused (Block, 2026-12-28).
- A load into the running game (F9) drops what the game remembers but never saves (`LoadReset`, from `GameAuthority.from_save`): fishing lines that are out, a wolf pack's plan, a minute of fire spread, the tide each player last saw.
  A new authority meta that holds something about players, things or hours goes in `LoadReset.keys`, unless its own `from_save` drops it.
  `VoxelWorld.edit_count` goes up by one, so everything kept while no block changes (cellars, shelters, pens) looks again.
- What a player carries in the computer's running time (last swing and sip, the spindle's and the wheel's last turn, a harpoon cast still drawn) starts afresh for everyone a save brings and for a player who comes back to a co-op game (`LoadReset.restart_clocks`); a new such stamp goes in there.
  A load also ends what the player's hands were in the middle of (`Player.forget`: a half-laid beam, a queued stroke) and the goals and hints reached in the world before it; what was hidden with H is as the loaded save has it (`HiddenHints`, in the player's record).
- The save's other players wait aside (`NetSync.park_absent`) after every load, and the unlock lines start afresh.
