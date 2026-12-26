# Questions 88200 to 88299: co-op join protection

Raised while building Block's 2026-12-25 answers before outside testers play: an optional host password, each character kept for the computer that made it, bug report screenshots without names or chat, and the router's forward asked for 2 hours.
How it works is in `docs/design/coop.md` and `docs/design/bug-reports.md`; what was built is in `docs/report/2026-12-25-join-protection.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

88201. **What should a router that refuses a 2 hour forward get?**
       Some home routers take only forwards with no time limit, and answer a 2 hour one with an error.
       As built, the game then asks again with no time limit, as before Block's 2026-12-25 answer, so hosting still opens the way in on those routers; a crash there leaves the port open until the router restarts.
       Options:
       (a) Keep it as built: fall back to no time limit on those routers (recommended: otherwise players on them must forward the port by hand).
       (b) Don't fall back: say the router refused, and the host forwards the port by hand.
       **Answered by Block (2026-12-26, on a card): (a), keep it as built: no time limit on those routers.**
88202. **How does a player get their character back on a new computer?**
       A character is now kept for the player key of the computer that made it (`user://coop_player.key`), so a player who moves to another PC, reinstalls Windows or deletes the game's user folder joins as a new character under another name.
       Options:
       (a) The host can free a name on the Co-op panel, so the next computer that joins with it takes the character (recommended: the host knows their players).
       (b) The player copies the key file to the new computer (written in the field guide's co-op page).
       (c) Both.
       (d) Leave it: a lost key means a new character.
       **Answered by Block (2026-12-26, on a card): (b), the player copies the key file to the new computer; the field guide's co-op page says where it is.**
