# Questions 2000 to 2009: one-pot stews

Raised while building one-pot stews (question 330, picked by Block 2026-12-22 in "Rank missing survival systems vs Vintage Story"; `docs/design/stews.md`, branch `claude/project-thread-hjqnq6`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2000. **Which pots make stews?**
      Options: (a) **fired clay pots only** (recommended: a clay-pot meal as in question 330, makes pottery worth having, and leaves the early bark pot as it is); (b) any pot or tub, bark and hot-stone tubs too; (c) clay pots, only with meal in.
      **Answered by Block (2026-12-22, on a card): (a), fired clay pots only.** Built that way (`any_pot` false).
2001. **How much more food should a stew give than its parts?**
      Options: (a) a flat 10% more energy (recommended: the roadmap's "a little more food value", without rewarding one of everything); (b) 10% more for each kind past the first, up to 30%; (c) no bonus, just the sum.
      **Answered by Block (2026-12-22, on a card): (b), +10% energy for each kind past the first, up to +30%.** Built that way (`kcal_bonus_per_kind`, `kcal_bonus_max`; the bonus is reckoned again on the whole pot when food is added to a stew).
2002. **What does meal or flour do in a stew?**
      Options: (a) **it thickens it** (recommended): the stew takes up the pot's broth and some water into its portions, and a thin stew leaves its broth in the pot; (b) it is just another ingredient.
      **Answered by Block (2026-12-22, on a card): (a), meal or flour thickens it and keeps the broth in.** Built that way.
2003. **How long should stew keep?** Built: like porridge, fresh a day and rotten a day later (`spoil` on the `stew` item).
      A lidded pot left by a warm fire could keep it longer.
      **Answered by Block (2026-12-22, on a card): longer in a lidded pot: fresh a day and rotten a day later as built, but stew left in a lidded pot by a warm fire keeps a few days longer.** Built on branch `claude/project-thread-okjc6g`: stew in a lidded fired clay pot on a fire that still heats it (flames or embers) spoils at `kept_hot_mult` (a quarter) of the usual rate whatever the warmth, so it stays fresh about four days; open, or once the fire is out, it spoils as before.
2004. **Should a stew portion need a bowl to be carried, not just to be eaten?** Built: like porridge, the portions are carried freely and a bowl is needed only to eat (`eat_from_bowl`).
      **Answered by Block (2026-12-22, on a card): yes, each stew portion carried needs a bowl, so stew stays by the pot unless you have bowls.** Built on branch `claude/project-thread-okjc6g`: E ladles one portion into each bowl carried, in the bowl's slot; portions in bowls never stack; eating one leaves the empty bowl in its slot, and stew that rots in its bowl is tipped out.
