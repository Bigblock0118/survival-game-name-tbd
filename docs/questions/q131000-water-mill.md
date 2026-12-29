# Questions 131001 to 131099

Raised by automation step 3's second slice, the big water mill (Block's bronze landmark, 2026-12-28; pull request 1310, `docs/roadmap/automation.md`, `docs/design/water-mill.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

131001. **How far out the overshot wheel stands from the spill:** `reach_blocks` in `data/survival.json` `mills.overshot`.
      Built at exactly 3 blocks, in line with the spill, so the flume that goes up with the wheel piece by piece always has the same length; the first draft took 3 to 8 blocks and drew one more flume length for each.
      **As built until a playtest (Block's rule, 2026-12-24).**
131002. **How much of the pool's stream the flume takes:** `share` in `mills.overshot`.
      Built at 0.9, so a stream of 0.1 m³ a second over the dam gives the 4 m wheel about 2.3 kW at `overshot_eff` 0.65.
      **As built until a playtest (Block's rule, 2026-12-24).**
131003. **How much the powered winch lifts:** `lift_kg` and `hook_kg` in `data/survival.json` `winch`.
      Built at 400 kg with the 10 kg hook and sling counted, four times what a person hauls on the hoist's rope.
      **As built until a playtest (Block's rule, 2026-12-24).**
131004. **How fast the powered winch winds and lets down:** `up_mps` and `down_mps` in `winch`.
      Built at up to 0.5 m a second up (less when the drive is short of power) and 0.6 m a second down on its brake.
      **As built until a playtest (Block's rule, 2026-12-24).**
131005. **How much power the powered winch takes:** `min_w`, `max_w` and `eff` in `winch`.
      Built at 30 W to turn at all, up to 1.5 kW, with 0.8 of it reaching the rope, so a full 400 kg load climbs at about 0.3 m a second on a full wheel.
      **As built until a playtest (Block's rule, 2026-12-24).**
131006. **How much work putting them up takes:** the marks in `data/hand_moves/water_mill.json`.
      Built at 36 marks over 5 stages for the overshot wheel (bands, axle and lay shaft, rims and spokes, flume, wheelhouse), against the waterwheel mill's 21, since it is the bronze age's big build, and 17 marks over 4 stages for the winch.
      **As built until a playtest (Block's rule, 2026-12-24).**
