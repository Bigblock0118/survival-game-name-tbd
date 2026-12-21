# Questions 1160 to 1169: picking piles up and bulk placing

Raised by single and bulk pickup from piles on the ground and bulk placing from the inventory (asked for by Block, 2026-12-20: "all placed item piles should allow single item pickup and bulk item pickup, bulk placing items should pull from inventory").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1160. **Which keys pick up one and the whole pile:** built as a tap of E for one thing and hold E (0.4 s, `TakeUp.HOLD_S`) for the whole pile, as hold E already picks placed things up whole; Q and Ctrl+Q set down.
     A tap on a pile now acts when E comes up, as on other things hold E works on; one thing alone still comes up on the press.
     Options: (a) **tap E one, hold E the pile** (recommended: one rule for everything on the ground); (b) E the pile as before, Shift+E one; (c) E the pile, hold E one.
     **Answered by Block (2026-12-21): in words: tap E takes one thing, Shift+E takes a single inventory stack's worth of the pile (a new choice beside the options). Read as: hold E still takes the whole pile as built. NEEDS CODE (Shift+E stack pickup, guide text); Block to confirm the hold E reading.**
     **Built (2026-12-21): tap E takes one, Shift+E one inventory stack's worth, hold E the whole pile as before (question 1394: Block to confirm hold E).**
1161. **Should hold E also gather like piles beside the one you aim at?** Built: hold E takes the aimed pile only.
     Ctrl+Q can spread a big load over several spots of a block once a pile is full (4 stacks).
     Options: (a) **the aimed pile only** (recommended: you see what you take); (b) the aimed pile, then like piles on the same block top.
     **Answered by Block (2026-12-21): (a), hold E takes the aimed pile only.**
1162. **Ctrl+Q aimed at a pile:** built: it adds everything you carry like that pile to it, whatever you hold; if you carry none of it, it sets down what you hold as usual.
     Q (one) always sets down what you hold.
     Options: (a) **top up the aimed pile** (recommended: store a load without first finding the stack in your hotbar); (b) always what you hold, with every stack like it.
     **Answered by Block (2026-12-21): (a), keep Ctrl+Q at a pile as built.**
