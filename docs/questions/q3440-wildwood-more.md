# Questions 3440 to 3449: the rest of the wildwood (ash, maple, hornbeam, fruit trees, aurochs)

Nothing here waits on an answer; issue #1230 is closed.

Raised by the wildwood's second part (`docs/roadmap/wildwood.md`), which Kyle asked for on 2026-12-23.
That it is built is Kyle's direction; how each part works below is this branch's suggestion, built so it can be seen and played, and none of it is decided.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3440. **How should the wildwood's trees be mixed, and where do the fruit trees stand?** Answered by Kyle, 2026-12-28 ("add dif wood forest like oak and the others"): (c), each kind in stands of its own, over the whole world (`docs/design/woodlands.md`); in the wildwood that is beech woods and linden woods, with hornbeam, ash, maple and the fruit trees as they were.
      As built: of the wildwood's own trees 46% are beech, 24% linden, 10% hornbeam (a smaller tree under the others), 8% ash, 6% maple and 6% oak; crab apple and wild cherry are three trees in ten where the wildwood thins out at its edge and round its glades, and none stand in the deep wood.
      Options:
      (a) As built (recommended: beech and linden still make the wood, the others are met often enough to be worth looking for, and fruit is a reason to walk the edges).
      (b) An even mix, so every kind is common.
      (c) Each kind in its own stands (an ash wood by the water, hornbeam thickets), which needs a noise layer of its own.
3441. **What can crab apples and wild cherries be used for?** Answered by Block, 2026-12-24: (b) build those uses now: drying on the rack, the berry press (juice, then wine) and stewing (first draft on main, pull request 721; follow-ups are questions 4100 to 4102).
      As built both lie under their tree in season (cherries in early and mid summer, crab apples in autumn) and are eaten raw; crab apples keep for weeks, cherries for a day or two.
      Fruit trees are also question 1462 (more fruits) and question 330.
      Options:
      (a) Raw only for now; drying on the rack, the berry press (juice, then wine) and stewing in a follow-up that fits them into the berry systems (recommended).
      (b) Build those uses in this branch.
      (c) Picked from the tree's branches instead of from the ground, which needs a way to pick from a tree.
3442. **How dangerous should an aurochs be?**
      As built it grazes by day in herds of 2 to 4, has four times a red deer's health, and turns on anyone who hurts it or comes within 6 m, like the boar but hitting more than twice as hard; it leaves off after four hits taken or when badly hurt.
      Options:
      (a) As built (recommended: the wildwood's big prize should be a hunt to plan, with pits, drives or several hunters).
      (b) Wary like deer, running unless cornered.
      (c) Bulls charge and cows run, which needs the two told apart.
      **Answered by Block (2026-12-24, on a card): (a), as built: it fights back.** As built.
3443. **What does an aurochs give beyond meat and hide?**
      As built: three times a red deer's meat, an aurochs hide (scraped, dehaired, rawhide and leather like a deer's, in bigger amounts), bones, sinew, fat.
      Options:
      (a) Add its horns as an item with a use, such as a drinking horn or a horn for carrying embers (recommended, in a follow-up).
      (b) Leave it as built.
      **Answered by Block (2026-12-24, on a card): (a), add the horns as an item with a use, in a follow-up.** Partly built on main (pull request 839): the horn item drops from jointing an aurochs.
      Its first use, the drinking horn, is a first draft on main (pull request 1339).
      **Which uses stay: answered by Block (2026-12-30, issue 1340): "Both", the drinking horn and an ember horn for carrying embers.** The ember horn is not built yet.
3444. **Sounds and young for the aurochs.**
      As built it borrows the boar's snort and the stag's roar pitched down, has no calf, can't be caught alive and isn't turned by drive fences.
      Block decided tamed aurochs come later, for cattle.
      Options:
      (a) Its own sounds with the next sound pass; calves and taming wait for the cattle work (recommended).
      (b) Calves now, as young animals that follow the herd.
      Sounds built with the next sound pass (asked for by Kyle, 2026-12-24: real recordings for the animals in the game): the aurochs bellows with four CC0 recordings of cattle, pitched a little down (`aurochs_bellow`); calves came with pull request 839 and taming with pull request 1064 (`docs/design/cattle.md`).
      **Answered by Block (2026-12-24, on a card): (b), calves now: young aurochs that follow the herd.** First draft on main (pull request 839).
3445. **Should the new woods do anything the old ones don't?**
      As built ash, maple, hornbeam, crab apple and wild cherry are woods with their own numbers (ash tough and springy, hornbeam the hardest and the hottest fuel), so they rank for tool parts and burn accordingly, and nothing else.
      Options:
      (a) Numbers only (recommended, as built).
      (b) Give some a special use, such as ash for bows and spear shafts by rule.
      **Answered by Block (2026-12-24, on a card): (b), ash for bows and spear shafts by rule, as well as the numbers.** Built on main (pull request 729; `docs/design/material-advice.md`).

**Answered by Block (2026-12-24, on a card): (b), build those uses now: drying on the rack, the berry press and stewing in one branch.** Built on main (pull request 721).

**Answered by Block (2026-12-24, on a card): (a), as built.** As built.
