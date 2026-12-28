# Questions 101700 to 101701: sawdust from sawing

Raised by pull request 1017 (Block, question 3531 (a): sawdust as tinder).
See "Open questions" in `ROADMAP.md` for the rules.

101701. **How much sawdust does sawing give, and how dry does it burn?**
        Built: `sawdust` (`data/items/sawdust.json`, weight 0.03 kg, stack 64, `cure_speed` 4.0) is produced as a by-product (`also: {"sawdust": 1}`) when sawing raw timber (`billet`) by hand (`saw_planks`) or at the saw mill (`saws_into`), inheriting the timber's wood and condition.
        In `data/fire.json`, `sawdust_dryness_mult` is 0.8 so seasoned sawdust catches slightly weaker than a tinder bundle of the same wood dryness.
        **As built until a playtest (Block's rule, 2026-12-24).**
