# Vercidium Audio

3D raytraced audio plugin for Mono Godot 4 with realistic muffling, reverb, ambience and visualisation. Plays sound through OpenAL Soft or FMOD Core, for spatialisation, filters and effects.

For Standard Godot (not C#), please use [this plugin](https://github.com/vercidium-audio/vaudio-godot-native-3d/releases).

## Features

- Muffle sounds in real time
- Accurate reverb in any environment
- Innovative event-based raytracing system
- Realistic energy-based model using materials
- Dynamic scene updates - automatically handles moving objects

## Requirements

This repository requires Vercidium Audio v1.12.1 and either OpenAL Soft or FMOD:
- Vercidium Audio SDK from [vercidium.com](https://vercidium.com)
- OpenAL Soft 1.25.2 from [github.com/kcat/openal-soft](https://github.com/kcat/openal-soft/releases/tag/1.25.2). Linux, Mac and ARM64 libraries are available in the latest [Releases](/releases)
- FMOD Engine 2.03.x from [fmod.com/download](https://www.fmod.com/download)

Windows (x64 and ARM64), Linux (x64 and ARM64) and macOS (universal: Apple Silicon and Intel) are supported. The Windows ARM64 build needs the ARM64 Visual C++ redistributable.

> Please note that the Vercidium Audio SDK is not free for commercial use. See [vercidium.com/eula](https://vercidium.com/eula)

## References
- [Vercidum Audio documentation](https://vercidium.com/docs)

## Installation

Setup instructions are [available here](https://vercidium.com/docs/godot/getting-started).

### 1. Copy DLL

Copy `vaudio.dll` and `vaudio.xml` from the `3d/dotnet/dev/` folder in the Vercidium Audio SDK, to the `addons/vaudio-godot-mono-3d/bin/` folder.

The dev `vaudio.dll` renders to a separate debug window. Copy the files from the SDK's `3d/debug-window/{platform}/` folder (e.g. `vaudio-debug-window.exe` and `glfw3.dll` for `windows`) to the `addons/vaudio-godot-mono-3d/bin/{platform}/` folder, for each platform you develop on. The production `vaudio.dll` doesn't use them, so you don't need them in your exported game.

### 2. Enable the Plugin

1. Open your project in Godot
2. Ensure your C# solution is created: `Project > Tools > C# > Create C# Solution`
3. Enable `Vercidium Audio` in `Project > Project Settings > Plugins`
4. Build the C# solution (Alt + B, or hammer icon in the top right)

You should then see a `[vaudio-godot-mono-3d] Vercidium Audio (vaudio) plugin enabled` log in Godot's output window.

### 3. Automatic Dependency Setup

The plugin setup script in `addons/vaudio-godot-mono-3d/plugin.gd` will perform some setup logic for you.

It will add the `vaudio.dll` reference, `AllowUnsafeBlocks` (needed to buffer audio data to the backend), and an audio backend block to your project's `.csproj` file:

```xml
<ItemGroup>
    <Reference Include="vaudio">
        <HintPath>addons\vaudio-godot-mono-3d\bin\vaudio.dll</HintPath>
    </Reference>
</ItemGroup>

<!-- vaudio audio backend (managed by the vaudio plugin) -->
...
<!-- end vaudio audio backend -->
```

The backend block reads `audio/vaudio/backend` from `project.godot` when building, so only the selected backend's code is compiled, and the `openal_soft_bindings` NuGet package is only referenced for OpenAL Soft. Don't edit the block, the plugin rewrites it. The `.csproj` doesn't change when you switch backend, just rebuild.

OpenAL Soft is loaded from `addons/vaudio-godot-mono-3d/bin/{platform}/` when the game starts, so it doesn't need to be copied anywhere. The platform folders match the Vercidium Audio SDK's:

| Folder | Library |
|---|---|
| `bin/windows/` | `soft_oal.dll` (Windows x64) |
| `bin/windows-arm64/` | `soft_oal.dll` (Windows ARM64) |
| `bin/linux/` | `libopenal.so.1` (Linux x64) |
| `bin/linux-arm64/` | `libopenal.so.1` (Linux ARM64) |
| `bin/mac/` | `libopenal.1.dylib` (macOS universal) |

When you export your game, the plugin also copies the export platform's OpenAL Soft library beside the exported executable.

### 4. Project Settings

These settings should now be visible in the `Project > Project Settings > General > Audio > Vaudio` section:

- `backend` - the audio library sounds play through: `OpenAL` or `FMOD`. Rebuild the C# project and restart Godot after changing it
- `output_device` - which device to use for playback (speakers, headphones, etc)
- `sample_rate` - device sample rate, or "System Default"

Settings for one backend are hidden while the other is selected:

- `openal_hrtf_enabled`, `openal_hrtf`, `openal_hrtf_folder` - HRTF for improved spatialisation
- `openal_max_reverb_sends` - max number of reverb effects per source. Keep it at 1.
- `openal_max_mono_sources`, `openal_max_stereo_sources` - OpenAL Soft source limits
- `fmod_library_path` - the FMOD library, or a folder holding it (see [Using FMOD](#5-using-fmod))
- `fmod_max_channels` - the most sounds FMOD tracks at once
- `fmod_dsp_buffer_size` - samples per mix buffer

The `output_device` setting should show a real device name once you've enabled the plugin, rather than just "System Default".

Other settings like master volume, distance model, meters per unit are set on the `VAWorld` node.

### 5. Using FMOD

To play sound through FMOD Core instead of OpenAL Soft:

1. Set `backend` to `FMOD` in `Project > Project Settings > General > Audio > Vaudio`
2. Rebuild the C# project (Alt + B) and restart Godot. Do this again whenever you switch backend
3. Copy the FMOD Core library from an FMOD Engine 2.03.x install ([fmod.com/download](https://www.fmod.com/download)) into your project folder, beside `project.godot`:

| Platform | File in the FMOD Engine |
|---|---|
| Windows x64 | `api/core/lib/x64/fmod.dll` |
| Windows ARM64 | `api/core/lib/arm64/fmod.dll` |
| Linux x64 | `api/core/lib/x86_64/libfmod.so` |
| Linux ARM64 | `api/core/lib/arm64/libfmod.so` |
| macOS (universal) | `api/core/lib/libfmod.dylib` |

Currently only FMOD 2.03.x is supported. Instead of copying the library, you can set `audio/vaudio/fmod_library_path` to it, or to the FMOD Engine's `api/core/lib` folder (the subfolder matching the current architecture is used). On Linux, `libfmod.so` is a symlink, so copy the real file with `cp -L`. On macOS, remove the quarantine flag from a downloaded library first: `xattr -d com.apple.quarantine libfmod.dylib`.

When you export, the plugin copies the library for the export's platform and architecture beside the exported game, or prints a warning if it can't find one. See [Using FMOD](https://vercidium.com/docs/godot/getting-started#using-fmod) for details.

## Visual Studio

To run your Godot project from Visual Studio, click the small dropdown arrow next to `your_game` and click `your_game Debug Properties`.

Create a new launch profile by clicking the green icon in the top left, and rename it to `Godot`. Then set:
- the executable path
- command line parameters to `--path, --verbose`
- working directory to `.`

![Godot debug properties in visual studio](docs/godot_visual_studio.png)

Then close the window, click the same small dropdown arrow, and select `Godot`. Use this launch profile from now on.

## Licencing

The Vercidium Audio SDK is free for non-commercial products only. To purchase a licence for commercial use, head over to the [Vercidium Audio website](https://vercidium.com).

This plugin uses OpenAL Soft, which is licensed under LGPL v2.1. Source is available at https://github.com/kcat/openal-soft.

FMOD is made by Firelight Technologies and isn't included in this plugin. Shipping a game that uses FMOD requires accepting the FMOD EULA and/or an FMOD licence. See [fmod.com/licensing](https://www.fmod.com/licensing).
