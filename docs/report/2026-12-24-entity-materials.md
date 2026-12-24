# Shared entity materials

Block requested the first three steps of the entity material plan (built by Codex in pull request 741, reviewed by Claude Code).
Meshless roots no longer keep a fallback material.
Burned stumps, untextured wood, fallback animal bodies and heads, storage and small piece details share materials.
Textured storage retains its UV scale, and the hive entrance and pitch retain their roughness.
Crucible glow now has eight cache keys for a given base colour.

Run `-- --only=smoke_entity_materials` to check the four meshless cases and burned stump identity.
This checks resource sharing, not graphics-card performance.
Vessel water waits for PRs 672 and 643.
Flame uniforms and the remaining rendering changes are separate work.
