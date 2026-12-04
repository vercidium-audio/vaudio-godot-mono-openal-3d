// Human-created

namespace vaudio_godot_mono_openal;

public partial class VAWorld : IVADeviceListener
{
    // Grouped reverb effects are only created once reverb updates with a listener
    void WarnMissingGroupedReverb(string emitterName, int groupedReverbIndex)
    {
        if (listener == null)
            LogWarning($"Emitter {emitterName} has a grouped reverb index of {groupedReverbIndex} but the VAWorld has no VAListener. Ensure the VAListener node is created and is a sibling or child node of VAWorld.");
        else
            LogWarning($"Emitter {emitterName} has a grouped reverb index of {groupedReverbIndex} but only {groupedReverbEffects.Count} reverb presets are available. Increase the 'Maximum Grouped Reverb Count' setting on the VAWorld node.");
    }

    public VAReverbEffect GetReverbEffect(VAEmitter emitter)
    {
        // Not raytraced outside the bounds, so any grouped reverb it has is stale, and the listener's reverb doesn't describe where it is either
        if (emitter.IsOutsideBounds())
            return null;

        if (emitter.AffectsGroupedReverb && emitter.GroupedReverbIndex >= 0)
        {
            if (emitter.GroupedReverbIndex >= groupedReverbEffects.Count)
            {
                WarnMissingGroupedReverb(emitter.Name, emitter.GroupedReverbIndex);
                return listenerReverbEffect;
            }

            return groupedReverbEffects[emitter.GroupedReverbIndex].Effect;
        }

        if (!emitter.UseListenerReverb)
            return null;

        return listenerReverbEffect;
    }

    // Whether the current listener's reverb effect has its first reverb, or never will: no reverb effect, no reverb rays, or outside the bounds. False with no listener. VASourceRelative waits for this
    internal bool IsListenerReverbReady()
    {
        if (listener?.emitter == null)
            return false;

        return listenerReverbEffect == null || !listenerReverbEffect.IsValid || !listener.IsWaitingForReverb() || listener.IsOutsideBounds();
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

        // Copy raytraced reverb results to the reverb effects
        if (listener.Reverb != null)
            listenerReverbEffect?.SetParams(listener.Reverb, 1, Vector3.Zero, Vector3.Zero);

        var backend = VAAudioBackend.Backend;

        for (int i = 0; i < world.GroupedReverb.Count; i++)
        {
            if (groupedReverbEffects.Count <= i)
            {
                if (backend == null)
                    break;

                groupedReverbEffects.Add(new(backend.CreateReverbEffect()));
            }

            var reverb = world.GroupedReverb[i];
            var grouped = groupedReverbEffects[i];

            if (reverb.HasRelativeResults(listener.emitter))
            {
                var gainLF = reverb.GetRelativeGainLF(listener.emitter);
                var gainHF = reverb.GetRelativeGainHF(listener.emitter);
                
                var averageGain = (gainLF + gainHF) / 2;
                grouped.Gain = Math.Clamp(averageGain, 0, 1);

                grouped.Pan = GetGroupedReverbPan(reverb);
            }

            // TODO - separate pan for late reverb and reflections
            grouped.Effect.SetParams(reverb, grouped.Gain, grouped.Pan, grouped.Pan);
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
