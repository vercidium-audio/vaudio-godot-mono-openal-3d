# AI-created

@tool
extends EditorExportPlugin

const VAOpenALLibrary = preload("VAOpenALLibrary.gd")
const VAProjectSettings = preload("VAProjectSettings.gd")

# Ships the selected audio backend's library beside the exported executable, where the backend loads it from.
# OpenAL: the addon's OpenAL Soft, plus the .mhr files in audio/vaudio/openal_hrtf_folder (they aren't Godot resources, so exports skip them unless they're added to the include filter by hand).
# FMOD: the user's own FMOD library, since vaudio doesn't ship FMOD

func _get_name() -> String:
	return "VABackendExportPlugin"

func _addon_root() -> String:
	return get_script().resource_path.get_base_dir().get_base_dir().get_base_dir()

func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
	match VAProjectSettings.selected_backend():
		"OpenAL":
			_export_openal(features)
			_export_hrtf()
		"FMOD":
			_export_fmod(features)

func _export_openal(features: PackedStringArray) -> void:
	var os_name := VAOpenALLibrary.get_feature_os(features)
	var library_path := VAOpenALLibrary.get_library_path(_addon_root(), os_name, VAOpenALLibrary.get_feature_arch(features))

	if library_path.is_empty():
		push_warning("[vaudio] OpenAL Soft isn't available for this export platform (%s), so the exported game will have no audio" % ", ".join(features))
		return

	if not FileAccess.file_exists(library_path):
		push_error("[vaudio] %s is missing, so the exported game will have no audio. Copy OpenAL Soft into %s" % [library_path, ProjectSettings.globalize_path(library_path.get_base_dir())])
		return

	add_shared_object(library_path, PackedStringArray(), "")

func _export_hrtf() -> void:
	var folder: String = ProjectSettings.get_setting("audio/vaudio/openal_hrtf_folder", "res://hrtf")

	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return

	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() != "mhr":
			continue

		var file_path := folder.path_join(file)
		add_file(file_path, FileAccess.get_file_as_bytes(file_path), false)

# The names FMODLibrary.cs loads at runtime, the first being the one exports use. Linux's libfmod.so is a symlink to the versioned file (FMODLibrary.cs's LinuxSoname), which a copy may not keep
static func _fmod_library_names(os_name: String) -> PackedStringArray:
	match os_name:
		"windows":
			return PackedStringArray(["fmod.dll"])
		"linux":
			return PackedStringArray(["libfmod.so", "libfmod.so.14"])
		"macos":
			return PackedStringArray(["libfmod.dylib"])

	return PackedStringArray()

# FMOD's api/core/lib subfolder for an architecture. Its macOS library is universal, with no subfolders. Must match FMODLibrary.cs's ArchFolder
static func _fmod_arch_folder(os_name: String, arch: String) -> String:
	match [os_name, arch]:
		["windows", "x86_64"]:
			return "x64"
		["windows", "arm64"], ["linux", "arm64"]:
			return "arm64"
		["linux", "x86_64"]:
			return "x86_64"

	return ""

static func _fmod_folder_paths(folder: String, names: PackedStringArray) -> PackedStringArray:
	var paths := PackedStringArray()
	for library_name in names:
		paths.append(folder.path_join(library_name))
	return paths

# A Windows or Linux library's architecture (Godot's names), or "" when it can't tell (e.g. a universal macOS library)
static func _binary_arch(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 64:
		return ""

	var head := file.get_buffer(64)

	# PE: the machine field follows the "PE\0\0" signature e_lfanew points at
	if head[0] == 0x4D and head[1] == 0x5A:
		file.seek(head.decode_u32(0x3C))
		if file.get_32() != 0x00004550:
			return ""
		match file.get_16():
			0x8664:
				return "x86_64"
			0xAA64:
				return "arm64"
			0x014C:
				return "x86_32"
		return ""

	# ELF: e_machine
	if head[0] == 0x7F and head[1] == 0x45 and head[2] == 0x4C and head[3] == 0x46:
		match head.decode_u16(18):
			0x3E:
				return "x86_64"
			0xB7:
				return "arm64"
			0x03:
				return "x86_32"
			0x28:
				return "arm32"

	return ""

# Looks in the project folder, then audio/vaudio/fmod_library_path (the library, its folder, or FMOD's api/core/lib with a subfolder per architecture), skipping libraries built for another architecture. The one found is copied under the first name FMODLibrary.cs loads, which also turns Linux's libfmod.so symlink into the real file
func _export_fmod(features: PackedStringArray) -> void:
	var os_name := VAOpenALLibrary.get_feature_os(features)
	var arch := VAOpenALLibrary.get_feature_arch(features)
	var names := _fmod_library_names(os_name)

	if names.is_empty():
		push_warning("[vaudio] FMOD isn't supported on this export platform (%s), so the exported game will have no audio" % ", ".join(features))
		return

	var candidates := _fmod_folder_paths(ProjectSettings.globalize_path("res://"), names)

	var setting: String = ProjectSettings.get_setting("audio/vaudio/fmod_library_path", "")
	if not setting.is_empty():
		var path := ProjectSettings.globalize_path(setting)
		if DirAccess.dir_exists_absolute(path):
			var arch_folder := _fmod_arch_folder(os_name, arch)
			if not arch_folder.is_empty():
				candidates.append_array(_fmod_folder_paths(path.path_join(arch_folder), names))
			candidates.append_array(_fmod_folder_paths(path, names))
		else:
			candidates.append(path)

	var wrong_arch := PackedStringArray()

	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue

		var library_arch := _binary_arch(candidate)
		if not library_arch.is_empty() and not arch.is_empty() and library_arch != arch:
			wrong_arch.append("%s (%s)" % [candidate, library_arch])
			continue

		var staged_dir := ProjectSettings.globalize_path("res://.godot/vaudio/export").path_join("%s-%s" % [os_name, arch])
		var staged := staged_dir.path_join(names[0])
		DirAccess.make_dir_recursive_absolute(staged_dir)
		var file := FileAccess.open(staged, FileAccess.WRITE)
		if file == null:
			push_error("[vaudio] Couldn't write %s, so the FMOD library isn't in the export" % staged)
			return

		file.store_buffer(FileAccess.get_file_as_bytes(candidate))
		file.close()
		add_shared_object(staged, PackedStringArray(), "")
		return

	var skipped := "" if wrong_arch.is_empty() else ". Skipped the libraries for another architecture than %s: %s" % [arch, ", ".join(wrong_arch)]
	push_warning("[vaudio] The FMOD library %s wasn't found, so it isn't included in the export. Copy it from the FMOD Engine (FMOD Studio API) 2.03.x install beside the exported game's executable, or the game will have no audio. Searched: %s%s" % [names[0], ", ".join(candidates), skipped])
