# Questions 630 to 639

Raised by fireclay and the crucible (2026-12-18), all answered by Block (2026-12-18). See "Open questions" in `ROADMAP.md` for the rules.

630. **How much fireclay a batch makes:** built as 2 clay and 1 grog kneaded into 2 lumps of fireclay (0.66 kg each), keeping the weight.
     A grog item is a handful (0.12 kg) against a 0.6 kg lump of clay, so by weight the batch is only about a tenth grog, where real fireclay bodies are a quarter to a third.
     Options: (a) keep it, the count ratio is what the player reads; (b) make a grog item a bigger measure (grinding 2 potsherds into 1 heavier grog), so 2 : 1 by count is about right by weight too; (c) make it 2 clay and 3 grog, shown as 2 : 1 by weight in the recipe name.
     Recommended: (b), since it keeps Block's 2 : 1 in the name and makes the mix realistic.
     **Answered by Block (2026-12-18): (b), a grog item becomes a bigger measure** (2 potsherds ground into 1 heavier grog), so 2 clay : 1 grog by count is about a third grog by weight.
     Built on `claude/project-thread-ogicun`: `potsherd` has `grind_takes` 2 and weighs 0.3 kg, a measure of `grog` 0.6 kg, and a lump of fireclay 0.9 kg.
631. **How much a crucible holds:** built as `holds_kg` 0.5 on the item, read by nothing yet (smelting is M9).
     Real Chalcolithic crucibles held a few hundred grams of copper, enough for a flat axe.
     Options: (a) 0.5 kg, about one flat axe a melt; (b) a small (0.3 kg) and a large (1 kg) crucible; (c) decide with M9.
     Recommended: (c).
     **Answered by Block (2026-12-18): a crucible holds at most 2.5 kg of melted copper.**
     General copper tools use about 0.5 kg each (a few larger items more where needed), and smelting yields come in 0.5 kg steps, so the player is never left with an odd, unusable amount of melted copper.
     Built on main (pull request 239): `holds_kg` is 2.5; the smelting and casting numbers are in M9.
632. **Soft-fired crucibles:** a crucible fired cool comes out soft-fired, like any pot, and nothing else happens yet.
     Options: (a) in M9 a soft-fired crucible cracks in the furnace more often; (b) a crucible must be hard-fired before it can be used at all; (c) firing heat doesn't matter for crucibles.
     Recommended: (a).
     **Answered by Block (2026-12-18): (a), a soft-fired crucible works but cracks in the furnace more often** (built with M9 smelting).
633. **Other fireclay pieces before M9:** fireclay makes only the crucible now; the furnace lining and tuyeres come with M9.
     Options: (a) only the crucible until M9; (b) also let fireclay make a fireproof pot that lasts longer over flames; (c) also fireclay bricks for a hearth or kiln (with the updraft kiln suggestion, question 331).
     Recommended: (a).
     **Answered by Block (2026-12-18): (c), also fireclay bricks for a hearth or kiln** (with the updraft kiln suggestion, question 331).
     Block then added (2026-12-18): **a fireclay cooking pot as well** (option (b), a pot that lasts longer over flames).
     Built on `claude/project-thread-ogicun`: the fireclay cooking pot (3 fireclay, coiled) and fireclay bricks (3 fireclay), laid flat as a brick hearth (`BrickHearths`, `FirePots`); the kiln itself comes with question 331.
     Follow-up questions 670 and 671 (answered by Block: keep as built).
