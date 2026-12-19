using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

// Autoplay bot: plays the real shop headless so tuning can be checked from logs.
// Off unless the game is started with -autoplay (see TryParse for the flags).
public class CMAutoPlay : MonoBehaviour
{
    public struct Settings
    {
        public string profile;
        public float speed;
        public int seed;
        public int games;
        public float minutes;
    }

    // True for the whole process once a bot has started.
    public static bool Active { get; private set; }

    public static CMAutoPlay Instance { get; private set; }

    const string ShopScene = "CheeseShop";
    const double StuckSeconds = 120.0;
    const float ReadScaleSeconds = 0.5f;

    static Settings current;

    public bool Finished { get; private set; }
    public string LastResult { get; private set; } = "";
    // Every log file this bot's games wrote, in order.
    public IReadOnlyList<string> LogFiles => logFiles;

    Settings settings;
    CMBotProfile profile;
    bool quitWhenDone;
    System.Random rng;
    readonly List<string> logFiles = new List<string>();
    double lastProgress;
    double capAt;
    int gameIndex;

    // ---------- Start / stop ----------

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    static void Bootstrap()
    {
        if (TryParse(Environment.GetCommandLineArgs(), out Settings s))
            Begin(s, quitWhenDone: true);
    }

    // Starts a bot: speeds time up, loads the shop (skipping the menu) and plays s.games games.
    public static CMAutoPlay Begin(Settings s, bool quitWhenDone)
    {
        Stop();
        current = s;
        Active = true;

        var go = new GameObject("CMAutoPlay");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<CMAutoPlay>();
        Instance.settings = s;
        Instance.profile = CMBotProfile.Get(s.profile);
        Instance.quitWhenDone = quitWhenDone;
        Time.timeScale = s.speed;
        Instance.StartCoroutine(Instance.Run());
        return Instance;
    }

    // Removes the bot (tests). Leaves the game as it is.
    public static void Stop()
    {
        if (Instance != null)
            Destroy(Instance.gameObject);
        Instance = null;
        Active = false;
        Time.timeScale = 1f;
    }

    void Awake()
    {
        CMLog.Logged += OnLogged;
    }

    void OnDestroy()
    {
        CMLog.Logged -= OnLogged;
    }

    void OnLogged(string name, object[] kv)
    {
        if (name == "header" && CMLog.FilePath != "")
            logFiles.Add(CMLog.FilePath);
        if (name == "serve" || name == "timeout" || name == "round_start")
            lastProgress = Time.timeAsDouble;
    }

    static double Now => Time.timeAsDouble;

    // ---------- Play ----------

    IEnumerator Run()
    {
        capAt = Now + settings.minutes * 60.0;
        RoundManager previous = null;

        for (gameIndex = 0; gameIndex < settings.games; gameIndex++)
        {
            int seed = settings.seed + gameIndex;
            rng = new System.Random(seed);
            UnityEngine.Random.InitState(seed);   // the rat queue

            if (previous == null)
                SceneManager.LoadScene(ShopScene);
            else
                previous.Hud.PressPrimary();      // "Play again", the end screen's button

            RoundManager round = null;
            while (round == null || round == previous)
            {
                yield return null;
                round = FindAnyObjectByType<RoundManager>();
            }
            yield return null;                    // let its Start open the log

            CMLog.Event("autoplay_start", "profile", profile.name, "speed", settings.speed, "seed", seed,
                "games", settings.games, "game", gameIndex + 1);
            lastProgress = Now;

            yield return PlayGame(round);
            CMLog.Event("autoplay_result", "reason", LastResult, "game", gameIndex + 1);
            previous = round;

            if (LastResult != "won" && LastResult != "lost")
                break;                            // time cap or stuck: stop the whole run
        }

        Finished = true;
        if (quitWhenDone)
            Application.Quit();
    }

