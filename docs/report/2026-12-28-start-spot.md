# A good start spot for a new world (2026-12-28)

Asked for by Block: a new player should begin close to water, sticks, tinder and shelter materials, with no rain until the first morning.

- The dry first day was already built (`Weather.dry_start_share`, asked for by Block on 2026-12-19): no rain or snow before 06:00 on day 2. Nothing changed there.
- What new worlds gave before, on 25 seeds: water within 31 m on all of them; on 10 of them something else was missing near the start, most often a dead fallen log, a hazel or willow, dry sticks or nettles.
- `StartSpot.choose` (`scripts/world/start_spot.gd`) now picks the start of a new world (`docs/design/new-world-start.md`). On the same 25 seeds it keeps the old spot on 15, moves it 4 to 40 m on 10, and none lacks anything.
- Checked by `tests/smoke_start_spot.gd`.
- No save version bump: generation is unchanged.
