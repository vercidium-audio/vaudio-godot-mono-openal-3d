// Human-created

using OpenALSource = global::OpenAL.managed.ALSource;

namespace vaudio_godot_mono_openal;

sealed class OpenALVoice(OpenALSource source, uint streamBuffer = 0) : VAVoice
{
    internal readonly OpenALSource Source = source;

    ALFilter directFilter;
    ALFilter sendFilter;

    public override bool IsDisposed => Source.IsDisposed();

    public override VAVoiceState State => AL.GetSourcei(Source.ID, AL.AL_SOURCE_STATE) switch
    {
        AL.AL_INITIAL => VAVoiceState.Initial,
        AL.AL_PLAYING => VAVoiceState.Playing,
        AL.AL_PAUSED => VAVoiceState.Paused,
        _ => VAVoiceState.Stopped,
    };

    public override bool IsFinished => Source.Finished();

    public override void Play() => Source.Play();
    public override void Pause() => AL.SourcePause(Source.ID);
    public override void Stop() => Source.Stop();

    public override float Duration => streamBuffer != 0 ? 0 : GetBufferLength((uint)AL.GetSourcei(Source.ID, AL.AL_BUFFER));

    public override float PlaybackPosition
    {
        get => AL.GetSourcef(Source.ID, AL.AL_SEC_OFFSET);
        set => Source.SetSecOffset(value);
    }

    public override bool Looping
    {
        get => Source.looping;
        set => Source.SetLooping(value);
    }

    public override void SetGain(float gain) => Source.SetGain(gain);
    public override void SetPitch(float pitch) => Source.SetPitch(pitch);
    public override void SetRelative(bool relative) => Source.SetRelative(relative);
    public override void SetSpatialised(bool spatialised) => Source.SetSpatialise(spatialised);
    public override void SetPosition(Vector3 position) => Source.SetPosition([position.X, position.Y, position.Z]);
    public override void SetVelocity(Vector3 velocity) => Source.SetVelocity([velocity.X, velocity.Y, velocity.Z]);
    public override void SetReferenceDistance(float distance) => Source.SetReferenceDistance(distance);
    public override void SetMaxDistance(float distance) => Source.SetMaxDistance(distance);
    public override void SetRolloff(float rolloff) => Source.SetRolloff(rolloff);

    public override void SetFilters(VALowPassFilter direct, VAReverbEffect reverbEffect, VALowPassFilter send)
    {
        UpdateFilter(ref directFilter, direct);
        UpdateFilter(ref sendFilter, send);

        // A direct cast passes null through, and throws if another backend's effect is ever passed in
        Source.SetFilter(((OpenALReverbEffect)reverbEffect)?.Effect, directFilter, sendFilter);
    }

    static void UpdateFilter(ref ALFilter filter, VALowPassFilter lowPass)
    {
        if (filter == null)
            filter = new(lowPass.GainLF, lowPass.GainHF);
        else
            filter.SetGain(lowPass.GainLF, lowPass.GainHF);
    }

    public override void Dispose()
    {
        // Source must be deleted before its buffer / filters
        if (!Source.IsDisposed())
            Source.Dispose();

        if (streamBuffer != 0)
        {
            AL.DeleteBuffer(streamBuffer);
            streamBuffer = 0;
        }

        directFilter?.Delete();
        directFilter = null;

        sendFilter?.Delete();
        sendFilter = null;
    }

    internal static float GetBufferLength(uint buffer)
    {
        if (buffer == 0)
            return 0;

        var bytesPerFrame = AL.GetBufferi(buffer, AL.AL_CHANNELS) * AL.GetBufferi(buffer, AL.AL_BITS) / 8;
        var frequency = AL.GetBufferi(buffer, AL.AL_FREQUENCY);

        if (bytesPerFrame <= 0 || frequency <= 0)
            return 0;

        return (float)AL.GetBufferi(buffer, AL.AL_SIZE) / bytesPerFrame / frequency;
    }
}
