# Simpler HUD and at-a-glance pictures (pull request 1130)

Asked for by Block, 2026-12-28.

- Meters top left (`scripts/ui/hud_meters.gd`): health, food and water bars with numbers in calmer colours, signs for body heat, wet and exhaustion, urgent chips only.
- Date and time box bottom left (`scripts/ui/hud_date_box.gd`): time, day, season, weather, how warm the air feels and the shelter you stand in.
- Hunger is a percentage; calories and food groups are on the inventory screen (pull request 1129), so this merges after it.
- Small pictures for time, season, weather and load (`GlanceIcons`), shared with the inventory screen.
- Field guide, tips and design file updated to match.
- Open: question 113001 for Kyle (numbers taken off the meters).
- Not built: the minimap and block coordinates toggle Block asked for the same day.
