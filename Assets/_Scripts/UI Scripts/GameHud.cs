using System;
using System.Collections;
using System.Collections.Generic;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

// Gameplay HUD built at runtime: the rat's order bubble, the rat-line tracker, serve
// feedback, round banner, and the round-summary / game-end panels. Placeholder styling; swap for designed
// prefabs (e.g. Franco's flavour bubble) when they're ready.
public class GameHud : MonoBehaviour
{
    public static readonly Color GoodColor = new Color(0.45f, 0.85f, 0.35f);
    public static readonly Color BadColor = new Color(0.95f, 0.4f, 0.35f);
    public static readonly Color NeutralColor = new Color(1f, 0.92f, 0.7f);

    private static readonly Color BubbleColor = new Color(1f, 0.97f, 0.88f, 0.95f);
    private static readonly Color InkColor = new Color(0.2f, 0.13f, 0.08f);
    private static readonly Color DimColor = new Color(0f, 0f, 0f, 0.65f);
    private static readonly Color CardColor = new Color(0.17f, 0.11f, 0.07f, 0.97f);
    private static readonly Color ButtonColor = new Color(0.98f, 0.73f, 0.2f);
    private static readonly Color TrackerColor = new Color(0.17f, 0.11f, 0.07f, 0.8f);
    private static readonly Color WaitingColor = new Color(1f, 0.92f, 0.7f, 0.3f);

    // Order bubble: docked top centre, or beside the rat's patience circle when that is on screen.
    private static readonly Vector2 BubbleSize = new Vector2(640f, 170f);
    private const float BubbleDockedTop = 170f;
    private const float BubbleGap = 30f;

    private const float PipSize = 28f;
    private const float PipCurrentSize = 38f;
    private const float PipSpacing = 10f;
    private const float TrackerPadding = 18f;

    [SerializeField] private int mainMenuSceneIndex = 0;
    [SerializeField] private float feedbackSeconds = 2f;
    [SerializeField] private float bannerSeconds = 2f;

    private Canvas canvas;
    private GameObject orderBubble;
    private RectTransform orderBubbleRect;
    private TextMeshProUGUI orderText;
    private RatController orderRat;

    private RoundManager round;
    private readonly Vector3[] corners = new Vector3[4];

    private RectTransform tracker;
    private TextMeshProUGUI trackerText;
    private RectTransform pipRow;
    private readonly List<Image> pips = new List<Image>();
    private List<RatLineSlot> ratLine = new List<RatLineSlot>();
    private TextMeshProUGUI feedbackText;
    private TextMeshProUGUI bannerText;
    private TextMeshProUGUI roundLabel;

    private GameObject modal;
    private TextMeshProUGUI modalTitle;
    private TextMeshProUGUI modalBody;
    private Button primaryButton;
    private TextMeshProUGUI primaryLabel;
    private Button secondaryButton;
    private TextMeshProUGUI secondaryLabel;

    private Coroutine feedbackRoutine;
    private Coroutine bannerRoutine;

    public static GameHud FindOrCreate()
    {
        GameHud hud = FindAnyObjectByType<GameHud>();

        if (hud != null)
            return hud;

        return new GameObject("GameHud").AddComponent<GameHud>();
    }

    private void Awake()
    {
        Build();
    }

    private void LateUpdate()
    {
        PlaceOrderBubble();
        RefreshRatLine();
    }

    // ---------- Read-outs (used by tests) ----------

    // The order bubble's rect in screen pixels.
    public Rect OrderBubbleScreenRect
    {
        get
        {
            float k = canvas.scaleFactor;
            Rect r = CanvasRectOf(orderBubbleRect);
            return new Rect(r.x * k, r.y * k, r.width * k, r.height * k);
        }
    }

    public IReadOnlyList<RatLineSlot> RatLineSlots => ratLine;
    public string RatLineText => trackerText.text;

