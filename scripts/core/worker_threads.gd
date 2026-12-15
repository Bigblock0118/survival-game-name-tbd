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
