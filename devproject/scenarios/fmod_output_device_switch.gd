# AI-created

extends "res://scenarios/lib/scenario.gd"

# Switches the FMOD output device at runtime (what changing output_device does) to each listed device, an unknown one and back to System Default, while a looping source plays. FMOD moves playing sounds to the new driver itself, so the source must keep playing and its playback time keep moving after every switch, with no backend errors. A machine with one device still switches to it by name and back

const DEFAULT_DEVICE := "System Default"
const UNKNOWN_DEVICE := "vaudio test device that doesn't exist"

func _init() -> void:
	requires_backends = ["fmod"]
	backend_smoke = true

func run() -> void:
	await wait_raytraced_by_listener(root.source)
	check(await wait_playing(root.source), "the looping source isn't playing before switching devices")

	var devices := VA.output_devices(root.world)
	print("[devproject] output devices: %s" % ", ".join(devices))
	check(not devices.is_empty(), "FMOD listed no output devices")

	for device in devices:
		await switch_to(device)

	# An unknown name falls back to the system default with one warning, rather than an error
	expect_warning("wasn't found", 1)
	await switch_to(UNKNOWN_DEVICE)

	await switch_to(DEFAULT_DEVICE)

func switch_to(device: String) -> void:
	check(VA.set_output_device(root.world, device), "set_output_device('%s') failed" % device)
	var before := VA.playback_time(root.source)
	await step("looping source playing on '%s'" % device, 0.5)
	check(VA.is_playing(root.source), "the looping source stopped after switching to '%s'" % device)
	check(VA.playback_time(root.source) != before, "the playback time didn't move after switching to '%s'" % device)

func teardown() -> void:
	VA.set_output_device(root.world, DEFAULT_DEVICE)
