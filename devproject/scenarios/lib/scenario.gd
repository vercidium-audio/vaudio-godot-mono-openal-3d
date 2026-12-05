# AI-created

extends RefCounted

# Base class for devproject test scenarios, run by lib/runner.gd. Override setup/run/teardown - each may be a coroutine. teardown must restore the scene so scenarios stay order-independent.

# Hides the C# (PascalCase properties, GainHF) vs native (snake_case, get_muffling_gain_hf()) naming differences, so scenarios are identical across the pair
const VA := preload("res://scenarios/lib/va.gd")

# 2D/3D geometry helpers with matching signatures
const DIM := preload("res://scenarios/lib/dim.gd")

# In --listen mode each step is stretched by this factor so it can be judged by ear
const LISTEN_STRETCH := 4.0

# Scene the runner switches to before setup(), set in _init() to override. Both scenes' roots use test_controller.gd, so root.listener/source/world work in either
const TEST_SCENE := "res://test_scene.tscn"
const REVERB_ROOM := "res://reverb_room.tscn"
var scene := TEST_SCENE

var root: Node
var listen := false
var failure := ""

# Set by skip(), when the machine can't run this scenario (e.g. no capture device). The runner prints SKIP instead of PASS
var skipped := ""

# Substrings of errors/warnings this scenario deliberately triggers - see expect_error()/expect_warning()
var expected_errors: PackedStringArray = []
var expected_warnings: PackedStringArray = []

# How many times each expected_warnings entry must be logged, or -1 for at least once
var expected_warning_counts: PackedInt32Array = []

# Raytrace passes to wait after a material/ray change before reading reverb results
const SETTLE_PASSES := 10

# See wait_grouped_reverb_count() and wait_grouped_reverb_baseline()
const GROUPED_REVERB_TIMEOUT_MS := 10000
const GROUPED_REVERB_STABLE_MS := 2000

# Seconds before the runner gives up on this scenario and fails the run, before the listen stretch is applied
var timeout_seconds := 60.0

# Audio backends (runner.gd --backend=) this scenario can run on, or empty for any. The runner skips it on the others
var requires_backends: PackedStringArray = []

# Drives playback through the audio backend, so it's in the --backend-smoke pass that checks each non-default backend
var backend_smoke := false

# Runs only when the backend's library was deliberately left out (runner.gd --missing-backend-lib, from godottest --no-fmod-lib), and every other scenario is skipped then
var missing_backend_lib := false

func setup() -> void:
	pass

func run() -> void:
	pass

func teardown() -> void:
	pass

# Records the first failure only, so the reason printed is the root cause rather than a knock-on effect
func fail(reason: String) -> void:
	if failure.is_empty():
		failure = reason

# Call before triggering an error on purpose. The runner fails the scenario if no error containing this text is logged, and godottest.cs stops treating matching ERROR lines as failures
func expect_error(substring: String) -> void:
	expected_errors.append(substring)
	print("[devproject] EXPECT_ERROR %s" % substring)

# Call before triggering a warning on purpose. The runner fails the scenario if no warning containing this text is logged, or with count >= 0 if it isn't logged exactly that many times - warnings never fail a run otherwise, so there's nothing for godottest.cs to ignore
func expect_warning(substring: String, count := -1) -> void:
	expected_warnings.append(substring)
	expected_warning_counts.append(count)

# Call from run() and return when the machine can't run this scenario. A failure recorded before or after still fails it
func skip(reason: String) -> void:
	skipped = reason

func check(condition: bool, reason: String) -> void:
	if not condition:
		fail(reason)

func duration(seconds: float) -> float:
	return seconds * LISTEN_STRETCH if listen else seconds

# Waits for a timed step, printing what to listen for first in --listen mode
func step(banner: String, seconds: float) -> void:
	if listen:
		print(">> %s" % banner)
	await root.get_tree().create_timer(duration(seconds)).timeout

func wait_frames(count: int) -> void:
	for i in count:
		await root.get_tree().process_frame

# Waits for fresh results after changing the scene. Two passes, because the pass already in flight when the change was made may have started before it
func wait_raytraced(passes := 2) -> void:
	var target: int = VA.raytrace_count(root.world) + passes
	while VA.raytrace_count(root.world) < target:
		await root.get_tree().process_frame