    // Screen-pixel rect of the rat's patience circle, when it is in front of the camera and on screen.
    public bool TryGetPatienceScreenRect(RatController rat, out Rect rect)
    {
        rect = default;
        Camera cam = ActiveCamera;

        if (rat == null || cam == null || !rat.TryGetPatienceCorners(corners))
            return false;

        Vector2 min = new Vector2(float.MaxValue, float.MaxValue);
        Vector2 max = new Vector2(float.MinValue, float.MinValue);

        foreach (Vector3 corner in corners)
        {
            Vector3 p = cam.WorldToScreenPoint(corner);
            if (p.z <= 0f)
                return false;

            min = Vector2.Min(min, p);
            max = Vector2.Max(max, p);
        }

        rect = Rect.MinMaxRect(min.x, min.y, max.x, max.y);
        return rect.Overlaps(cam.pixelRect);
    }

    // ---------- Public API ----------

    public void ShowOrder(RatController rat, float sliceWeight)
    {
        int slices = Mathf.RoundToInt(rat.order.requestedWeight / Mathf.Max(0.0001f, sliceWeight));
        string sliceWord = slices == 1 ? "slice" : "slices";

        string text = "<b>" + rat.DisplayName + "</b>\n" +
                      "\"" + rat.order.flavour + " cheese, " + slices + " " + sliceWord + " please!\"" +
                      "  <size=80%>(" + Mathf.RoundToInt(rat.order.requestedWeight) + " g)</size>";

        if (!string.IsNullOrEmpty(rat.greeting))
            text += "\n<size=80%><i>" + rat.greeting + "</i></size>";

        orderText.text = text;
        orderRat = rat;
        orderBubble.SetActive(true);
        PlaceOrderBubble();
    }

    public void HideOrder()
    {
        if (orderBubble != null)
            orderBubble.SetActive(false);

        orderRat = null;
    }

    public void ShowFeedback(string message, Color color)
    {
        if (feedbackRoutine != null)
            StopCoroutine(feedbackRoutine);

        feedbackRoutine = StartCoroutine(ShowFor(feedbackText, message, color, feedbackSeconds));
    }

    public void ShowRoundBanner(int round, int lastRound)
    {
        string label = lastRound > 0 ? "Round " + round + " / " + lastRound : "Round " + round;
        roundLabel.text = label;

        if (bannerRoutine != null)
            StopCoroutine(bannerRoutine);

        bannerRoutine = StartCoroutine(ShowFor(bannerText, label, NeutralColor, bannerSeconds));
    }

    public void ShowRoundSummary(RoundManager round, Action onContinue)
    {
        RoundManager.RoundStats stats = round.Stats;
        float starChange = round.StarManager.stars - stats.starsAtStart;

        string body =
            "Rats served: " + stats.served + "\n" +
            "Perfect serves: " + stats.perfect + "\n" +
            "Rats who gave up: " + stats.timedOut + "\n" +
            "Cheese wasted: " + stats.wasted + " slices\n\n" +
            "Rating: " + FormatStars(round.StarManager.stars) +
            "  (" + FormatStarChange(starChange) + " this round)";

        ShowModal(
            "Round " + round.CurrentRound + " complete!",
            body,
            "Next round",
            () =>
            {
                HideModal();
                onContinue?.Invoke();
            },
            "Main menu",
            LoadMainMenu);
    }

    public void ShowGameEnd(RoundManager round)
    {
        RoundManager.RoundStats total = round.TotalStats;

        string title = round.GameWon ? "Shop's closed. Great day!" : "The rats have spoken...";
        string intro = round.GameWon
            ? "You made it through every round."
            : "Your rating hit zero stars.";

        string body =
            intro + "\n\n" +
            "Rats served: " + total.served + "\n" +
            "Perfect serves: " + total.perfect + "\n" +
            "Rats who gave up: " + total.timedOut + "\n" +
            "Cheese wasted: " + total.wasted + " slices\n\n" +
            "Final rating: " + FormatStars(round.StarManager.stars);

        ShowModal(title, body, "Play again", RestartScene, "Main menu", LoadMainMenu);
    }

    // ---------- Internals ----------

    // Plain text: the default TMP font has no star glyph.
    public static string FormatStars(float stars)
    {
        return stars.ToString("0.##") + (Mathf.Approximately(stars, 1f) ? " star" : " stars");
    }

