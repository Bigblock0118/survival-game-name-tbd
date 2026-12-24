# Questions 4020 to 4029: salted food that fills more

Raised while building Block's answer to question 2016 (b): salted food gives a small bonus to how filling or healing a meal is, with no salt need (`docs/design/salt.md`).
These are suggestions, not decisions: each is built as its recommended option until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4020. **How much more filling should salted food be?**
      Built: a portion of a salted stack gives 10% more kcal when eaten (`eat_kcal_bonus` 0.1 in `data/survival.json` spoilage "salting"); dried meat goes from 80 to 88 kcal.
      Options: (a) **10% more kcal** (recommended: noticeable over a winter of salted stores, small enough not to make salt a must); (b) 5% more, barely felt; (c) 20% more, so salting is worth it for the food alone.

4021. **Should salted food also heal a little?**
      Built: filling only; health comes back as it does now.
      Options: (a) **filling only** (recommended: one clear effect, shown as kcal everywhere food values show); (b) a salted meal also gives back a little health, like a weak remedy; (c) both filling and healing, each half as large.

4022. **Should cooking or boiling salted meat keep the salt?**
      Built: no, as before: roasting or boiling a salted portion makes fresh cooked food without the salt, so the bonus counts for salted meat and fish eaten raw, dried or smoked.
      Options: (a) cooking and boiling drop the salt (as built); (b) **a salted portion roasted or boiled comes out salted, keeping longer and filling more** (recommended: salt stays in the meat when it is cooked, and most meat is eaten cooked, so the bonus would reach most meals); (c) roasting keeps it, boiling washes it out into the water.
