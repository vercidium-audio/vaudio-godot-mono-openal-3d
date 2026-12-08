# AI-created

extends "res://scenarios/lib/scenario.gd"

# FMOD's 3D rolloff comes after a voice's reverb send, so the send applies the voice's rolloff curve itself: a leech far from the listener sends less to the listener's reverb than one beside it, and moving only the listener swaps them. Changing the world's distance model while they play moves the send onto the new curve

# VADistanceModel values
const MODEL_NONE := 0
const MODEL_INVERSE := 1
const MODEL_LINEAR_CLAMPED := 4
const MODEL_EXPONENT_CLAMPED := 6

var near_emitter: Node
var far_emitter: Node
var near: Node
var far: Node
var original_listener_position
var original_distance_model

func _init() -> void:
	scene = REVERB_ROOM
	requires_backends = ["fmod"]
	backend_smoke = true

func setup() -> void:
	original_listener_position = root.listener.global_position
	original_distance_model = VA.get_value(root.world, "distance_model")
	near_emitter = add_emitter("NearEmitter", root.listener.global_position)
	far_emitter = add_emitter("FarEmitter", root.source.global_position)
	near = add_leech("Near", near_emitter)
	far = add_leech("Far", far_emitter)

	check(await wait_playing(near), "the near leech never started")
	check(await wait_playing(far), "the far leech never started")
	check(await wait_until(func(): return send_level(near) >= 0 and send_level(far) >= 0), "the leeches never sent to the listener's reverb")

func run() -> void:
	await wait_frames(2)
	var near_level := send_level(near)
	var far_level := send_level(far)
	check(far_level < near_level, "the far leech's reverb send (%f) isn't quieter than the near one's (%f)" % [far_level, near_level])
	await step("reverb from a near and a far source", 1.0)

	await check_distance_model_switch()

	# Only the listener moves, so the sources' own positions don't change
	root.listener.global_position = root.source.global_position
	await wait_frames(3)
	var moved_near := send_level(near)
	var moved_far := send_level(far)
	check(moved_far > far_level, "the far leech's reverb send (%f -> %f) didn't get louder when the listener moved to it" % [far_level, moved_far])
	check(moved_near < moved_far, "after the listener moved, the now-far leech's reverb send (%f) isn't quieter than the now-near one's (%f)" % [moved_near, moved_far])
	await step("listener moved to the far source", 1.0)

# Changing the world's distance model while the far leech plays moves its send level onto the new model's curve. None is the baseline, since it leaves only the voice's own gain
func check_distance_model_switch() -> void:
	const PROPERTIES := ["reference_distance", "max_distance", "rolloff_factor"]
	var original := {}
	for property in PROPERTIES:
		original[property] = VA.get_value(far, property)

	# Scaled to the distance, so every curve lands well between 0 and 1 in both 2D (pixels) and 3D (metres), and each model gives a different level (0.36, 0.18, 0.125)
	const ROLLOFF := 1.5
	var distance: float = root.listener.global_position.distance_to(far.global_position)
	var reference := distance / 4.0
	var max_distance := distance * 2.0
	VA.set_value(far, "reference_distance", reference)
	VA.set_value(far, "max_distance", max_distance)
	VA.set_value(far, "rolloff_factor", ROLLOFF)

	VA.set_value(root.world, "distance_model", MODEL_NONE)
	await wait_frames(2)
	var base := send_level(far)
	check(base > 0.0, "the far leech's reverb send (%f) isn't above 0 with no distance model" % base)

	for model in [MODEL_LINEAR_CLAMPED, MODEL_INVERSE, MODEL_EXPONENT_CLAMPED, MODEL_NONE]:
		VA.set_value(root.world, "distance_model", model)
		await wait_frames(2)
		var expected := base * curve_gain(model, distance, reference, max_distance, ROLLOFF)
		var actual := send_level(far)
		check(absf(actual - expected) <= 0.001 * base, "distance model %d: the far leech's reverb send is %f, expected %f" % [model, actual, expected])

	VA.set_value(root.world, "distance_model", original_distance_model)
	for property in original:
		VA.set_value(far, property, original[property])
	await step("distance model switched while playing", 1.0)

# The OpenAL distance models the FMOD backends sample into each voice's rolloff curve, for a distance between the reference and max distance
func curve_gain(model: int, distance: float, reference: float, max_distance: float, rolloff: float) -> float:
	match model:
		MODEL_INVERSE:
			return reference / (reference + rolloff * (distance - reference))
		MODEL_LINEAR_CLAMPED:
			return 1.0 - rolloff * (distance - reference) / (max_distance - reference)
		MODEL_EXPONENT_CLAMPED:
			return pow(distance / reference, -rolloff)
	return 1.0

func send_level(player: Node) -> float:
	return VA.reverb_send_level(root.world, player)

func add_emitter(node_name: String, position) -> Node:
	var node := VA.create_node(root.world, "VAEmitter")
	node.name = node_name
	VA.set_value(node, "use_listener_reverb", true)
	root.add_child(node)
	node.global_position = position
	return node

func add_leech(node_name: String, parent: Node) -> Node:
	var node := spawn_leech(node_name, parent)
	VA.set_value(node, "looping", true)
	VA.set_value(node, "autoplay", true)
	# The default (8) is wider than the 3D reverb room, and nothing attenuates inside it
	VA.set_value(node, "reference_distance", 1.0)
	return node

func teardown() -> void:
	root.listener.global_position = original_listener_position
	VA.set_value(root.world, "distance_model", original_distance_model)
	near_emitter.queue_free()
	far_emitter.queue_free()
	await wait_raytraced()