    public static string FormatStarChange(float delta)
    {
        if (Mathf.Approximately(delta, 0f))
            return "no change";

        string sign = delta > 0f ? "+" : "-";
        return sign + FormatStars(Mathf.Abs(delta));
    }

    private RoundManager Round
    {
        get
        {
            if (round == null)
                round = FindAnyObjectByType<RoundManager>();
            return round;
        }
    }

    // The rendering camera (Camera.main is disabled in CheeseShop).
    private Camera ActiveCamera
    {
        get
        {
            RoundManager r = Round;
            if (r != null && r.cameraManagerScript != null && r.cameraManagerScript.Camera != null)
                return r.cameraManagerScript.Camera;
            return Camera.main;
        }
    }

    private Rect CanvasBounds => ((RectTransform)canvas.transform).rect;

    // Rect of a bottom-left-anchored child of the canvas, in canvas units.
    private static Rect CanvasRectOf(RectTransform rect)
    {
        return new Rect(rect.anchoredPosition, rect.sizeDelta);
    }

    private void PlaceOrderBubble()
    {
        if (orderBubble == null || !orderBubble.activeSelf)
            return;

        Rect bounds = CanvasBounds;
        bounds.position = Vector2.zero;

        Rect placed;
        if (TryGetPatienceScreenRect(orderRat, out Rect circle))
        {
            float k = canvas.scaleFactor;
            var circleCanvas = new Rect(circle.x / k, circle.y / k, circle.width / k, circle.height / k);
            placed = HudLayout.PlaceBeside(circleCanvas, BubbleSize, bounds, BubbleGap);
        }
        else
        {
            placed = new Rect(
                (bounds.width - BubbleSize.x) * 0.5f,
                bounds.height - BubbleDockedTop - BubbleSize.y,
                BubbleSize.x,
                BubbleSize.y);
        }

        orderBubbleRect.anchoredPosition = placed.position;
        orderBubbleRect.sizeDelta = placed.size;
    }

    private void RefreshRatLine()
    {
        RoundManager r = Round;

        if (r == null || r.GameOver)
        {
            tracker.gameObject.SetActive(false);
            return;
        }

        ratLine = HudLayout.BuildRatLine(r.Stats.outcomes, r.currentRat != null, r.queuedRats.Count);
        trackerText.text = HudLayout.RatLineSummary(r.queuedRats.Count);
        tracker.gameObject.SetActive(ratLine.Count > 0);

        while (pips.Count < ratLine.Count)
        {
            var go = new GameObject("Pip", typeof(RectTransform), typeof(Image));
            go.transform.SetParent(pipRow, false);
            var image = go.GetComponent<Image>();
            image.raycastTarget = false;
            pips.Add(image);
        }

        float x = 0f;
        for (int i = 0; i < pips.Count; i++)
        {
            bool used = i < ratLine.Count;
            pips[i].gameObject.SetActive(used);
            if (!used)
                continue;

            RatLineSlot slot = ratLine[i];
            float size = slot == RatLineSlot.AtCounter ? PipCurrentSize : PipSize;

            pips[i].color = SlotColor(slot);
            Place(pips[i].rectTransform, new Vector2(0f, 0.5f), new Vector2(x, 0f), new Vector2(size, size), new Vector2(0f, 0.5f));
            x += size + PipSpacing;
        }

        float rowWidth = Mathf.Max(0f, x - PipSpacing);
        tracker.sizeDelta = new Vector2(Mathf.Max(330f, rowWidth + TrackerPadding * 2f), tracker.sizeDelta.y);
    }

    private static Color SlotColor(RatLineSlot slot)
    {
        switch (slot)
        {
            case RatLineSlot.Served: return GoodColor;
            case RatLineSlot.GaveUp: return BadColor;
            case RatLineSlot.AtCounter: return ButtonColor;
            default: return WaitingColor;
        }
    }

    private IEnumerator ShowFor(TextMeshProUGUI label, string message, Color color, float seconds)
    {
        label.text = message;
        label.color = color;
        label.gameObject.SetActive(true);

        yield return new WaitForSeconds(seconds);

        label.gameObject.SetActive(false);
    }

