# Questions 109801 to 109899

Raised by how machines join the drive (Block, 2026-12-28, on the forge test: "none of the mechanical stuff seems to attach together"; pull request 1098, `docs/roadmap/automation.md`, `docs/design/mechanical-power.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

109801. **How much a side belt loses:** a machine right beside a shaft lying the same way takes power through a short belt that loses `belt.side_loss` of what passes (`data/survival.json`, `power.belt`).
      Built at 5%, the same as a rope belt between two pulleys (`belt.loss`): the short belt is a rope or strap like the long one, and it comes with no item.
      **As built until a playtest (Block's rule, 2026-12-24).**
