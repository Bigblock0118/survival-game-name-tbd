# Salted food fills more (2026-12-24)

Built to Block's answer to question 2016 (b): salted food gives a small bonus to how filling or healing a meal is, with no salt need, and to his answers to questions 4020 (a), 4021 (b), 4022 (b) and 4023 (a).

- A portion of a salted stack gives `eat_kcal_bonus` (0.1, 10%) more kcal when eaten (`Salting.eat_bonus`, `Salting.meal`, used by `PlayerSurvival.eat`), and gives back `eat_heal` (2) health at once (`Salting.eat_heal`; Block, question 4023 (a)).
- The eat message, the right-click line, the held item's line and the inventory details show the salted kcal and health.
- Roasting on a fire, boiling in a pot or tub and roasting in the clay oven keep the salt (`Salting.carry`); a stew gets none.
- Cheese is left out.
- No save version change: the `salted` mark was already saved, and cook entries are saved as dictionaries, so the new key rides along.
- Tests: new smoke step `smoke_salted_food` (in `tests/smoke_salt.gd`).
