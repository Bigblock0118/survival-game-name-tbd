# Questions 2430 to 2439: easier co-op joining

Raised while building Block's answers to questions 2080 to 2082 (2026-12-22): hosting asks the router to open its port (`RouterPort`), and the Host address box remembers the last address joined (`CoopPrefs`).
How it works is in `docs/design/coop.md`; what was built is in `docs/report/2026-12-22-coop-joining.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2430. **How long should the router keep the opened port?**
      Now the game asks for a forward with no time limit (many home routers accept only those) and takes it away when hosting stops or the game closes.
      A game that crashes leaves the port forwarded to the host's PC until the router restarts; nothing else listens on it, but it stays open.
      Options:
      (a) Keep it as built: no time limit, taken away when hosting stops (recommended, works on the most routers).
      (b) Ask for a 2 hour forward and ask again every hour while hosting, falling back to no limit on routers that refuse a limit.
      **Answered by Block (2026-12-23, on a card): (a), keep it as built: no time limit, taken away when hosting stops.**
      **Changed by Block (2026-12-25, on a card, before outside testers): (b), the forward is asked for 2 hours and renewed while hosting.** Built in pull request 882 (`RouterPort.LEASE_S`, `RENEW_MS`).
2431. **Remember the player's name too?**
      The Host address box now starts with the last address joined, but "Your name" still starts as "Player" each run, and the host gives a returning player their character back by name.
      Options:
      (a) Remember the last name used for joining and hosting, beside the address (recommended: a player who forgets to type it again joins as a new character).
      (b) Leave it as it is.
      **Answered by Block (2026-12-23, on a card): (a), remember the last name used for joining and hosting, beside the address.** First draft on main (pull request 649; `CoopPrefs.last_name`).
