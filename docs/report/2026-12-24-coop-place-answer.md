# Co-op: a client's place no longer raises a script error (2026-12-24)

Found by Kyle's overnight bug hunt on main `b7704cca`, with a host and a joiner run as two games on one machine.

- When the host answered a client's place, `main._on_net_result` read `res["position"]`, but most ways of placing answer without one (only a few, such as a hive, a kiln or a rope ladder, give it).
  Each such place raised "Invalid access to property or key 'position'" on the client, and the place sound didn't play.
- The sound now plays at the answer's position when it has one, and otherwise where the client aimed (the target it sent).
  `_on_net_acted`, which plays it for other players, already checked for the key.
- No design change, no save version change.

## Tests

- `tests/boot_test.gd`: a host's answer to a place with and without a position raises no script error.
  Without the fix the check fails.
