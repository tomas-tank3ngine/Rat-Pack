using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;

// Play-mode tests: the real game writes the playtest log. Each body is a static IEnumerator run after
// EnterPlayMode (locals captured before the domain reload come back null).
public class CMLogGameTests
{
    [UnityTest]
    public IEnumerator PerfectGame_LogsEveryEvent()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return PerfectGameBody();
        yield return new ExitPlayMode();
    }

    [UnityTest]
    public IEnumerator Cut_WithPieceOnScale_LogsRefusal()
    {
        EditorSceneManager.OpenScene("Assets/CheeseShop.unity");
        yield return new EnterPlayMode();
        yield return RefusalBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator PerfectGameBody()
    {
        Time.timeScale = 6f;
        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");
        yield return null;
        string path = CMLog.FilePath;
        Assert.IsTrue(CMLog.Writing, "Log not open");
        StringAssert.Contains("playtest_", Path.GetFileName(path));

        bool binnedOnce = false;
        float guard = 0f;
        while (!round.GameOver && guard < 600f)
        {
            if (round.Hud.ModalOpen)
            {
                round.Hud.PressPrimary();
            }
            else if (round.CanServe)
            {
                RatController rat = round.GetCurrentRat();
                int wanted = Mathf.RoundToInt(rat.order.requestedWeight / 10f);
                SelectWheel(round, rat.order.flavour);

                if (!binnedOnce)
                {
                    round.cheeseController.CutSlices(wanted + 3);
                    round.cheeseController.BinPiece();
                    binnedOnce = true;
                    SelectWheel(round, rat.order.flavour);
                }

                round.cheeseController.CutSlices(wanted);
                round.cheeseController.ConfirmCut();
            }

            guard += Time.unscaledDeltaTime;
            yield return null;
        }

        Assert.IsTrue(round.GameOver, "Game never ended");
        Time.timeScale = 1f;

        List<string> lines = ReadLines(path);
        CMLog.Close();   // the file stays open after game_end until the scene goes
        File.Delete(path);

        StringAssert.Contains("\"e\":\"header\"", lines[0]);
        Assert.AreEqual(3, Count(lines, "round_start"));
        Assert.AreEqual(12, Count(lines, "rat_arrive"));
        Assert.AreEqual(12, Count(lines, "serve"));
        Assert.GreaterOrEqual(Count(lines, "bin"), 1);
        Assert.AreEqual(Count(lines, "serve") + Count(lines, "bin"), Count(lines, "cut"));
        Assert.IsTrue(lines.Any(l => Is(l, "view") && l.Contains("\"to\":\"counter\"")), "No view to counter");
        Assert.IsTrue(lines.Any(l => Is(l, "view") && l.Contains("\"to\":\"cheese")), "No view to a cheese");
        Assert.AreEqual(3, Count(lines, "round_end"));
        Assert.AreEqual(1, Count(lines, "game_end"));

        string end = lines.Last(l => Is(l, "game_end"));
        StringAssert.Contains("\"won\":true", end);
        Assert.Less(lines.FindLastIndex(l => Is(l, "round_end")), lines.FindIndex(l => Is(l, "game_end")));

        // A serve's grams match the cut that made the piece.
        int firstServe = lines.FindIndex(l => Is(l, "serve"));
        string cut = lines.Take(firstServe).Last(l => Is(l, "cut"));
        Assert.AreEqual(Grams(cut), Grams(lines[firstServe]));
        StringAssert.Contains("\"rating\":\"Perfect\"", lines[firstServe]);
    }

    private static IEnumerator RefusalBody()
    {
        Time.timeScale = 6f;
        RoundManager round = null;
        for (int i = 0; i < 300 && round == null; i++)
        {
            round = Object.FindAnyObjectByType<RoundManager>();
            if (round == null) yield return null;
        }
        Assert.IsNotNull(round, "RoundManager not found");
        string path = CMLog.FilePath;

        float t = 0f;
        while (!round.CanServe && t < 60f)
        {
            t += Time.unscaledDeltaTime;
            yield return null;
        }
        Assert.IsTrue(round.CanServe);

        round.ViewCheese1();
        Assert.IsTrue(round.cheeseController.CutSlices(2));
        Assert.IsFalse(round.cheeseController.CutSlices(2));
        Time.timeScale = 1f;

        List<string> lines = ReadLines(path);
        Assert.IsTrue(lines.Any(l => Is(l, "cut_refused") && l.Contains("\"reason\":\"piece_on_scale\"")),
            "No cut_refused piece_on_scale line");
        CMLog.Close();
        File.Delete(path);
    }

    // ---------- helpers ----------

    private static void SelectWheel(RoundManager round, string flavour)
    {
        IReadOnlyList<CheeseWheel> wheels = round.cheeseController.Wheels;
        int pick = -1;
        for (int i = 0; i < wheels.Count; i++)
        {
            if (wheels[i].RemainingSlices > 0 && wheels[i].Profile.cheeseFlavour.ToString() == flavour)
                pick = i;
        }
        for (int i = 0; i < wheels.Count && pick < 0; i++)
        {
            if (wheels[i].RemainingSlices > 0)
                pick = i;   // wheel ran out: any wheel with stock
        }
        Assert.GreaterOrEqual(pick, 0, "All wheels empty");

        if (pick == 0) round.ViewCheese1();
        else if (pick == 1) round.ViewCheese2();
        else round.ViewCheese3();
    }

    private static List<string> ReadLines(string path)
    {
        // The game may still hold the file open: share it.
        using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        using (var reader = new StreamReader(stream))
        {
            return reader.ReadToEnd().Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0).ToList();
        }
    }

    private static bool Is(string line, string name)
    {
        return line.Contains("\"e\":\"" + name + "\"");
    }

    private static int Count(List<string> lines, string name)
    {
        return lines.Count(l => Is(l, name));
    }

    private static int Grams(string line)
    {
        Match m = Regex.Match(line, "\"grams\":(\\d+)");
        Assert.IsTrue(m.Success, "No grams in " + line);
        return int.Parse(m.Groups[1].Value);
    }
}
