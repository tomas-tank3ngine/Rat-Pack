using UnityEngine;

// The outcome of serving one customer, for scoring and the HUD.
public struct ServeResult
{
    public string cheeseName;
    public int requestedSlices;
    public int deliveredSlices;
    public bool flavourMatch;
    public float deliveredWeight;

    // 0 (spot on) to 4 (way off), per Grady's satisfaction table.
    public int weightPoints;
    public int flavourPoints;
    public int combinedPoints;

    public float starDelta;
    public string rating;
}

public static class SatisfactionSystem
{
    public const int MaxPoints = 4;

    // Grady's satisfaction table: points off -> rating and star effect.
    private static readonly string[] Ratings = { "Perfect", "Good", "OK", "Bad", "Terrible" };
    private static readonly float[] StarEffects = { 0.5f, 0.25f, 0f, -0.25f, -0.5f };

    // weightShare: how much the weight counts against the flavour (0.6 = 60% weight, 40% flavour).
    public static ServeResult Evaluate(
        CustomerOrder order,
        int deliveredSlices,
        float weightPerSlice,
        string deliveredFlavour,
        float weightShare = 0.6f)
    {
        float sliceWeight = Mathf.Max(0.0001f, weightPerSlice);
        int requestedSlices = Mathf.RoundToInt(order.requestedWeight / sliceWeight);

        int weightPoints = Mathf.Min(MaxPoints, Mathf.Abs(requestedSlices - deliveredSlices));

        // Placeholder until cheeses and orders get the three flavour axes (Phase 2):
        // a match is 0 points off, a mismatch is the maximum.
        bool flavourMatch = string.Equals(order.flavour, deliveredFlavour, System.StringComparison.OrdinalIgnoreCase);
        int flavourPoints = flavourMatch ? 0 : MaxPoints;

        float w = Mathf.Clamp01(weightShare);
        float blended = w * weightPoints + (1f - w) * flavourPoints;
        int combinedPoints = Mathf.Clamp(Mathf.FloorToInt(blended + 0.5f), 0, MaxPoints);

        return new ServeResult
        {
            requestedSlices = requestedSlices,
            deliveredSlices = deliveredSlices,
            flavourMatch = flavourMatch,
            weightPoints = weightPoints,
            flavourPoints = flavourPoints,
            combinedPoints = combinedPoints,
            starDelta = StarEffects[combinedPoints],
            rating = Ratings[combinedPoints]
        };
    }
}
