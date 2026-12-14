using System;
using System.Linq;
using NUnit.Framework;

// EditMode tests for the autoplay bot's flags, skill profiles and decision rules.
public class CMAutoPlayTests
{
    [Test]
    public void TryParse_Defaults()
    {
        Assert.IsTrue(CMAutoPlay.TryParse(new[] { "game.exe", "-autoplay" }, out CMAutoPlay.Settings s));
        Assert.AreEqual("average", s.profile);
        Assert.AreEqual(10f, s.speed);
        Assert.AreEqual(1, s.games);
        Assert.AreEqual(30f, s.minutes);
    }

    [Test]
    public void TryParse_AllFlags()
    {
        string[] args =
        {
            "game.exe", "-autoplay", "sloppy", "-autoplay-speed", "20", "-autoplay-seed", "7",
            "-autoplay-games", "3", "-autoplay-minutes", "5"
        };
        Assert.IsTrue(CMAutoPlay.TryParse(args, out CMAutoPlay.Settings s));
        Assert.AreEqual("sloppy", s.profile);
        Assert.AreEqual(20f, s.speed);
        Assert.AreEqual(7, s.seed);
        Assert.AreEqual(3, s.games);
        Assert.AreEqual(5f, s.minutes);
    }

    [Test]
    public void TryParse_NoFlag_False()
    {
        Assert.IsFalse(CMAutoPlay.TryParse(new[] { "game.exe", "-batchmode" }, out _));
    }

    [Test]
    public void TryParse_ProfileFollowedByFlag()
    {
        Assert.IsTrue(CMAutoPlay.TryParse(new[] { "game.exe", "-autoplay", "-autoplay-seed", "4" }, out CMAutoPlay.Settings s));
        Assert.AreEqual("average", s.profile);
        Assert.AreEqual(4, s.seed);
    }

    [Test]
    public void Profiles_MatchSpec()
    {
        CMBotProfile good = CMBotProfile.Get("good");
        Assert.AreEqual(2f, good.reactionMin);
        Assert.AreEqual(4f, good.reactionMax);
        Assert.AreEqual(0.05f, good.wrongFlavour);
        Assert.AreEqual(1f, good.sliceErrorSd);
        Assert.AreEqual(3, good.binWhenOffBy);
        Assert.AreEqual(0.4f, good.binIfPatienceAbove);

        CMBotProfile perfect = CMBotProfile.Get("perfect");
        Assert.AreEqual(1f, perfect.reactionMin);
        Assert.AreEqual(1f, perfect.reactionMax);
        Assert.AreEqual(0f, perfect.wrongFlavour);
        Assert.AreEqual(0f, perfect.sliceErrorSd);
        Assert.AreEqual(0, perfect.binWhenOffBy);

        CMBotProfile average = CMBotProfile.Get("average");
        Assert.AreEqual(3f, average.reactionMin);
        Assert.AreEqual(6f, average.reactionMax);
        Assert.AreEqual(0.15f, average.wrongFlavour);
        Assert.AreEqual(2f, average.sliceErrorSd);
        Assert.AreEqual(4, average.binWhenOffBy);
        Assert.AreEqual(0.5f, average.binIfPatienceAbove);

        CMBotProfile sloppy = CMBotProfile.Get("sloppy");
        Assert.AreEqual(5f, sloppy.reactionMin);
        Assert.AreEqual(10f, sloppy.reactionMax);
        Assert.AreEqual(0.3f, sloppy.wrongFlavour);
        Assert.AreEqual(4f, sloppy.sliceErrorSd);
        Assert.AreEqual(0, sloppy.binWhenOffBy);

        Assert.AreEqual("average", CMBotProfile.Get("nonsense").name);
        CollectionAssert.AreEqual(new[] { "perfect", "good", "average", "sloppy" }, CMBotProfile.Names);
    }

    [Test]
    public void IntendedSlices_Perfect_IsExact()
    {
        var rng = new Random(1);
        CMBotProfile p = CMBotProfile.Get("perfect");
        for (int i = 0; i < 1000; i++)
            Assert.AreEqual(7, CMAutoPlay.IntendedSlices(7, 32, p, rng));
    }

    [Test]
    public void IntendedSlices_Clamped()
    {
        var rng = new Random(2);
        CMBotProfile p = CMBotProfile.Get("sloppy");
        for (int i = 0; i < 1000; i++)
        {
            int n = CMAutoPlay.IntendedSlices(2, 3, p, rng);
            Assert.That(n, Is.InRange(1, 3));
        }
    }

    [Test]
    public void IntendedSlices_SpreadMatchesSd()
    {
        var rng = new Random(3);
        CMBotProfile p = CMBotProfile.Get("average");
        double[] draws = Enumerable.Range(0, 5000).Select(_ => (double)CMAutoPlay.IntendedSlices(20, 32, p, rng)).ToArray();
        double mean = draws.Average();
        double sd = Math.Sqrt(draws.Select(d => (d - mean) * (d - mean)).Average());
        Assert.AreEqual(20.0, mean, 0.2);
        Assert.AreEqual(2.0, sd, 0.2);
    }

    [Test]
    public void ShouldBin_Good()
    {
        CMBotProfile p = CMBotProfile.Get("good");
        Assert.IsTrue(CMAutoPlay.ShouldBin(8, 5, 0.5f, p));
        Assert.IsTrue(CMAutoPlay.ShouldBin(2, 5, 0.5f, p));
        Assert.IsFalse(CMAutoPlay.ShouldBin(7, 5, 0.5f, p));
        Assert.IsFalse(CMAutoPlay.ShouldBin(8, 5, 0.4f, p));
    }

    [Test]
    public void ShouldBin_SloppyAndPerfect_Never()
    {
        Assert.IsFalse(CMAutoPlay.ShouldBin(20, 5, 1f, CMBotProfile.Get("sloppy")));
        Assert.IsFalse(CMAutoPlay.ShouldBin(20, 5, 1f, CMBotProfile.Get("perfect")));
    }

    private static readonly string[] Flavours = { "Soft", "Crumbly", "Mild" };

    [Test]
    public void ChooseWheel_Perfect_PicksFlavour()
    {
        var rng = new Random(4);
        for (int i = 0; i < 100; i++)
        {
            int pick = CMAutoPlay.ChooseWheel(Flavours, new[] { 32, 32, 32 }, "Mild", CMBotProfile.Get("perfect"), rng, out bool fallback);
            Assert.AreEqual(2, pick);
            Assert.IsFalse(fallback);
        }
    }

    [Test]
    public void ChooseWheel_EmptyWheel_FallsBack()
    {
        var rng = new Random(5);
        int pick = CMAutoPlay.ChooseWheel(Flavours, new[] { 10, 0, 4 }, "Crumbly", CMBotProfile.Get("perfect"), rng, out bool fallback);
        Assert.That(pick, Is.EqualTo(0).Or.EqualTo(2));
        Assert.IsTrue(fallback);

        Assert.AreEqual(-1, CMAutoPlay.ChooseWheel(Flavours, new[] { 0, 0, 0 }, "Soft", CMBotProfile.Get("perfect"), rng, out _));
    }

    [Test]
    public void ChooseWheel_Sloppy_SometimesWrong()
    {
        var rng = new Random(6);
        CMBotProfile p = CMBotProfile.Get("sloppy");
        int wrong = 0;
        for (int i = 0; i < 2000; i++)
        {
            if (CMAutoPlay.ChooseWheel(Flavours, new[] { 32, 32, 32 }, "Soft", p, rng, out _) != 0)
                wrong++;
        }
        Assert.AreEqual(0.30, wrong / 2000.0, 0.04);
    }
}
