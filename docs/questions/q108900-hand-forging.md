# Forging by hand: numbers (questions 108901 to 108904)

From pull request 1089 (Block, 2026-12-28: "Real smithing moves"; `docs/design/forge.md`).
All are numbers in `data/smithing.json` and `data/survival.json`.

108901. **How many blows a move takes?**
        Built: two blows on the same place with a metal hammer or a chisel, one fewer on an iron anvil and one fewer with smith's tongs carried, never below one; six a move for the iron anvil's big block.
        Why: a move should be felt as work, but an axe head should still be done in about a minute.
        **As built until a playtest (Block's rule, 2026-12-24).**

108902. **How fast metal heats in the coals?**
        Built: it comes most of the way to the fire's heat in about 7 seconds of play (`fire_tau_h` 0.06).
        Why: a bar is ready in about 10 seconds of cranking, so an axe head made alone takes four heats and a little over a minute.
        **As built until a playtest (Block's rule, 2026-12-24).**

108903. **How long a hand-cranked blast lasts?**
        Built: about 20 seconds after the last turn of the crank (`hand_keep_h` 0.17; it was about 2).
        Why: Block asked that one player can heat iron by hand (2026-12-28); that is time to lift it, lay it on the anvil and strike it.
        **As built until a playtest (Block's rule, 2026-12-24).**

108904. **How cold is too cold?**
        Built: copper and bronze move from 500 °C; iron from 850 °C without harm, down to 600 °C with a flaw a blow, and not at all below that.
        Why: iron's 850 °C is question 99811's number; under 600 °C a blow would only have added flaws.
        **As built until a playtest (Block's rule, 2026-12-24).**
