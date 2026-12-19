# Sticks as fuel once a fire is going (2026-12-19)

Built from Block's answer to question 761 (decided by Block, 2026-12-19): thick dry sticks count as fuel once a fire is going.

- `data/fire.json` `fuel_once_going` lists the kindling items that burn as fuel on a going fire (now `stick`).
- `Fires._catch`: a dry stick put on kindling that has burned `catch_minutes`, or on a fire already on fuel, catches as fuel (`Fires.going`, `Fires.stick_fuel`), so a fire fed only sticks moves to the fuel stage and full heat.
  Sticks on tinder or on new kindling still burn as kindling, and damp (punky or green) sticks never count as fuel.
- The fire guide page ("What you need" and "3. Build it up") and the raw timber hint say dry sticks keep a going fire alive but burn out in minutes.
- Tests: `tests/smoke_first_day.gd` `_sticks_as_fuel` (a stick on new kindling is kindling, one on going kindling moves the fire to fuel at `catch_minutes`, a punky one stays kindling, one on a fuel fire keeps it on fuel).
- `docs/roadmap/m6-early-game-easing.md` and `docs/questions/q760-early-game-easing.md` mark question 761 built.
