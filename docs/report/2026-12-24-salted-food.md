# Salted food fills more (2026-12-24)

Built to Block's answer to question 2016 (b): salted food gives a small bonus to how filling or healing a meal is, with no salt need.

- A portion of a salted stack gives `eat_kcal_bonus` (0.1, 10%) more kcal when eaten (`Salting.eat_bonus`, `Salting.meal`, used by `PlayerSurvival.eat`).
- The eat message, the right-click line, the held item's line and the inventory details show the salted kcal.
- Cheese is left out, and cooking still makes fresh food without the salt.
- The size, healing and cooking are open as questions 4020 to 4022 (`docs/questions/q4020-salted-food.md`).
- No save version change: the `salted` mark was already saved.
- Tests: new smoke step `smoke_salted_food` (in `tests/smoke_salt.gd`).
