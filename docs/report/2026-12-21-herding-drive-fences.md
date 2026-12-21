# Herding goats and sheep with drive fences (2026-12-21)

Asked for by Block (his answer to question 421, 2026-12-18; started 2026-12-21). Branch `claude/project-thread-d7t0ds`.

- Drive fences already turned deer and boar and helped pit traps (M4.1 leftovers). Now they turn wild goats and sheep too.
- A pit with two fence arms meeting at it can catch a goat or a sheep (only then), and E hauls it out alive as your kept animal.
- A wild grown goat or sheep shut in a closed fenced pen becomes your kept animal, with the rest of its herd in there. Young ones are still grabbed by hand.
- Code: `scripts/gameplay/herding.gd` (new), small hooks in `Animals.step`, `Traps` (`driven_catch`, `lives_here`, `interact`, `describe`) and `Husbandry.pen_of` (returns `ys`); data in `data/animals.json` "drive_fences" with validation in `GameData`.
- Field guide: "Keeping animals" has a "Driving a herd" paragraph and the pit trap page mentions goats and sheep. No new picture yet.
- No new item, block or art, so no textures. No save format change (no `SaveSystem.VERSION` bump); no new `request_*`.
- Tests: `tests/smoke_herding.gd` (data, pit catch odds, hauling out alive, a pen with the gate open then shut, young ones left alone, no player near, open ground).
- Open: questions 1320 to 1324.
