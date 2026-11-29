// Human-created

namespace vaudio_godot_mono_openal;

public partial class VAWorld
{
    const int FirstCustomMaterialId = 1000;

    // Mapping from ID to material name. Persists after custom material nodes are freed
    public Dictionary<int, string> customMaterials = [];

    /// <summary>Assigns an ID to a VACustomMaterial node</summary>
    public int RegisterCustomMaterial(VACustomMaterial material)
    {
        int type = FirstCustomMaterialId;

        foreach (var id in customMaterials.Keys)
            if (id >= type)
                type = id + 1;

        customMaterials[type] = material.Name;
        return type;
    }

    /// <summary>Get the material type for a node</summary>
    /// <returns>MaterialType.Air if no materials are found</returns>
    vaudio.MaterialType GetMaterial(Node node, bool warnUnknown = true)
    {
        if (!node.HasMeta(MATERIAL_META_KEY))
            return vaudio.MaterialType.Air;

        var materialString = node.GetMeta(MATERIAL_META_KEY).As<string>();

        // Match default materials
        if (DefaultMaterialDict.TryGetValue(materialString, out var type))
            return type;

        // Match custom materials
        foreach (var kvp in customMaterials)
            if (kvp.Value.Equals(materialString, StringComparison.CurrentCultureIgnoreCase))
                return (vaudio.MaterialType)kvp.Key;

        if (warnUnknown)
            LogWarning($"Unknown material for node {node.Name}: {materialString}. Defaulting to Air");

        return vaudio.MaterialType.Air;
    }
}
