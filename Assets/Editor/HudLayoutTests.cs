using System.Collections;
using System.Collections.Generic;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;

// HUD layout: the order bubble stays clear of the rat's patience circle, and the
// rat-line tracker shows who has been served, who is at the counter and who is waiting.
public class HudLayoutTests
{
    private static readonly Rect Screen1080 = new Rect(0f, 0f, 1920f, 1080f);
    private static readonly Vector2 Bubble = new Vector2(640f, 170f);

    [Test]
    public void Bubble_GoesRightOfTheCircle_WhenThereIsRoom()
    {
        var circle = new Rect(880f, 750f, 160f, 160f);
        Rect placed = HudLayout.PlaceBeside(circle, Bubble, Screen1080, 30f);

        Assert.IsFalse(placed.Overlaps(circle), "Bubble overlaps the circle: " + placed);
        Assert.AreEqual(circle.xMax + 30f, placed.xMin, 0.01f);
        Assert.AreEqual(circle.center.y, placed.center.y, 0.01f);
    }

    [Test]
    public void Bubble_GoesLeft_WhenTheRightSideIsTooNarrow()
    {
        var circle = new Rect(1500f, 500f, 160f, 160f);
        Rect placed = HudLayout.PlaceBeside(circle, Bubble, Screen1080, 30f);

        Assert.IsFalse(placed.Overlaps(circle));
        Assert.AreEqual(circle.xMin - 30f, placed.xMax, 0.01f);
        AssertInside(placed, Screen1080);
    }

    [Test]
    public void Bubble_GoesBelow_OnANarrowScreen()
    {
        var narrow = new Rect(0f, 0f, 900f, 1080f);
        var circle = new Rect(370f, 750f, 160f, 160f);
        Rect placed = HudLayout.PlaceBeside(circle, Bubble, narrow, 30f);

        Assert.IsFalse(placed.Overlaps(circle));
        AssertInside(placed, narrow);
        Assert.Less(placed.yMax, circle.yMin + 0.01f, "Expected the bubble under the circle");
    }

    [Test]
    public void Bubble_StaysOnScreen_WhenTheCircleIsNearTheTop()
    {
        var circle = new Rect(880f, 1000f, 160f, 160f);
        Rect placed = HudLayout.PlaceBeside(circle, Bubble, Screen1080, 30f);

        AssertInside(placed, Screen1080);
        Assert.IsFalse(placed.Overlaps(circle));
    }

    [Test]
    public void RatLine_ListsDoneThenCurrentThenWaiting()
    {
        var done = new List<RatOutcome> { RatOutcome.Served, RatOutcome.GaveUp };
        List<RatLineSlot> line = HudLayout.BuildRatLine(done, hasCurrent: true, waiting: 2);

        CollectionAssert.AreEqual(
            new[] { RatLineSlot.Served, RatLineSlot.GaveUp, RatLineSlot.AtCounter, RatLineSlot.Waiting, RatLineSlot.Waiting },
            line);
    }

    [Test]
    public void RatLine_WithNoRatAtTheCounter_HasNoCounterSlot()
    {
        List<RatLineSlot> line = HudLayout.BuildRatLine(new List<RatOutcome>(), hasCurrent: false, waiting: 3);
        CollectionAssert.AreEqual(new[] { RatLineSlot.Waiting, RatLineSlot.Waiting, RatLineSlot.Waiting }, line);
    }

    [Test]
    public void RatLine_SummaryText()
    {
        Assert.AreEqual("Rat line: 3 waiting", HudLayout.RatLineSummary(3));
        Assert.AreEqual("Rat line: 1 waiting", HudLayout.RatLineSummary(1));
        Assert.AreEqual("Rat line: last rat!", HudLayout.RatLineSummary(0));
    }

    // ---------- Play mode ----------

    [UnityTest]
    public IEnumerator InGame_BubbleClearsCircle_AndTrackerFollowsTheLine()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return InGameBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator InGameBody()
    {
        Time.timeScale = 10f;

        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");

        yield return WaitUntil(() => round.CanServe);
        yield return null;
        yield return null;

        GameHud hud = round.Hud;
        RatController rat = round.GetCurrentRat();

        // Bubble vs patience circle, in screen pixels.
        Assert.IsTrue(hud.TryGetPatienceScreenRect(rat, out Rect circle), "Patience circle not on screen in counter view");
        Rect bubble = hud.OrderBubbleScreenRect;
        Assert.IsFalse(bubble.Overlaps(circle), "Order bubble " + bubble + " covers the patience circle " + circle);

        // Tracker: one rat at the counter, the rest waiting.
        Assert.AreEqual(1 + round.queuedRats.Count, hud.RatLineSlots.Count);
        Assert.AreEqual(RatLineSlot.AtCounter, hud.RatLineSlots[0]);
        Assert.AreEqual(HudLayout.RatLineSummary(round.queuedRats.Count), hud.RatLineText);

        // Let the first rat give up: its slot turns into GaveUp.
        GameObject first = round.currentRat;
        yield return WaitUntil(() => round.currentRat != first);
        yield return null;
        Assert.AreEqual(RatLineSlot.GaveUp, hud.RatLineSlots[0]);

        Time.timeScale = 1f;
    }

    private static IEnumerator WaitUntil(System.Func<bool> condition, float timeout = 120f)
    {
        float t = 0f;
        while (!condition() && t < timeout)
        {
            t += Time.unscaledDeltaTime;
            yield return null;
        }
        Assert.IsTrue(condition(), "Timed out waiting");
    }

    private static void AssertInside(Rect inner, Rect outer)
    {
        Assert.GreaterOrEqual(inner.xMin, outer.xMin - 0.01f, "off the left: " + inner);
        Assert.LessOrEqual(inner.xMax, outer.xMax + 0.01f, "off the right: " + inner);
        Assert.GreaterOrEqual(inner.yMin, outer.yMin - 0.01f, "off the bottom: " + inner);
        Assert.LessOrEqual(inner.yMax, outer.yMax + 0.01f, "off the top: " + inner);
    }
}
