using UnityEngine;

// Pure maths for knife cutting: aim angle -> slices, and how balanced the scale is.
public static class CutMath
{
    // 32 slices per wheel.
    public const float DegreesPerSlice = 11.25f;

    // Angle (degrees) measured from the wheel's cut edge, in the cutting direction.
    // Snaps to the nearest slice line; at least 1 slice, never more than is left.
    public static int SlicesForAngle(float angleFromEdge, int remaining)
    {
        if (remaining <= 0)
            return 0;

        float angle = Mathf.Repeat(angleFromEdge, 360f);
        int slices = Mathf.RoundToInt(angle / DegreesPerSlice);
        return Mathf.Clamp(slices, 1, remaining);
    }

    // -1 = empty scale (money side down), 0 = exactly the order, +1 = far too much.
    public static float Balance(float pieceWeight, float requestedWeight)
    {
        if (pieceWeight <= 0f)
            return -1f;

        if (requestedWeight <= 0f)
            return 0f;

        return Mathf.Clamp((pieceWeight - requestedWeight) / requestedWeight, -1f, 1f);
    }
}
