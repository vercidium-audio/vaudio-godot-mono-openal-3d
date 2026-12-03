// Human-reviewed

namespace vaudio_godot_mono_openal;

public partial class VAWorld
{
    // Where a grouped reverb's reverb comes from relative to the listener, derived from the listener's pitch and yaw. Used by common/world/VAWorldReverb.cs
    Vector3 GetGroupedReverbPan(vaudio.Reverb reverb)
    {
        Vector3 listenerRotation = listener.GlobalRotation;
        var pan = world.CalculateListenerRelativePan(reverb.GetRelativeDirection(listener.emitter), listenerRotation.X, listenerRotation.Y);

        return new Vector3(pan.X, pan.Y, pan.Z);
    }
}
