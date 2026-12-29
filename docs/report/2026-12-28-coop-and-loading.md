# Co-op joins, loading and saving (2026-12-28)

The third of the fixes from the outside code review (Block, 2026-12-28; plan: `docs/roadmap/code-review-fixes.md`).

- A player who came back after the host had restarted the game could not swing, dig or strike until the host's computer had run as long as it had before.
  They can act at once now.
- Playing a co-op world alone kept the other players standing in it: they grew hungry, were hunted and kept land loaded round them.
  They wait aside after every load.
- Two friends who both typed the host's name were both let in as "Host 2"; the second is asked for another name.
- In a one-life world a player who is out can't come back under another name from the same computer.
- Stopping hosting forgets joins that were still waiting, and god mode ends when a player leaves.
- A save with a part missing is refused before anything changes, where the load used to stop half way with the land already changed.
- A save cut off by a full disk no longer replaces the last good one.
- F9 no longer carries hand lines, spreading fires or animals' plans from the world before it into the loaded one, and cellars, shelters and pens are looked at again.
- The host checks more of what a joined game sends before using it.
- No save version change.
- `tests/smoke_coop_and_loading.gd` checks all of this.
  The arrivals test now looks for the "wait aside" step in the load itself, where it moved from the start of hosting.
