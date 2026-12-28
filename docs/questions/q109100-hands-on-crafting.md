# Questions 109101 to 109199

Raised by the hands-on crafting plan (asked for by Block, 2026-12-28; pull request 1091, `docs/roadmap/hands-on-crafting.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

109101. **How should working a piece by hand feel?**
      Today 429 of 481 recipes are worked by holding one button until a count runs out.
      Options: (a) **aim at the place that needs work and sweep over it**: the piece shows its spots, each kind of work has its own thing to get right, and each spot changes as it is worked, in the same time as now; (b) **move the mouse as the hand moves**, back and forth to grind or saw and round to stir or wind, the most physical but tiring over a long session and awkward on a controller; (c) **aim as in (a), and time each stroke**, a well-timed one counting for more.
      Recommended: (a): it fits knapping and the new forging, works the same on a mouse and a controller, and takes no longer than today.
      **Answered by Block (2026-12-28, on a card): (a), "Aim and sweep over the piece": the piece shows where it needs work, you sweep over those places, and each one changes as you go, in the same time as now.**

109102. **What should happen when you make the same thing many times?**
      Options: (a) **practice makes each stroke do more**: as the skill grows a stroke covers two or three spots, so the tenth stake is quick but still made by hand; (b) every one is worked in full, always; (c) **once you have made one well, holding the button does the rest** at a plain, middling quality, and working it by hand gives better.
      Recommended: (a).
      **Answered by Block (2026-12-28, on a card): (a), "Practice makes strokes do more": as the skill grows one stroke covers two or three places, so the tenth stake is quick but still made by hand.**

109103. **What should happen when you work a piece badly?**
      Knapping and carving outlines can already be ruined, and stay as they are.
      Options: (a) **it only lowers the quality**: a skipped wrap or a scraped-thin patch makes a worse item, never a lost one; (b) it lowers the quality, and enough mistakes ruin the piece and lose the material.
      Recommended: (a), like the new forging, where no wrong blow ruins a piece for good.
      **Answered by Block (2026-12-28, on a card): (a), "It only lowers the quality": a skipped wrap or a hide scraped thin gives a worse item, never a lost one; knapping can still break, as now.**

109104. **How should big things such as racks, boats and mills be made?**
      Today they are made from one item on the ground by holding the button, and come out finished to carry and place.
      Options: (a) **put up part by part where they will stand**: each pole, board and lashing goes where its outline shows, and several players can work on one; (b) made on the ground as now, with the new hand moves, then carried and placed.
      Recommended: (a) for things too big to carry in the hands, (b) for the rest.
      **Answered by Block (2026-12-28, on a card): (a), "Put up part by part on the spot": each pole, board and lashing goes where its outline shows, and friends can help; small things are still made on the ground.**

109105. **At what skill should one stroke cover more places?**
      Built: two places from skill 20 and three from 55 (`pace` in `data/hand_moves.json`), so the first evening is worked in full and a settled player is about three times as quick.
      **As built until a playtest (Block's rule, 2026-12-24).**

109106. **How much quality should a loose place cost?**
      Built: 2% each, less with skill as other mistakes, and never more than 15% in all (`rough_loss`, `rough_floor`), so one slip is hardly felt and careless work shows.
      **As built until a playtest (Block's rule, 2026-12-24).**

109107. **How near a mark should the aim have to pass?**
      Built: about two thirds of the way to the next mark, held between 3 and 12 cm (`HandMoveModels.snap`), so a quick sweep on a mouse or a pad catches every place.
      **As built until a playtest (Block's rule, 2026-12-24).**
