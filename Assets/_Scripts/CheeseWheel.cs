using UnityEngine;

public class CheeseWheel : MonoBehaviour
{
    [Header("Profile")]
    [SerializeField] private CheeseProfileSO profile;

    [Header("Cheese State")]
    [SerializeField] private int maxSlices = 32;

    [SerializeField] private int remainingSlices = 32;

    [Header("Visual Models")]
    [SerializeField] private GameObject[] cheeseModels;

    public int RemainingSlices => remainingSlices;

    public CheeseProfileSO Profile => profile;

    public int MaxSlices => maxSlices;

    // Geometry, measured from Giuls' models in Awake (all models share one centre).
    public Vector3 Center { get; private set; }
    public float Radius { get; private set; }
    public float TopY { get; private set; }

    // Slices come off in increasing SignedAngle around world up. Flip if the models are ever mirrored.
    private const float RotationSign = 1f;

    // Cut edge direction (flat on XZ) when nothing has been removed.
    private Vector3 baseEdge = Vector3.forward;

    // Current cut edge: where the next piece starts.
    public Vector3 CutEdgeDirection =>
        Quaternion.AngleAxis(RotationSign * CutMath.DegreesPerSlice * (maxSlices - remainingSlices), Vector3.up) * baseEdge;

    private void Awake()
    {
        MeasureGeometry();
    }

    private void Start()
    {
        UpdateVisual(remainingSlices);
    }

    private void MeasureGeometry()
    {
        if (cheeseModels == null || cheeseModels.Length < maxSlices || cheeseModels[0] == null)
        {
            Debug.LogError(name + ": needs " + maxSlices + "+ cheese models to measure its geometry");
            return;
        }

        Center = VertexCentroid(cheeseModels[0]);
        Bounds full = WorldBounds(cheeseModels[0]);
        Radius = Mathf.Max(full.extents.x, full.extents.z);
        TopY = full.max.y;

        // The model with one slice left: its centroid points at the middle of the final slice.
        GameObject lastSlice = cheeseModels[maxSlices - 1];
        Vector3 lastDir = Flatten(VertexCentroid(lastSlice) - Center);
        baseEdge = Quaternion.AngleAxis(RotationSign * CutMath.DegreesPerSlice / 2f, Vector3.up) * lastDir;
    }

    // Angle (degrees, 0-360) of a world point around the wheel, measured from the cut edge
    // in the cutting direction.
    public float AngleFromCutEdge(Vector3 worldPoint)
    {
        Vector3 dir = Flatten(worldPoint - Center);
        float angle = RotationSign * Vector3.SignedAngle(CutEdgeDirection, dir, Vector3.up);
        return Mathf.Repeat(angle, 360f);
    }

    // An inactive copy of the model that has `slices` slices left, rotated into the gap that
    // ends after `removedAfterCut` slices have been taken off this wheel.
    public GameObject CreatePieceVisual(int slices, int removedAfterCut)
    {
        slices = Mathf.Clamp(slices, 1, maxSlices);
        GameObject model = cheeseModels[maxSlices - slices];

        GameObject piece = Instantiate(model, model.transform.parent);
        piece.name = this.name + " piece (" + slices + ")";
        piece.SetActive(false);
        piece.transform.RotateAround(Center, Vector3.up, RotationSign * CutMath.DegreesPerSlice * removedAfterCut);
        return piece;
    }

    // Average of every mesh vertex in world space. Works on inactive objects.
    public static Vector3 VertexCentroid(GameObject go)
    {
        Vector3 sum = Vector3.zero;
        int count = 0;

        foreach (MeshFilter mf in go.GetComponentsInChildren<MeshFilter>(true))
        {
            if (mf.sharedMesh == null)
                continue;

            Matrix4x4 m = mf.transform.localToWorldMatrix;
            foreach (Vector3 v in mf.sharedMesh.vertices)
            {
                sum += m.MultiplyPoint3x4(v);
                count++;
            }
        }

        return count > 0 ? sum / count : go.transform.position;
    }

    // World-space bounds of every mesh. Works on inactive objects (Renderer.bounds does not).
    public static Bounds WorldBounds(GameObject go)
    {
        bool any = false;
        Bounds result = new Bounds(go.transform.position, Vector3.zero);

        foreach (MeshFilter mf in go.GetComponentsInChildren<MeshFilter>(true))
        {
            if (mf.sharedMesh == null)
                continue;

            Bounds b = mf.sharedMesh.bounds;
            Matrix4x4 m = mf.transform.localToWorldMatrix;
            for (int i = 0; i < 8; i++)
            {
                Vector3 corner = b.center + Vector3.Scale(b.extents,
                    new Vector3((i & 1) == 0 ? -1 : 1, (i & 2) == 0 ? -1 : 1, (i & 4) == 0 ? -1 : 1));
                Vector3 w = m.MultiplyPoint3x4(corner);
                if (!any) { result = new Bounds(w, Vector3.zero); any = true; }
                else result.Encapsulate(w);
            }
        }

        return result;
    }

    private static Vector3 Flatten(Vector3 v)
    {
        v.y = 0f;
        return v.sqrMagnitude > 1e-8f ? v.normalized : Vector3.forward;
    }

    public void CutSlices(int amount)
    {
        remainingSlices -= amount;

        remainingSlices =
            Mathf.Clamp(
                remainingSlices,
                0,
                maxSlices
            );

        UpdateVisual(remainingSlices);
    }

    // Refill the wheel, e.g. at the start of a round.
    public void Restock()
    {
        remainingSlices = maxSlices;
        UpdateVisual(remainingSlices);
    }

    private void UpdateVisual(int slicesRemaining)
    {
        if (cheeseModels.Length == 0)
        {
            Debug.LogError(
                "No cheese models assigned!"
            );

            return;
        }

        for (int i = 0; i < cheeseModels.Length; i++)
        {
            if (cheeseModels[i] != null)
            {
                cheeseModels[i].SetActive(false);
            }
        }

        int index =
            maxSlices - slicesRemaining;

        index = Mathf.Clamp(
            index,
            0,
            cheeseModels.Length - 1
        );

        if (cheeseModels[index] != null)
        {
            cheeseModels[index].SetActive(true);
        }
    }
}