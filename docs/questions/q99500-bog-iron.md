# Questions 99501 and on: bog iron (pull request 995)

Plan: `docs/roadmap/iron-ore-and-slate.md` ("Bog iron").

99501. **How much bog iron, and how heavy?**
       As built: a patch noise over the fen's bare peat hollows (`Fens.IRON_FROM` -0.05, changed to 0.2 by question 102302) puts bog iron under about half of them (326 of 591 hollow columns in the test world's nearest fen), one block thick under three blocks of peat (`Fens.IRON_SOIL` 4).
       The block's toughness is 1.6 (peat 1.1, gravel 1.5), the item weighs 0.5 kg (limonite 0.6, hematite 0.8), and a metal finder senses it 0.8 m away (limonite 1.0).
       In the bloomery a piece gives 0.07 kg of iron raw and 0.12 kg roasted (limonite 0.08 and 0.14); roasted bog iron weighs 0.4 kg.
       Why: bog ore is patchy where iron-rich water seeps, crusty but dug with a spade, and leaner and lighter than ore from the rock.
       **As built until a playtest (Block's rule, 2026-12-24).**
