# Questions 91601

Raised by the goal-first crafting pick list (chosen by Block on a card, 2026-12-26; pull request 916). See "Open questions" in `ROADMAP.md` for the rules.

91601. **When the goal tiles show.** A list of 9 or more recipes opens on goal tiles; a shorter one, one with a single goal, or a piece that work has started on shows its list straight away.
     Built: `goal_min` 9 in `data/recipes.json` "choices", since nine rows are what the list shows without scrolling.
     Options: (a) **9 recipes (as built)**; (b) always show the tiles when there are two goals or more; (c) never, with a key to switch to them.
     **As built until a playtest (Block's rule, 2026-12-24).**

Block, 2026-12-28: the tiles stay after the first craft, with a "Last: <recipe>" tile before them, and a list of more than ten recipes has a search box.
Question 87301 (headings on a long list) was answered the same day: no headings.
