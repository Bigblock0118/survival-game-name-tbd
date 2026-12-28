# Bronze as an age of its own

Part of the plan in `ROADMAP.md` (asked for by Block, 2026-12-28; owner: Block).
Block: "it feels like we put a lot into stonage touched on copper and jumped to iron with no real landmarks for bronze age".
A player could go from copper through bog iron to the bloomery and never touch bronze, and after the first bronze tool there was nothing left to aim for.

## The landmarks Block chose (2026-12-28)

Block sent back all five proposed landmarks as the work to do.
Each is its own branch and pull request.

- **Iron needs bronze:** the gate, below; first draft on main (pull request 1071).
- **Copper, timber house:** pegged frames, plank floors and hinged doors, cut with copper tools (its own thread).
- **Copper, village smith:** traders bring copper and salt, and a smith casts and mends your tools (its own thread; `settlements-and-trade.md`).
- **Bronze, big water mill:** a dam feeds a large wheel that runs the saw, winch and grindstone; waits for automation step 2 (pull request 1019).
- **Bronze, carts:** oxen pull them, so roads become worth building; waits for tame cattle (pull request 1064).
- **Bronze, tin expedition:** a camp out on the far moor for tin, with bronze as the trade good that makes villages grow; first draft on main (pull request 1075, [the tin expedition](tin-expedition.md)).

## Iron needs bronze (decided by Block, on a card, 2026-12-28)

Asked "Should players need bronze before they can work iron?", Block picked "Yes, iron needs bronze": digging iron ore takes a bronze pick, so the tin trip becomes a real step for everyone.

Asked how bog iron and the loose lumps should need bronze too, Block picked "Both" (question 107101, 2026-12-28): every iron ore takes a bronze pick, and beating the bloom takes a bronze hammer as well.

- **The ironstone bed:** hematite and limonite break only under a bronze or iron pick.
  A hammerstone, a stone maul, an antler pick and a copper pick are refused with a line that says what is needed, also on rock cracked by fire.
- **Bog iron:** a hard, rusted crust under the fen's peat that takes the same pick.
- **Loose lumps:** iron ore no longer lies on the ground; copper ore and coal lumps still do.
- **The bloom:** by hand, only a bronze or iron hammer beats it into a bar or an iron anvil.
  A mill's trip hammer beats blooms with no bronze asked for (decided by Block, question 107102, 2026-12-28).
- **Cave-ins:** a roof of iron ore that falls comes down as loose ore anybody can scoop (decided by Block, question 107103, 2026-12-28).
  With the trip hammer's missing check it leaves one slow way to iron with no bronze, which stays as it is (decided by Block, 2026-12-28).
- **Iron somebody already has:** ore, blooms, bars and tools stay as they are; bars still forge under a copper hammer, and an iron pick or hammer does whatever a bronze one does.

First draft on main (pull request 1071); code in `IronGate`, checks in `tests/smoke_iron_gate.gd`.
