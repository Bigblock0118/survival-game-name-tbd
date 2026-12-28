# Questions 103401 to 103406

Raised while building fighting people, the ash-marked bandits and band raids (asked for by Kyle, 2026-12-28; `docs/roadmap/bandits.md`, `docs/design/fighting-and-bandits.md`).
These are suggestions, not decisions: each is built as its recommended option until Block or Kyle answers it, except the number questions marked as built until a playtest.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

103401. **How hard does a person fight?**
      Built (`data/fighting.json` "fight"): 100 health like a player, running at 4.4 m/s, swinging 1.8 times slower than a player with the same weapon at quality 35, striking from at most 2.6 m, running below 35% health, and letting a player be at 25 health.
      Two bandits with clubs beat an unarmed player down in about ten seconds; a player with a stone-tipped spear drives one off in three thrusts.
      **As built until a playtest (Block's rule, 2026-12-24).**

103402. **How often do the ash-marked come, and how many?**
      Built (`data/fighting.json` "bandits"): from game day 3, a 3.5% chance each game hour a player is out in the wilds (about once in a game day and a bit; 1.8 times that in winter, 0.8 in summer), groups of 2 or 3, showing up 50 m off and following at 28 m for 30 s before they attack, never within 150 m of a band camp, and taking 3 stacks from a beaten player.
      **As built until a playtest (Block's rule, 2026-12-24).**

103403. **The band raid numbers.**
      Built (`data/fighting.json` "raids"): a standing at or below -10 hours, or a winter with under 6 hours of food held and 12 food portions in a player's stores within 400 m; the raid comes 18 game hours after the warning once a player is within 30 m of the stores; up to 3 raiders, who fight a player within 5 m and take 4 stacks.
      Striking one of a band's people costs 12 hours of goodwill (a killing takes it to the lowest), and they chase within 45 m of their fire.
      **As built until a playtest (Block's rule, 2026-12-24).**

103404. **Can the ash-marked come for a sleeping player?**
      Built: yes; they follow and attack as for a waking player, and the first blow wakes the sleeper.
      Options: (a) **yes, as built** (recommended: a camp out in the wilds is a risk, as Kyle wanted the game hard, and sleeping by a band's camp is safe); (b) never while asleep; (c) only while asleep out in the open, never under a roof.

103405. **Can a calm band person be struck by accident?**
      Built: only with the look line on them (no aim slack, as kept animals, question 1010), and left click on one strikes.
      Options: (a) **as built** (recommended: Block's answer to question 2265 lets people be hurt, and the slack rule keeps a near miss at an animal off them); (b) a first left click on a calm person only warns ("Strike Alan? Click again"); (c) calm people can't be struck at all, only ones already fighting.

103406. **Do the bands thank a player who drives off or kills the ash-marked?**
      The lore says the bands hate them.
      Built: no; bands don't know or care.
      Options: (a) **no, for now** (recommended: keeps this first draft small); (b) a killed bandit's things brought to a band raise goodwill a little; (c) any band within a few hundred metres of a fight with the ash-marked gives the player some goodwill.

103407. **The numbers of the camps of the ash-marked.**
      Built (`data/fighting.json` "camps"): a 10% chance of one camp in each 512 m square (about one in ten; Kyle, 2026-12-28: "make sure bandit camps are rare"), laid out once a player is within 180 m of its spot, never within 150 m of a band camp nor within 320 m of the start; 2 or 3 guards, out while a player is within 90 m, setting on one who comes within 22 m and chasing at most 60 m from their fire.
      40% of camps look first for a river crossing: a bank 4 m from flowing water at most 14 m across, tried from 48 seeded points.
      Round the fire: a fence 7 blocks out with a 32 degree gap, a lookout 11 m out who sees 35 m, a raised cache always with 1 or 2 good things and a 25% chance of a rare one, 2 or 3 stolen weapons on a rack, 1 or 2 stolen clothes on another, and 2 to 4 goods lying about; no tree within 8 m of the fire.
      The stash rolls three tiers: always 2 to 4 common things, a 60% chance of 1 or 2 good ones and a 10% chance of a rare copper one.
      **As built until a playtest (Block's rule, 2026-12-24).**

103408. **What happens to a camp of the ash-marked once it is cleared?**
      Built: it stays empty for good, its stash left for the taking (the coordinator's default, 2026-12-28, until Kyle picks).
      Options: (a) **stays cleared, as built** (recommended: simplest, and either other option can be added on top); (b) a new group moves into an emptied camp after a season, so it can be raided again; (c) the roaming groups come from the nearest camp, and clearing every camp near a player stops them in that area.

103409. **Does a person a player killed still count in their band's size?**
      Since main gained band growth and shrinking (`SettlementGrowth`, Block, question 2269), a band's size is the length of its people list, and a killed person stays in that list marked `dead` (so they are never brought out again).
      So a band whose people were killed still counts them: it is no nearer to being abandoned and no further from growing.
      Built: dead people still count (nothing changed when the two were merged).
      Options: (a) **a killed person is taken out of the band at the next winter turn** (recommended: a band that lost people shrinks and may move away, which fits Block's growth rules); (b) dead people still count, as built; (c) a band that lost half its people to a player leaves its camp at once.
