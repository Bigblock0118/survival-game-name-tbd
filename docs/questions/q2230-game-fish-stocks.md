# Questions 2230 to 2233

Raised while building game and fish stocks (Block, question 2210; `docs/design/wild-stocks.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
The first draft is built with the recommended option of each, so a playtest can show whether it feels right.
See "Open questions" in `ROADMAP.md` for the rules.

2230. **How big is a place that keeps its own stock?** Question 2210 said "each region", but a region is 1024 m across, so one valley hunted hard would empty land a player hasn't been near.
      Options: (a) **squares 256 m on a side, about a valley or a stretch of stream** (recommended, built: walking on a few hundred metres finds fresh ground); (b) whole 1024 m regions; (c) for fish, each connected body of water rather than a square.
      **Answered by Block (2026-12-23): (a), 256 m squares.** Built as the first draft already does (PR 493).

2231. **Are the numbers right?** Built: a deer takes 0.2 of a square's deer stock, a boar 0.25, a wild goat or sheep 0.15, a hare or grouse 0.1, a duck or goose 0.1, a fox, badger or beaver 0.3 and a fish 0.05; the gap to full closes by about two thirds in 6 days (small game), 8 (fish, waterfowl), 12 (boar), 14 (deer, goats and sheep) or 20 (furbearers).
      A fishing net left in one stream settles at about a fifth of the fish, a basket trap at about a third.
      Options: (a) **keep these and tune after a playtest** (recommended); (b) recover faster (about a week for everything); (c) take less per animal.
      **Answered by Block (2026-12-23): (a), keep these and tune after a playtest.** Built as the first draft already is.

2232. **Should a fox's or wolf's kill thin the stock too?** Built: only what players take counts, so predators keep the numbers they had.
      Options: (a) **only players' takes** (recommended, built: predators are part of the land's own balance); (b) predators' kills count as well, so wolves about make deer scarcer.
      **Answered by Block (2026-12-23): (a), only players' takes count.** Built as the first draft already does.

2233. **Should wolves and bears have stocks of their own?** Built: they are in no group, so killing wolves never makes them rarer.
      Options: (a) **no, leave them as they are** (recommended: wolves come on set nights and bears on few days already); (b) yes, a predator stock that thins when wolves and bears are killed.
      **Answered by Block (2026-12-23): (b), a predator stock that thins when wolves and bears are killed.** Partly built on branch `claude/project-thread-se5eyx`: wolves and bears share one "predators" group; its own questions are 3840 to 3842.