    IEnumerator PlayGame(RoundManager round)
    {
        GameObject handled = null;
        while (true)
        {
            if (round.GameOver)
            {
                LastResult = round.GameWon ? "won" : "lost";
                yield break;
            }
            if (Now > capAt)
            {
                LastResult = "time_cap";
                yield break;
            }
            if (Now - lastProgress > StuckSeconds)
            {
                Fail("stuck");
                LastResult = "stuck";
                yield break;
            }

            if (round.Hud.ModalOpen)
                round.Hud.PressPrimary();         // "Next round"
            else if (round.CanServe && round.currentRat != handled)
            {
                handled = round.currentRat;
                yield return ServeRat(round, handled);
            }
            yield return null;
        }
    }

    // One customer: think, pick a cheese, cut, maybe bin and recut once, serve.
    IEnumerator ServeRat(RoundManager round, GameObject ratObject)
    {
        RatController rat = ratObject.GetComponent<RatController>();
        CheeseController cheese = round.cheeseController;

        yield return new WaitForSeconds(Reaction());
        if (!StillServing(round, ratObject)) yield break;

        // Same conversion the HUD uses for "N slices please".
        int wanted = Mathf.RoundToInt(rat.order.requestedWeight / Mathf.Max(0.0001f, round.orderWeightStep));

        // A piece left from a rat who gave up: serve it if it's exactly right, else bin it.
        if (cheese.CurrentPiece != null)
        {
            CheesePiece left = cheese.CurrentPiece;
            bool right = left.Slices == wanted &&
                         string.Equals(left.Profile.cheeseFlavour.ToString(), rat.order.flavour, StringComparison.OrdinalIgnoreCase);
            if (right)
            {
                cheese.ConfirmCut();
                yield break;
            }
            cheese.BinPiece();
        }

        bool binned = false;
        while (true)
        {
            IReadOnlyList<CheeseWheel> wheels = cheese.Wheels;
            var flavours = new string[wheels.Count];
            var remaining = new int[wheels.Count];
            for (int i = 0; i < wheels.Count; i++)
            {
                flavours[i] = wheels[i].Profile.cheeseFlavour.ToString();
                remaining[i] = wheels[i].RemainingSlices;
            }

            int pick = ChooseWheel(flavours, remaining, rat.order.flavour, profile, rng, out bool fallback);
            if (pick < 0)
            {
                Fail("no_wheel");                 // nothing left to cut: the rat will give up
                yield break;
            }

            ViewWheel(round, pick);
            int slices = IntendedSlices(wanted, remaining[pick], profile, rng);
            CMLog.Event("autoplay_decision", "rat", rat.DisplayName, "want_slices", wanted,
                "chose_cheese", wheels[pick].Profile.cheeseName,
                "right_flavour", string.Equals(flavours[pick], rat.order.flavour, StringComparison.OrdinalIgnoreCase),
                "fallback", fallback, "intended_slices", slices, "error", slices - wanted);

            if (!cheese.CutSlices(slices))
            {
                Fail("cut_refused");
                yield break;
            }

            yield return new WaitForSeconds(ReadScaleSeconds);   // reads the scale
            if (!StillServing(round, ratObject) || cheese.CurrentPiece == null) yield break;

            float patienceLeft = rat.maxPatience > 0f ? rat.patience / rat.maxPatience : 0f;
            if (!binned && ShouldBin(cheese.CurrentPiece.Slices, wanted, patienceLeft, profile))
            {
                cheese.BinPiece();
                binned = true;
                yield return new WaitForSeconds(Reaction() * 0.5f);
                if (!StillServing(round, ratObject)) yield break;
                continue;
            }

            cheese.ConfirmCut();
            yield break;
        }
    }

    static bool StillServing(RoundManager round, GameObject ratObject)
    {
        return round != null && round.CanServe && round.currentRat == ratObject;
    }

    static void ViewWheel(RoundManager round, int index)
    {
        if (index == 0) round.ViewCheese1();
        else if (index == 1) round.ViewCheese2();
        else round.ViewCheese3();
    }

    float Reaction()
    {
        return profile.reactionMin + (float)rng.NextDouble() * (profile.reactionMax - profile.reactionMin);
    }

