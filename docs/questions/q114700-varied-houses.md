# Questions 114701 to 114799

Raised by the varied-house test of round 3 of simpler building (asked for by Block, 2026-12-28; pull request 1147, `docs/roadmap/building-simplification.md` section 6).
Both were answered by Block on 2026-12-28 and built in the same pull request.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

114701. **How far may a crafted block reach past what holds it?**
      Earth blocks (sod, dirt) float beside any block, so any shape of earth house works.
      Stone, brick, log, plank and rough log blocks and plank floors are refused unless a wall, a post, a beam or the ground is directly under them, so a lid, an upper floor, an overhang or a stepped-in dome is refused: 5 blocks on a small L-shape's lid, 12 on a round dome, 20 on a one-block overhang, and a whole upper floor.
      The only way round is three hewn beams across even a 3 m room, and the refusal always says "lay a hewn beam" (also over a doorway, where hanging the door is what works).
      Options: (a) **reach two blocks**: a crafted block may sit up to two blocks from a block, post or beam that holds it (like a roof piece's reach), so small lids, a doorway lintel, short overhangs and a dome go up without beams, and wide rooms still need beams; earth blocks stay as they are; (b) **keep the rule, help the player**: a preview and the refusal name exactly what to place and where (a beam here, a post there, the door first); (c) **as built**: fix the messages only.
      Recommended: (a): it is what "pick up blocks and make a house" needs, and beams stay the answer for wide spans.
      **Answered by Block (2026-12-28, on a card): (a), reach two blocks.**
      He had just written "Those notes need to be used to improve the building system. Realism is a main goal, but we still want creative building and freedom."
      Built per material, so realism holds: log, rough log, plank block and plank floor reach two blocks; cut stone, brick, mud brick, wattle and daub and the framed walls reach one (`data/survival.json` `building.hang_reach`).
      **As built until a playtest (Block's rule, 2026-12-24)** for the per-material numbers.

114702. **Should the open space under an overhanging roof count as part of the room?**
      A roof that sticks out past the walls (a porch, an eave) makes the room check take in the space under it, so the house reads "partial" even with every wall up (openings 24 on a 4 x 4 house with a one-block overhang).
      Options: (a) **the room is what the walls enclose**: space under a roof outside the walls does not count, and the overhang is free to build; (b) **as built**: a house with an overhang needs walls round it too.
      Recommended: (a): a porch should not make the house worse.
      **Answered by Block (2026-12-28, on a card): (a), the room is what the walls enclose.**
      Built in `Shelters.room_at` (`_between_walls`).
