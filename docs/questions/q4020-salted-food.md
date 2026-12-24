# Questions 4020 to 4029: salted food that fills more

Raised while building Block's answer to question 2016 (b): salted food gives a small bonus to how filling or healing a meal is, with no salt need (`docs/design/salt.md`).
Questions 4020 to 4022 are answered by Block; question 4023 is a suggestion, built as its recommended option until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4020. **How much more filling should salted food be?**
      Options: (a) **10% more kcal** (recommended: noticeable over a winter of salted stores, small enough not to make salt a must); (b) 5% more, barely felt; (c) 20% more, so salting is worth it for the food alone.
      **Answered (a) by Block (2026-12-24, on a card): 10% more kcal.**
      Built: a portion of a salted stack gives 10% more kcal when eaten (`eat_kcal_bonus` 0.1 in `data/survival.json` spoilage "salting"); dried meat goes from 80 to 88 kcal.

4021. **Should salted food also heal a little?**
      Options: (a) filling only; (b) a salted meal also gives back a little health; (c) both filling and healing, each half as large.
      **Answered (b) by Block (2026-12-24, on a card): a little health too.**
      Built: as well as 10% more kcal, a salted portion gives back `eat_heal` health at once when eaten (its size is question 4023).

4022. **Should cooking or boiling salted meat keep the salt?**
      Options: (a) cooking and boiling drop the salt (as first built); (b) **a salted portion roasted or boiled comes out salted, keeping longer and filling more** (recommended: salt stays in the meat when it is cooked, and most meat is eaten cooked, so the bonus would reach most meals); (c) roasting keeps it, boiling washes it out into the water.
      **Answered (b) by Block (2026-12-24, on a card): salt stays when cooked.**
      Built: a salted portion roasted on a fire, boiled in a pot or tub, or roasted in the clay oven comes out salted (`Salting.carry` in `Spoilage.cook_entry`, `entry_stack` and `Oven._bake`), and keeps longer while it waits on the fire; portions boiled together into a stew give the stew no salt.

4023. **How much health should a salted portion give back?**
      Built: 2 health at once for each salted portion eaten (`eat_heal` 2.0), scaled down like its kcal when the food has started to spoil; the weakest remedy, plantain, gives back 6.
      Options: (a) **2 health a portion** (recommended: "a little", felt over several meals, never a stand-in for remedies); (b) 1 health, barely felt; (c) 5 health, close to a weak remedy.
