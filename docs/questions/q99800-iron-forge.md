# Questions 99801 to 99899

Raised by the iron forge, anvils and blowers, Iron Age step 2 (asked for by Block, 2026-12-27; pull request 998, `docs/roadmap/iron-forge.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

99801. **How should the smith's forge hearth be built?**
      Options: (a) **a low clay-walled charcoal hearth built round a fire pit**, a fired tuyere at its side for the blower, kept between uses and mended with clay like the bloomery; (b) **a waist-high hearth of stone or fired brick with a chimney hood**, more to build and worked standing, the look of a later smithy; (c) **any fire pit with a tuyere laid in and a blower beside it** works as a forge, with nothing new to build.
      Recommended: (a): early Iron Age smiths worked low clay hearths blown through a tuyere, and it reuses the bloomery's clay building.
      **Answered by Block (2026-12-27, on a card): (b), a raised stone hearth with a hood ("Raised stone hearth with hood"): waist-high, of stone or fired brick, with a chimney hood, worked standing.**

99802. **Should iron need a blown forge's heat to be worked?**
      A wood fire stops near 900 °C, and iron is worked at a yellow to white heat, about 1100 to 1300 °C, which takes charcoal and forced air.
      Options: (a) **iron's hot stages work only beside a forge hearth with a blower going**, while copper and bronze still forge beside a plain fire as now; (b) iron still forges beside a plain fire, and a blown forge takes fewer heats and gives better quality; (c) keep it as built in pull request 987, iron forging beside any fire.
      Recommended: (a).
      **Answered by Block (2026-12-27, on a card): (a), iron needs a blown forge ("Iron needs a blown forge"): iron's hot stages work only beside a forge hearth with a blower going; copper and bronze still forge beside a plain fire.**

99803. **What should an anvil be?**
      Now the "anvil stone" is the stone ground under the workpiece.
      Options: (a) **a dressed stone anvil you place and forge on instead of bare stone ground, then an iron anvil on a stump forged from many bars**, taking fewer blows and giving better quality; (b) forging stays on bare stone ground, and an iron anvil is added later that forges faster and better; (c) like (a), but iron tools with eyes or punched holes need the iron anvil, and the stone anvil does bars and simple pieces.
      Recommended: (a): a placed anvil makes the smithy a place to build, and the iron anvil is a goal that doesn't block the first iron tools.
      **Answered by Block (2026-12-27, on a card): (a), a placed stone anvil, then an iron anvil ("Stone anvil, then iron anvil"): forging is done on a dressed stone anvil instead of bare stone ground, and later an iron anvil on a stump, forged from many bars, takes fewer blows and gives better quality.**

99804. **Should a hot piece keep a heat that drops while it is hammered?**
      Options: (a) **the piece has a heat that drops as it is hammered, shown by its glow; hammering it too cold adds flaws and too hot burns it, so it goes back in the fire**; (b) keep the fixed heat-then-hammer stages as built; (c) the glow and reheats are there, but hammering it cold only slows the work.
      Recommended: (a): reading the glow and reheating in time is the heart of smithing, and the game already shows heat by colour (`FireHeat`).
      **Answered by Block (2026-12-27, on a card): (a), the piece cools and is reheated by its glow ("Piece cools; reheat by glow"): its heat drops as it is hammered, shown by its glow; hammering it too cold adds flaws and too hot burns it.**

99805. **Which blowers come with this step?**
      Block, question 3970 (a): the hand-cranked wooden fan comes with iron, then belt-driven.
      Options: (a) **the hand-cranked fan with iron bearings now (hold E to crank, a steady blast hotter than pot bellows), and driving it by a mill belt in a later step**; (b) both the hand-cranked fan and its mill belt drive now; (c) no fan yet, pot bellows blow the forge for now.
      Recommended: (a): it keeps this step a manageable size.
      **Answered by Block (2026-12-27, on a card): (b), the cranked fan and its belt drive both in this step ("Cranked fan and belt drive"): the fan is cranked by hand or belted to a mill shaft so no one has to crank.**

99806. **How much should this step cover?**
      Block, question 98705 (c): steeled edges come in a later step.
      Options: (a) **the hearth, anvils, the fan and iron's working heat, with forge welding, steeled edges, quenching and tempering in the next steps**; (b) also forge welding now (joining pieces at a white heat for bigger stock such as an iron pot, chain or long bars); (c) also steeled edges, quenching and tempering now.
      Recommended: (a): smaller steps reach a playtest sooner, and welding and steel build on the forge's heat once it works.
      **Answered by Block (2026-12-27, on a card): (a) ("Forge, anvil, fan; welding next"): this step is the hearth, anvils, the fan and iron's working heat; forge welding, steeled edges, quenching and tempering come in the next steps.**

99807. **Should the mill's trip hammer also beat and draw iron?**
      Options: (a) **yes: it beats blooms and draws iron bars and sheet, but only for a piece brought hot from a forge hearth next to it**; (b) not yet: iron is worked by hand only, and the trip hammer keeps doing copper and bronze.
      Recommended: (a): it joins the forge to the mill power already built.
      **Answered by Block (2026-12-27, on a card): (a), yes ("Yes, hot from a forge beside it"): the trip hammer beats blooms and draws iron bars and sheet, only for a piece brought hot from a forge hearth next to it.**

99808. **How many blocks build the forge?**
      Built: three courses of one stone or brick block each, then a hood of two more of the same kind (`data/metal.json` "forge" `courses`, `hood_blocks`), and a fired tuyere.
      Five blocks is about a day's quarrying or a kiln load of bricks, a real step past the bloomery's clay without being a wall's worth.
      **As built until a playtest (Block's rule, 2026-12-24).**

99809. **How close must the anvil and the trip hammer be to the forge?**
      Built: within 2.2 m of the forge's pit (`work_m`, `trip_m`), so the anvil and the trip hammer stand right beside it, as a smith carries the hot piece one step.
      **As built until a playtest (Block's rule, 2026-12-24).**

99810. **How fast does iron heat and cool on the anvil?**
      Built: each turn in the forge brings the piece 45% of the way to the forge's heat (`share`), each hammer blow takes 40 °C off (`blow_c`), and it cools toward the air with a half-hour time constant (`cool_tau_h`), so a heat gives about seven to nine good blows before it dulls below a working heat.
      **As built until a playtest (Block's rule, 2026-12-24).**

99811. **At what heats does iron crack or burn, and what does it cost?**
      Built: a blow below 850 °C (`work_c`, a cherry red) adds a flaw and a turn that leaves it over 1350 °C (`burn_c`, sparkling white) burns it; each flaw costs 2 quality points and each burn 4 (`flaw_q`, `burn_q`), the piece never below 1.
      A blown charcoal forge reaches 1370 °C, so a piece left in for many turns burns.
      **As built until a playtest (Block's rule, 2026-12-24).**

99812. **How much do the iron anvil and the fans help?**
      Built: on the iron anvil each blow counts one more hit (`iron_anvil_blows`), and its surface quality is 1.1 against the stone anvil's 1.0.
      The wooden fan keeps a fire blasting 0.32 h ahead belted to a mill (15 to 200 W) and 0.02 h a crank by hand, as hot as pot bellows (100 °C over the plain blast); the iron fan blows 80 °C hotter again (`iron_c`).
      **As built until a playtest (Block's rule, 2026-12-24).**
