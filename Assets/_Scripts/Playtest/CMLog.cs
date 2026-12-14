using System;
using System.Globalization;
using System.IO;
using System.Text;
using UnityEngine;

// Playtest event log. Writes one JSON Lines file per game (one JSON object per line), e.g.
//   {"t":12.3,"e":"serve","rat":"Jerry","grams":110,"want_grams":100}
// "t" is real seconds since the game started; in autoplay bot runs it's game seconds (the bot speeds time up),
// and the file is autoplay_<session ID>.jsonl instead of playtest_<session ID>.jsonl.
// Call it from anywhere with one line: CMLog.Event("bin", "cheese", name, "slices", n).
// Event names and fields: .claude/skills/playtest-bots/events.md.
// Logging must never break the game: any file error logs one warning and turns the logger off until the next Init.
public static class CMLog
{
    const string HumanPrefix = "playtest_";
    const string BotPrefix = "autoplay_";
    const float SnapshotEvery = 10f;
    const string IdAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";   // no 0/O or 1/I/L: easy to read out

    public static string SessionId { get; private set; } = "";
    public static string FilePath { get; private set; } = "";
    public static bool Writing => writer != null;

    // Windows: %USERPROFILE%\AppData\LocalLow\Rat Pack\CheeseMonger\playtests
    // Games played by the test runner log to a temp folder instead (CMLogTestRun sets this key).
    public static string Folder
    {
        get
        {
#if UNITY_EDITOR
            if (UnityEditor.SessionState.GetBool(TestRunKey, false))
                return Path.Combine(Application.temporaryCachePath, "playtests-tests");
#endif
            return Path.Combine(Application.persistentDataPath, "playtests");
        }
    }

    public const string TestRunKey = "CMLog.TestRun";

    // Fired for every event, even when the file is off. The bot listens here.
    public static event Action<string, object[]> Logged;

    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;   // always "1.5", never "1,5"
    static readonly StringBuilder sb = new StringBuilder(256);
    static readonly System.Random idRng = new System.Random();
    static TextWriter writer;
    static double startTime;
    static float nextSnapshot;

    // Seconds since the session started, on the log's clock.
    public static float Elapsed => (float)(Clock - startTime);

    static double Clock => CMAutoPlay.Active ? Time.timeAsDouble : Time.realtimeSinceStartupAsDouble;

    // Starts a new session and file. Called when CheeseShop's RoundManager starts a game.
    public static void Init()
    {
        Close();
        string id = NewId(idRng);
        TextWriter fileWriter;
        try
        {
            Directory.CreateDirectory(Folder);
            FilePath = Path.Combine(Folder, (CMAutoPlay.Active ? BotPrefix : HumanPrefix) + id + ".jsonl");
            // AutoFlush: every line reaches the disk at once, so a crash keeps the end of the run.
            fileWriter = new StreamWriter(FilePath, false, new UTF8Encoding(false)) { AutoFlush = true };
        }
        catch (Exception ex)
        {
            Debug.LogWarning("CMLog: can't write the playtest log: " + ex.Message);
            return;
        }
        Start(fileWriter, id);
    }

    // Starts a session on any writer (tests).
    public static void UseWriter(TextWriter w)
    {
        Close();
        FilePath = "";
        Start(w, NewId(idRng));
    }

    static void Start(TextWriter w, string id)
    {
        writer = w;
        SessionId = id;
        startTime = Clock;
        nextSnapshot = SnapshotEvery;

        object[] fields =
        {
            "build", Application.version, "session", SessionId,
            "date", DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss", Inv), "os", SystemInfo.operatingSystem,
            "screen", Screen.width + "x" + Screen.height, "unity", Application.unityVersion,
            "platform", Application.platform, "autoplay", CMAutoPlay.Active
        };
        object[] bot = CMAutoPlay.HeaderFields();
        if (bot.Length > 0)
        {
            object[] all = new object[fields.Length + bot.Length];
            fields.CopyTo(all, 0);
            bot.CopyTo(all, fields.Length);
            fields = all;
        }
        Event("header", fields);
    }

    public static void Close()
    {
        if (writer == null) return;
        try { writer.Dispose(); }
        catch (Exception) { }
        writer = null;
    }

    // One event line: name, then key / value pairs. Values can be strings, numbers, bools or enums.
    public static void Event(string name, params object[] kv)
    {
        if (kv == null) kv = new object[0];
        try { Logged?.Invoke(name, kv); }
        catch (Exception ex) { Debug.LogException(ex); }

        if (writer == null) return;
        try
        {
            writer.WriteLine(FormatLine(Elapsed, name, kv));
        }
        catch (Exception ex)
        {
            Debug.LogWarning("CMLog: write failed, logging stopped: " + ex.Message);
            Close();
        }
    }

    // True at most once per SnapshotEvery seconds of log time.
    public static bool SnapshotDue()
    {
        if (writer == null || Elapsed < nextSnapshot) return false;
        nextSnapshot = Elapsed + SnapshotEvery;
        return true;
    }

    // The value of one key in an event's key / value list, or null.
    public static object Field(object[] kv, string key)
    {
        for (int i = 0; i + 1 < kv.Length; i += 2)
            if ((kv[i] as string) == key) return kv[i + 1];
        return null;
    }

    public static string NewId(System.Random rng)
    {
        char[] id = new char[6];
        for (int i = 0; i < id.Length; i++) id[i] = IdAlphabet[rng.Next(IdAlphabet.Length)];
        return new string(id);
    }

    public static string FormatLine(double t, string name, object[] kv)
    {
        sb.Length = 0;
        sb.Append("{\"t\":").Append(t.ToString("0.0", Inv)).Append(",\"e\":");
        AppendString(name);
        for (int i = 0; i + 1 < kv.Length; i += 2)
        {
            sb.Append(',');
            AppendString(Convert.ToString(kv[i], Inv));
            sb.Append(':');
            AppendValue(kv[i + 1]);
        }
        sb.Append('}');
        return sb.ToString();
    }

    static void AppendValue(object v)
    {
        switch (v)
        {
            case null: sb.Append("null"); break;
            case string s: AppendString(s); break;
            case bool b: sb.Append(b ? "true" : "false"); break;
            case Enum e: AppendString(e.ToString()); break;
            case float f:
                if (float.IsNaN(f) || float.IsInfinity(f)) sb.Append("null");
                else sb.Append(f.ToString("0.###", Inv));
                break;
            case double d:
                if (double.IsNaN(d) || double.IsInfinity(d)) sb.Append("null");
                else sb.Append(d.ToString("0.###", Inv));
                break;
            case IFormattable n: sb.Append(n.ToString(null, Inv)); break;   // int, long, ...
            default: AppendString(v.ToString()); break;
        }
    }

    static void AppendString(string s)
    {
        sb.Append('"');
        foreach (char c in s ?? "")
        {
            switch (c)
            {
                case '"': sb.Append("\\\""); break;
                case '\\': sb.Append("\\\\"); break;
                case '\n': sb.Append("\\n"); break;
                case '\r': sb.Append("\\r"); break;
                case '\t': sb.Append("\\t"); break;
                default:
                    if (c < ' ') sb.Append("\\u").Append(((int)c).ToString("x4"));
                    else sb.Append(c);
                    break;
            }
        }
        sb.Append('"');
    }
}
