using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;

// In a cheese close-up: a ghost knife follows the mouse around the wheel, snapping to the
// slice lines, with a see-through preview of the wedge it would cut. Click to cut.
// Never shows a number: the scale is the only feedback.
public class KnifeAimer : MonoBehaviour
{
    [SerializeField] private CheeseController controller;
    [SerializeField] private RoundManager round;

    [Tooltip("Camera the player sees. Empty = the CameraManager's camera. (The scene's MainCamera-tagged camera is disabled, so Camera.main can't be relied on.)")]
    [SerializeField] private Camera cam;

    [Header("Ghosts")]
    [SerializeField] private GameObject knifePrefab;
    [SerializeField] private Material ghostMaterial;

    [Tooltip("Extra rotation for the knife, in a frame where +Z runs along the cut line (spin Z to roll the blade, Y 180 to flip it end for end).")]
    [SerializeField] private Vector3 knifeRotationOffset = Vector3.zero;
    [SerializeField] private float knifeHeight = 0.02f;

    [Tooltip("Knife length as a fraction of the wheel's radius.")]
    [SerializeField] private float knifeLengthOfRadius = 1.1f;

    [Tooltip("The preview is drawn this much bigger than the wedge, so it wraps it instead of flickering against it.")]
    [SerializeField] private float previewInflate = 1.04f;

    private GameObject ghostKnife;
    private Vector3 knifeLongAxis = Vector3.forward;
    private float knifeLength = 1f;

    private GameObject preview;
    private CheeseWheel previewWheel;
    private int previewSlices = -1;
    private int previewRemoved = -1;

    private bool warnedEmpty;

    // The camera actually rendering the shop.
    public Camera ActiveCamera
    {
        get
        {
            if (cam != null && cam.isActiveAndEnabled)
                return cam;

            CameraManager manager = FindAnyObjectByType<CameraManager>();
            if (manager != null && manager.Camera != null && manager.Camera.isActiveAndEnabled)
                return cam = manager.Camera;

            return Camera.main;
        }
    }

    // How many slices the knife would cut with the pointer at this point on the wheel's top.
    // 0 when the point is off the wheel.
    public static int SlicesUnderPointer(CheeseWheel wheel, Vector3 worldPointOnTop)
    {
        Vector3 flat = worldPointOnTop - wheel.Center;
        flat.y = 0f;

        if (flat.magnitude > wheel.Radius * 1.1f)
            return 0;

        return CutMath.SlicesForAngle(wheel.AngleFromCutEdge(worldPointOnTop), wheel.RemainingSlices);
    }

    public static bool ShouldCut(bool clickedThisFrame, bool pointerOverUi, bool canCut)
    {
        return clickedThisFrame && !pointerOverUi && canCut;
    }

    private void Awake()
    {
        if (controller == null)
            controller = GetComponent<CheeseController>();

        if (controller == null)
            controller = FindAnyObjectByType<CheeseController>();

        if (round == null)
            round = FindAnyObjectByType<RoundManager>();
    }

    private void Update()
    {
        Mouse mouse = Mouse.current;
        Camera view = ActiveCamera;
        CheeseWheel wheel = controller != null ? controller.ActiveCheese : null;

        if (mouse == null || view == null || wheel == null || round == null || !round.IsCheeseView)
        {
            HideGhosts();
            warnedEmpty = false;
            return;
        }

        Ray ray = view.ScreenPointToRay(mouse.position.ReadValue());
        Plane top = new Plane(Vector3.up, new Vector3(0f, wheel.TopY, 0f));

        if (!top.Raycast(ray, out float distance))
        {
            HideGhosts();
            return;
        }

        Vector3 point = ray.GetPoint(distance);
        bool overWheel = (Flat(point - wheel.Center)).magnitude <= wheel.Radius * 1.1f;

        if (overWheel && wheel.RemainingSlices == 0 && controller.CurrentPiece == null)
        {
            if (!warnedEmpty)
            {
                round.Hud.ShowFeedback("Out of " + wheel.Profile.cheeseName + "!", GameHud.NeutralColor);
                warnedEmpty = true;
            }
        }
        else if (!overWheel)
        {
            warnedEmpty = false;
        }

        if (!controller.CanCut)
        {
            HideGhosts();
            return;
        }

        int slices = SlicesUnderPointer(wheel, point);

        if (slices <= 0)
        {
            HideGhosts();
            return;
        }

        ShowGhosts(wheel, slices);

        bool overUi = EventSystem.current != null && EventSystem.current.IsPointerOverGameObject();

        if (ShouldCut(mouse.leftButton.wasPressedThisFrame, overUi, controller.CanCut))
        {
            HideGhosts();
            controller.CutSlices(slices);
        }
    }

