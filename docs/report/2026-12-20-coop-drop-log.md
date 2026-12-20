# Co-op drop reports in the log (2026-12-20)

Asked for by Kyle, after his joining window lost its link to a host on the same PC and the logs couldn't say why.

- `NetSession` now logs, when a link drops (host side for each client, client side for the host), when it last heard from the other side, its own longest frame in the last 30 s, and ENet's round trip time and packet loss from the last one-second sample.
- A frame longer than a second while online is logged as it happens ("Long frame: 2.3 s").
- Log only: no timeout, packet or save changes.
- Smoke: one new check in `test_coop` (both sides can report when they last heard from each other).

Note for testing two windows on one PC: both windows write to the same `godot.log` by default and overwrite each other's lines; start each with its own `--log-file`.

## D3D12 resource descriptors raised

- Kyle's host window, after a long session on D3D12 (the Windows default since PR 4), ran out of resource descriptors: its log grew to 166 MB of "Cannot create uniform set because there's not enough room in the RESOURCES descriptor heap", and trees and water stopped drawing.
- `project.godot` now sets `rendering/rendering_device/d3d12/max_resource_descriptors` to 524288 (Godot's default is 65536; the range goes to 1,000,000). Vulkan is unaffected.
- Still open: whether something keeps making new uniform sets over a long session (a leak would only be delayed by this). The log shows it hit hardest while switching the graphics preset (`apply_quality` from the debug keys).
