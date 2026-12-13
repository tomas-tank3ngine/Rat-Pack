using NUnit.Framework;

public class CutMathTests
{
    [Test]
    public void SlicesForAngle_RoundsToNearestLine()
    {
        Assert.AreEqual(1, CutMath.SlicesForAngle(0.1f, 32));          // minimum 1
        Assert.AreEqual(3, CutMath.SlicesForAngle(38.7f, 32));         // 3.44 slices
        Assert.AreEqual(4, CutMath.SlicesForAngle(39.8f, 32));         // 3.54 slices
        Assert.AreEqual(4, CutMath.SlicesForAngle(39.8f + 360f, 32));  // wraps
    }

    [Test]
    public void SlicesForAngle_ClampsToStock()
    {
        Assert.AreEqual(5, CutMath.SlicesForAngle(200f, 5));
    }

    [Test]
    public void SlicesForAngle_EmptyWheel_IsZero()
    {
        Assert.AreEqual(0, CutMath.SlicesForAngle(50f, 0));
    }

    [Test]
    public void Balance_LevelWhenExact_SignedByError_Clamped()
    {
        Assert.AreEqual(0f, CutMath.Balance(60f, 60f));
        Assert.AreEqual(-0.5f, CutMath.Balance(30f, 60f));
        Assert.AreEqual(1f, CutMath.Balance(180f, 60f));
        Assert.AreEqual(-1f, CutMath.Balance(0f, 60f));   // empty scale: money-side down
        Assert.AreEqual(0f, CutMath.Balance(40f, 0f));    // no order: level
    }

    [Test]
    public void ShouldCut_OnlyOnClickOffUiWhenAllowed()
    {
        for (int i = 0; i < 8; i++)
        {
            bool clicked = (i & 1) != 0, overUi = (i & 2) != 0, canCut = (i & 4) != 0;
            bool expected = clicked && !overUi && canCut;
            Assert.AreEqual(expected, KnifeAimer.ShouldCut(clicked, overUi, canCut),
                "clicked=" + clicked + " overUi=" + overUi + " canCut=" + canCut);
        }
    }
}
