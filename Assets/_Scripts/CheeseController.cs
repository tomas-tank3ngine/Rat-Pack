using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

// Owns the single cut piece: cut it from the active wheel, then serve or bin it.
public class CheeseController : MonoBehaviour
{

    [SerializeField] private RoundManager roundManager;
    [Header("Cheese Wheels")]
    [SerializeField]
    private CheeseWheel[] cheeseWheels;

    [Header("UI")]
    [SerializeField] private Button serveButton;
    [SerializeField] private Button binButton;

    [Header("Piece")]
    [SerializeField] private Transform scrapBowl;
    [SerializeField] private GameObject crumbsPrefab;
    [SerializeField] private ScaleDisplay scale;
    [SerializeField] private float moveToScaleSeconds = 0.3f;

    private CheeseWheel activeCheese;

    [Header("Scoring")]
    // Kept for existing scene references; stars are now applied by the RoundManager.
    [SerializeField] private StarManager starManager;

    [Tooltip("How much weight counts against flavour when rating a serve (0.6 = 60% weight, 40% flavour).")]
    [Range(0f, 1f)]
    [SerializeField] private float weightShare = 0.6f;

    public CheeseWheel ActiveCheese => activeCheese;

    // The wheels in view order (Cheese1, Cheese2, Cheese3).
    public IReadOnlyList<CheeseWheel> Wheels => cheeseWheels;

    // The piece on the scale, or null. Only one can exist at a time.
    public CheesePiece CurrentPiece { get; private set; }

    public bool CanCut =>
        CurrentPiece == null &&
        roundManager != null && roundManager.CanServe &&
        activeCheese != null && activeCheese.RemainingSlices > 0;

    private void Start()
    {
        if (cheeseWheels.Length > 0)
        {
            SetActiveCheese(0);
        }

        RefreshButtons();
    }

    public void SetActiveCheese(int index)
    {
        if (index < 0 || index >= cheeseWheels.Length)
        {
            Debug.LogError(
                "Invalid cheese index: " + index
            );

            return;
        }

        activeCheese = cheeseWheels[index];
    }

    // Cuts a piece of `slices` slices (clamped to what's left) from the active wheel.
    // Returns false, changing nothing, when a cut isn't allowed right now.
    public bool CutSlices(int slices)
    {
        if (!CanCut)
        {
            if (CurrentPiece == null && activeCheese != null && activeCheese.RemainingSlices == 0 && roundManager != null)
                roundManager.Hud.ShowFeedback("Out of " + activeCheese.Profile.cheeseName + "!", GameHud.NeutralColor);

            CMLog.Event("cut_refused", "reason", RefusalReason());
            return false;
        }

        int amount = Mathf.Clamp(slices, 1, activeCheese.RemainingSlices);

        activeCheese.CutSlices(amount);
        int removedAfterCut = activeCheese.MaxSlices - activeCheese.RemainingSlices;

        GameObject visual = activeCheese.CreatePieceVisual(amount, removedAfterCut);
        visual.SetActive(true);

        CheesePiece piece = visual.AddComponent<CheesePiece>();
        piece.Init(activeCheese.Profile, amount);
        CurrentPiece = piece;

        RatController rat = roundManager.GetCurrentRat();
        CMLog.Event("cut", "cheese", activeCheese.Profile.cheeseName, "flavour", activeCheese.Profile.cheeseFlavour,
            "slices", amount, "grams", amount * activeCheese.Profile.weightPerSlice,
            "want_grams", rat != null ? rat.order.requestedWeight : 0f, "left_in_wheel", activeCheese.RemainingSlices);

        if (scale == null)
            scale = FindAnyObjectByType<ScaleDisplay>();

        if (scale != null)
            StartCoroutine(MovePieceToScale(piece, scale.Holder));

        RefreshButtons();
        return true;
    }

