# Questions 81801 to 81803

Raised by pull request 818 (branch `claude/project-thread-pfecte`, 2026-12-24), which records Block's decision that plugins are allowed when necessary, especially when they can improve the game or are needed for core functionality (`ROADMAP.md`, Vision; `CLAUDE.md`, "Engine and code").
No plugin has been chosen; these are the first candidates, from a review of how the project works.
See "Open questions" in `ROADMAP.md` for the rules.

81801. **Steam's networking, invites and overlay:** co-op joins by address today and opens the router's port by UPnP (`docs/design/coop.md`).
     On Steam, players expect to invite a friend from the overlay with no router setup; that, achievements and the overlay need Steam's own library, which GDScript alone can't reach.
     The usual route in Godot is the GodotSteam add-on (a GDExtension) with a Steam multiplayer peer; it has not been tried with Godot 4.8 here.
     Options: (a) add it once the Steamworks account exists, as a second way to join beside the address, kept behind one helper so the game still runs without Steam; (b) add it only for achievements and the overlay, and keep joining by address; (c) not yet, decide nearer the store page.
     Recommended: (a), since joining is the part of co-op that has failed for players so far.
     **Answered by Block (2026-12-27, on a card): (a), add GodotSteam once the Steamworks account exists, as a second way to join beside the address, behind one helper so the game still runs without Steam.** Not built yet; waits for the account.
81802. **Crash and error reports from outside testers:** bug reports are files the tester sends by hand (`docs/design/bug-reports.md`), and a crash of the game itself leaves nothing.
     Sentry publishes a Godot add-on that captures crashes and script errors and has a feedback form; it sends data to an outside service, so testers would have to be told and agree.
     Options: (a) add it before the first outside playtest; (b) keep the GDScript bug report and add an upload the tester agrees to; (c) decide when outside playtests are planned.
     Recommended: (c).
     **Answered by Block (2026-12-27, on a card): (a), add Sentry's Godot add-on before the first outside playtest, with testers told and agreeing.** Not built yet.
81803. **A native library of our own:** Block's decision names plugins, meaning ones made by others.
     Does it also cover a small GDExtension written for this game in C++ or Rust, for the loops GDScript runs slowest (chunk meshing, generation)?
     It would add a second language and a build step for both developers, which the "Leave alone" list warns about.
     Options: (a) no: third-party plugins only, the game's own code stays GDScript; (b) yes, but only after a measured need on the Minimum hardware tier, and proposed first like any plugin.
     Recommended: (a) for now; no Minimum tier measurement exists yet (`docs/roadmap/hardware-targets.md`).
     **Answered by Block (2026-12-27, on a card): (b), yes, a small native library of our own is allowed, but only after a measured need on the Minimum hardware tier, and proposed first like any plugin.** Nothing is built; `CLAUDE.md`'s plugin rule says so.
