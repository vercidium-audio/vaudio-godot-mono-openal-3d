# AI-created

extends "res://scenarios/lib/scenario.gd"

# With FMOD selected but its library missing (godottest --no-fmod-lib), the backend stays FMOD but uninitialised, logs exactly one error when the first world starts (godottest checks it names the searched paths), and sources and the world keep running silently without more errors (the runner checks that part). The error is logged before the runner starts, so it's checked through the backend's error count since startup

var sources: Array[Node] = []

func _init() -> void:
	requires_backends = ["fmod"]
	backend_smoke = true
	missing_backend_lib = true

func run() -> void:
	var backend := VA.backend_name(root.world)
	check(backend == "FMOD", "the audio backend is '%s', not FMOD" % backend)
	check(not VA.is_backend_initialised(root.world), "the FMOD backend initialised without its library")
	check(VA.backend_error_count(root.world) == 1, "the backend logged %d error(s) since startup, expected exactly 1 (the missing library)" % VA.backend_error_count(root.world))

	var positional := spawn_source("MissingLibSource", root.source.position, 1)
	var relative := VA.create_node(root.world, "VASourceRelative")
	relative.name = "MissingLibRelative"
	VA.set_value(relative, "streams", VA.get_value(root.source, "streams"))
	VA.set_value(relative, "use_listener_reverb", false)
	VA.set_value(relative, "looping", true)
	VA.set_value(relative, "autoplay", true)
	root.add_child(relative)
	sources = [positional, relative]

	# The world keeps raytracing, and the sources get as far as asking the backend to play
	await wait_raytraced(SETTLE_PASSES)
	await wait_raytraced_by_listener(positional)
	await step("silence: FMOD has no library", 1.0)

	# The runner fails the scenario if these sources logged any more backend errors
	check(not VA.is_backend_initialised(root.world), "the FMOD backend initialised later on")

func teardown() -> void:
	for source in sources:
		if is_instance_valid(source):
			source.queue_free()
	await wait_raytraced()