    private IEnumerator MovePieceToScale(CheesePiece piece, Transform holder)
    {
        Vector3 start = piece.transform.position;
        Vector3 offset = start - CheeseWheel.VertexCentroid(piece.gameObject);
        float t = 0f;

        while (t < 1f)
        {
            // Served or binned while moving: stop.
            if (piece == null || piece != CurrentPiece)
                yield break;

            t += Time.deltaTime / Mathf.Max(0.01f, moveToScaleSeconds);
            piece.transform.position = Vector3.Lerp(start, holder.position + offset, Mathf.SmoothStep(0f, 1f, t));
            yield return null;
        }

        if (piece != null && piece == CurrentPiece)
            piece.transform.SetParent(holder, true);
    }

    // Wired to the Serve button: asks the round to serve the current rat.
    public void ConfirmCut()
    {
        if (roundManager == null)
        {
            Debug.LogError("CheeseController has no RoundManager");
            return;
        }

        if (!roundManager.CanServe)
        {
            roundManager.Hud.ShowFeedback("Wait for a customer at the counter", GameHud.NeutralColor);
            return;
        }

        if (CurrentPiece == null)
        {
            roundManager.Hud.ShowFeedback("Cut some cheese first!", GameHud.NeutralColor);
            return;
        }

        roundManager.ServeCurrentRat();
    }

    // Scores the piece on the scale for this rat and hands it over.
    // Returns null when there is nothing to serve.
    public ServeResult? ServeCurrentCut(RatController rat)
    {
        if (CurrentPiece == null || rat == null)
            return null;

        CheesePiece piece = CurrentPiece;

        ServeResult result = SatisfactionSystem.Evaluate(
            rat.order,
            piece.Slices,
            piece.Profile.weightPerSlice,
            piece.Profile.cheeseFlavour.ToString(),
            weightShare);

        result.cheeseName = piece.Profile.cheeseName;
        result.deliveredWeight = piece.Slices * piece.Profile.weightPerSlice;

        CurrentPiece = null;
        Destroy(piece.gameObject);
        RefreshButtons();

        return result;
    }

    // Wired to the Bin button: throws the piece away. Its slices are gone for the round.
    public void BinPiece()
    {
        if (CurrentPiece == null)
            return;

        CheesePiece piece = CurrentPiece;
        CurrentPiece = null;

        CMLog.Event("bin", "cheese", piece.Profile.cheeseName, "slices", piece.Slices);

        if (roundManager != null)
            roundManager.RecordWaste(piece.Slices);

        if (scrapBowl != null)
        {
            // Move by the mesh centre, not the pivot: Giuls' models have pivots far from the mesh.
            piece.transform.SetParent(null, true);
            Vector3 offset = piece.transform.position - CheeseWheel.VertexCentroid(piece.gameObject);
            piece.transform.position = scrapBowl.position + offset;

            GameObject crumbs = crumbsPrefab != null
                ? Instantiate(crumbsPrefab, scrapBowl.position, Quaternion.identity)
                : null;

            Destroy(piece.gameObject, 1.5f);
            if (crumbs != null)
                Destroy(crumbs, 1.5f);
        }
        else
        {
            Destroy(piece.gameObject);
        }

        RefreshButtons();
    }

    // Bins any piece left over (e.g. at round end), counting it as waste.
    public void DiscardPiece()
    {
        BinPiece();
    }

    private string RefusalReason()
    {
        if (activeCheese == null) return "no_wheel";
        if (CurrentPiece != null) return "piece_on_scale";
        if (roundManager == null || !roundManager.CanServe) return "no_customer";
        return "empty_wheel";
    }

    public void RestockAll()
    {
        foreach (CheeseWheel wheel in cheeseWheels)
        {
            if (wheel != null)
                wheel.Restock();
        }
    }

    private void RefreshButtons()
    {
        bool hasPiece = CurrentPiece != null;

        if (serveButton != null)
            serveButton.interactable = hasPiece;

        if (binButton != null)
            binButton.interactable = hasPiece;
    }
}
