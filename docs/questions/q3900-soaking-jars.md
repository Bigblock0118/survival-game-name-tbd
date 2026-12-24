# Questions 3900 to 3909: the lidded soaking jar

Raised while building Block's answer to question 3534 (b): the first soaking vessel is a lidded clay jar, the kind pickling uses (`docs/design/soaking-jars.md`).
Facts below come from Grok's research note for the vault task T-0006 (2026-12-24, read at main 5e34ffd4), checked against the game; they are research, not decisions.
Block answered all ten on 2026-12-24 (cards).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3900. **Which jar is the soaking jar?**
      Built: a new big wide-mouthed clay jar (about 40 litres), coiled from 12 clay and fired, set down like a tub and closed with the clay pot lid, since the storage jar holds 3 litres of brine or vinegar and a hide takes about 5.
      Options: (a) **a big soaking jar of its own, as built** (recommended: room for hides, and the storage jar keeps its food slots); (b) the storage jar itself, made to hold one small pelt (hare, fox) at a time; (c) both: small pelts in the storage jar, big hides in the soaking jar.
      **Answered by Block (2026-12-24): (a), a big soaking jar of its own, as built.**

3901. **Should tan liquor start weak and grow strong?**
      Built: one liquor, as strong as the bark that went in, that tans any hide put in it.
      Real tanners moved hides from a weak liquor to stronger ones: a fresh hide put straight into a strong one tans on the outside and stays raw inside ("case-hardening"), and rots later.
      Options: (a) **one liquor, as built** (recommended for now: simple, and nothing in the game yet shows a hide's inside); (b) the liquor strengthens over its steeping, and a hide put into fully steeped liquor at the start comes out worse; (c) two jars in turn, a weak one and then a strong one.
      **Answered by Block (2026-12-24): (a), one liquor, as built.**

3902. **Should warmth change tanning?**
      Built: tanning takes the same 4 game days in any weather.
      Bark tanning goes best at about 15 to 25 °C, slows in the cold, stops when frozen, and in hot weather the liquor sours and the hide can rot.
      Options: (a) **speed by the jar's air temperature, the way food spoils (`Spoilage.temp_mult`), and stopped when frozen** (recommended: cellars and seasons matter, with no new meter); (b) as built, the same in any weather; (c) (a), and above about 30 °C the liquor sours and a hide in it is spoiled.
      **Answered by Block (2026-12-24): (b), the same in any weather, as built.**

3903. **When does oak bark peel?**
      Built: oak bark peels from oak trees and logs at any season with a sharp flake or knife, like birch bark.
      Bark peels freely only in spring and early summer, while the sap rises; tanners felled oaks for bark then.
      Options: (a) as built, any season; (b) **easily in spring and early summer, slowly (more swings) the rest of the year** (recommended: seasons give a reason to plan, without locking tanning out); (c) only in spring and early summer.
      **Answered by Block (2026-12-24): (b), easily in spring and early summer, slowly the rest of the year.** Built on branch `claude/project-thread-n1bosn` (pull request 672): out of season a slab takes twice the swings (`SoakingJars.bark_swings`).

3904. **Oak galls too?**
      The roadmap names oak galls beside oak bark for tanning (`docs/roadmap/m4-1-fish-and-small-game.md`); galls are not built.
      Options: (a) **not now** (recommended: bark is enough for a first draft); (b) galls picked from oak twigs in late summer, crushed in the mortar, a stronger tannin than bark (fewer galls for the same liquor).
      **Answered by Block (2026-12-24): (a), not now.**

3905. **Does the liquor wear out?**
      Built: each hide lifted out tanned takes 1 litre of liquor with it; what is left tans as well as before.
      Real liquor gives up its tannin to the hides and grows weak.
      Options: (a) **as built** (recommended for now); (b) each hide tanned uses up a share of the bark, and after about four hides the liquor needs fresh bark; (c) the liquor is spent after one batch.
      **Answered by Block (2026-12-24): (a), as built.**

3906. **Is oak-tanned leather different from brain-tanned?**
      Built: the same leather and furs (a stack marked "oak-tanned", kept apart from brain-tanned), its quality a tenth better, used by every recipe that takes leather.
      Bark leather is firmer and stands water better; brain-tanned leather is soft, and wet it stiffens unless smoked.
      Options: (a) **as built, the same leather with better quality** (recommended: no recipe changes); (b) oak-tanned leather sheds rain better on clothing and lasts longer on tools and belts; (c) its own item, needed for harder uses (soles, sheaths, buckets).
      **Answered by Block (2026-12-24): (a), the same leather with better quality, as built.**

3907. **Should the lid matter for limewater too?**
      Built: limewater in the jar works as in a tub, lid on or off.
      Limewater left open to the air turns chalky and weak; a hide left in it too long, worst in warm weather, goes soft and its grain is spoiled.
      Options: (a) **as built** (recommended for now); (b) open limewater weakens day by day and a lid keeps it, so the jar is the better lime vessel; (c) (b), and a hide left more than about twice the soak goes soft (quality lost).
      **Answered by Block (2026-12-24): (a), lid on or off, as built.**

3908. **Stronger brine for long keeping?**
      Built (question 2012): spring brine poured into a lidded storage jar salts meat and fish in 48 game hours.
      Spring brine is about 8 % salt, a short cure; brine saturated with salt (about 26 %, boiled down from spring brine, or with salt stirred in) keeps meat and fish for months, with a stone to hold the pieces under.
      Options: (a) **as built** (recommended for now); (b) salt stirred into brine strengthens it, and salted food kept under strong brine in a lidded jar keeps far longer; (c) (b), and a piece not weighted under goes off.
      **Answered by Block (2026-12-24): (a), as built.**

3909. **One soaking system for every liquid?**
      Built: tanning is its own helper (`SoakingJars`) beside brining (`BrineJars`, storage jar) and lime (`Liming`, any tub or trough); Grok's note suggests one jar-soaking mechanic for all three.
      Options: (a) **keep them apart for now** (recommended: each works, and merging them touches built brine and lime saves); (b) one shared soaking list on the soaking jar for hides, food and liquids, with brine and lime moved onto it.
      **Answered by Block (2026-12-24): (a), keep them apart for now.**
