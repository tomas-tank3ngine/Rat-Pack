using System.Collections;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;
using UnityEngine.UI;

// Smoke tests for the Phase 1 gameplay loop. Run from Window > General > Test Runner (EditMode).
public class Phase1SmokeTests
{
    [Test]
    public void Scoring_FollowsSatisfactionTable()
    {
        var order = new CustomerOrder { flavour = "Soft", requestedWeight = 50 };

        Assert.AreEqual(0.5f, SatisfactionSystem.Evaluate(order, 5, 10, "Soft").starDelta);
        Assert.AreEqual(0.25f, SatisfactionSystem.Evaluate(order, 6, 10, "Soft").starDelta);
        Assert.AreEqual(0.25f, SatisfactionSystem.Evaluate(order, 3, 10, "Soft").starDelta);
        Assert.AreEqual(0f, SatisfactionSystem.Evaluate(order, 5, 10, "Aged").starDelta);
        Assert.AreEqual(-0.25f, SatisfactionSystem.Evaluate(order, 7, 10, "Aged").starDelta);
        Assert.AreEqual(-0.5f, SatisfactionSystem.Evaluate(order, 12, 10, "Aged").starDelta);
    }

    [UnityTest]
    public IEnumerator PerfectServes_WinAllRounds()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        Time.timeScale = 6f;

        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");
        Assert.IsNotNull(round);
        Assert.AreEqual(3, round.LastRoundNumber);

        int served = 0;
        int shortServes = 0;
        float guard = 0f;

        while (!round.GameOver && guard < 600f)
        {
            if (IsModalOpen())
            {
                Assert.IsFalse(round.IsLastRound, "Summary shown after the last round");
                ClickPrimary();
                yield return null;
                continue;
            }

            if (round.CanServe)
            {
                float before = round.StarManager.stars;
                bool full = ServeCorrectly(round, extraSlices: 0);
                served++;
                if (!full) shortServes++;
                yield return null;
                if (full)
                    Assert.AreEqual(Mathf.Min(5f, before + 0.5f), round.StarManager.stars, 0.001f);
                Assert.IsTrue(round.currentRat == null || round.GetCurrentRat().patience > 0f);
            }

            guard += Time.unscaledDeltaTime;
            yield return null;
        }

        Assert.IsTrue(round.GameOver, "Game never ended");
        Assert.IsTrue(round.GameWon, "Expected a win");
        Assert.AreEqual(12, served);
        Assert.AreEqual(12 - shortServes, round.TotalStats.perfect);
        Debug.Log("Serves limited by an empty wheel: " + shortServes);
        Assert.IsTrue(IsModalOpen(), "End screen not shown");

        Time.timeScale = 1f;
        yield return new ExitPlayMode();
    }

    [UnityTest]
    public IEnumerator TimeoutsAndBadServes_LoseAtZeroStars()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        // Lambdas below capture locals; start them after the play-mode domain reload.
        yield return LosePath();
        yield return new ExitPlayMode();
    }

    private static IEnumerator LosePath()
    {
        Time.timeScale = 10f;

        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");

        // First rat: let it time out (-1 star) and check the next rat comes up.
        yield return WaitUntil(() => round.CanServe);
        GameObject firstRat = round.currentRat;
        float before = round.StarManager.stars;

        // Serve with no piece on the scale must not serve.
        round.cheeseController.ConfirmCut();
        yield return null;
        Assert.AreEqual(firstRat, round.currentRat);

        yield return WaitUntil(() => round.currentRat != firstRat);
        Assert.AreEqual(before - round.timeoutStarPenalty, round.StarManager.stars, 0.001f);
        yield return WaitUntil(() => firstRat == null);  // despawned at the exit

        // Keep serving the wrong cheese, badly, until the rating hits zero.
        float guard = 0f;
        while (!round.GameOver && guard < 300f)
        {
            if (IsModalOpen())
                ClickPrimary();
            else if (round.CanServe)
                ServeWrongCheese(round);

            guard += Time.unscaledDeltaTime;
            yield return null;
        }

        Assert.IsTrue(round.GameOver);
        Assert.IsFalse(round.GameWon);
        Assert.AreEqual(0f, round.StarManager.stars, 0.001f);
        Assert.IsTrue(IsModalOpen());

        Time.timeScale = 1f;
    }

    // ---------- helpers ----------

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

    // Returns false when the wheel didn't have enough slices left for the order.
    private static bool ServeCorrectly(RoundManager round, int extraSlices)
    {
        RatController rat = round.GetCurrentRat();
        SelectCheese(round, w => w.Profile.cheeseFlavour.ToString() == rat.order.flavour);
        int wanted = Mathf.RoundToInt(rat.order.requestedWeight / 10f) + extraSlices;
        int got = Cut(round, wanted);
        round.cheeseController.ConfirmCut();
        return got == wanted;
    }

    private static void ServeWrongCheese(RoundManager round)
    {
        RatController rat = round.GetCurrentRat();
        SelectCheese(round, w => w.Profile.cheeseFlavour.ToString() != rat.order.flavour);
        Cut(round, Mathf.RoundToInt(rat.order.requestedWeight / 10f) + 4);
        round.cheeseController.ConfirmCut();
    }

    private static void SelectCheese(RoundManager round, System.Func<CheeseWheel, bool> want)
    {
        RoundManager.CameraView[] views =
        {
            RoundManager.CameraView.Cheese1, RoundManager.CameraView.Cheese2, RoundManager.CameraView.Cheese3
        };

        foreach (var view in views)
        {
            round.ChangeCameraView(view);
            if (want(round.cheeseController.ActiveCheese))
                return;
        }

        Assert.Fail("No cheese matched");
    }

    // Cuts a piece from the active wheel (clamped to what's left). Returns the piece's size.
    private static int Cut(RoundManager round, int slices)
    {
        CheeseController cc = round.cheeseController;
        if (cc.ActiveCheese.RemainingSlices == 0)
        {
            // Wheel ran out: fall back to any wheel with stock.
            SelectCheese(round, w => w.RemainingSlices > 0);
        }
        cc.CutSlices(slices);
        return cc.CurrentPiece != null ? cc.CurrentPiece.Slices : 0;
    }

    private static bool IsModalOpen()
    {
        var modal = GameObject.Find("GameHud/HudCanvas/Modal");
        return modal != null && modal.activeInHierarchy;
    }

    private static void ClickPrimary()
    {
        GameObject.Find("GameHud/HudCanvas/Modal/Card/PrimaryButton").GetComponent<Button>().onClick.Invoke();
    }
}
