# Release guardrails

Asked for by Block (2026-12-28, from an audit Block shared): safety nets to have before a public demo or Early Access.

- **Testing tools off by default:** first draft on main (pull request 1169).
  A world switch "Allow debug / cheats"; off, F6, Shift+T, V and the Calm Seas prank do nothing and the host puts back a joined player who flies (`docs/design/cheats.md`).
- **The solo world is saved before joining a host:** first draft on main (pull request 1169).
- **Older saves carried forward:** the upgrade chain is on main with no steps yet (pull request 1169; `docs/design/save-versions.md`).
  Nothing is promised yet, so an older save is still refused.
  It is switched on from the first public demo: the coordinator's pick (2026-12-28), not yet Block's (question 116901).
- **Not in this part:** Steam networking and invites are planned apart.
