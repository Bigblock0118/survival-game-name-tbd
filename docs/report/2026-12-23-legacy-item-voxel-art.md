# Legacy item voxel art (Kyle)

First draft on branch `codex/legacy-item-voxel-art`, awaiting Claude Code review and in-game testing.
35 approved 64×64 RGBA item icons replace old painted icons, and 30 matching ground models use the existing coloured-box registry.
The new models preserve the previous in-game bounds, offsets, ground orientation and pickup boxes, measured from the original meshes in Godot; shared item visuals use the existing paths.
The travois and plank sledge icons use their existing voxel scenes.
The bark bucket, waterskin and log trough icons are refreshed, but their dynamic liquid models are left unchanged.
No item IDs, textures.json keys, gameplay, placement code or save format changes.
The old GLB files are retained; the ground mesh registry takes precedence.
Godot 4.8 stable imported successfully; the targeted smoke_ground_items and smoke_ground_spots steps passed 88 checks with zero failures.
The JSON duplicate-key check passed; full CI and visual playtesting remain.
