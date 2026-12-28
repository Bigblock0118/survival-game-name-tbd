# Simpler HUD and at-a-glance pictures (pull request 1130)

Asked for by Block, 2026-12-28.

- Meters top left (`scripts/ui/hud_meters.gd`): health, food and water bars with numbers in calmer colours, signs for body heat, wet and exhaustion, urgent chips only.
- Date and time box bottom left (`scripts/ui/hud_date_box.gd`): time, day, season, weather, how warm the air feels and the shelter you stand in.
- Hunger is a percentage; calories and food groups are on the inventory screen (pull request 1129), so this merges after it.
- Small pictures for time, season, weather and load (`GlanceIcons`), shared with the inventory screen.
- Field guide, tips and design file updated to match.
- Question 113001 (numbers taken off the meters): agreed by Block and Kyle on 2026-12-28.
- Minimap redrawn: colour washes, compass points, scale bar, facing, and a block coordinates line (yellow X, Y and Z, white numbers, as Block asked) switched with N or in Options.
- Players and waypoints on both maps (`scripts/ui/map_markers.gd`): other players live by name, signs ticked "Show the way to it", and edge markers with distances for whatever is off the shown part, including your own way back.
- No save version bump: a sign's `show` is a new optional key.
- Question 113002 (players on live maps only, hidden while PvP is on): Block OK'd it as built.
