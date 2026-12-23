# M6: co-op stale storage selections (2026-12-23)

First draft on branch `codex/co-op-storage-selection` (pull request PENDING), asked for by Block.
A guest could move the replacement item from the same numeric slot if another player changed the store while a drag or shift-click was in flight.
The authority now checks the container and displayed source and explicit destination before any mutation or ownership notification; ordinary progress of curing and food spoilage is ignored, but changes to count, spoilage stage, material or wear are not.
The inventory screen captures the displayed selection and refreshes when the currently shown store changes or disappears.
Co-op protocol 5 requires the guard on slot and quick-move RPCs; both players need the updated build and saves are unchanged.

Godot 4.8 targeted smoke: 172 passed, 0 failed (storage, co-op workpieces, map/slot, invites and UI style); boot test exited 0 with 0 failed.
New cases cover two players, replaced source or destination, spoilage, switching or closing a store and retrying.
Next: full CI, review and a real two-player progression playtest.
