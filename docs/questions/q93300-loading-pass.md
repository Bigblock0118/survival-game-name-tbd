# Questions 93301 to 93399 (numbered 5110 to 5112 in pull request 725; moved in the fixes pack, pull request 902, since the sea dangers use 5110, then to 93301 in its carry, pull request 933, which CI numbers from)

Nothing here waits on an answer; issue #1266 is closed.

Raised by the loading pass (asked for by Kyle, 2026-12-24: "big performance patch", "work on the world loading faster"; `docs/roadmap/hardware-targets.md`, `docs/report/2026-12-24-loading-pass.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

93301. **Should a load leave the far regions a save has changed for later?** Answered by Kyle, 2026-12-24: yes, "load the land near your saved spot first, and the rest a bit at a time after": option (a), with those regions made in the background after the load (built in pull request 725).
      A save keeps every chunk a player or the world has changed, and loading it makes the whole 512 m region round each of them at once, about 2.7 s a region on the 4-core test machine, wherever the player is now.
      A world someone has travelled far in pays that for every region they dug, built or wore a trail in.
      Options: (a) **keep the far ones aside and write them when their land is made, as a co-op client already does (`VoxelWorld.net_take_chunk`), with saves carrying the ones still waiting, after a check of every system that reads blocks far from players (water flow, dams, fires, curing, farming)** (recommended, as its own pull request); (b) make them in the background after the load, accepting that a system reading one early makes its region in one frame; (c) leave it: every changed region is made behind the loading screen.
93302. **How much land should be made behind the loading screen?**
      Built on Kyle's ask for faster loading: the view distance + 48 m (`WorldStart.start_reach`), with the rest of the land kept round a player (`keep_m`, the view + 160 m, at least 384 m) made in the background over the first seconds of play; it was `keep_m` + 128 m.
      Nothing in view changes; what changes is that land past the view is still being made for some seconds after a start (about 15 s on the 4-core test machine), which costs a few frames a second meanwhile.
      Options: (a) **keep the view + 48 m** (recommended); (b) the view + 160 m (`keep_m`), one or two regions more behind the screen; (c) back to `keep_m` + 128 m.
      **As built until a playtest (Block's rule, 2026-12-24).**
93303. **Should the models built behind the loading screen be kept on disk between runs?**
      Each start of the game builds about 850 voxel item models and the trees' trunk points again, about 3 s on the test machine after this pass (it was 4 s).
      Options: (a) keep the built surfaces in a file in the user folder, named by a hash of the model files and the builder, and read that in a fraction of a second; (b) **leave it until a slow machine's F10 or load times say it matters** (recommended: a stale file is a trap for anyone changing art).
      **Answered by Block (2026-12-27, on a card): (a), keep the built surfaces in a file in the user folder, named by a hash of the model files and the builder.** First draft on main (pull request 1123; `ModelCache`, `user://cache/models-<hash>.bin`, ZSTD-compressed).
