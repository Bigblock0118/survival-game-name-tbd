# Questions 2900 to 2909: the Jimbo debuff

Raised by the first draft of the Jimbo debuff (`docs/roadmap/m6-jimbo-debuff.md`, asked for by Block, 2026-12-23).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2900. **Are the debuff's numbers right?**
      The first draft picked them (data/survival.json "jimbo"): walks and sprints 40% slower, every swing of work takes 50% longer, strikes, throws and shots hurt animals 50% less, food burns 50% faster, and the player feels 5 °C colder.
      Options:
      (a) Keep them (recommended: heavy enough to notice in a minute, and it never stops anyone moving, working or hitting).
      (b) Heavier, for example walking at half speed and work taking twice as long.
      (c) Lighter, for example 20% slower and 25% longer.
      **Answered by Block (2026-12-23): (a), keep the numbers.** Built as the first draft has them.

2901. **Should the switch be saved with the world?**
      The first draft doesn't save it: every world starts with it off, so it can't be left on by mistake.
      Options:
      (a) Not saved, switched on again each session (recommended: it is a joke for a playtest, not part of the game).
      (b) Saved with the world, so it stays on after loading.
      **Answered by Block (2026-12-23): (b), saved with the world.** First draft on branch `claude/project-thread-nctu4t`: "jimbo" in the authority's save (`Jimbo.to_save`, `from_save`); a save from before loads with it off.
2902. **Should a game on your own count the name you use in co-op?**
      A player's name comes from co-op (the name typed when hosting or joining), so in a game on your own that was never hosted the debuff finds no name and does nothing.
      Options:
      (a) Leave it to co-op (recommended: the joke is for playtests with other players).
      (b) Use the co-op name from the Co-op menu in a game on your own too.
      **Answered by Block (2026-12-23): (a), leave it to co-op.** Built as the first draft already does.
