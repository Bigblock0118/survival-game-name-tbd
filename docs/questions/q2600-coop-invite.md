# Questions 2600 to 2609: the co-op invite button

Raised while building the Co-op panel's Copy invite button (asked for by Block, 2026-12-23).
How it works is in `docs/design/coop.md`; what was built is in `docs/report/2026-12-23-coop-invite.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2600. **Should the game look up the host's public IP when the router doesn't give it?**
      Now the invite uses the router's internet address only when UPnP opened the port; otherwise it carries the home network address and the panel says to swap in the public IP by hand.
      Options:
      (a) Keep it as built: the game never asks an outside service, and the host looks the address up themselves (recommended: no outside request, and an address the router didn't open isn't reachable anyway until the port is forwarded).
      (b) Ask a public "what is my IP" service when the button is pressed, and say in the panel that it did.
      **Answered (b) by Block, 2026-12-23.** Built: `InviteMaker` asks api.ipify.org once per hosting session when the router gave no public address and there is no Tailscale address (`docs/design/coop.md`).
2601. **Should the invite also be offered where hosting starts?**
      Now Copy invite is only in Esc → Co-op... while hosting.
      Options:
      (a) Keep it there only (recommended: one place, beside the router's answer).
      (b) Also copy it from the "Hosting on UDP port..." message, or put the button on the start screen's Host for co-op choice once the world has loaded.
      **Answered (b) by Block, 2026-12-23.** Built: hosting copies the invite once by itself when the router's answer is in, and a message says so; Copy invite in the panel copies it again.
