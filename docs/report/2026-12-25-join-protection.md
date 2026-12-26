# Co-op join protection for outside testers (2026-12-25, pull request 882)

Block's answers on 2026-12-25, before outside testers join co-op games:

- An optional host password (`JoinGuard`): Password boxes on the Co-op panel, the Join page and beside "Host for co-op" on New game and Load game; blank lets anyone join.
  Only a salted hash travels; a missing or wrong one is refused with words saying which, and five wrong tries from one connection wait 10 minutes.
  The invite says the game has a password, never the password.
- Each character kept for the computer that made it (`JoinGuard`): a random player key per copy (`user://coop_player.key`), a salted hash of it kept with the character (`key_hash`), and a name kept for another key refused.
  Characters from before have no key and are kept for the next computer that joins with their name.
- Bug report screenshots without name tags, the chat box, HUD messages or the "paused by" note (`ShotPrivacy`).
- The router's forward asked for 2 hours and renewed every hour while hosting (`RouterPort.LEASE_S`, `RENEW_MS`), with no time limit on routers that refuse one (question 88201); this changes Block's question 2430 answer, at his word.

`NetSession.PROTOCOL` goes from 7 to 8 (the hello's fifth argument), so a copy from before can't join a copy from after, and is told to update.
The save version doesn't change: `key_hash` is a new field older saves simply lack.

Tests: `tests/smoke_join_guard.gd` (the password and its wait, keys made once and checked, the router's renewal, the invite's line, the screenshot's hiding, and a real loopback join refused without the password, with a wrong one, and under another computer's key, and taken with the right ones).

Answered by Block on 2026-12-26: question 88201 (a router that refuses a time limit gets a forward with none, as built) and 88202 (a player on a new computer copies the key file, which the field guide's co-op page explains).
