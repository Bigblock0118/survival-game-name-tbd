# Draft animals (`Leading`, `Packs`, `Draft`, `Carts`)

This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Step two of cattle (Block, 2026-12-28: "Cattle first", then "Halter in stone, yoke with copper"; questions 106403 (a), 110101 (a), 110102 (a); numbers 110103).
The herd itself is in [cattle](cattle.md).

- **The halter** (`rope_halter`: 2 ropes and 1 cordage, no tool) goes on a kept grown aurochs or cow at least `halter_tame` tame, with a right click.
  An aurochs caught wild can get that far by hand feeding, so it is a Stone Age way to walk an animal home.
  Goats and sheep take a halter too, once hand fed a little (Block, 2026-12-28): each full belly given by hand adds `flock_per_fed` until they reach `halter_tame`, and it goes no further (`Leading.on_fed`).
- **Leading** (`Leading`): E on one with a halter takes its rope (`led`, the player's id), and it walks after them, stopping `follow_m` short.
  Further off than `lose_m`, or when that player is gone, the rope slips and it stands where it is.
  A player leads at most `lead_max`.
  Anyone may lead anyone's animal, but not one that is on somebody's rope.
- **Tied up:** E again leaves it at `tie_at`.
  It grazes within `tie_m` of the spot and doesn't run off, pen or not (Block, 2026-12-28: "Yes, tied up it stays put"); it still gets hungry and thirsty, and breeds only in a closed pen.
- **The yoke** (`ox_yoke`: raw timber, a pole and 2 ropes, its beam carved with a copper knife or chisel) goes on one that wears a halter and is at least `yoke_tame` tame.
- **The pack saddle** (`pack_saddle`: 4 poles, 2 sticks, 12 cut grass, 6 cordage and a rope, no tool; `Packs`) goes on an aurochs or cow that wears a halter and is at least `pack.tame` tame (step three; Block, 2026-12-28: "Yes, after the sledge works", question 106404 (a)).
  It is made in the Stone Age for now: which age it belongs to is question 111201.
  A full basket, box or jar carried in both hands (`Lifting`) is right-clicked onto it, `pack.loads` of them, and rides in the animal's `cargo`, the same form as on a sledge or boat.
  The load slows the animal down to `pack.full_mult` of its pace when full; the ground under it doesn't, which is what packs are for.
  The food inside keeps spoiling as in a basket standing where the animal is (`Packs.step`).
- **Taking things off:** hold E lifts the last basket back into both hands, then takes the pack saddle, the yoke and the halter (`TakeUp`, `Leading.take_off`).
  What it wears is kept on the animal as whole stacks (`halter`, `yoke`, `saddle`), so exactly what went on comes back; from a dead one they and what it carried are set down at the first cut of the carcass or within the hour (`gear`, `cargo`, `Packs.shed`).
- **Pulling** (`Draft`): Shift+E on a plank sledge, leading a yoked one within `hitch_m`, hitches it (`pulls` on the animal, `ox` on the hauler), and again unhitches it.
  The storage panel's "Hitch up" does the same.
  `Haulers.drag_to` slides the sledge after the ox, and `Haulers.pull_mult` slows the ox by its load and the ground, with the ox's own numbers from the hauler's `haul.ox`: `max_kg` 600 against a person's 220.
  The leader is slowed to the ox's pace once it is `taut_m` behind (`Draft.leader_mult`).
  When either of the pair is removed, `EntityManager.remove` lets the other loose (`Draft.on_removed`).
- **The ox cart** (`Carts`; Block, 2026-12-28: "Bronze, carts: oxen pull them, so roads become worth building"):
  - Its bed (`cart_bed`, with its axle and shafts) is set down as storage, and a `cart_wheel` is right-clicked on for each side, so a cart is put together where it stands, as question 109104 asks of big things.
    The wheels are kept as stacks in the entity's `wheels`.
  - A pair of wheels takes a bronze or iron bar for the pins and a saw for the round boards, which makes it bronze age.
  - Only a yoked ox pulls it (`Carts.hitch_refusal`), and only with both wheels on; the ox stands between the shafts (`shafts` on the animal, so no rope traces are drawn).
  - Hold E takes the wheels off one at a time once it is empty and unhitched, then the bed; it can't be picked up with its wheels on.
  - The ground sets its pace (`Carts.ground_at`, the item's `haul.ground`): full pace on a "road", which is a trail worn to packed earth, tamped earth or gravel, paving, slabs, planks or brick; half on open grass; least in mud, peat and bog.
    Rain that leaves the ground wetter than `wet_from` slows it off the road only, and frozen ground carries it better than soft ground.
    Slow off the road and fast on it is Block's choice (on a card, 2026-12-28: "Slow off road, fast on roads"), over a cart that only goes on roads or one that goes anywhere.
  - A half block's step (`step_m`) doesn't slow it.
    A whole block's step, up or down, is heaved over at a crawl (Block, on a card, 2026-12-28: "Yes, but slowly"; `Carts.on_full_step`, the ground "full_step"): the pace holds while any part of the cart within `FOOT_M` of its axle is astride the step, about 4 seconds for each block empty and 5 loaded.
    It is drawn at the mean height of the ground it stands over, so it rises across the step (`Carts.drawn_y`).
  - A step of more than `climb_m`, so two blocks, stops the cart and the ox with it, and tells the leader once (`Draft.follow`, `Haulers.drag_to` returning false).
  - Drawn by `CartModels` from `assets/models/cart_models.json`; `CartRoll` turns the wheels as far as it has rolled.
- **For later loads:** a plough or the horse whim is hitched the same way once its `haul` has an `ox` part, or by setting the same two ids.
- **Co-op:** everything goes through `request_place`, `request_interact`, `request_take_up`, `request_drag` and `request_lift_down`, which clients already forward, and the walking runs on the host.
- **Saves:** plain fields on the animal and the hauler, so no save version change.
- **Keys:** a moulting sheep is plucked before E leads it, unless it is already on your rope; the target box says what E, hold E and right click do, milking included.
- Numbers: `data/animals.json` "husbandry" "leading", `data/items.json` `plank_sledge`, `data/items/ox_cart.json`.
