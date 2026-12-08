// AI-created

namespace vaudio_godot_mono;

/// <summary>
/// One playing instance of a sound inside the audio backend (an OpenAL source, an FMOD channel, ...). Each player node owns one, or a few while one-shots overlap
/// </summary>
public abstract class VAVoice : IDisposable
{
    public abstract bool IsDisposed { get; }

    public abstract VAVoiceState State { get; }

    /// <summary>Stopped and not looping, so it can be disposed</summary>
    public abstract bool IsFinished { get; }

    public abstract void Play();
    public abstract void Pause();
    public abstract void Stop();

    /// <summary>The length in seconds of the buffer the voice plays, or 0 if unknown (e.g. a stream).</summary>
    public abstract float Duration { get; }

    /// <summary>Seconds into the sound</summary>
    public abstract float PlaybackPosition { get; set; }

    public abstract bool Looping { get; set; }

    public abstract void SetGain(float gain);
    public abstract void SetPitch(float pitch);

    /// <summary>Whether the position is relative to the listener rather than the world</summary>
    public abstract void SetRelative(bool relative);

    public abstract void SetSpatialised(bool spatialised);
    public abstract void SetPosition(Vector3 position);
    public abstract void SetVelocity(Vector3 velocity);
    public abstract void SetReferenceDistance(float distance);
    public abstract void SetMaxDistance(float distance);
    public abstract void SetRolloff(float rolloff);

    /// <summary>Sets the direct path's low pass, and sends the voice through the send low pass into reverbEffect (null for no reverb)</summary>
    public abstract void SetFilters(VALowPassFilter direct, VAReverbEffect reverbEffect, VALowPassFilter send);

    // The reverb send's level (0-1) after distance attenuation, or -1 when not sending or the backend doesn't report it. For tests
    internal virtual float ReverbSendLevel => -1;

    // The EQ crossovers: muffling low, muffling high, send low, send high (-1 for an EQ the voice doesn't have), or empty when the backend doesn't report them. For tests
    internal virtual float[] EQCrossovers => [];

    public abstract void Dispose();
}

/// <summary>
/// Raw PCM pushed into the backend and played by <see cref="Voice"/>, e.g. for VAStreamSource. Disposing the voice closes the stream
/// </summary>
public abstract class VAStream
{
    public abstract VAVoice Voice { get; }

    /// <summary>Queues audio to play after what's already queued. The array must not be changed until it's been played</summary>
    public abstract void Enqueue(byte[] data, int offset, int length);
}

/// <summary>
/// Decoded audio the backend can play
/// </summary>
public abstract class VASound : IDisposable
{
    /// <summary>The duration of the sound in seconds</summary>
    public abstract float Duration { get; }

    /// <summary>Fails when the backend is out of voices</summary>
    public abstract bool TryCreateVoice(bool spatialised, out VAVoice voice);

    public abstract void Dispose();
}

/// <summary>
/// A reverb effect that voices send into. Each VAWorld owns one for the listener's reverb, plus one per grouped reverb
/// </summary>
public abstract class VAReverbEffect : IDisposable
{
    /// <summary>False if the backend failed to create it</summary>
    public abstract bool IsValid { get; }

    /// <summary>Applies the raytraced reverb. gain is the effect's output volume, and the pans point where the reflections and late reverb come from, relative to the listener</summary>
    public abstract void SetParams(vaudio.Reverb reverb, float gain, Vector3 reflectionsPan, Vector3 lateReverbPan);

    public abstract void Dispose();

    // Frees the backend's effect before its device is destroyed, then recreates it (silent until the next SetParams) on the new device. In place, since sources and emitters hold references to this object
    internal virtual void Release()
    {
    }

    internal virtual void Recreate()
    {
    }
}

/// <summary>
/// A microphone or other input device
/// </summary>
public abstract class VACaptureDevice
{
    public abstract void Start();
    public abstract void Stop();

    /// <summary>Reads what's been captured since the last poll into the onData callback</summary>
    public abstract void Poll();

    public abstract void Close();
}
