# Craft panel fits the window

Reported by Kyle (2026-12-18): carving an axe haft from a stick, the carving grid was cut off the top of the screen.
Branch: `claude/project-thread-17xcy1`.

- A stick now offers over 20 recipes, and their buttons and "Leads to" lines made the panel taller than the game window; the panel centred itself anyway, so its top (title, outline buttons and grid) went off screen.
- The recipe list now sits in a scroll box, and `CraftPanel._fit()` shrinks it (to no less than 120 px) until the whole panel fits the window with a small margin, then centres it.
- Old recipe rows are taken out of the list before they are freed, so the list's size counts only the new rows.
- Tested: boot test passes, with a new check that opens the panel on a stick in a 1280×720 window and finds it inside the window (it was 16 to 704 px).
- The smoke test does not touch the panel; CI runs it on the pull request.
