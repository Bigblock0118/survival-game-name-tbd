# Easier co-op joining (2026-12-22)

Block's answers to questions 2080 to 2082 (2026-12-22, on cards), raised after Kyle's "Could not connect" to Block's host over the internet.
Branch `claude/project-thread-4izrmm`, pull request 508.

## What the player sees

- Hosting (Esc → Co-op... → Host this game, or "Host for co-op" on New game and Load game) has an "Open the port on my router (UPnP)" switch, on by default and remembered between runs.
  With it on, a message says the game is asking the router, then what the router answered, and the Co-op panel keeps that line while hosting: the port was opened and players over the internet join with the router's address and port (`203.0.113.5:7777`); it was opened but the router's own internet address isn't a public one, so they still can't reach the host (use Tailscale or ask the provider); the router refused, and why; or no router answered, so forward the port by hand.
- The Host address box (the Join page and the Co-op panel) starts with the last address that reached its host, never `127.0.0.1`; before the first join it is empty, with "the host's IP address" greyed in it.
  Join with it empty asks for the host's address instead of trying to connect.
- An address typed with its port (`203.0.113.5:7800`) joins on that port.
- The Co-op panel's Port box now counts: before, the panel always passed the port last used (7777), whatever the box said.
- The field guide's "Getting connected" says all this.

## How it works

- `RouterPort` (new, `scripts/net/router_port.gd`) asks the router through Godot's built-in `UPNP` on a `Thread` of its own, since UPnP calls wait on the network: finding the router takes up to about 8 s here when none answers.
  The thread touches only its arguments and locals; the `UPNP` object is made on the main thread, because the engine refuses to set up a class from another thread the first time one is made.
  `NetSession.host(port, name, open_port)` starts it, `NetSession._process` picks up the answer and says it, `stop` takes the forward away on a thread, and `_exit_tree` waits for both threads.
- `CoopPrefs` (new, `scripts/net/coop_prefs.gd`) keeps the last address and the switch in `user://settings.cfg`, section `coop`, read once into `Engine` metadata; tests never write it.
  `main` remembers the address when the host answers; a port other than 7777 is written after it.
- `JoinHelp.split_address` reads `host:port`, `name:port` and `[IPv6]:port`, and `NetSession.join` uses it, so the command line's `--join=` reads a port too; `NetSession.launch()` starts the address at the last one joined.
- No save format change.

## Tested

- `tests/smoke_coop_joining.gd` (new step `smoke_coop_joining`): addresses with and without ports, what the box starts with, the switch's default, every router answer's words, a real ask on a thread (here: no router answered, after about 8 s, with under a millisecond on the main thread), closing while still asking, the Co-op panel's Port box, switch and empty Join, and `NetSession.join` with an empty address and with a port in the address.
- `tests/smoke_start_menu.gd`: the Join page's address isn't `127.0.0.1`, Join with it empty asks, an address with a port starts the join, and hosting from the start screen carries the switch.
- `tests/smoke_join_help.gd`: the message for a port that can't be one.
- No router here answers UPnP, so a router actually opening the port is untested: that needs a host at home (next step).

## Left

- A real join over the internet through a router that allows UPnP.
- Questions 2430 (how long the router keeps the port) and 2431 (remember the player's name too).
