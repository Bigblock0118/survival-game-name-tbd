# Questions 96001 to 96004

Raised by building carrying a full basket or box in both hands (Block's answer to question 95505 (a), 2026-12-27; pull request 960, plan in `docs/roadmap/mod-inspired-features.md`, design in `docs/design/storage.md`).
96001 and 96002 are answered; 96003 and 96004 are tuning numbers kept as built until a playtest.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

96001. **Which key lifts a full container?** The plan said hold E, but hold E on a big container already empties it into your inventory and picks it up, and Shift+E is how a hauler or boat is taken up to drag (Kyle, 2026-12-26).
      Built as: Shift+E at a storage basket, plank box or storage jar lifts it whole; Shift+E again sets it down just ahead; right click sets it down where you aim or onto a hauler or boat; hold E keeps its old job.
      Options: (a) **Shift+E, as built** (recommended: one key for "take this along", like dragging a hauler, and hold E still empties a box into your inventory); (b) hold E lifts it, and emptying moves to the panel only; (c) a button in the open container's panel.
      **Answered by Block (2026-12-27, on a card): (a) Shift+E, as built.**

96002. **Should fragile things break when a carried container is dropped?** The plan suggested that pots and greenware inside take a knock when a fall or deep water makes you drop it; nothing in the game breaks that way yet.
      Built as: dropping it sets it down where you are, still full, nothing broken.
      Options: (a) **nothing breaks, as built** (recommended: the drop already costs time, and no other way of dropping things breaks them); (b) unfired greenware in it breaks on a fall that hurts you; (c) greenware and fired pots both have a chance to break.
      **Answered by Block (2026-12-27, on a card): (a) nothing breaks, as built.**

96003. **How heavy, and how slow?** A lifted container counts in your carried weight, and slows you on top of that by its own weight share.
      Built as: at most 40 kg with what is in it (about what a pack frame carries, `comfortable_kg`), walking at 85 % of your speed with an empty one down to 60 % at 40 kg, no sprinting; Shift+E sets it down 1 m ahead; water 0.9 m deep at you sets it down at the edge (`data/items.json` "carry" "lift").
      **As built until a playtest (Block's rule, 2026-12-24).**

96004. **How many lifted containers ride on a hauler or boat?** Built as: two on a plank sledge, one on a drag sled, canoe, hide boat or raft (`cargo` in their haul or boat block), the boat's load limit still counting.
      **As built until a playtest (Block's rule, 2026-12-24).**