    // A failure means "fix the bot before trusting the run".
    static void Fail(string what)
    {
        CMLog.Event("autoplay_fail", "what", what);
    }

    public static object[] HeaderFields()
    {
        if (!Active) return new object[0];
        return new object[]
        {
            "bot_profile", CMBotProfile.Get(current.profile).name, "bot_speed", current.speed, "bot_seed", current.seed,
            "bot_games", current.games, "bot_minutes", current.minutes
        };
    }

    // ---------- Flags ----------

    // -autoplay [perfect|good|average|sloppy] -autoplay-speed <x> -autoplay-seed <n> -autoplay-games <n>
    // -autoplay-minutes <game minutes>. False when -autoplay isn't there.
    public static bool TryParse(string[] args, out Settings s)
    {
        s = new Settings
        {
            profile = "average", speed = 10f, seed = Environment.TickCount & 0x7fffffff, games = 1, minutes = 30f
        };
        bool found = false;

        for (int i = 0; i < args.Length; i++)
        {
            string next = i + 1 < args.Length ? args[i + 1] : null;
            switch (args[i])
            {
                case "-autoplay":
                    found = true;
                    if (next != null && !next.StartsWith("-"))
                        s.profile = CMBotProfile.Get(next).name;
                    break;
                case "-autoplay-speed":
                    if (TryFloat(next, out float speed) && speed > 0f) s.speed = speed;
                    break;
                case "-autoplay-seed":
                    if (int.TryParse(next, out int seed)) s.seed = seed;
                    break;
                case "-autoplay-games":
                    if (int.TryParse(next, out int games) && games > 0) s.games = games;
                    break;
                case "-autoplay-minutes":
                    if (TryFloat(next, out float minutes) && minutes > 0f) s.minutes = minutes;
                    break;
            }
        }
        return found;
    }

    static bool TryFloat(string text, out float value)
    {
        return float.TryParse(text, System.Globalization.NumberStyles.Float,
            System.Globalization.CultureInfo.InvariantCulture, out value);
    }

    // ---------- Decisions ----------

    // The requested slices plus the profile's normal error, rounded and clamped to 1..remaining.
    public static int IntendedSlices(int wanted, int remaining, CMBotProfile p, System.Random rng)
    {
        double error = 0.0;
        if (p.sliceErrorSd > 0f)
        {
            // Box-Muller: a normal draw from two uniform ones.
            double u1 = 1.0 - rng.NextDouble();
            double u2 = rng.NextDouble();
            error = p.sliceErrorSd * Math.Sqrt(-2.0 * Math.Log(u1)) * Math.Cos(2.0 * Math.PI * u2);
        }
        int n = (int)Math.Round(wanted + error, MidpointRounding.AwayFromZero);
        return Math.Max(1, Math.Min(remaining, n));
    }

    // Bin and recut when the piece is far enough off and the rat can still wait.
    public static bool ShouldBin(int delivered, int wanted, float patienceFraction, CMBotProfile p)
    {
        return p.binWhenOffBy > 0 &&
               Math.Abs(delivered - wanted) >= p.binWhenOffBy &&
               patienceFraction > p.binIfPatienceAbove;
    }

    // Index of the wheel to cut from, or -1 when every wheel is empty. fallback: the right cheese ran out.
    public static int ChooseWheel(IReadOnlyList<string> flavours, IReadOnlyList<int> remaining, string wanted,
        CMBotProfile p, System.Random rng, out bool fallback)
    {
        fallback = false;
        int right = -1;
        var others = new List<int>();
        for (int i = 0; i < flavours.Count; i++)
        {
            if (remaining[i] <= 0) continue;
            if (right < 0 && string.Equals(flavours[i], wanted, StringComparison.OrdinalIgnoreCase)) right = i;
            else others.Add(i);
        }

        if (right < 0)
        {
            if (others.Count == 0) return -1;
            fallback = true;
            return others[rng.Next(others.Count)];
        }

        if (others.Count > 0 && p.wrongFlavour > 0f && rng.NextDouble() < p.wrongFlavour)
            return others[rng.Next(others.Count)];

        return right;
    }
}
