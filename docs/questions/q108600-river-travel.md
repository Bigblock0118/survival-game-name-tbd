# Questions 108601 to 108606: river travel by boat

Unanswered questions here are open as issue #1211: answer there.

Raised by the first draft of river travel (asked for by Kyle, 2026-12-28; `docs/design/canoes.md`, "On a river").
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

108601. **An empty boat left on a river:** does the current carry it away?
     Built: no, a boat nobody sits in stays where it was left, as on main.
     Options: (a) **as built**; (b) it drifts off unless the bow is on the bank; (c) it drifts off unless it is tied up with rope to a tree or a post.
     Recommended: (a) until a playtest, since a lost boat with its load is a harsh surprise; (c) later, as a use for rope.
108602. **Paddling up a step in the river:** can a boat go back up rapids?
     Built: a boat can be paddled up a step of one block, as on main, but not up a waterfall (it could be on main, by driving into the falling water).
     Options: (a) **as built**; (b) no step at all: every one means getting out and dragging the boat round; (c) only with a paddle in hand, not bare hands.
     Recommended: (a), since many rivers step down every 60 to 90 metres and a trip home would be all dragging.
108603. **Damage to the boat:** does going over a waterfall or being rolled in rapids harm it?
     Built: no, it floats on in the pool, empty.
     Options: (a) **as built**; (b) a waterfall costs a boat some quality, and a hide boat some of its grease; (c) a high fall breaks a raft up into its logs.
     Recommended: (a) until a playtest: you have already lost your seat and your load.
108604. **How strong the river's push is:** a boat drifts at the current's own speed (0.9 m/s in mid-river; a dugout canoe and a hide boat at 0.8 of it, a raft at all of it).
     A kilometre of drifting takes about 19 minutes on a raft and 23 in a canoe; paddling with it, about 7 minutes in a canoe and 5 in a hide boat (walking: about 4).
     Options: (a) **as built**; (b) faster rivers, which also push swimmers and floating items harder; (c) a boat rides the current faster than the water.
     Recommended: (a) until Kyle has tried a long trip, then (b) if it drags.
     **As built until a playtest (Block's rule, 2026-12-24).**
108605. **How far across the current rolls a boat in rapids:** past about 40 degrees for a dugout canoe and 55 for a hide boat (`rapid_side` 0.64 and 0.82, the sine of the angle); a raft never rolls, but everyone aboard gets splashed.
     **As built until a playtest (Block's rule, 2026-12-24).**
108606. **How far off a waterfall is heard:** 45 m, about a minute's drift, told again every 30 seconds.
     **As built until a playtest (Block's rule, 2026-12-24).**
