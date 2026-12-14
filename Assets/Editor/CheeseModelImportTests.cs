using NUnit.Framework;
using UnityEditor;

// The knife reads the cheese meshes' vertices at runtime (to find each wheel's centre and
// cut direction). Unity only keeps that data once a mesh has rendered, or in a web build,
// when the model is imported with Read/Write on.
public class CheeseModelImportTests
{
    [Test]
    public void CheeseWheelModels_AreReadable()
    {
        string[] guids = AssetDatabase.FindAssets("cheese-wheel t:Model", new[] { "Assets/3D/Meshes/Modular" });
        Assert.That(guids.Length, Is.GreaterThanOrEqualTo(32), "expected the full wheel and 31 cut models");

        foreach (string guid in guids)
        {
            string path = AssetDatabase.GUIDToAssetPath(guid);
            ModelImporter importer = (ModelImporter)AssetImporter.GetAtPath(path);
            Assert.That(importer.isReadable, Is.True, path + " needs Read/Write enabled");
        }
    }
}