    private void ShowGhosts(CheeseWheel wheel, int slices)
    {
        int removedNow = wheel.MaxSlices - wheel.RemainingSlices;

        // Preview wedge: rebuilt only when what it shows changes.
        if (preview == null || previewWheel != wheel || previewSlices != slices || previewRemoved != removedNow)
        {
            DestroyPreview();
            preview = wheel.CreatePieceVisual(slices, removedNow + slices);
            preview.name = "Cut preview";
            Inflate(preview.transform, wheel.Center, previewInflate);
            MakeGhost(preview);
            previewWheel = wheel;
            previewSlices = slices;
            previewRemoved = removedNow;
        }

        preview.SetActive(true);

        // Knife along the far cut line of the wedge.
        if (knifePrefab != null)
        {
            if (ghostKnife == null)
                CreateGhostKnife();

            Vector3 lineDir = Quaternion.AngleAxis(CutMath.DegreesPerSlice * slices, Vector3.up) * wheel.CutEdgeDirection;
            PlaceKnife(ghostKnife.transform, lineDir, wheel);
            ghostKnife.SetActive(true);
        }
    }

    public GameObject CreateGhostKnife()
    {
        if (ghostKnife != null)
            return ghostKnife;

        ghostKnife = Instantiate(knifePrefab, Vector3.zero, Quaternion.identity);
        ghostKnife.name = "Ghost knife";
        MakeGhost(ghostKnife);

        // Measure the model as authored: its longest axis is the blade.
        Vector3 size = CheeseWheel.WorldBounds(ghostKnife).size;
        Vector3 scale = ghostKnife.transform.localScale;
        size = new Vector3(size.x / scale.x, size.y / scale.y, size.z / scale.z);

        if (size.x >= size.y && size.x >= size.z) { knifeLongAxis = Vector3.right; knifeLength = size.x; }
        else if (size.y >= size.z) { knifeLongAxis = Vector3.up; knifeLength = size.y; }
        else { knifeLongAxis = Vector3.forward; knifeLength = size.z; }

        return ghostKnife;
    }

    // Lies the knife flat along the cut line, spanning the wheel's radius, resting on its top.
    public void PlaceKnife(Transform knife, Vector3 lineDir, CheeseWheel wheel)
    {
        knife.localScale = Vector3.one * (wheel.Radius * knifeLengthOfRadius / Mathf.Max(knifeLength, 1e-4f));
        knife.rotation = Quaternion.LookRotation(lineDir, Vector3.up)
                         * Quaternion.Euler(knifeRotationOffset)
                         * Quaternion.FromToRotation(knifeLongAxis, Vector3.forward);
        knife.position = Vector3.zero;

        Bounds b = CheeseWheel.WorldBounds(knife.gameObject);
        Vector3 target = wheel.Center + lineDir * wheel.Radius * 0.5f;
        target.y = wheel.TopY + knifeHeight + b.extents.y;
        knife.position = target - b.center;
    }

    // Scales a transform about a world point.
    private static void Inflate(Transform t, Vector3 about, float factor)
    {
        t.position = about + (t.position - about) * factor;
        t.localScale *= factor;
    }

    private void HideGhosts()
    {
        if (preview != null)
            preview.SetActive(false);

        if (ghostKnife != null)
            ghostKnife.SetActive(false);
    }

    private void DestroyPreview()
    {
        if (preview != null)
            Destroy(preview);

        preview = null;
    }

    private void MakeGhost(GameObject go)
    {
        foreach (Collider c in go.GetComponentsInChildren<Collider>(true))
            c.enabled = false;

        if (ghostMaterial == null)
            return;

        foreach (Renderer r in go.GetComponentsInChildren<Renderer>(true))
        {
            Material[] mats = new Material[r.sharedMaterials.Length];
            for (int i = 0; i < mats.Length; i++)
                mats[i] = ghostMaterial;
            r.sharedMaterials = mats;
            r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        }
    }

    private void OnDestroy()
    {
        DestroyPreview();

        if (ghostKnife != null)
            Destroy(ghostKnife);
    }

    private static Vector3 Flat(Vector3 v)
    {
        v.y = 0f;
        return v;
    }
}
