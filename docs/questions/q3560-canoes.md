# Questions 3560 to 3566: dugout canoes

Nothing here waits on an answer; issue #1234 is closed.

Raised by the first draft of the dugout canoe (Block, question 3531: paddled in deep water, carrying one player and a small load; `docs/design/canoes.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

3560. **Which logs make a canoe?**
      Built: a felled log longer than 3 m (the trough's longest) and up to 5 m, at least 50 cm across, hollowed where it lies with an adze or by charring and scraping, like the trough; shorter logs still make troughs.
      Options: (a) as built; (b) only a log of 4 m or more, so the canoe is clearly bigger work than a trough; (c) any species but only conifers and oak for a canoe that lasts (the Pesse canoe is Scots pine).
      Claude's suggestion, not decided: (a), since the Pesse canoe is about 3 m long.
      **Answered by Block (2026-12-24, on a card): (a), as built.** As built.
3561. **Is a paddle needed to move a canoe?**
      Built: a carved paddle held in the selected hotbar slot paddles at full speed; with bare hands it moves at about a third of that.
      Options: (a) as built; (b) no paddle, no movement (hands only drift you); (c) no paddle item at all, the canoe always moves at full speed.
      Claude's suggestion, not decided: (a), so a canoe is usable at once and the paddle is a clear step up.
      **Answered by Block (2026-12-24, on a card): (a), a carved paddle paddles at full speed; with bare hands it is about a third.** As built.
3562. **How do you get in and out?**
      Built: open the canoe (E) and press "Get in", or hold E on the canoe; Space gets you out onto the nearest bank in the direction you look, or into the water if there is none.
      Options: (a) as built; (b) hold E on the canoe to get in, without the panel; (c) both.
      Claude's suggestion, not decided: (c), since getting in is something you do often.
      **Answered by Block (2026-12-24, on a card): (c), both: Get in from the panel, or hold E on the canoe; Space gets out.** First draft on main (pull request 778).
3563. **How does a canoe move on land?**
      Built: dragged like a sledge (Hitch up in its panel), slowly; it can never be picked up.
      Options: (a) as built; (b) also carried on the shoulders over short distances (a portage), very slowly and only with an empty inventory; (c) only rolled on log rollers laid in front of it.
      Claude's suggestion, not decided: (a) for now.
      **Answered by Block (2026-12-24, on a card): (a), dragged like a sledge, as built.** As built.
3564. **Can a canoe tip over?**
      Not built: it never capsizes, and Kyle's sea waves (pull request 643) say boats can read the waves later.
      Options: (a) never; (b) in storm waves at sea or in fast river water it can tip, throwing you and its load into the water; (c) only when overloaded.
      Claude's suggestion, not decided: (b), once the sea waves are on main.
      **Answered in part by Kyle (2026-12-23):** "if the waves are too big and they are sideways to them they can flip off the canoe": big waves at sea taken from the side throw the paddler out (first draft on main, pull request 643; `docs/design/canoes.md`).
      Still open: whether the load goes into the water too (built: it stays in the canoe, which stays afloat), and whether fast river water tips it (built: no).
      **Answered by Block (2026-12-24, on a card): (b), a canoe can tip in storm waves or fast river water, throwing you and the load in.**
      Partly built (pull request 643, `docs/design/canoes.md`): big waves at sea sideways to the canoe throw the paddler out, and the canoe stays afloat with its load; tipping in fast river water, with the load going in, is a first draft on main (pull request 1086, `RiverRuns`); the load going in when a wave tips it at sea is not built yet.
3565. **Does fishing from a canoe need anything of its own?**
      Built: nothing new; the leister, harpoon, traps and nets work from the canoe as from the bank, within reach.
      Options: (a) as built; (b) a hand line with a bone hook for deep water, used only from a canoe; (c) setting a net between the canoe and the bank.
      Claude's suggestion, not decided: (b), since "fishing deeper" is the canoe's decided purpose.
      **Answered by Block (2026-12-24, on a card): (b), a hand line with a bone hook for deep water, used only from a canoe.** Kyle asked for the same (question 4955, "a hook and line from the canoe out in deep water, for cod and flounder").
      First draft on branch `claude/canoe-hand-line-1798108846` (pull request 793) (`HandLines`, `docs/design/canoes.md`): the bone and copper hook lines both work as hand lines.
      **Widened by Block (2026-12-29, on a card):** line fishing from the bank as well as the canoe, with a fight with the fish: first draft on main (pull request FPRNUM, `docs/design/line-fishing.md`).
3566. **How big is a canoe's small load?**
      Built: six slots and at most 40 kg besides the paddler, slowing it a fifth when full.
      Options: (a) as built; (b) by the log's size: a 5 m canoe carries more than a 3 m one; (c) a few slots only (three), so it is for crossing, not hauling.
      Claude's suggestion, not decided: (b), so a bigger log is worth the work.
      **Answered by Block (2026-12-24, on a card): (b), a canoe's small load scales with the log: a 5 m canoe carries more than a 3 m one.** First draft on main (pull request 778): six slots and 40 kg at 3 m up to ten slots and 60 kg at 5 m (first-draft numbers).