    private void ShowModal(string title, string body, string primary, Action onPrimary, string secondary, Action onSecondary)
    {
        modalTitle.text = title;
        modalBody.text = body;

        primaryLabel.text = primary;
        primaryButton.onClick.RemoveAllListeners();
        primaryButton.onClick.AddListener(() => onPrimary?.Invoke());

        secondaryLabel.text = secondary;
        secondaryButton.onClick.RemoveAllListeners();
        secondaryButton.onClick.AddListener(() => onSecondary?.Invoke());

        HideOrder();
        modal.SetActive(true);
    }

    private void HideModal()
    {
        modal.SetActive(false);
    }

    private void RestartScene()
    {
        SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
    }

    private void LoadMainMenu()
    {
        SceneManager.LoadScene(mainMenuSceneIndex);
    }

    private void Build()
    {
        var canvasGo = new GameObject("HudCanvas", typeof(RectTransform), typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
        canvasGo.transform.SetParent(transform, false);

        canvas = canvasGo.GetComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvas.sortingOrder = 100;

        var scaler = canvasGo.GetComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1920, 1080);
        scaler.matchWidthOrHeight = 0.5f;

        Transform root = canvasGo.transform;

        // Order bubble: placed every frame by PlaceOrderBubble, in canvas units from the bottom left.
        orderBubble = CreatePanel(root, "OrderBubble", Vector2.zero, Vector2.zero, BubbleSize, BubbleColor, false);
        orderBubbleRect = (RectTransform)orderBubble.transform;
        orderBubbleRect.pivot = Vector2.zero;
        orderText = CreateText(orderBubble.transform, "OrderText", 30f, InkColor, TextAlignmentOptions.Center);
        orderText.enableAutoSizing = true;
        orderText.fontSizeMin = 18f;
        orderText.fontSizeMax = 30f;
        Stretch(orderText.rectTransform, 20f);
        orderBubble.SetActive(false);

        // Rat-line tracker, top left: one pip per rat this round (served, gave up, at the counter, waiting).
        tracker = (RectTransform)CreatePanel(root, "RatLineTracker", new Vector2(0f, 1f), new Vector2(40f, -40f), new Vector2(330f, 100f), TrackerColor, false).transform;
        tracker.pivot = new Vector2(0f, 1f);
        tracker.anchoredPosition = new Vector2(40f, -40f);

        trackerText = CreateText(tracker, "Label", 28f, NeutralColor, TextAlignmentOptions.Left);
        trackerText.textWrappingMode = TextWrappingModes.NoWrap;
        Place(trackerText.rectTransform, new Vector2(0f, 1f), new Vector2(TrackerPadding, -10f), new Vector2(600f, 40f), new Vector2(0f, 1f));

        pipRow = new GameObject("Pips", typeof(RectTransform)).GetComponent<RectTransform>();
        pipRow.SetParent(tracker, false);
        Place(pipRow, new Vector2(0f, 0f), new Vector2(TrackerPadding, 30f), new Vector2(0f, PipCurrentSize), new Vector2(0f, 0.5f));
        tracker.gameObject.SetActive(false);

        // Round label, top right.
        roundLabel = CreateText(root, "RoundLabel", 30f, NeutralColor, TextAlignmentOptions.Right);
        Place(roundLabel.rectTransform, new Vector2(1f, 1f), new Vector2(-40f, -40f), new Vector2(400f, 50f), new Vector2(1f, 1f));

        // Serve feedback, middle of the screen.
        feedbackText = CreateText(root, "Feedback", 52f, NeutralColor, TextAlignmentOptions.Center);
        feedbackText.fontStyle = FontStyles.Bold;
        feedbackText.outlineWidth = 0.2f;
        feedbackText.outlineColor = Color.black;
        Place(feedbackText.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0f, 120f), new Vector2(1200f, 90f), new Vector2(0.5f, 0.5f));
        feedbackText.gameObject.SetActive(false);

