# AI-created

extends "res://scenarios/lib/scenario.gd"

# The audio/vaudio/* settings: audio/vaudio/backend selects the running backend, the OpenAL-only settings have the openal_ prefix (the 1.11 names are gone), the FMOD ones fmod_, and only the selected backend's are shown in Project Settings. Switching the backend setting swaps which ones are shown. Native registers them at startup, mono only in the editor, so VA.register_project_settings does that for the game

const OPENAL_SETTINGS := ["openal_hrtf_enabled", "openal_hrtf", "openal_hrtf_folder", "openal_max_reverb_sends", "openal_max_mono_sources", "openal_max_stereo_sources"]
const FMOD_SETTINGS := ["fmod_library_path", "fmod_max_channels", "fmod_dsp_buffer_size"]
const SHARED_SETTINGS := ["backend", "output_device", "sample_rate"]
const REMOVED_SETTINGS := ["hrtf_enabled", "hrtf", "hrtf_folder", "max_reverb_sends", "max_mono_sources", "max_stereo_sources"]

const BACKEND_SETTING := "audio/vaudio/backend"

var original_backend := ""

func _init() -> void:
	backend_smoke = true

func run() -> void:
	VA.register_project_settings(root.world)

	original_backend = ProjectSettings.get_setting(BACKEND_SETTING)
	check(VA.backend_name(root.world) == original_backend, "the running backend is '%s', but %s is '%s'" % [VA.backend_name(root.world), BACKEND_SETTING, original_backend])
	check(VA.is_backend_initialised(root.world), "the %s backend didn't initialise" % original_backend)

	for setting in SHARED_SETTINGS:
		check(is_shown("audio/vaudio/" + setting), "audio/vaudio/%s isn't registered and shown" % setting)

	for setting in REMOVED_SETTINGS:
		check(not ProjectSettings.has_setting("audio/vaudio/" + setting), "the 1.11 setting audio/vaudio/%s is still registered" % setting)

	check_visibility(original_backend)

	# Only the settings change, the running backend stays until a restart
	var other := "FMOD" if original_backend == "OpenAL" else "OpenAL"
	await select_backend(other)
	check_visibility(other)

	await select_backend(original_backend)
	check_visibility(original_backend)

func teardown() -> void:
	if not original_backend.is_empty() and ProjectSettings.get_setting(BACKEND_SETTING) != original_backend:
		await select_backend(original_backend)

# Waits for settings_changed (emitted deferred) to update which settings are shown
func select_backend(backend: String) -> void:
	ProjectSettings.set_setting(BACKEND_SETTING, backend)
	await wait_until(func(): return is_shown("audio/vaudio/" + FMOD_SETTINGS[0]) == (backend == "FMOD"), 2000)

func check_visibility(selected: String) -> void:
	for setting in OPENAL_SETTINGS:
		check(is_shown("audio/vaudio/" + setting) == (selected == "OpenAL"), "audio/vaudio/%s should be shown only for OpenAL (%s selected)" % [setting, selected])

	for setting in FMOD_SETTINGS:
		check(is_shown("audio/vaudio/" + setting) == (selected == "FMOD"), "audio/vaudio/%s should be shown only for FMOD (%s selected)" % [setting, selected])

# Registered, and not hidden by set_as_internal
func is_shown(setting: String) -> bool:
	for property in ProjectSettings.get_property_list():
		if property.name == setting:
			return property.usage & PROPERTY_USAGE_EDITOR != 0
	return false
