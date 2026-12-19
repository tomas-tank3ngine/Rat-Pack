using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using NUnit.Framework;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.TestTools;

// Play-mode tests: the autoplay bot plays whole games. Each body is a static IEnumerator run after
// EnterPlayMode (locals captured before the domain reload come back null). The bot loads CheeseShop itself.
public class CMAutoPlayGameTests
{
    [UnityTest]
    public IEnumerator PerfectBot_WinsAllRounds()
    {
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
        yield return new EnterPlayMode();
        yield return PerfectBody();
        yield return new ExitPlayMode();
    }

    [UnityTest]
    public IEnumerator SloppyBot_MakesMistakes()
    {
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
        yield return new EnterPlayMode();
        yield return SloppyBody();
        yield return new ExitPlayMode();
    }

    [UnityTest]
    public IEnumerator TwoGames_TwoLogs()
    {
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
        yield return new EnterPlayMode();
        yield return TwoGamesBody();
        yield return new ExitPlayMode();
    }

    private static IEnumerator PerfectBody()
    {
        CMAutoPlay bot = CMAutoPlay.Begin(Settings("perfect", 1, 1), false);
        yield return WaitFinished(bot);

        List<string> files = new List<string>(bot.LogFiles);
        List<string> lines = Finish(files);

        Assert.AreEqual(1, files.Count);
        StringAssert.StartsWith("autoplay_", Path.GetFileName(files[0]));
        Assert.IsTrue(lines[0].Contains("\"e\":\"header\"") && lines[0].Contains("\"autoplay\":true"), lines[0]);
        Assert.AreEqual(3, Count(lines, "round_start"));
        Assert.AreEqual(12, Count(lines, "rat_arrive"));
        Assert.AreEqual(12, Count(lines, "serve"));
        Assert.AreEqual(0, Count(lines, "timeout"));
        Assert.AreEqual(0, Count(lines, "autoplay_fail"), string.Join("\n", lines.Where(l => Is(l, "autoplay_fail"))));
        Assert.IsTrue(lines.Single(l => Is(l, "game_end")).Contains("\"won\":true"));
        Assert.IsTrue(lines.Single(l => Is(l, "autoplay_result")).Contains("\"reason\":\"won\""));
        Assert.AreEqual(12, Count(lines, "autoplay_decision"));
    }

    private static IEnumerator SloppyBody()
    {
        CMAutoPlay bot = CMAutoPlay.Begin(Settings("sloppy", 3, 1), false);
        yield return WaitFinished(bot);

        List<string> lines = Finish(new List<string>(bot.LogFiles));

        bool mistake = Count(lines, "timeout") > 0 ||
                       lines.Any(l => Is(l, "serve") && !l.Contains("\"rating\":\"Perfect\""));
        Assert.IsTrue(mistake, "Sloppy bot played perfectly");

        string result = lines.Single(l => Is(l, "autoplay_result"));
        Assert.IsTrue(result.Contains("\"reason\":\"won\"") || result.Contains("\"reason\":\"lost\""), result);
        Assert.AreEqual(0, Count(lines, "autoplay_fail"), string.Join("\n", lines.Where(l => Is(l, "autoplay_fail"))));
    }

    private static IEnumerator TwoGamesBody()
    {
        CMAutoPlay bot = CMAutoPlay.Begin(Settings("perfect", 5, 2), false);
        yield return WaitFinished(bot);

        List<string> files = new List<string>(bot.LogFiles);
        Assert.AreEqual(2, files.Count);
        Assert.AreNotEqual(files[0], files[1]);

        CMLog.Close();
        CMAutoPlay.Stop();
        foreach (string file in files)
        {
            List<string> lines = ReadLines(file);
            File.Delete(file);
            Assert.AreEqual(1, Count(lines, "game_end"), file);
            Assert.AreEqual(1, Count(lines, "autoplay_result"), file);
        }
    }

    // ---------- helpers ----------

    private static CMAutoPlay.Settings Settings(string profile, int seed, int games)
    {
        return new CMAutoPlay.Settings { profile = profile, speed = 20f, seed = seed, games = games, minutes = 30f };
    }

    private static IEnumerator WaitFinished(CMAutoPlay bot)
    {
        float t = 0f;
        while (!bot.Finished && t < 240f)
        {
            t += Time.unscaledDeltaTime;
            yield return null;
        }
        Assert.IsTrue(bot.Finished, "Bot never finished");
    }

    // Stops the bot, reads the single log and deletes every log the bot wrote.
    private static List<string> Finish(List<string> files)
    {
        CMLog.Close();
        CMAutoPlay.Stop();
        Assert.GreaterOrEqual(files.Count, 1, "No log written");
        List<string> lines = ReadLines(files[0]);
        foreach (string file in files)
            File.Delete(file);
        return lines;
    }

    private static List<string> ReadLines(string path)
    {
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
}
