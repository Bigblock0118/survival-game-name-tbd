# Questions 5030 to 5039

Unanswered questions here are open as issue #1260: answer there.

Raised while building Block's answer to question 2015 (b) (2026-12-24: grazing animals within a few hundred metres sometimes drift to a salt spring), with numbers from Grok's research note on salt licks (in Block's vault, outside the repository).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

5030. **How should a visit to a salt spring show, when animals exist only near a player?**
      Animals spawn 24 to 48 m from a player and leave past 80 m, so nothing walks a few hundred metres to a spring while no one is there.
      Options: (a) only a roll as a player comes near: by chance, season and hours, a herd is already at the spring; (b) only a lean: while a player is within reach of a spring, spawns of deer, goats and sheep come on the spring's side and walk to it; (c) **both, and herds already out walk there by their own hourly roll** (recommended, as built on main (pull request 773): a spring near the player often has a herd on its crust, one further off draws herds past the player toward it).
      **Answered by Block (2026-12-24, on a card): (c), both ways, as built:** a spring near the player often has a herd already on its crust, and further off herds pass the player walking toward it.
5031. **Are the first-draft visit numbers right?**
      Built (`data/animals.json` "salt_licks"): red deer come from 250 m, about one summer day in three, licking a quarter of a game hour, and hardly in winter; roe deer from 150 m, a little shorter; goats and sheep from 300 m, about twice as often, goats staying three quarters of a game hour; half of the spawns near a spring in season go to it; after a visit no new trip for a game day.
      Options: (a) **keep them until a playtest** (recommended); (b) fewer visits, so a spring is a lucky find rather than a sure hunting spot; (c) more.
      **As built until a playtest (Block's rule, 2026-12-24).**
5032. **Should goats and sheep bed down near the spring after licking, as real ones do?**
      Built: they lick and go back to their routes; deer bed in forest cover by their hours as before, and goats and sheep don't bed at all yet.
      Options: (a) **not now** (recommended: bedding for hill animals is its own change); (b) goats and sheep lie down on open ground near the spring for a while after licking.
