// Human-created

namespace vaudio_godot_mono_openal;

public partial class VAWorld : IVADeviceListener
{
    // Grouped reverb effects are only created once reverb updates with a listener
    void WarnMissingGroupedEAX(string emitterName, int groupedEAXIndex)
    {
        if (listener == null)
            LogWarning($"Emitter {emitterName} has a grouped EAX index of {groupedEAXIndex} but the VAWorld has no VAListener. Ensure the VAListener node is created and is a sibling or child node of VAWorld.");
        else
            LogWarning($"Emitter {emitterName} has a grouped EAX index of {groupedEAXIndex} but only {groupedReverbEffects.Count} EAX presets are available. Increase the 'Maximum Grouped EAX Count' setting on the VAWorld node.");
    }

    public VAReverbEffect GetReverbEffect(VAEmitter emitter)
    {
        // Not raytraced outside the bounds, so any grouped EAX it has is stale, and the listener's reverb doesn't describe where it is either
        if (emitter.IsOutsideBounds())
            return null;

        if (emitter.AffectsGroupedEAX && emitter.GroupedEAXIndex >= 0)
        {
            if (emitter.GroupedEAXIndex >= groupedReverbEffects.Count)
            {
                WarnMissingGroupedEAX(emitter.Name, emitter.GroupedEAXIndex);
                return listenerReverbEffect;
            }

            return groupedReverbEffects[emitter.GroupedEAXIndex].Effect;
        }

        if (!emitter.UseListenerReverb)
            return null;

        return listenerReverbEffect;
    }

    // Whether the current listener's reverb effect has its first EAX, or never will: no reverb effect, no reverb rays, or outside the bounds. False with no listener. VASourceRelative waits for this
    internal bool IsListenerReverbReady()
    {
        if (listener?.emitter == null)
            return false;

        return listenerReverbEffect == null || !listenerReverbEffect.IsValid || !listener.IsWaitingForEAX() || listener.IsOutsideBounds();
    }

    // Warns once per source (warned tracks it) that uses the listener's reverb effect while the current listener casts no reverb rays, as it then plays without reverb
    internal void WarnIfListenerCastsNoReverbRays(Node source, ref bool warned)
    {
        if (warned || listener?.emitter == null || listener.emitter.ReverbEnabled)
            return;

        warned = true;
        LogWarning($"{source.Name}: The listener '{listener.Name}' casts no reverb rays, so this source plays without the listener's reverb. Set the listener's reverb ray and bounce counts above 0.");
    }

    void OnReverbUpdated()
    {
        raytraceCount++;
        VAAudioBackend.Ensure();

        // Shouldn't access anything until user adds a VAListener to the scene - else what is reverb relative to?
        if (listener == null)
            return;

        // Copy raytraced EAX results to the reverb effects
        if (listener.EAX != null)
            listenerReverbEffect?.SetParams(listener.EAX, 1, Vector3.Zero, Vector3.Zero);

        var backend = VAAudioBackend.Backend;

        for (int i = 0; i < world.GroupedEAX.Count; i++)
        {
            if (groupedReverbEffects.Count <= i)
            {
                if (backend == null)
                    break;

                groupedReverbEffects.Add(new(backend.CreateReverbEffect()));
            }

            var eax = world.GroupedEAX[i];
            var grouped = groupedReverbEffects[i];

            if (eax.HasRelativeResults(listener.emitter))
            {
                grouped.Gain = Math.Clamp(eax.GetRelativeGain(listener.emitter), 0, 1);
                grouped.Pan = GetGroupedEAXPan(eax);
            }

            // TODO - separate pan for late reverb and reflections
            grouped.Effect.SetParams(eax, grouped.Gain, grouped.Pan, grouped.Pan);
        }
    }

    // Released and recreated in place across a full device recreation, since sources and emitters hold references to them
    void IVADeviceListener.ReleaseEffects()
    {
        listenerReverbEffect?.Release();

        foreach (var grouped in groupedReverbEffects)
            grouped.Effect.Release();
    }

    void IVADeviceListener.RecreateEffects()
    {
        listenerReverbEffect?.Recreate();

        foreach (var grouped in groupedReverbEffects)
            grouped.Effect.Recreate();
    }
}
