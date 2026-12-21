# Pens worked out once per curing pass (2026-12-21)

The first of the efficiency audit's quick fixes (Block chose them, question 1600; audit report `docs/report/2026-12-21-efficiency-audit.md`).
Branch `claude/pen-once-per-pass`.

- `Husbandry.step` (hourly, from the curing pass) flood-filled the pen again for every kept animal: about 17 ms a fill, and every animal of a pen paid it in the same frame.
- Now `Gathering.cure_cell` opens a pen memo for the cell (`Husbandry.pen_pass_begin` / `pen_pass_end`): the first animal fills the pen, and the others standing on any of its cells get the same answer; a block edit during the pass starts the memo again.
  Outside a curing pass (letting an animal out, herding) every call fills the pen as before.
- A pen also keeps its cells as a set (`inside`), so breeding and herding look an animal's cell up instead of searching the list.
- Measured (4-core cloud CPU, headless): one curing step of 10 kept goats on one 401-cell stretch, 114 ms before, 13 ms after.
- Same outcome: the pen an animal reads is the one a fill of its own would give, unless something in the same cell's step changes a vessel's water in the pen (water is read once per cell's step).
- Checks: `tests/smoke_pen_pass.gd` (shared fill in a pass, same answer as a fill of its own, a block edit seen, kept goats stepped through the real curing pass, no memo left behind).
