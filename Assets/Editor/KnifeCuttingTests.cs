using System.Collections;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;

// Play-mode tests for knife cutting. Each test body runs in a static IEnumerator after
// EnterPlayMode, because locals captured before the domain reload come back null.
public class KnifeCuttingTests
{
    [UnityTest]
    public IEnumerator PieceVisual_SitsInTheGapItCameFrom()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return PieceVisualBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator PieceVisualBody()
    {
        yield return null;
        CheeseWheel[] wheels = Object.FindObjectsByType<CheeseWheel>(FindObjectsSortMode.None);
        Assert.AreEqual(3, wheels.Length);

        foreach (CheeseWheel wheel in wheels)
        {
            Vector3 edge = wheel.CutEdgeDirection;

            GameObject piece = wheel.CreatePieceVisual(3, 3);
            Vector3 c = CheeseWheel.VertexCentroid(piece);
            float angle = wheel.AngleFromCutEdge(c);
            Assert.Less(Mathf.Abs(angle - 16.875f), 3f, wheel.name + " piece angle " + angle);
            Object.Destroy(piece);

            wheel.CutSlices(3);
            Vector3 expected = Quaternion.AngleAxis(33.75f, Vector3.up) * edge;
            Assert.Less(Vector3.Angle(wheel.CutEdgeDirection, expected), 1f, wheel.name + " edge after cut");
        }
    }
}
