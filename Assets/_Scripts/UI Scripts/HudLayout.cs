using System.Collections.Generic;
using UnityEngine;

// How each rat of the round ended up, in the order they reached the counter.
public enum RatOutcome
{
    Served,
    GaveUp
}

// One place in the HUD's rat-line tracker.
public enum RatLineSlot
{
    Served,
    GaveUp,
    AtCounter,
    Waiting
}

// Pure layout helpers for GameHud, kept free of scene objects so they can be unit tested.
// Rects are in screen space with y up (Unity's screen and overlay-canvas convention).
public static class HudLayout
{
    // Places a box of the given size next to `avoid` without covering it: to the right,
    // else to the left, else below, else above. The box is centred on `avoid` along the
    // other axis and kept inside `bounds`.
    public static Rect PlaceBeside(Rect avoid, Vector2 size, Rect bounds, float gap)
    {
        var right = new Rect(avoid.xMax + gap, avoid.center.y - size.y * 0.5f, size.x, size.y);
        var left = new Rect(avoid.xMin - gap - size.x, avoid.center.y - size.y * 0.5f, size.x, size.y);
        var below = new Rect(avoid.center.x - size.x * 0.5f, avoid.yMin - gap - size.y, size.x, size.y);
        var above = new Rect(avoid.center.x - size.x * 0.5f, avoid.yMax + gap, size.x, size.y);

        // Sideways placements may slide vertically, stacked ones horizontally; the side
        // facing the circle must already fit.
        if (right.xMax <= bounds.xMax && size.y <= bounds.height)
            return ClampY(right, bounds);

        if (left.xMin >= bounds.xMin && size.y <= bounds.height)
            return ClampY(left, bounds);

        if (below.yMin >= bounds.yMin && size.x <= bounds.width)
            return ClampX(below, bounds);

        if (above.yMax <= bounds.yMax && size.x <= bounds.width)
            return ClampX(above, bounds);

        // Nothing fits cleanly: stay on screen, accepting some overlap.
        return ClampX(ClampY(right, bounds), bounds);
    }

    public static List<RatLineSlot> BuildRatLine(IList<RatOutcome> done, bool hasCurrent, int waiting)
    {
        var slots = new List<RatLineSlot>();

        if (done != null)
        {
            foreach (RatOutcome outcome in done)
                slots.Add(outcome == RatOutcome.Served ? RatLineSlot.Served : RatLineSlot.GaveUp);
        }

        if (hasCurrent)
            slots.Add(RatLineSlot.AtCounter);

        for (int i = 0; i < waiting; i++)
            slots.Add(RatLineSlot.Waiting);

        return slots;
    }

    public static string RatLineSummary(int waiting)
    {
        return waiting > 0 ? "Rat line: " + waiting + " waiting" : "Rat line: last rat!";
    }

    private static Rect ClampX(Rect r, Rect bounds)
    {
        r.x = Mathf.Clamp(r.x, bounds.xMin, Mathf.Max(bounds.xMin, bounds.xMax - r.width));
        return r;
    }

    private static Rect ClampY(Rect r, Rect bounds)
    {
        r.y = Mathf.Clamp(r.y, bounds.yMin, Mathf.Max(bounds.yMin, bounds.yMax - r.height));
        return r;
    }
}
