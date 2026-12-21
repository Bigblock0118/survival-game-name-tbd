# Rope bridges (2026-12-21)

Block's answer to question 1560 (rope gets haulers, pulleys, bridges and ladders), second part: rope bridges.
Block's answers to questions 1742 (posts or trees) and 1743 (built in place from carried rope and planks or poles); two anchors side by side at each end, the deck between them, after his preview markup.

## What was built

- Right-click a rope onto a wooden post, pole upright or tree to tie the first end; right-click a rope onto one at the far end to string the bridge between the two pairs (`RopeBridges`, `partners` finds the anchor beside each).
- A deck of planks or poles on two ropes, with hand ropes, from 2 m to 12 m, sagging a twentieth of its span; about a rope and two slats a metre, taken from what you carry.
- Its slats and hand ropes are solid for the mover through a new registry hook, `colliders`; you walk on between the posts.
- E at either end takes it down and gives back what it took.
- A second new registry hook, `place_on`, lets a system use an item that isn't its own kit (rope onto a post).
- Voxel model (`BridgeVoxels`), target box and right-click lines (`BridgeHints`), field guide text (the "Rope ladders and bridges" page).
- Settings in `data/survival.json` "rope_works" "bridge".

## Tests

- New smoke step `smoke_rope_bridges`: tying and untying the first end, one post at each end refused, too few ropes, too far and too close, the plan's numbers, building, the deck level and sag, walking on between the posts and across, the hand ropes holding you in the middle, the hint, the model, out-of-reach E, and taking it down for the parts.

## Open

- Hoist pulleys (question 1740, answered: a hook hoist, a second pulley doubles the lift) are next.
- Preview: `/mnt/project-files/previews/rope-works/rope_bridge_v2.png`.
