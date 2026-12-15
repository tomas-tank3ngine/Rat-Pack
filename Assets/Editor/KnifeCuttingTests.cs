using System.Collections;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;

// Play-mode tests for knife cutting. Each test body runs in a static IEnumerator after
// EnterPlayMode, because locals captured before the domain reload come back null.
public class KnifeCuttingTests
{
    [UnityTest]
    public IEnumerator PieceVisual_SitsInTheGapItCameFrom()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return PieceVisualBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator PieceVisualBody()
    {
        yield return null;
        CheeseWheel[] wheels = Object.FindObjectsByType<CheeseWheel>(FindObjectsSortMode.None);
        Assert.AreEqual(3, wheels.Length);

        foreach (CheeseWheel wheel in wheels)
        {
            Vector3 edge = wheel.CutEdgeDirection;

            GameObject piece = wheel.CreatePieceVisual(3, 3);
            Vector3 c = CheeseWheel.VertexCentroid(piece);
            float angle = wheel.AngleFromCutEdge(c);
            Assert.Less(Mathf.Abs(angle - 16.875f), 3f, wheel.name + " piece angle " + angle);
            Object.Destroy(piece);

            wheel.CutSlices(3);
            Vector3 expected = Quaternion.AngleAxis(33.75f, Vector3.up) * edge;
            Assert.Less(Vector3.Angle(wheel.CutEdgeDirection, expected), 1f, wheel.name + " edge after cut");
        }
    }

    // ---------- Task 3: one piece per order ----------

    [UnityTest]
    public IEnumerator Bin_RemovesSlicesAndCountsWaste()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return BinBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator BinBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        SelectMatchingCheese(round);
        int n = cc.ActiveCheese.RemainingSlices;

        Assert.IsTrue(cc.CutSlices(3));
        Assert.AreEqual(n - 3, cc.ActiveCheese.RemainingSlices);
        Assert.AreEqual(3, cc.CurrentPiece.Slices);

        cc.BinPiece();
        Assert.IsNull(cc.CurrentPiece);
        Assert.AreEqual(3, round.Stats.wasted);
        Assert.AreEqual(n - 3, cc.ActiveCheese.RemainingSlices);

        Assert.IsTrue(cc.CutSlices(OrderSlices(round)));
        cc.ConfirmCut();
        yield return WaitUntil(() => round.Stats.served == 1);
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator SecondCut_RefusedWhilePieceOnScale()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return SecondCutBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator SecondCutBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        SelectMatchingCheese(round);
        int n = cc.ActiveCheese.RemainingSlices;

        Assert.IsTrue(cc.CutSlices(2));
        Assert.IsFalse(cc.CutSlices(2));
        Assert.AreEqual(n - 2, cc.ActiveCheese.RemainingSlices);
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator Serve_UsesPiecesCheese_AfterSwitchingWheels()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return SwitchWheelsBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator SwitchWheelsBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;
        RatController rat = round.GetCurrentRat();

        SelectMatchingCheese(round);
        string matchingName = cc.ActiveCheese.Profile.cheeseName;
        Assert.IsTrue(cc.CutSlices(2));

        SelectCheese(round, w => w.Profile.cheeseName != matchingName);
        Assert.IsFalse(cc.CutSlices(1));

        ServeResult? result = cc.ServeCurrentCut(rat);
        Assert.IsTrue(result.HasValue);
        Assert.AreEqual(matchingName, result.Value.cheeseName);
        Assert.IsTrue(result.Value.flavourMatch);
        Assert.AreEqual(2, result.Value.deliveredSlices);
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator Cut_EmptyWheel_Refused()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return EmptyWheelBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator EmptyWheelBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        SelectMatchingCheese(round);
        while (cc.ActiveCheese.RemainingSlices > 0)
        {
            Assert.IsTrue(cc.CutSlices(10));
            cc.BinPiece();
        }

