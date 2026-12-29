# Questions 133001 to 133099

Raised by the ash-marked keeping pace with the player (pull request 1330, asked for by Kyle, 2026-12-29; `docs/roadmap/bandits.md`, `docs/design/fighting-and-bandits.md`).
These are suggestions, not decisions: each is built as its recommended option until Block or Kyle answers it, except the number questions marked as built until a playtest.
See "Open questions" in `ROADMAP.md` for the rules.

133001. **What counts as the player's progress?**
      Built: the best gear the player has made themselves (the journal's `made:` entries; `data/fighting.json` "pace" `made_any`): stone, better stone (war club, sling, hide shield or padded tunic), copper (any copper tool or weapon), bronze.
      Options: (a) **the best gear made, as built** (the coordinator's default, 2026-12-29, which Kyle can change: it follows the player's technology, as `CLAUDE.md` asks); (b) days survived; (c) field guide pages unlocked.

133002. **In co-op, whose step does a camp take?**
      Built: the highest step among the players near it when it wakes (a roaming group takes the step of the player it comes for).
      Options: (a) **the highest, as built** (recommended: a camp is a place a group goes together); (b) the lowest, so a new player beside a far-along friend isn't overrun; (c) the step of whoever came nearest first.

133003. **The pace numbers.**
      Built (`data/fighting.json` "pace"): a bandit lags a step behind the player 40% of the time, weapon quality rises 8 a step from 35, armour at the better stone step a padded tunic 40% of the time, at copper a padded tunic 40% and hide armour 30%, at bronze hide armour 60% and a padded tunic 30%; a camp sets out one basket of 1 to 3 of that step's goods for each step it climbs.
      **As built until a playtest (Block's rule, 2026-12-24).**
