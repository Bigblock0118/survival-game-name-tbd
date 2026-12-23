# Questions 2050 to 2059

Raised by milk souring into cheese (branch `claude/project-thread-xodqsd`, 2026-12-22), which builds Block's answer to question 420 (a): milk sours over a day or two into soured milk, then curds and cheese are the way to keep it.
See "Open questions" in `ROADMAP.md` for the rules.

2050. **How soured milk turns into curds:** asked of Block on a card (2026-12-22).
      Options: (a) warm it in a pot on the fire or with hot stones until it splits into curds and whey, then strain through a cloth or grass basket; (b) it splits by itself if left a few more days, strain only; (c) as (a), and later a kid's or lamb's stomach (rennet) sets fresh milk into curds without souring.
      Recommended: (a), how acid-set cheese was made before rennet, using the pot, hot stones and strainers already in the game.
      **Answered by Block (2026-12-22): (a), warm it, then strain it.**
      Built (first draft, `Dairy.on_heated`, `Dairy.strain`).
2051. **How curds become a cheese that keeps:** asked of Block on a card (2026-12-22).
      Options: (a) four curds pressed into young cheese (keeps about two weeks), aged on the drying rack into hard cheese (months), or smoked beside a fire or in a smokehouse (longest); (b) curds rolled into balls and dried hard on the rack, no pressing; (c) cheese keeps long only once salted, so it waits for salt.
      Recommended: (a), which uses the rack and smoking already in the game and works before salt.
      **Answered by Block (2026-12-22): (a), press, then age on the rack.**
      Built (first draft, recipe `young_cheese`, items `hard_cheese` and `smoked_cheese`).
2052. **Salt and cheese:** once salt exists (its own thread), should salting young cheese make it keep longer still, or be needed for hard cheese at all?
      Recommended: salt as an optional step that makes it keep longer, so cheese still works without it.
      **Answered by Block (2026-12-22, on a card): salt is needed for hard cheese: young cheese must be salted before it can harden on the rack.** First draft on branch `codex/food-preservation` (pull request 600): rub salt into young cheese before drying; smoking is unchanged.
2053. **First-draft numbers:** milk sours in 72 game hours at the spoilage reference of 10 °C (about 36 hours on a 20 °C day, near a week in a cellar, almost never frozen); soured milk, curds and whey go off after 10 more days, whey after 14; a litre strains into 2 handfuls of curds through a cloth (1.4 through a grass basket) and 0.85 l of whey; four curds press into three young cheeses; young cheese hardens after 10 days on the rack or smokes in 3.
      Keep these, or change them after a playtest?
      **Answered by Block (2026-12-22, on a card): keep these numbers until a playtest.**
