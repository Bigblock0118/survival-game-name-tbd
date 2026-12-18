# Fire (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Fire (M4, first draft): numbers in `data/fire.json`, rules in `Fires`.
  Lay a tinder bundle on the ground, add sticks (kindling) and raw timber (fuel), and light it by holding LMB with a fire drill or bow drill.
  Stages: laid → tinder → kindling → fuel → embers → out.
  Lighting never fails by chance: damp tinder, a poor drill or cold, tired hands only add strokes.
  Only dry wood (seasoned or deadwood) catches from tinder or kindling, and green wood can't make a drill; dead fallen logs give dry wood from day 1.
  Burn time and heat come from the wood's species and condition.
  A fire warms players through `warmth_sources` and roasts food.
  Firewood and raw timber are fuel; split kindling and dry wood scraps get it going faster than whole sticks, and dry scraps are tinder.
  Splitting and kindling are swings at wood lying on the ground (`Firewood`).
  A digging stick laid on embers fire-hardens (more durability) in about 10 game minutes and chars if left too long (`FireHardening`).
  Amadou (from horse-hoof fungus on birches) catches an ember from a lit fire and carries it for a few game hours, to light laid tinder without a drill (`Embers`).
  A pyrite nodule (dug at the foot of the limestone hill) struck with carried flint or chert lights very dry tinder in fewer strokes than a drill, or any tinder when amadou is carried to catch the sparks (`Sparks`).
  Chert buried under a bare fire pit, with a fire burned over it and left to cool, comes out heat-treated: it knaps more cleanly (`HeatTreating`).
  A burned-out fire leaves a fire pit; ash builds up and chokes the fire at 2 kg until a wooden spade scoops it out as wood ash.
  Fires are drawn from Block's fireplace pack (`FireModels`: the campfire model's parts that fit the stage, flipbook flames, smoke puff and spark particles); the light stays in `EntityViews._fire_mesh`.