        // Round start banner.
        bannerText = CreateText(root, "RoundBanner", 80f, NeutralColor, TextAlignmentOptions.Center);
        bannerText.fontStyle = FontStyles.Bold;
        bannerText.outlineWidth = 0.2f;
        bannerText.outlineColor = Color.black;
        Place(bannerText.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0f, 260f), new Vector2(1200f, 120f), new Vector2(0.5f, 0.5f));
        bannerText.gameObject.SetActive(false);

        // Modal: dim backdrop + card with title, body and two buttons.
        modal = CreatePanel(root, "Modal", new Vector2(0.5f, 0.5f), Vector2.zero, Vector2.zero, DimColor, true);
        Stretch((RectTransform)modal.transform, 0f);

        GameObject card = CreatePanel(modal.transform, "Card", new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(820f, 560f), CardColor, true);

        modalTitle = CreateText(card.transform, "Title", 48f, NeutralColor, TextAlignmentOptions.Center);
        modalTitle.fontStyle = FontStyles.Bold;
        Place(modalTitle.rectTransform, new Vector2(0.5f, 1f), new Vector2(0f, -40f), new Vector2(740f, 70f), new Vector2(0.5f, 1f));

        modalBody = CreateText(card.transform, "Body", 32f, Color.white, TextAlignmentOptions.Center);
        Place(modalBody.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0f, 10f), new Vector2(720f, 300f), new Vector2(0.5f, 0.5f));

        primaryButton = CreateButton(card.transform, "PrimaryButton", new Vector2(-190f, 50f), out primaryLabel);
        secondaryButton = CreateButton(card.transform, "SecondaryButton", new Vector2(190f, 50f), out secondaryLabel);

        modal.SetActive(false);
    }

    private static GameObject CreatePanel(Transform parent, string name, Vector2 anchor, Vector2 position, Vector2 size, Color color, bool blocksClicks)
    {
        var go = new GameObject(name, typeof(RectTransform), typeof(Image));
        go.transform.SetParent(parent, false);

        var image = go.GetComponent<Image>();
        image.color = color;
        image.raycastTarget = blocksClicks;

        Place((RectTransform)go.transform, anchor, position, size, new Vector2(0.5f, anchor.y));
        return go;
    }

    private static TextMeshProUGUI CreateText(Transform parent, string name, float size, Color color, TextAlignmentOptions alignment)
    {
        var go = new GameObject(name, typeof(RectTransform), typeof(TextMeshProUGUI));
        go.transform.SetParent(parent, false);

        var text = go.GetComponent<TextMeshProUGUI>();
        text.fontSize = size;
        text.color = color;
        text.alignment = alignment;
        text.raycastTarget = false;
        text.textWrappingMode = TextWrappingModes.Normal;
        return text;
    }

    private static Button CreateButton(Transform parent, string name, Vector2 position, out TextMeshProUGUI label)
    {
        var go = new GameObject(name, typeof(RectTransform), typeof(Image), typeof(Button));
        go.transform.SetParent(parent, false);
        go.GetComponent<Image>().color = ButtonColor;
        Place((RectTransform)go.transform, new Vector2(0.5f, 0f), position, new Vector2(320f, 80f), new Vector2(0.5f, 0f));

        label = CreateText(go.transform, "Label", 32f, InkColor, TextAlignmentOptions.Center);
        label.fontStyle = FontStyles.Bold;
        Stretch(label.rectTransform, 0f);

        return go.GetComponent<Button>();
    }

    private static void Place(RectTransform rect, Vector2 anchor, Vector2 position, Vector2 size, Vector2 pivot)
    {
        rect.anchorMin = anchor;
        rect.anchorMax = anchor;
        rect.pivot = pivot;
        rect.anchoredPosition = position;
        rect.sizeDelta = size;
    }

    private static void Stretch(RectTransform rect, float padding)
    {
        rect.anchorMin = Vector2.zero;
        rect.anchorMax = Vector2.one;
        rect.pivot = new Vector2(0.5f, 0.5f);
        rect.offsetMin = new Vector2(padding, padding);
        rect.offsetMax = new Vector2(-padding, -padding);
    }
}
