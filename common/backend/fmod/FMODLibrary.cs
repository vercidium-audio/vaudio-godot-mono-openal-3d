// AI-created

using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Runtime.Loader;

namespace vaudio_godot_mono;

// Finds the user-supplied FMOD Core library. fmod.cs's DllImports bind by name to a module that's already loaded on Windows, so loading it here by full path decides which copy they use. On Linux/macOS a name only matches a loaded library's SONAME/install name, so the load context's ResolvingUnmanagedDll event hands them the loaded handle, without taking this assembly's DllImportResolver
internal static class FMODLibrary
{
    // The FMOD Engine 2.03 Linux library's SONAME, which libfmod.so links to. Must match VA_FMOD_LINUX_SONAME in the native plugin
    const string LinuxSoname = "libfmod.so.14";

    // The names to look for, the first being the one fmod.cs's DllImport("fmod") resolves to. Linux's libfmod.so is a symlink to the versioned file, which a copy may not keep
    static string[] FileNames => OperatingSystem.IsWindows() ? ["fmod.dll"] : OperatingSystem.IsMacOS() ? ["libfmod.dylib"] : ["libfmod.so", LinuxSoname];

    static IntPtr _handle;

    // Returns where FMOD was loaded from, or null with the folders that were searched in error
    internal static string Load(string libraryPathSetting, out string error)
    {
        error = null;
        string fileName = FileNames[0];

        // Another FMOD integration (or an earlier call) already loaded it, so share that runtime
        if (IsAlreadyLoaded())
            return "the already loaded module";

        List<string> searched = [];

        foreach (string path in CandidatePaths(libraryPathSetting))
        {
            searched.Add(path);

            if (File.Exists(path) && NativeLibrary.TryLoad(path, out IntPtr handle))
                return Loaded(handle, path);
        }

        // The OS search (PATH etc.)
        if (NativeLibrary.TryLoad(fileName, out IntPtr systemHandle))
            return Loaded(systemHandle, $"the system search path ({fileName})");

        error = $"Failed to load the FMOD library {fileName}, so the FMOD backend can't play audio. FMOD isn't shipped with vaudio: copy {fileName} from the FMOD Engine (FMOD Studio API) 2.03.x install into the project folder or beside the game's executable, or set audio/vaudio/fmod_library_path. Searched: {string.Join(", ", searched)}";
        return null;
    }

    static string Loaded(IntPtr handle, string from)
    {
        _handle = handle;
        AssemblyLoadContext.GetLoadContext(typeof(FMODLibrary).Assembly).ResolvingUnmanagedDll += (_, name) => name == FMOD.VERSION.dll ? _handle : IntPtr.Zero;
        return from;
    }

    static IEnumerable<string> CandidatePaths(string libraryPathSetting)
    {
        // The project folder, when running from the editor or `godot --path`
        if (!OS.HasFeature("template"))
            foreach (string path in FolderPaths(ProjectSettings.GlobalizePath("res://")))
                yield return path;

        foreach (string path in FolderPaths(Path.GetDirectoryName(OS.GetExecutablePath()) ?? ""))
            yield return path;

        if (string.IsNullOrEmpty(libraryPathSetting))
            yield break;

        // The library itself, or the folder holding it, or FMOD's api/core/lib folder with a subfolder per architecture
        string setting = ProjectSettings.GlobalizePath(libraryPathSetting);
        if (!Directory.Exists(setting))
        {
            yield return setting;
            yield break;
        }

        if (ArchFolder() is string arch)
            foreach (string path in FolderPaths(Path.Combine(setting, arch)))
                yield return path;

        foreach (string path in FolderPaths(setting))
            yield return path;
    }

    static IEnumerable<string> FolderPaths(string folder) => FileNames.Select(name => Path.Combine(folder, name));

    // FMOD's api/core/lib subfolder for this process. Its macOS library is universal, with no subfolders. Must match VABackendExportPlugin.gd's _fmod_arch_folder
    static string ArchFolder() => (OperatingSystem.IsWindows(), OperatingSystem.IsLinux(), RuntimeInformation.ProcessArchitecture) switch
    {
        (true, _, Architecture.X64) => "x64",
        (true, _, Architecture.Arm64) => "arm64",
        (true, _, Architecture.X86) => "x86",
        (_, true, Architecture.X64) => "x86_64",
        (_, true, Architecture.Arm64) => "arm64",
        (_, true, Architecture.X86) => "x86",
        (_, true, Architecture.Arm) => "arm",
        _ => null,
    };

    static bool IsAlreadyLoaded()
    {
        if (_handle != IntPtr.Zero)
            return true;

        if (!OperatingSystem.IsWindows())
            return false;

        IntPtr handle = GetModuleHandleW(FileNames[0]);
        if (handle == IntPtr.Zero)
            return false;

        Loaded(handle, null);
        return true;
    }

    [DllImport("kernel32", CharSet = CharSet.Unicode)]
    static extern IntPtr GetModuleHandleW(string moduleName);
}
