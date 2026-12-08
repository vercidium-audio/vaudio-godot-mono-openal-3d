# AI-created

extends "res://scenarios/lib/scenario.gd"

# Fully recreates the OpenAL device (the fallback when it can't be reopened or reset in place), which destroys every AL object. Sources release their sounds before the old device goes, so no stale IDs are left to hit objects on the new device. Looping sources restart, non-looping ones stay stopped, and open streams reopen

const SEED := 20261201
const FREQUENCY := 44100

var one_shot: Node
var stream: Node

func _init() -> void:
	requires_backends = ["openal"]

func run() -> void:
	await wait_raytraced_by_listener(root.source)
	check(await wait_playing(root.source), "looping source isn't playing before recreating the device")

	one_shot = spawn_source("OneShot", root.source.position, SEED, false, true)
	await wait_raytraced_by_listener(one_shot)
	check(await wait_playing(one_shot), "non-looping source isn't playing before recreating the device")

	stream = VA.create_node(root.world, "VAStreamSource")
	stream.name = "Stream"
	stream.position = root.source.position
	root.add_child(stream)
	check(VA.open_stream(stream, VA.PCM_MONO16, FREQUENCY), "open_stream failed")
	await wait_raytraced_by_listener(stream)
	VA.push_audio_data(stream, sine_wave(1.0))
	check(await wait_playing(stream), "stream isn't playing before recreating the device")

	var errors_before := VA.backend_error_count(root.world)
	check(VA.recreate_device(root.world), "recreate_device() failed")

	check(not VA.is_playing(one_shot), "non-looping source is still playing after recreating the device")
	check(VA.is_stream_open(stream), "stream was closed by recreating the device")

	VA.push_audio_data(stream, sine_wave(2.0))
	check(await wait_playing(stream), "stream didn't play on the new device")
	check(await wait_playing(root.source), "looping source didn't restart after recreating the device")
	await step("looping source and stream playing on the new device", 1.0)

	# Stopping sources on the new device must not touch the other's AL objects
	VA.stop(root.source)
	await step("stream playing after stopping the looping source", 0.5)
	check(VA.is_playing(stream), "stream stopped when the looping source was stopped")
	check(not VA.is_playing(one_shot), "non-looping source restarted after recreating the device")

	check(VA.backend_error_count(root.world) == errors_before, "the backend logged %d errors after recreating the device" % (VA.backend_error_count(root.world) - errors_before))

func teardown() -> void:
	if one_shot:
		one_shot.queue_free()
	if stream:
		VA.close_stream(stream)
		stream.queue_free()
	VA.play(root.source)

func sine_wave(seconds: float) -> PackedByteArray:
	var frames := int(FREQUENCY * seconds)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		data.encode_s16(i * 2, int(sin(TAU * 440.0 * i / FREQUENCY) * 8000.0))
	return data
