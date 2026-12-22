# Questions 1660 to 1662

Raised while making co-op send less (asked for by Block, 2026-12-21, question 1604; report `docs/report/2026-12-21-coop-sync-traffic.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1660. **Hold back far changes by each player's own view distance?** A player gets entity and chunk changes within 448 m of them now (`NetInterest.NEAR_M`: the longest view distance, 400 m, and the renderer's margin), whatever view distance they play at.
      A player on Low (96 m) could be sent changes within about 150 m instead, if their game told the host its view distance when it joins and when it changes.
      Options: (a) **keep 448 m for everyone until a playtest shows the traffic matters** (recommended: simple, and nothing a player can see is ever late); (b) send each player's view distance to the host and hold back by it; (c) a smaller fixed distance.
      **Answered by Block (2026-12-21, on a card): (a), keep 448 m for everyone until a playtest shows the traffic matters.**

1661. **Send only nearby trail wear too?** After the shared state became changes, the largest part a far player still gets is trail wear from the other player's land (about 0.5 KB/s while they walk into new land and game trails are laid there).
      Trail wear is one state for the whole map; splitting it by place, like entities and chunks, would cut a far player's traffic to about a third of what it is now.
      Options: (a) **leave it until full co-op (dedicated server, 2 to 8 players)** (recommended); (b) split it by place now.
      **Answered by Block (2026-12-21, on a card): (b), split trail wear by place now, so a far player gets only nearby trail wear; built (`NetInterest._split_trails`, `docs/design/coop.md`).**

1662. **Send a changed entity or chunk as its change instead of whole?** A changed entity still goes whole (about 250 bytes before compression), and a one-cell dig sends its whole chunk (about 7 KB before compression, about 600 bytes after).
      Sending only what changed would keep a copy of every entity and chunk each player was sent, on the host.
      Options: (a) **leave them whole until a playtest with 4 or more players shows the traffic matters** (recommended: entities and chunks are now held back by place, and they were under a third of a nearby player's traffic); (b) send changes for chunks only; (c) both.
      **Answered by Block (2026-12-21, on a card): (a), leave changed entities and chunks whole until a playtest with 4 or more players shows the traffic matters.**
