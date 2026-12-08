# AI-created

extends "res://scenarios/lib/scenario.gd"

# FMOD's THREE_EQ crossovers on a voice's muffling EQ and its reverb send EQ sit at the world's reference_frequency_lf / reference_frequency_hf, which the SDK's gainLF / gainHF describe, and follow a change while the voice plays

var emitter: Node
var leech: Node
var original := {}

func _init() -> void:
	scene = REVERB_ROOM
	requires_backends = ["fmod"]
	backend_smoke = true

func setup() -> void:
	for property in ["reference_frequency_lf", "reference_frequency_hf"]:
		original[property] = VA.get_value(root.world, property)

	emitter = VA.create_node(root.world, "VAEmitter")
	emitter.name = "CrossoverEmitter"
	VA.set_value(emitter, "use_listener_reverb", true)
	root.add_child(emitter)
	emitter.global_position = root.listener.global_position

	leech = spawn_leech("CrossoverLeech", emitter)
	VA.set_value(leech, "looping", true)
	VA.set_value(leech, "autoplay", true)

	check(await wait_playing(leech), "the leech never started")
	check(await wait_until(func(): return VA.reverb_send_level(root.world, leech) >= 0), "the leech never sent to the listener's reverb")

func run() -> void:
	await wait_frames(2)
	check_crossovers("on load")
	await step("crossovers at the scene's reference frequencies", 0.5)

	VA.set_value(root.world, "reference_frequency_lf", 150.0)
	VA.set_value(root.world, "reference_frequency_hf", 7000.0)
	await wait_frames(2)
	check_crossovers("after changing the reference frequencies")
	await step("crossovers moved while playing", 0.5)

	# Past THREE_EQ's 10-22000 Hz range, so the crossovers clamp
	VA.set_value(root.world, "reference_frequency_hf", 30000.0)
	await wait_frames(2)
	var crossovers: Array = VA.voice_eq_crossovers(root.world, leech)
	check(crossovers.size() == 4 and is_equal_approx(crossovers[1], 22000.0), "the muffling EQ's high crossover %s isn't clamped to 22000" % [crossovers])

# [direct low, direct high, send low, send high]
func check_crossovers(when: String) -> void:
	var lf: float = VA.get_value(root.world, "reference_frequency_lf")
	var hf: float = VA.get_value(root.world, "reference_frequency_hf")
	var crossovers: Array = VA.voice_eq_crossovers(root.world, leech)

	check(crossovers.size() == 4, "%s: expected 4 crossovers, got %s" % [when, crossovers])
	if crossovers.size() != 4:
		return

	for i in 4:
		var expected := lf if i % 2 == 0 else hf
		check(is_equal_approx(crossovers[i], expected), "%s: crossover %d is %s, expected %s" % [when, i, crossovers[i], expected])

func teardown() -> void:
	for property in original:
		VA.set_value(root.world, property, original[property])
	emitter.queue_free()
	await wait_raytraced()
