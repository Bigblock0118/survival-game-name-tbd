# Smoke hanging over a camp's fire (Kyle, 2026-12-28)

Kyle's picture shows a pale ball of smoke, as tall as the lean-tos, hanging still over a band camp's fire at night ("smoke getting stuck").

- **Cause, on main:** it was not the campfire's own smoke but the tall column that shows a band's camp from far off (`BandSmoke`), which stops puffing within 70 m.
  The engine hides a dead particle by scaling it to nothing, but the particle billboard mode ignores scale unless `billboard_keep_scale` is on, so each dead 5 m puff was still drawn full size at the column's foot with the last colour it had.
  Normally that colour has almost faded (about 5% opacity in all), but puffs that die during one long frame keep much more: about 50% after a 12 s frame and 90% after a 20 s one, as after a load or a far jump.
  The ball stayed until the column's last puff had gone, up to about 40 s.
- **Fix:** the column's material keeps the particles' scale.
  Its size curve and random size had never been drawn for the same reason, so they are removed and the column looks as it did.
- **At night:** the smoke is unshaded and was as bright at midnight as at noon.
  It is now dimmed with the sky, by the same rule as the waterfalls' mist (`FallMist.daylight`).
- **Test:** `tests/smoke_band_smoke.gd`.
- No save change.
