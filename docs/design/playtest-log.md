# Playtest log

Asked for by Block (2026-12-24): while a world is open the game writes a local log of what a playtest needs to look back on.
It stays on the PC: nothing is sent anywhere, by this or by anything else, and bug reports stay manual (Block, 2026-12-24; `docs/design/bug-reports.md`).
A tester who wants the log read sends the file themselves.

## Where and what

- One file for each play, `playtest-<date>_<time>.log` in `user://playtest_logs/` (`PlaytestLog`, `scripts/core/playtest_log.gd`).
  The newest 20 are kept; a file stops growing at 2 MB with a last line saying it is full.
- One JSON object a line: `{"t": seconds since the log began, "kind": ..., fields}`, so a person can read it and a script can count it.
- Opened at the end of `Main._start_world` (`_begin_playtest_log`), closed in `Main._exit_tree`.
  The option Options → Game → Playtest log (`gameplay/playtest_log`, on by default) turns it off.
- Private details never go in (Kyle's rule, 2026-12-22): every text field goes through `BugReport.scrub`, players are numbers, and the header holds the build, the machine and the world's seed, never a name, address or folder.

## Events (`PlaytestLog.KINDS`)

- `start`: commit, save version, Godot version, system, threads, graphics card, role (alone / hosting / joined), mode, seed, one life, quality.
- `death`: player number, cause, block position, game hour, how many deaths that player has had (`PlayerSurvival.die`, so every cause is covered: cold, thirst, falls, drowning, fire).
- `first_held`: the first time each item is in the selected hotbar slot, with the place and game hour (`PlaytestWatch.step`).
  Held stands in for "used": it shows which things a tester ever reached for.
- `hint`: each next-step hint when it first shows (its id and text; `PlaytestWatch.hint`, called where main works the hint out), so a tester's screen can be matched to what the hint line said.
- `tip`: each help tip when it first shows (`HUD.tip`).
- `stuck`: movement keys held for 3 seconds on foot (not flying, boating, climbing, asleep or in a menu) while moving less than 0.4 blocks sideways, at most once every 30 seconds, with the place and the held item.
- `spike`: a frame over 100 ms (the line the walk test uses), with its length in ms, the place and the game hour; none in the first 20 seconds while the world settles, none while the window is out of focus, at most 80 a log.
- `debug`: what the F6 menu did, so a tester's first held items can be told from ones found by play: an item spawned with its count (`SpawnPanel._give`), the test kit or building kit given, or a time skip in game hours (`DebugMenu.skip_hours`) (the second Stone Age playtest, 2026-12-24).
- `end`: how many events of each kind the log holds.

## Not logged

- Nothing is sampled on a timer, and no screenshots, chat text, player names or settings beyond the quality preset.

## Tests

`tests/smoke_playtest_log.gd` (step `smoke_playtest_log`): the option off, a file with start and end lines, scrubbing, a second play's own file, spikes, first held items, stuck points, hints, the spike cap, a real death, pruning to 20 files.
