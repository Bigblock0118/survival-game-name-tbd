# Questions 620 to 629

Raised by making food keeping and the sky follow latitude (2026-12-18, thread "Make food storage use latitude", branch `claude/project-thread-ngbd3h`), open:

620. **The sky's latitude at the start band:** the sky used a fixed 45 degrees from `data/lighting.json`, but the calendar's days (16.25 h at midsummer) are those of about 51 degrees, so the sun seen in the sky rose about half an hour before the game's sunrise in summer.
     Built: the sky picks the latitude whose midsummer day matches the calendar's at the player's latitude (`Calendar.sky_latitude_deg`), so the start band's sun stands about 6 degrees lower at noon than before, and about 60 degrees at 20 degrees north.
     Options: (a) keep it; (b) keep the old 45 degrees at the start band and only add the player's latitude on top (the sun and the game's sunrise then disagree a little); (c) shorten the calendar's summer days to match 45 degrees instead.
     Recommended: (a).
621. **Frozen deep ground far north:** going north costs 0.6 °C a degree on the deep ground too, so a cellar 20 degrees north sits at about −1 °C even in midsummer (permafrost), and food in it barely spoils all year.
     Options: (a) keep it (real permafrost cellars, as in the far north); (b) hold the deep ground at or above 2 °C so cellars always stay just above freezing; (c) a smaller step for the ground than for the air.
     Recommended: (a).
