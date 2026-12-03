// Human-created

namespace vaudio_godot_mono_openal;

public partial class VARaytracedSource
{
    protected VAWorld vercidiumAudio;
    protected VAEmitter emitter;

    public VAEmitter RaytracedEmitter => emitter;

    public bool Raytraced => emitter != null && emitter.Raytraced;

    /// <summary>
    /// See <see cref="VAEmitter.IsReadyToPlay"/>
    /// </summary>
    public bool IsReadyToPlay => emitter != null && emitter.IsReadyToPlay;

    /// <summary>
    /// See <see cref="VAEmitter.IsSilencedByBounds"/>
    /// </summary>
    public bool IsSilencedByBounds() => emitter != null && emitter.IsSilencedByBounds();

    // True once the world's listener has actually raytraced this source, i.e. GainLF/GainHF reflect a real listener->source occlusion result rather than the unmuffled default. Stricter than Raytraced.
    public bool IsRaytracedByListener
    {
        get
        {
            if (!Raytraced || vercidiumAudio?.listener == null)
                return false;

            var listener = vercidiumAudio.listener;
            return listener != emitter && listener.HasRaytracedTarget(emitter);
        }
    }

    private bool _RaytraceOnce = false;

    [Export]
    public bool RaytraceOnce
    {
        get => _RaytraceOnce;
        set => _RaytraceOnce = value;
    }

    // Read-only muffling stats - how muffled this source currently is (0..1, 1 = not muffled)
    public float GainLF => emitter?.GainLF ?? 0;
    public float GainHF => emitter?.GainHF ?? 0;

    // Index into VAWorld's grouped reverb list, or -1 if this source doesn't contribute to it (yet)
    public int GroupedReverbIndex => emitter?.GroupedReverbIndex ?? -1;

    // Set while waiting for a VAWorld to appear. _ExitTree cancels the pending retry if this node leaves the tree before one is found.
    Action cancelWaitForVAWorld;

    public override void _EnterTree()
    {
        base._EnterTree();

        if (Engine.IsEditorHint())
            return;

        cancelWaitForVAWorld = this.WaitForVAWorld(OnVAWorldFound);
    }

    void OnVAWorldFound(VAWorld world)
    {
        cancelWaitForVAWorld = null;
        vercidiumAudio = world;

        // After a reparent the child VAEmitter is still here, and keeps its emitter or re-attaches itself to the new world
        if (emitter == null)
            CreateEmitter();
    }

    public override string[] _GetConfigurationWarnings()
    {
        var baseWarnings = base._GetConfigurationWarnings();

        var sceneRoot = Engine.IsEditorHint() ? GetTree()?.EditedSceneRoot : GetTree()?.CurrentScene;
        if (sceneRoot == null)
            return baseWarnings;

        // A VAWorld can be found anywhere or added later, so this is just a hint, not a hard requirement
        if (sceneRoot.GetVAWorldParent() == null)
            return [.. baseWarnings, "No VAWorld node found in the scene tree."];

        return baseWarnings;
    }

    public virtual void CreateEmitter()
    {
        emitter = new VAEmitter()
        {
            Name = $"{Name}-Emitter",
            OnRaytracedByAnotherEmitterCallback = OnRaytracedByAnotherEmitter,
            OnEmitterRemovedCallback = OnEmitterRemoved,
            RaytraceOnce = RaytraceOnce,

            // Reverb
            ReverbRayCount = ReverbRayCount,
            ReverbBounceCount = ReverbBounceCount,
            ReverbEnergyCap = ReverbEnergyCap,
            MinimumReverbEnergy = MinimumReverbEnergy,
            MaxVolume = MaxVolume,
            MaxEchogramTime = MaxEchogramTime,
            EchogramGranularity = EchogramGranularity,
            AffectsGroupedReverb = AffectsGroupedReverb,
            KeepReverbTailAlive = KeepReverbTailAlive,
            UseListenerReverb = UseListenerReverb,
            HasRelativeReverb = false,

            // Muffling
            OcclusionRayCount = 0,
            OcclusionBounceCount = 0,
            PermeationRayCount = 0,
            PermeationBounceCount = 0,
            OcclusionEnergyCap = OcclusionEnergyCap,
            PermeationEnergyCap = PermeationEnergyCap,

            // Ambience
            AmbientOcclusionRayCount = AmbientOcclusionRayCount,
            AmbientOcclusionBounceCount = AmbientOcclusionBounceCount,
            AmbientPermeationRayCount = AmbientPermeationRayCount,
            AmbientPermeationBounceCount = AmbientPermeationBounceCount,
            AmbientOcclusionEnergyCap = AmbientOcclusionEnergyCap,
            AmbientPermeationEnergyCap = AmbientPermeationEnergyCap,
            MinimumAmbientOcclusionEnergy = MinimumAmbientOcclusionEnergy,
            MinimumAmbientPermeationEnergy = MinimumAmbientPermeationEnergy,

            // Clustering
            ClusteringEnabled = ClusteringEnabled,
            ClusteringDistance = ClusteringDistance,

            // Advanced
            TrailRefreshCount = TrailRefreshCount,
            RefreshDistanceThreshold = RefreshDistanceThreshold,
            ScatteringSeed = ScatteringSeed,
            ClampPosition = ClampPosition,
        };

        AddChild(emitter);
    }

    protected virtual void OnRaytracedByAnotherEmitter(vaudio.Emitter other)
    {
        ApplyRaytracingResults();
    }

    void OnEmitterRemoved()
    {
        Debug.Assert(emitter != null);

        RemoveChild(emitter);
        emitter = null;
    }

    public override void _Process(double delta)
    {
        base._Process(delta);

        ApplyRaytracingResults();
    }

    void ApplyRaytracingResults()
    {
        if (!IsReadyToPlay)
            return;

        // Read from the listener rather than the child VAEmitter, which processes after this node. The effect is null if it casts no reverb rays
        reverbEffect = vercidiumAudio.GetReverbEffect(emitter);

        // A raytrace-once source has left the listener's targets, so it keeps its last filter
        if (!IsRaytracedByListener)
            return;

        var vaudioFilter = vercidiumAudio.listener.GetTargetFilter(emitter);
        UpdateFilter(vaudioFilter.GainLF, vaudioFilter.GainHF, true);
    }

    public override void _ExitTree()
    {
        if (cancelWaitForVAWorld != null)
        {
            cancelWaitForVAWorld();
            cancelWaitForVAWorld = null;

            LogWarning($"'{Name}' left the tree without ever finding a VAWorld - no emitter was created for it. Make sure this node's scene was added under a VAWorld while it was in the tree.");
        }

        base._ExitTree();
    }
}
