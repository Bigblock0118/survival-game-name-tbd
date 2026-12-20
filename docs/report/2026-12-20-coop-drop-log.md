# Co-op drop reports in the log (2026-12-20)

Asked for by Kyle, after his joining window lost its link to a host on the same PC and the logs couldn't say why.

- `NetSession` now logs, when a link drops (host side for each client, client side for the host), when it last heard from the other side, its own longest frame in the last 30 s, and ENet's round trip time and packet loss from the last one-second sample.
- A frame longer than a second while online is logged as it happens ("Long frame: 2.3 s").
- Log only: no timeout, packet or save changes.
- Smoke: one new check in `test_coop` (both sides can report when they last heard from each other).

Note for testing two windows on one PC: both windows write to the same `godot.log` by default and overwrite each other's lines; start each with its own `--log-file`.