# Waits for fresh results after a change, then prints and returns the source's (muffling LF, muffling HF). Defaults to the scene's own source
func measure_muffling(label: String, banner: String, source: Node = null) -> Vector2:
	if source == null:
		source = root.source
	await wait_raytraced(SETTLE_PASSES)
	await step(banner, 1.0)
	var muffling := Vector2(VA.muffling_lf(source), VA.muffling_hf(source))
	print("[devproject] %s -> muffling LF %.4f HF %.4f" % [label, muffling.x, muffling.y])
	return muffling

# Adds a looping, autoplaying VASource that plays the scene source's streams. Freed emitters linger until their reverb tails finish - see wait_grouped_reverb_count()
func spawn_source(source_name: String, position, scattering_seed: int, looping := true, autoplay := true, raytrace_once := false) -> Node:
	var source := VA.create_node(root.world, "VASource")
	source.name = source_name
	source.position = position
	VA.set_value(source, "streams", VA.get_value(root.source, "streams"))
	VA.set_value(source, "looping", looping)
	VA.set_value(source, "autoplay", autoplay)
	VA.set_value(source, "reverb_ray_count", 64)
	VA.set_value(source, "reverb_bounce_count", 64)
	VA.set_value(source, "scattering_seed", scattering_seed)
	VA.set_value(source, "raytrace_once", raytrace_once)
	root.add_child(source)
	return source

# Adds a VASourceLeech under parent that plays the scene source's streams
func spawn_leech(node_name: String, parent: Node) -> Node:
	var node := VA.create_node(root.world, "VASourceLeech")
	node.name = node_name
	VA.set_value(node, "streams", VA.get_value(root.source, "streams"))
	parent.add_child(node)
	return node

# Freed emitters stay in the world until their reverb tails finish, so this polls for the grouped reverb count to reach target rather than waiting a fixed number of passes. Fails the scenario if it never does, so a teardown that leaves groups behind is blamed instead of the next scenario. Returns the last count seen
func wait_grouped_reverb_count(target: int, timeout_ms := GROUPED_REVERB_TIMEOUT_MS) -> int:
	var started := Time.get_ticks_msec()
	var count := VA.grouped_reverb_count(root.world)
	while count != target and Time.get_ticks_msec() - started < timeout_ms:
		await wait_raytraced()
		count = VA.grouped_reverb_count(root.world)
	check(count == target, "grouped reverb count %d didn't return to %d within %d s" % [count, target, timeout_ms / 1000])
	return count

# Scenes are reused between scenarios, so an earlier scenario's freed emitters can still be in the grouped reverb blend. Waits until the count has held for GROUPED_REVERB_STABLE_MS before returning it as the baseline
func wait_grouped_reverb_baseline(timeout_ms := GROUPED_REVERB_TIMEOUT_MS) -> int:
	await wait_raytraced(SETTLE_PASSES)
	var started := Time.get_ticks_msec()
	var count := VA.grouped_reverb_count(root.world)
	var stable_since := started
	while Time.get_ticks_msec() - stable_since < GROUPED_REVERB_STABLE_MS:
		if Time.get_ticks_msec() - started >= timeout_ms:
			fail("grouped reverb count never settled within %d s, last count %d" % [timeout_ms / 1000, count])
			break
		await wait_raytraced()
		var latest := VA.grouped_reverb_count(root.world)
		if latest != count:
			count = latest
			stable_since = Time.get_ticks_msec()
	return count

# For sources created or moved at runtime - waits until the listener has actually raytraced them, not just until any pass completes
func wait_raytraced_by_listener(source: Node) -> void:
	while not VA.is_raytraced_by_listener(source):
		await root.get_tree().process_frame

# The Standard plugin autoplays once the source is raytraced, but only starts once its streams finish decoding on a worker thread, so is_playing() can lag a few frames behind. Returns whether it started before the timeout
func wait_playing(source: Node, timeout_ms := 5000) -> bool:
	return await wait_until(func(): return VA.is_playing(source), timeout_ms)

# Polls condition once per frame. Returns whether it became true before the timeout
func wait_until(condition: Callable, timeout_ms := 5000) -> bool:
	var started := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - started < timeout_ms:
		await root.get_tree().process_frame
	return condition.call()
