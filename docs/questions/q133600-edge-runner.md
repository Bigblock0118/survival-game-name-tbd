# Questions 133601 to 133699

Raised by automation step 3's fourth slice, the edge runner mill (Block, questions 100807, 101910 and 101911; pull request 1336, `docs/roadmap/automation.md`, `docs/design/edge-runner.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

133601. **How much power the edge runner takes:** `min_w` and `max_w` in `data/survival.json` `machines.edge_runner`.
      Built at 40 W to turn at all and up to 600 W, so a walked treadwheel turns it slowly and it stays well inside a wooden run's 3 kW (question 133403).
      **As built until a playtest (Block's rule, 2026-12-24).**
133602. **How much work crushing and mixing take:** `kj_per_kg` in `machines.edge_runner`.
      Built at 40 kJ a kilogram, so an oak bark (0.3 kg) takes 12 kJ, about two minutes of game time at 100 W, and two lumps of clay for fireclay take their weight's worth too.
      **As built until a playtest (Block's rule, 2026-12-24).**
133603. **How much faster crushed bark steeps:** `crushed_share` in `data/survival.json` `soaking_jars`.
      Built at 0.25: a jar stirred with crushed bark is ready in a quarter of `steep_h`, the same number of pieces as whole bark (Block chose that it steeps "in a fraction of the time", 2026-12-28).
      **As built until a playtest (Block's rule, 2026-12-24).**
133604. **How much oil it presses and how hard:** `oil_share` and `press_kj` in `machines.edge_runner`.
      Built at 1.3 times the screw press's litres for the same seed (the heavy stone squeezes more out) and 6 kJ a pressing of three flax seeds.
      **As built until a playtest (Block's rule, 2026-12-24).**
133605. **How much it holds:** `hopper`, `grog_slot` and `pan_l` in `machines.edge_runner`.
      Built at 64 on the bed, 32 grog in its own side, and a 2 litre catch pot (a clay pot's worth) before it stops pressing.
      **As built until a playtest (Block's rule, 2026-12-24).**
133606. **How much work putting it up takes:** the marks of its group in `data/hand_moves/machines.json`.
      Built at 43 marks over 5 stages (runner stone, frame, bed, spindle and shaft, hopper and catch pot), between the grindstone and the stamp mill.
      **As built until a playtest (Block's rule, 2026-12-24).**
