# Questions 3460 to 3469

Raised by the Bronze Age work Block asked for (2026-12-23: "Begin aging bronze to the world and associated recipes tools machines, and mechanics"; plan in `docs/roadmap/later-ages.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3460. **How is tin measured into the copper to make bronze?**
      Copper runs together in 0.5 kg lots and a crucible holds 2.5 kg (question 631), so whole tin ingots alone can only make one part tin to four of copper.
      Options were: (a) **cut a tin ingot into 5 pieces and melt any mix, best near 1 part tin to 9** (recommended); (b) whole ingots only, 1 tin to 4 copper; (c) a bigger 5 kg crucible taking whole ingots at 1 to 9.
      **Answered by Block (2026-12-23): "Tin is best 1:9 either cut or whole ingots, with the ability to make larger crucibles"**, so (a) and (c) together: tin goes in as whole ingots or cut pieces, and a large fireclay crucible holds 5 kg, nine copper ingots and one tin ingot.
      Built on branch `claude/project-thread-b9hzlm`.
3461. **Should the share of tin change how good the bronze is?**
      Options were: (a) **yes, best near 10% tin: little tin is barely better than copper, 8 to 12% is best, over 15% hard but brittle; the crucible's inspect text gives the mix** (recommended); (b) no, any tin makes the same bronze.
      **Answered by Block (2026-12-23, on a card): (a).**
      Built on branch `claude/project-thread-b9hzlm` (`data/metal.json` smelting `alloy.q_by_tin`).
3462. **Can a bronze pick break sound granite?**
      The copper pick stops at `max_toughness` 5 (everything but sound granite, which is fire-set first), and a bronze pick is the same item cast in bronze, so for now it stops there too.
      Options were: (a) no: sound granite still needs fire-setting, as Bronze Age miners did; the bronze pick only wears slower (recommended); (b) **yes, a bronze pick breaks sound granite slowly**.
      **Answered by Block (2026-12-23, on a card): (b).**
      Built on branch `claude/project-thread-b9hzlm`: the bronze pick reaches `max_toughness` 6 (sound granite and basalt) at half its damage on rock tougher than 5 (`copper_pick` `by_material.bronze.tool`, `Mining.profile` and `damage`), so a cell of sound granite takes about ten swings where cracked rock takes five or fewer.
3463. **How much better should bronze cast than copper?**
      A bronze casting comes out 1.1 times the quality of a copper one from the same melt and mould (`alloy.q_mult`), and its edge wears slower (`ToolDefs.edge_mult`: a knife about 1.6 times, an axe about 1.1 times, since an axe's wear counts copper's toughness too).
      Options were: (a) **keep these first-draft numbers until a playtest** (recommended); (b) a bigger step (1.2 times the quality); (c) quality the same, only the slower wear.
      **Answered by Block (2026-12-23, on a card): (a), keep them until the playtest.**
