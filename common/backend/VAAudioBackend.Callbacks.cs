// AI-created

namespace vaudio_godot_mono_openal;

// Implemented by nodes that own backend objects. When the device is fully recreated (or shut down), every voice, sound and reverb effect becomes invalid, so owners release them while the old device still exists and rebuild them once the new one is open. Voices are released before effects, since an effect can't be deleted while a voice still sends to it, and effects come back before voices restart
internal interface IVADeviceListener
{
    void ReleaseVoices()
    {
    }

    void ReleaseEffects()
    {
    }

    void RecreateEffects()
    {
    }

    void RecreateVoices()
    {
    }
}

public static partial class VAAudioBackend
{
    // Callbacks for when the device is destroyed (e.g. when switching audio devices)
    static HashSet<Action> OnDeviceDestroyedCallbacks = [];

    // Callbacks for when the device is recreated (e.g. after switching audio devices)
    static HashSet<Action> OnDeviceRecreatedCallbacks = [];

    // Nodes register when they enter the tree and unregister when freed, so ones removed from the tree still release their objects. A list so the order is stable, locked since scenes can be instantiated on a loader thread
    static readonly List<IVADeviceListener> DeviceListeners = [];
    static readonly object DeviceListenersLock = new();

    internal static void AddDeviceListener(IVADeviceListener listener)
    {
        lock (DeviceListenersLock)
        {
            if (!DeviceListeners.Contains(listener))
                DeviceListeners.Add(listener);
        }
    }

    internal static void RemoveDeviceListener(IVADeviceListener listener)
    {
        lock (DeviceListenersLock)
            DeviceListeners.Remove(listener);
    }

    // A copy, since a callback may add or remove listeners
    static void NotifyDeviceListeners(Action<IVADeviceListener> callback)
    {
        IVADeviceListener[] listeners;

        lock (DeviceListenersLock)
            listeners = [.. DeviceListeners];

        foreach (var listener in listeners)
            callback(listener);
    }

    /// <summary>
    /// Register a callback to be invoked when the audio device is destroyed.
    /// Use this to clean up any backend resources (reverb effects, etc.)
    /// </summary>
    public static void RegisterDeviceDestroyedCallback(Action callback)
    {
        if (callback == null)
            throw new ArgumentException("callback cannot be null");

        OnDeviceDestroyedCallbacks.Add(callback);
    }

    /// <summary>
    /// Unregister a previously registered device destroyed callback.
    /// </summary>
    public static void UnregisterDeviceDestroyedCallback(Action callback)
    {
        if (callback == null)
            throw new ArgumentException("callback cannot be null");

        OnDeviceDestroyedCallbacks.Remove(callback);
    }

    /// <summary>
    /// Register a callback to be invoked when the audio device is recreated.
    /// Use this to recreate any backend resources (reverb effects, etc.) after the device is ready.
    /// </summary>
    public static void RegisterDeviceRecreatedCallback(Action callback)
    {
        if (callback == null)
            throw new ArgumentException("callback cannot be null");

        OnDeviceRecreatedCallbacks.Add(callback);
    }

    /// <summary>
    /// Unregister a previously registered device recreated callback.
    /// </summary>
    public static void UnregisterDeviceRecreatedCallback(Action callback)
    {
        if (callback == null)
            throw new ArgumentException("callback cannot be null");

        OnDeviceRecreatedCallbacks.Remove(callback);
    }

    // Releases everything that lives on the device, before the backend destroys it
    static void OnDeviceDestroying()
    {
        CancelLoadingSounds();

        NotifyDeviceListeners(listener => listener.ReleaseVoices());
        NotifyDeviceListeners(listener => listener.ReleaseEffects());

        Action[] callbacks = [.. OnDeviceDestroyedCallbacks];

        foreach (var callback in callbacks)
            callback.Invoke();
    }

    static void OnDeviceRecreated()
    {
        NotifyDeviceListeners(listener => listener.RecreateEffects());

        Action[] callbacks = [.. OnDeviceRecreatedCallbacks];

        foreach (var callback in callbacks)
            callback.Invoke();

        NotifyDeviceListeners(listener => listener.RecreateVoices());
    }
}
