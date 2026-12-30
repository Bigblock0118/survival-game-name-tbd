# Questions 135201 to 135299

Raised by automation slice 6, the fulling mill (Block, questions 100807, 101906 and 101913, and the card of 2026-12-30: "Build it, water only"; pull request 1352, `docs/roadmap/automation.md`, `docs/design/fulling-mill.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

135201. **How much power the fulling mill takes:** `min_w` and `max_w` in `data/survival.json` `machines.fulling`.
      Built at 60 W to lift the stocks at all and up to 500 W, so a walked treadwheel works it slowly and it stays inside a wooden run.
      **As built until a playtest (Block's rule, 2026-12-24).**
135202. **How much work a batch takes:** `batch_kj` in `machines.fulling`.
      Built at 40 kJ for four lengths of cloth, about four and a half minutes of game time at 150 W.
      **As built until a playtest (Block's rule, 2026-12-24).**
135203. **How much the cloth shrinks and gains:** `takes`, `makes` and `q_mult` in `machines.fulling`.
      Built at four woven cloth into three fulled cloth, quality times 1.05.
      **As built until a playtest (Block's rule, 2026-12-24).**
135204. **How much water it holds and uses:** `trough_l`, `splash_l` and `below_m` in `machines.fulling`.
      Built at a 12 litre trough, 2 litres splashed out a batch, and water beside it feeding it when its surface is no more than 1.5 m under the mill's foot.
      **As built until a playtest (Block's rule, 2026-12-24).**
135205. **How warm the fulled clothes are:** `clothing` of `fulled_coat`, `fulled_hood` and `fulled_mittens` in `data/items/fulling.json`.
      Built at warmth 5, 1.4 and 1.3 (a wool cloak gives about 3.4, a fur cloak 6), keeping 80%, 80% and 75% of it when wet; the coat sheds half the rain and the hood a third.
      **As built until a playtest (Block's rule, 2026-12-24).**
135206. **How much work putting it up takes:** the marks of its group in `data/hand_moves/machines.json`.
      Built at 29 marks over 5 stages (posts and beam, trough, stocks, shaft, spout), a little fewer than the edge runner.
      **As built until a playtest (Block's rule, 2026-12-24).**
