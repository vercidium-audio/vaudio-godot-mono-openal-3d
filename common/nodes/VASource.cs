// Human-created

namespace vaudio_godot_mono_openal;

public partial class VASource
{
    public override void CreateEmitter()
    {
        base.CreateEmitter();

        // Debug rendering - not part of VARaytracedSource's shared property surface (mirrors
        // VAEmitter, which also excludes these from its own base surface)
        emitter.RandomTrailColor = RandomTrailColor;
        emitter.TrailColor = TrailColor;
        emitter.OcclusionColor = OcclusionColor;
        emitter.PermeationColor = PermeationColor;
        emitter.AmbientPermeationColor = AmbientPermeationColor;
    }

    protected override void OnRaytracedByAnotherEmitter(vaudio.Emitter other)
    {
        base.OnRaytracedByAnotherEmitter(other);

        // Only autoplay once - moving to a different VAWorld creates a fresh emitter that gets raytraced again, while the sound is still playing
        PlayIfPending();
    }

    readonly VABoundsPlayback playback = new();

    // Autoplay waits for _Process, once the source is ready to play and inside the bounds
    public override void _Ready()
    {
    }

    public override bool Play(float startTime)
    {
        var silenced = IsSilencedByBounds();

        // Returns true while waiting for the emitter to be ready, and false while silenced by the bounds, even for a loop that will play once inside
        if (!playback.RequestPlay(this, silenced, IsReadyToPlay, startTime))
            return !silenced;

        var played = base.Play(startTime);

        if (played)
            playback.OnPlayed();

        return played;
    }

    // Also cancels a play that's waiting, e.g. a loop waiting outside the bounds
    public override void Stop()
    {
        playback.Cancel();
        base.Stop();
    }

    void PlayIfPending()
    {
        if (playback.Process(this, IsSilencedByBounds(), IsReadyToPlay, Autoplay))
            Play(playback.PendingStartTime);
    }

    public override void _Process(double delta)
    {
        base._Process(delta);

        if (!Engine.IsEditorHint())
            PlayIfPending();
    }
}
