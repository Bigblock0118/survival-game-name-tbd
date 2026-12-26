# Held actions stop when their job is done (2026-12-24)

Fixes findings 7, 18 and 23 of Block's Stone Age playtest (2026-12-24), handed over from the agents' task board as task T-0137.
Branch `claude/project-thread-22mami`, pull request 848.

## What changed

- Holding left click or E sends its request again every stroke; a refusal that holding can't change was repeated every stroke ("It's already burning" 21 times, with the hands left in the drill pose; "Nothing to do with that here" 8 times with the scraper on a scraped pelt; "No room for raw clay" 6 times).
- Such refusals now come back with `"stop": true` (`GameAuthority._fail_stop`): the fire drill's (already burning, still glowing, no tinder, choked with ash, not a fire starter), `Firewood.swing`'s (nothing to do with that item, the wrong tool, no wedge carried) and the no room check in `Digging.swing_voxel`.
- `HeldStop` (`scripts/player/held_stop.gd`) keeps the player from sending more for that key until it is let go and pressed again, or another item is taken in hand; `ActionFeedback.on_swing` plays no motion for a stopped refusal.
- Too far away, still working and the rate refusal are unchanged and repeat as before.
- Co-op: the host's answer carries the stop to the client (`main._on_net_result` → `Player.held_stopped`).

## Tests

- New step `smoke_held_stop` (`tests/smoke_held_stop.gd`), which passes alone with `--only`.

## Saves

No save version change.
