# Progression hints and goals (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Progression hints (M6, asked for by Block, first draft): `ProgressHints` (`scripts/ui/progress_hints.gd`) shows one observation in the tips box at the top right of the screen, under the minimap when it shows (`HUD.set_hint`; moved off the crosshair by Block, 2026-12-18) for the next early step after the furthest reached (sticks → digging stick → hammerstone → chert → flakes → tinder → raw timber → fire drill → fire → shelter in parts: poles and withies, wattle, rafter or beam, thatch, then the copper age (Block, 2026-12-18): a fired pot → copper found → charcoal → crucible → mould → a casting, each done by carrying anything that step or a later one makes), plus held-item hints (Shift+RMB lays clay or limestone rubble to craft).
  It reads only the local player's state (no `request_*`).
  The first-day help tips (`main._start_tips`, Options → Gameplay "Tips at the start") also go to that box (`HUD.tip`, fading like messages); the crosshair box keeps only what you aim at and its actions.
  H hides a hint (kept in `user://settings.cfg`); Options → Gameplay "Next-step hints" (`GameSettings` "gameplay/hints") turns them off.
  Keep hint facts true to world generation and data (the smoke test checks hammerstones and chert).
  The craft panel shows a "Leads to" line under each recipe (`GuideBook.leads_to`, from recipe inputs, parts, tool actions, `places_shape` and `roof_cover`, then uses out in the world from `WorldUses`, such as crushed ore washed into malachite grains; first-day guide recipes first).
  Tab shows "Current goals" under Surroundings (`ProgressGoals`, fed the same facts each frame from `main`; stone tool, hafted tool, fire, a fire kept through the night, enclosed shelter, then fire a clay pot, find copper, make charcoal, cast a copper tool; session-sticky, folded with its header).
