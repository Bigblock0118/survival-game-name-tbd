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
	return clampi(OS.get_processor_count(), 1, MAX_THREADS)


## Threads for work that runs behind the game for seconds at a time (a
## region's column data, WorldGenerator.start_region): two fewer than the
## pool has, so a chunk fill or a mesh started meanwhile finds a free thread
## instead of queueing behind it (on a 4- or 8-thread CPU a fill waited up to
## half a second, and the frame with it; the frame hitches pass, 2026-12-19).
static func background_count() -> int:
	return clampi(OS.get_processor_count() - 2, 1, count())
