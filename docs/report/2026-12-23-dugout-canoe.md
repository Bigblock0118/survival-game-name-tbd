# 2026-12-23: dugout canoes, first draft

Built from Block's answer to question 3531 (a dugout canoe is paddled in deep water, carrying one player and a small load).
Design: `docs/design/canoes.md`; open questions 3560 to 3566 (`docs/questions/q3560-canoes.md`).

- A log longer than 3 m and up to 5 m, at least 50 cm across, is hollowed into a dugout canoe where it lies, with an adze or by charring and scraping (`Hollowing`); shorter logs still make troughs.
- The canoe is placed storage with six slots (the load) and a hauler: Hitch up drags it to the water, where it floats.
- "Get in" in its panel seats you; W and S paddle, A and D turn, Space gets out onto the bank (`Canoes`, `Player._step_boat`).
- A paddle, carved from raw timber, paddles at full speed; bare hands at about a third.
- The canoe follows its rider and heading on the host and in co-op (`request_board`, `request_steer`); others see the rider sitting.
- Art: a voxel hull built from the log (`CanoeMeshes`), icons for the canoe and paddle and the paddle's voxel model (`tools/items/canoe_art.py`; preview `canoe_icons_v1.png` shown to Block).
- No save version change: the canoe is an ordinary storage entity, and the seat keys ("boat", "rider") are new keys that older saves simply don't have.
- Tests: `tests/smoke_canoes.gd` (hollowing and refusals, floating, getting in, paddling with and without a paddle, turning, grounding at a bank, following, steering, getting out, a respawn leaving it behind, the hull model, co-op forwarding); `smoke_woodwork_answers` now checks a 6 m log is refused (4.5 m logs make canoes).
