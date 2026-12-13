using UnityEngine;
using UnityEngine.UI;

public class CheeseController : MonoBehaviour
{

    [SerializeField] private RoundManager roundManager;
    [Header("Cheese Wheels")]
    [SerializeField]
    private CheeseWheel[] cheeseWheels;

    [Header("UI")]
    [SerializeField]
    private Slider cutSlider;

    private CheeseWheel activeCheese;

    [Header("Scoring")]
    // Kept for existing scene references; stars are now applied by the RoundManager.
    [SerializeField] private StarManager starManager;

    [Tooltip("How much weight counts against flavour when rating a serve (0.6 = 60% weight, 40% flavour).")]
    [Range(0f, 1f)]
    [SerializeField] private float weightShare = 0.6f;

    public CheeseWheel ActiveCheese => activeCheese;

    public int SelectedSlices =>
        cutSlider != null ? Mathf.RoundToInt(cutSlider.value) : 0;

    private void Start()
    {

        cutSlider.onValueChanged.AddListener(
            OnSliderChanged
        );

        if (cheeseWheels.Length > 0)
        {
            SetActiveCheese(0);
        }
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

        if (activeCheese != null && activeCheese != cheeseWheels[index])
        {
            // Leave the wheel we're moving away from showing its real state.
            activeCheese.PreviewCut(0);
        }

        activeCheese = cheeseWheels[index];

        RefreshUI();
        activeCheese.PreviewCut(SelectedSlices);
    }

    // Wired to the Confirm button: asks the round to serve the current rat.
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

        if (activeCheese == null)
        {
            Debug.LogError("activeCheese is NULL");
            return;
        }

        if (SelectedSlices <= 0)
        {
            roundManager.Hud.ShowFeedback("Cut some cheese first!", GameHud.NeutralColor);
            return;
        }

        roundManager.ServeCurrentRat();
    }

    // Scores the current cut for this rat and removes the slices from the wheel.
    // Returns null when there is nothing to serve.
    public ServeResult? ServeCurrentCut(RatController rat)
    {
        if (activeCheese == null || rat == null)
            return null;

        int amount = Mathf.Min(SelectedSlices, activeCheese.RemainingSlices);

        if (amount <= 0)
            return null;

        ServeResult result = SatisfactionSystem.Evaluate(
            rat.order,
            amount,
            activeCheese.Profile.weightPerSlice,
            activeCheese.Profile.cheeseFlavour.ToString(),
            weightShare);

        result.cheeseName = activeCheese.Profile.cheeseName;

        activeCheese.CutSlices(amount);

        cutSlider.value = 0;
        RefreshUI();

        return result;
    }

    public void RestockAll()
    {
        foreach (CheeseWheel wheel in cheeseWheels)
        {
            if (wheel != null)
                wheel.Restock();
        }

        if (cutSlider != null)
            cutSlider.value = 0;

        RefreshUI();
    }

    private void RefreshUI()
    {
        if (activeCheese == null)
            return;

        cutSlider.maxValue =
            activeCheese.RemainingSlices;

        cutSlider.value =
            Mathf.Min(
                cutSlider.value,
                activeCheese.RemainingSlices
            );
    }

    private void OnSliderChanged(float value)
    {
        if (activeCheese == null)
            return;

        int amount =
            Mathf.RoundToInt(value);

        activeCheese.PreviewCut(amount);
    }
}
