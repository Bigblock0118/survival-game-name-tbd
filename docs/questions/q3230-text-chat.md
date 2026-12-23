# Questions 3230 to 3239: co-op text chat

Raised by the co-op text chat (asked for by Block, 2026-12-23: "we need in game text chat"; `docs/design/coop.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3230. **Which key opens the chat line?**
      Options:
      (a) Enter (recommended: T was the debug +1 hour key, so nothing else would move).
      (b) T, and the debug +1 hour moves to Shift+T.
      (c) Both Enter and T, and the debug +1 hour moves to Shift+T.
      **Answered by Block (2026-12-23, on a card): (b).**
      T opens the chat line (in a co-op game; alone it says so), Enter sends, Esc closes, and Shift+T skips an hour on the debug keys.

3231. **Are chat messages kept in the world save, or only live?**
      Options:
      (a) Live only: lines last for the session and scroll back; a player who joins sees from their join on (recommended).
      (b) The last 50 lines are kept in the save and shown again on load and to joiners (a save version bump).
      **Answered by Block (2026-12-23, on a card): (a).** Nothing of the chat is saved.

3232. **Who sees a chat message?**
      Options:
      (a) Everyone in the world, wherever they are (recommended).
      (b) Only players within about 64 m.
      **Answered by Block (2026-12-23, on a card): (a).**

3233. **Should chat have a mute or a swear word filter?**
      Options:
      (a) Mute only: /mute Name hides that player's lines on your own screen for the session, /unmute Name shows them again; no word filter (recommended).
      (b) A mute and an Options switch that stars out a list of swear words.
      (c) Neither for now.
      **Answered by Block (2026-12-23, on a card): (a).**
