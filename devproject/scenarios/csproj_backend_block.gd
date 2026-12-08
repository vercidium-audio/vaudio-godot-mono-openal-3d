# AI-created

extends "res://scenarios/lib/scenario.gd"

# VACsproj.update, which the editor plugin runs on the user's .csproj: adds the vaudio.dll reference, the unsafe/docs PropertyGroup and the backend block to a new Godot .csproj, replaces an older backend block, and migrates a 1.11 .csproj (unconditional openal_soft_bindings, the old addon folder). Runs on fixture strings only, the devproject's .csproj is only read

const HEADER := """<Project Sdk="Godot.NET.Sdk/4.7.0">
    <PropertyGroup>
        <TargetFramework>net8.0</TargetFramework>
        <EnableDynamicLoading>true</EnableDynamicLoading>
        <RootNamespace>fixture</RootNamespace>
    </PropertyGroup>"""

# What the 1.11 plugin added, with {addon} being its addon folder, vaudio-godot-mono-openal-{2d,3d}
const OLD_ADDITIONS := """

    <PropertyGroup>
        <AllowUnsafeBlocks>true</AllowUnsafeBlocks>
        <GenerateDocumentationFile>true</GenerateDocumentationFile>
        <NoWarn>$(NoWarn);1591</NoWarn>
    </PropertyGroup>

    <ItemGroup>
        <Reference Include="vaudio">
            <HintPath>addons\\{addon}\\bin\\vaudio.dll</HintPath>
        </Reference>
    </ItemGroup>"""

const OLD_BINDINGS := """

    <ItemGroup>
        <PackageReference Include="openal_soft_bindings" Version="1.0.10" />
    </ItemGroup>"""

# A pre-release 1.12 block: older bindings, no FMOD line, different indentation
const OLD_BLOCK := """
  <!-- vaudio audio backend (managed by the vaudio plugin) -->
  <ItemGroup>
    <PackageReference Include="openal_soft_bindings" Version="1.0.9" Condition="'$(VaudioBackend)' == 'OpenAL'" />
  </ItemGroup>
  <!-- end vaudio audio backend -->"""

var csproj: GDScript
var addon_name := ""

func run() -> void:
	csproj = load(VA.addon_dir(root.world) + "/common/editor/VACsproj.gd")
	addon_name = VA.addon_dir(root.world).get_file()

	var block: String = csproj._backend_block(addon_name)
	var current := HEADER + OLD_ADDITIONS.replace("{addon}", addon_name) + "\n\n" + block + "\n</Project>"

	# A new Godot .csproj, with Windows line endings too
	var fresh := HEADER + "\n</Project>\n"
	check_updated("new .csproj", fresh)
	check_updated("new .csproj (CRLF)", fresh.replace("\n", "\r\n"))

	# Already up to date
	check(csproj.update(current, addon_name) == current, "an up to date .csproj was changed")

	# Replaces an older block in place
	var older := HEADER + OLD_ADDITIONS.replace("{addon}", addon_name) + "\n" + OLD_BLOCK + "\n</Project>"
	check_equal("older block", csproj.update(older, addon_name), current)

	# 1.11 .csproj
	var legacy_addon := addon_name.replace("vaudio-godot-mono-", "vaudio-godot-mono-openal-")
	var legacy := HEADER + OLD_ADDITIONS.replace("{addon}", legacy_addon) + OLD_BINDINGS + "\n</Project>\n"
	check_equal("1.11 .csproj", csproj.update(legacy, addon_name), current + "\n")
	check_updated("1.11 .csproj (CRLF)", legacy.replace("\n", "\r\n"))

	# Not a .csproj the plugin can edit
	check(csproj.update("<Project>", addon_name) == "<Project>", "a .csproj without </Project> was changed")

	# The block doesn't depend on the selected backend, so switching backend leaves the .csproj alone (it only needs a rebuild)
	var backend_setting := "audio/vaudio/backend"
	var original_backend: String = ProjectSettings.get_setting(backend_setting, "OpenAL")
	for backend in ["FMOD", "OpenAL"]:
		ProjectSettings.set_setting(backend_setting, backend)
		check(csproj.update(current, addon_name) == current, "the .csproj changed after selecting %s" % backend)
	ProjectSettings.set_setting(backend_setting, original_backend)

	# The devproject's own .csproj is already up to date, so the plugin never rewrites it
	var devproject_path := "res://%s.csproj" % ProjectSettings.get_setting("application/config/name")
	var devproject := FileAccess.get_file_as_string(devproject_path)
	check(not devproject.is_empty(), "couldn't read %s" % devproject_path)
	check(csproj.update(devproject, addon_name) == devproject, "the devproject's .csproj isn't up to date")

# Checks the vaudio parts are there exactly once and current, and that updating again changes nothing
func check_updated(label: String, content: String) -> void:
	var updated: String = csproj.update(content, addon_name)
	var hint_path := "<HintPath>addons\\%s\\bin\\vaudio.dll</HintPath>" % addon_name

	check(updated.count(hint_path) == 1, "%s: the vaudio.dll reference to the %s addon isn't there exactly once" % [label, addon_name])
	check(updated.count("<AllowUnsafeBlocks>") == 1, "%s: AllowUnsafeBlocks isn't there exactly once" % label)
	check(updated.count(csproj._backend_block(addon_name)) == 1, "%s: the current backend block isn't there exactly once" % label)
	check(updated.count(csproj.BACKEND_BEGIN) == 1 and updated.count(csproj.BACKEND_END) == 1, "%s: more than one backend block" % label)
	check(updated.count("openal_soft_bindings") == 1, "%s: openal_soft_bindings is referenced outside the backend block" % label)
	check(updated.strip_edges().ends_with("</Project>"), "%s: doesn't end with </Project>" % label)
	check(csproj.update(updated, addon_name) == updated, "%s: updating it a second time changed it" % label)

func check_equal(label: String, actual: String, expected: String) -> void:
	if actual != expected:
		fail("%s: expected\n%s\n---- got\n%s" % [label, expected, actual])
