# Questions 2270 to 2279

Raised by Block's answer to question 2265 (2026-12-22): NPC people can be hurt and fight back, and raids go both ways (plan `docs/roadmap/settlements-and-trade.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2270. **What makes a settlement raid players?** Options: (a) **only causes players can see and change: low standing (after a theft or a raid of theirs), or a hungry season when a player's camp nearby holds plenty; they warn first (gestures, a sign left at the camp), and raid at most once a season** (recommended: raids follow from what players do, and can be headed off by trade or a gift); (b) the same, plus now and then at random; (c) only in revenge for a raid or killing.
      **Answered by Block (2026-12-22, on a card): (a), only causes players can see and change, warned first, at most once a season.** Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).

2271. **How do people fight?** Options: (a) **with the weapons of their age, the same as players' (clubs, spears, throwing sticks, then bows and copper), about as strong as a player, and like animals they break off and flee when badly hurt; their strikes use the same paths as players' (`Hunting`, `Thrust`)** (recommended: fair, readable, and little new code); (b) tougher than a player, so a raid is something to avoid; (c) weaker than a player.
      **Answered by Block (2026-12-22, on a card): (a), weapons of their age, about a player's strength, fleeing when badly hurt.** Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).

2272. **Can a camp be raided while no player is near?** Storage raiders (animals) already take food from placed storage in an hour with no player near (`Raiders`).
      Options: (a) **people raid only while a player is near the camp (awake or asleep there, waking them); a camp nobody is near is never raided by people, as nothing is simulated there** (recommended: no fights out of sight, and nothing lost to a roll while you're away); (b) raids happen in the catch-up while players are away too, taking from storage by rolls like the animal raiders; (c) both.
      **Answered by Block (2026-12-22, on a card): (a), people raid only while a player is near the camp.** Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).

2273. **What are raiders after?** Options: (a) **stores: they take food, tools and goods, and fight to drive players off, killing only if a player keeps fighting; they leave once they carry what they came for or are hurt** (recommended: realistic for small raids, and a raid isn't always a death); (b) they fight to kill; (c) they only take, and run from a player.
      **Answered by Block (2026-12-22, on a card): (a), stores, killing only if a player keeps fighting.** Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).

2274. **What does raiding a settlement give and cost?** Options: (a) **its stores can be taken (its storage is ordinary placed storage), its people fight back, standing with it falls to the lowest and the other settlements in the region think worse of you too; people killed stay dead, and the settlement loses them in the catch-up and may move away** (recommended: a real choice with lasting costs); (b) only standing with the raided settlement falls; (c) raided stores refill in the catch-up as if nothing happened.
      **Answered by Block (2026-12-22, on a card): (b), only standing with the raided settlement falls; other settlements don't mind.** Its stores are still taken for real and its people fight back, and by question 2269 a raided settlement loses people or moves away. Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).

2275. **How do raids and fighting fit one life worlds and co-op?** The host runs fights, as it runs wolves.
      Options: (a) **a death in a raid counts like any death (out for good in a one life world); in co-op a raid on a camp comes for the players near it, and its standing loss falls on whoever raided or stole** (recommended: no special rules); (b) people never kill in one life worlds, only take and drive off; (c) raids are off in one life worlds.
      **Answered by Block (2026-12-22, on a card): (a), no special rules.** Recorded in `docs/roadmap/settlements-and-trade.md`. First draft on main (pull request 1119).
