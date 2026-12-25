# Controller support, stage 1 (2026-12-24)

Asked for by Block, 2026-12-24; pull request 834, branch `claude/project-thread-wk7ovd`.

- New `PadInput` (`scripts/core/pad_input.gd`) and its layout `data/controls.json`: a gamepad plays the game through the keys and mouse buttons the game already reads (design: `docs/design/controller.md`).
- The player and the spectator take the left stick as analog walking (one line each).
- The start screen and `main` add the node (`PadInput.ensure`).
- New smoke step `smoke_pad_input`.
- Stage 2 on the same branch: `PadPrompts` (`scripts/ui/pad_prompts.gd`) and the button pictures in `assets/ui/pad/` (drawn by `tools/ui/pad_glyphs.py`, preview approved by Block): the target box, hints, tips, messages and the guide show the pad's buttons while it is in use (small edits in `hud.gd` and `guide_panel.gd`).
- No save version change.
- Not tried on a real controller yet: CI and the container have no pad, so the checks feed the pad's state in by hand.
- Questions 83400 to 83402 answered by Block: layout kept, prompts follow the pad (stage 2), sprint and sneak toggle (built here).
