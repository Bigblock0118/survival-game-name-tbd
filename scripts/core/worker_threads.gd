class_name WorkerThreads
extends RefCounted
## How many worker threads to use for world generation and meshing.
##
## Measured in M0.2: while Godot's debugger is attached (running from the
## editor with F5, or with -d), GDScript running on worker threads is
## effectively serialized: 8 threads take as long as 1, and they can stall the
## main thread too. So with the debugger attached we use one worker. Without
## it (exported builds, or launching the project directly) up to 8 threads.

const MAX_THREADS := 8


static func debugger_attached() -> bool:
	return EngineDebugger.is_active()


static func count() -> int:
	if debugger_attached():
		return 1
	return clampi(processors(), 1, MAX_THREADS)


## The processor threads the game counts on: the machine's, or fewer when a
## test holds the game to a smaller machine (`limit_processors`). The CI walk
## check on Low uses it to act like the Minimum tier's 2 threads (question 1617).
static func processors() -> int:
	var lim: int = int(Engine.get_meta("worker_thread_limit")) if Engine.has_meta("worker_thread_limit") else 0
	var n := OS.get_processor_count()
	return mini(n, lim) if lim > 0 else n


## Hold the game to `n` processor threads (0 lifts the limit). For tests only;
## it lives in `Engine` metadata, which static vars on class_name scripts can't
## be trusted with (CLAUDE.md).
static func limit_processors(n: int) -> void:
	Engine.set_meta("worker_thread_limit", maxi(0, n))


## Threads for work that runs behind the game for seconds at a time (a
## region's column data, WorldGenerator.start_region): two fewer than the
## pool has, so a chunk fill or a mesh started meanwhile finds a free thread
## instead of queueing behind it (on a 4- or 8-thread CPU a fill waited up to
## half a second, and the frame with it; the frame hitches pass, 2026-12-19).
static func background_count() -> int:
	return clampi(processors() - 2, 1, count())


## Threads each kind of work on land coming in while playing keeps busy at
## once: the chunk mesher's lanes (`ChunkRenderer._send`) and a batch of
## chunk columns filled ahead of the player (`VoxelWorld.prefill_start`).
## Half the machine's, so that with both running, and a region's column
## workers, the main thread still finds a core (the land loading pass, asked
## for by Kyle, 2026-12-28: with every thread taken, each frame of a flight
## into new land took a third longer on a 4-core machine).
static func land_count() -> int:
	return clampi(processors() / 2, 1, count())
