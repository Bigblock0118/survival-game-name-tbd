# Questions 2080 to 2082: getting connected for co-op

Raised by Kyle's "Could not connect" on 2026-12-22, when Block hosted on main-921bce1 over the internet and asked how to forward a port.
That message means the join got no answer at all (a different build gives its own message), so it was the address, the router or the firewall, not the game.
The messages now say what to check (`JoinHelp`, `docs/design/coop.md`); these are the changes to how connecting works that were left for a developer to choose.

2080. **Open the port on the router from the game?**
     Godot has UPnP built in (`UPNP`), which asks a home router to forward the port while hosting, so most hosts would need no router settings.
     Many routers have UPnP off, and it does nothing behind a provider's shared address (CGNAT).
     (a) Add a "Open the port on my router (UPnP)" switch to hosting, on by default, saying in the Co-op panel whether the router agreed (recommended).
     (b) Leave port forwarding to the host, with the steps in the field guide.
     (c) Leave it as it is.
     **Answered by Block (2026-12-22, on a card): (a), a "Open the port on my router (UPnP)" switch for hosting, on by default, the Co-op panel saying whether the router agreed.** First draft on branch `claude/project-thread-4izrmm` (pull request 508; `RouterPort`).
2081. **The Host address box starts at `127.0.0.1`**, which is the joining player's own computer, so a player who doesn't change it can't join anyone.
     (a) Start it empty, or with the last address joined, and say "type the host's address" if Join is pressed with it empty (recommended).
     (b) Leave it: the failed join now says that address is this computer.
     **Answered by Block (2026-12-22, on a card): (a), the box starts empty or with the last address joined, and Join with it empty says to type the host's address.** First draft on branch `claude/project-thread-4izrmm` (pull request 508; `CoopPrefs`).
2082. **An address typed with its port (`81.2.69.160:7777`)** fails now, with a message to put the port in the Port box.
     (a) Read the port from the address when it has one (recommended).
     (b) Leave it to the message.
     **Answered by Block (2026-12-22, on a card): (a), Join reads the port from the address when it has one.** First draft on branch `claude/project-thread-4izrmm` (pull request 508; `JoinHelp.split_address`).