        Assert.IsFalse(cc.CutSlices(1));
        Assert.IsNull(cc.CurrentPiece);
        Assert.AreEqual(cc.ActiveCheese.MaxSlices, round.Stats.wasted);
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator EndRound_BinsPieceAsWaste()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return EndRoundBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator EndRoundBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        SelectMatchingCheese(round);
        Assert.IsTrue(cc.CutSlices(4));

        round.EndRound();
        Assert.IsNull(cc.CurrentPiece);
        Assert.AreEqual(4, round.Stats.wasted);
        Time.timeScale = 1f;
    }

    // ---------- Task 4: the scale ----------

    [UnityTest]
    public IEnumerator Scale_BalanceFollowsPieceAndOrder()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return ScaleBalanceBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator ScaleBalanceBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        ScaleDisplay scale = EnsureScale();
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;
        SelectMatchingCheese(round);

        yield return null;
        Assert.AreEqual(-1f, scale.Balance, 0.001f, "empty scale");

        Assert.IsTrue(cc.CutSlices(OrderSlices(round)));
        yield return null;
        Assert.AreEqual(0f, scale.Balance, 0.001f, "exact cut");

        cc.BinPiece();
        Assert.IsTrue(cc.CutSlices(OrderSlices(round) + 4));
        yield return null;
        Assert.Greater(scale.Balance, 0f, "over");

        cc.BinPiece();
        Assert.IsTrue(cc.CutSlices(1));
        yield return null;
        Assert.Less(scale.Balance, 0f, "under");
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator RatGivesUp_PieceStays()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return RatGivesUpBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator RatGivesUpBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        ScaleDisplay scale = EnsureScale();
        Time.timeScale = 10f;
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        GameObject firstRat = round.currentRat;
        SelectMatchingCheese(round);
        Assert.IsTrue(cc.CutSlices(1));

        yield return WaitUntil(() => firstRat == null && round.CanServe);
        yield return null;

        Assert.IsNotNull(cc.CurrentPiece, "piece should stay on the scale");
        RatController newRat = round.GetCurrentRat();
        Assert.AreEqual(CutMath.Balance(cc.CurrentPiece.Weight, newRat.order.requestedWeight), scale.Balance, 0.001f);
        Time.timeScale = 1f;
    }

    private static ScaleDisplay EnsureScale()
    {
        ScaleDisplay scale = Object.FindAnyObjectByType<ScaleDisplay>();
        if (scale == null)
        {
            GameObject go = GameObject.Find("Scale");
            Assert.IsNotNull(go, "Scale object not found");
            scale = go.AddComponent<ScaleDisplay>();
        }
        return scale;
    }

    // ---------- Task 5: aiming ----------

    [UnityTest]
    public IEnumerator SlicesUnderPointer_MatchesAngle()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return SlicesUnderPointerBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator SlicesUnderPointerBody()
    {
        yield return null;
        foreach (CheeseWheel wheel in Object.FindObjectsByType<CheeseWheel>(FindObjectsSortMode.None))
        {
            Vector3 dir = Quaternion.AngleAxis(3.4f * CutMath.DegreesPerSlice, Vector3.up) * wheel.CutEdgeDirection;

            Vector3 inside = wheel.Center + dir * wheel.Radius * 0.5f;
            inside.y = wheel.TopY;
            Assert.AreEqual(3, KnifeAimer.SlicesUnderPointer(wheel, inside), wheel.name + " inside");

            Vector3 outside = wheel.Center + dir * wheel.Radius * 2f;
            outside.y = wheel.TopY;
            Assert.AreEqual(0, KnifeAimer.SlicesUnderPointer(wheel, outside), wheel.name + " outside");
        }
    }

    // ---------- Playtest fixes ----------

    [UnityTest]
    public IEnumerator GhostKnife_LiesAlongTheCutLine_SizedToTheWheel()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return GhostKnifeBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator GhostKnifeBody()
    {
        yield return null;
        KnifeAimer aimer = Object.FindAnyObjectByType<KnifeAimer>();
        CheeseWheel wheel = Object.FindAnyObjectByType<CheeseWheel>();

        GameObject knife = aimer.CreateGhostKnife();
        aimer.PlaceKnife(knife.transform, Vector3.right, wheel);
        Bounds b = CheeseWheel.WorldBounds(knife);

        Assert.That(b.size.x, Is.EqualTo(wheel.Radius * 1.1f).Within(wheel.Radius * 0.15f), "length along the cut line");
        Assert.Less(b.size.z, b.size.x * 0.5f, "should lie along the line, not across it");
        Assert.Less(b.size.y, b.size.x * 0.5f, "should lie flat, not stand up");
        Assert.GreaterOrEqual(b.min.y, wheel.TopY, "should rest on top of the wheel");
        Assert.That(b.center.x, Is.EqualTo(wheel.Center.x + wheel.Radius * 0.5f).Within(wheel.Radius * 0.1f));
        Assert.That(b.center.z, Is.EqualTo(wheel.Center.z).Within(wheel.Radius * 0.1f));
    }

    // ---------- Final review fixes ----------

    [UnityTest]
    public IEnumerator KnifeAimer_ResolvesTheRenderingCamera()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return AimerCameraBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator AimerCameraBody()
    {
        yield return null;
        yield return null;
        KnifeAimer aimer = Object.FindAnyObjectByType<KnifeAimer>();
        Assert.IsNotNull(aimer, "KnifeAimer not in scene");
        Assert.IsNotNull(aimer.ActiveCamera, "no camera");
        Assert.IsTrue(aimer.ActiveCamera.isActiveAndEnabled, "camera not rendering");
    }

    [UnityTest]
    public IEnumerator Bin_DropsPieceIntoTheBowl()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return BinBowlBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator BinBowlBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;
        Transform bowl = GameObject.Find("ScrapBowl").transform;

        SelectMatchingCheese(round);
        Assert.IsTrue(cc.CutSlices(3));
        GameObject piece = cc.CurrentPiece.gameObject;
        cc.BinPiece();

        Vector3 c = CheeseWheel.VertexCentroid(piece);
        Vector2 flat = new Vector2(c.x - bowl.position.x, c.z - bowl.position.z);
        Assert.Less(flat.magnitude, 0.05f, "binned piece should sit in the bowl");
        Time.timeScale = 1f;
    }

    [UnityTest]
    public IEnumerator GameOver_BinsPieceAndShowsWaste()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return GameOverWasteBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator GameOverWasteBody()
    {
        RoundManager round = null;
        yield return FindRound(r => round = r);
        yield return WaitUntil(() => round.CanServe);
        CheeseController cc = round.cheeseController;

        SelectMatchingCheese(round);
        Assert.IsTrue(cc.CutSlices(4));

        round.EndGame(false);
        yield return null;
        Assert.IsNull(cc.CurrentPiece);
        Assert.AreEqual(4, round.TotalStats.wasted);

        var body = GameObject.Find("GameHud/HudCanvas/Modal/Card/Body").GetComponent<TMPro.TMP_Text>();
        StringAssert.Contains("Cheese wasted: 4 slices", body.text);
        Time.timeScale = 1f;
    }

    // ---------- helpers ----------

    private static IEnumerator FindRound(System.Action<RoundManager> found)
    {
        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");
        Time.timeScale = 4f;
        found(round);
    }

    private static IEnumerator WaitUntil(System.Func<bool> condition, float timeout = 60f)
    {
        float t = 0f;
        while (!condition() && t < timeout)
        {
            t += Time.unscaledDeltaTime;
            yield return null;
        }
        Assert.IsTrue(condition(), "Timed out waiting");
    }

    private static int OrderSlices(RoundManager round)
    {
        return Mathf.RoundToInt(round.GetCurrentRat().order.requestedWeight / 10f);
    }

    private static void SelectMatchingCheese(RoundManager round)
    {
        string flavour = round.GetCurrentRat().order.flavour;
        SelectCheese(round, w => w.Profile.cheeseFlavour.ToString() == flavour);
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
}
