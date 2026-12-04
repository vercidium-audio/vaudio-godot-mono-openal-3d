// Human-reviewed

namespace vaudio_godot_mono_openal;

public partial class VAWorld
{
    // Each node's primitive, keyed by the node's instance id
    readonly Dictionary<ulong, VAPrimitiveRef> primitiveRefs = [];

    bool HasPrimitive(Node node) => primitiveRefs.ContainsKey(node.GetInstanceId());

    VAPrimitiveRef GetPrimitiveRef(Node node) => primitiveRefs.GetValueOrDefault(node.GetInstanceId());

    void SetPrimitiveRef(Node node, VAPrimitiveRef primitiveRef) => primitiveRefs[node.GetInstanceId()] = primitiveRef;

    bool TakePrimitiveRef(Node node, out VAPrimitiveRef primitiveRef) => primitiveRefs.Remove(node.GetInstanceId(), out primitiveRef);
}
