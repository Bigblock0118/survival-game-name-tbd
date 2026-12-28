# Questions 102600 to 102609: settlement growth, shrinking and abandonment

Raised by building Block's answer to question 2269 (a) (`docs/questions/q2260-settlements-and-trade.md`, pull request 1026).
Numbers are recorded as built until a playtest (Block's rule, 2026-12-24).
Non-number design choices stay open until Block or Kyle answers them.
See "Open questions" in `ROADMAP.md` for the rules.

102600. **Settlement growth tuning numbers.** As built until a playtest (Block's rule, 2026-12-24) in `data/trade.json` (`growth`):
        - `supply_kinds`: `["food", "fuel"]` (what counts as supply given in trade).
        - `supply_goal_h`: `12.0` (hours of food/fuel worth supplied to count a winter as well-supplied).
        - `grow_winters`: `1` (well-supplied winters per growth step).
        - `shrink_winters`: `2` (consecutive unsupplied winters before losing a non-elder person).
        - `abandon_winters`: `4` (consecutive unsupplied winters before abandoning the camp).
        - `min_people`: `2` (below this, the band abandons the camp).
        - `max_people`: `8` (drawn count stays capped at `people.max_near = 6`).
        - `people_per_shelter`: `2`, `max_extra_shelters`: `2`.
        - `specialist_roles`: `["potter", "weaver", "smith"]` (`smith` joins only once copper is known).
        - `raid_loss`: `1` person per raid severity unit.
        - `resettle_winters`: `3` (quiet winters an abandoned camp stays empty before a new band can move in).
        - `resettle_people`: `3` (size of a new band resettling an empty camp, clamped to `min_people`..`max_people`).
        - `resettle_clear_m`: `16.0` (radius kept clear of player structures, lit fires, paint, storage or tilled ground before a new band moves in).
102601. **Should an unvisited band shrink before players first meet it?**
        As built, winter catch-up evaluates supply whenever `Settlements.catch_up` advances across winter turns, even if players have never traded there yet (so distant ignored camps can eventually move away).
        Options:
        (a) Evaluate every band once its record exists, as built (recommended: the world moves on between visits).
        (b) Only start counting unsupplied winters after a player has met the band (`rec["met"]` non-empty).
        **Answered by Block (2026-12-28, on a card): (a), every band counts its winters once its record exists, as built.**
102602. **Can an abandoned camp later be re-settled?**
        As built, an abandoned camp stays abandoned (cold fire pit, bare posts, no smoke).
        Options:
        (a) Leave it abandoned as a lasting mark of hard times (recommended for the first draft).
        (b) Allow a new band to move in after several quiet years.
        **Answered by Block (2026-12-28, on a card): (b), a new band can move in after several quiet years.**
