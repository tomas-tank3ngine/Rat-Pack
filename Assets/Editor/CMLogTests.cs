using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using NUnit.Framework;
using UnityEngine;

// EditMode tests for the playtest event log's line format and its failure handling.
public class CMLogTests
{
    [TearDown]
    public void TearDown()
    {
        CMLog.Close();
    }

    [Test]
    public void FormatLine_FieldsInOrder()
    {
        string line = CMLog.FormatLine(12.34, "serve",
            new object[] { "rat", "Jerry", "grams", 110, "ok", true, "err", -9.5f });

        Assert.AreEqual("{\"t\":12.3,\"e\":\"serve\",\"rat\":\"Jerry\",\"grams\":110,\"ok\":true,\"err\":-9.5}", line);
    }

    [Test]
    public void FormatLine_InvariantNumbers()
    {
        CultureInfo before = CultureInfo.CurrentCulture;
        try
        {
            CultureInfo.CurrentCulture = new CultureInfo("de-DE");
            string line = CMLog.FormatLine(2.5, "x", new object[] { "f", 1.5f, "d", 2.25 });
            Assert.AreEqual("{\"t\":2.5,\"e\":\"x\",\"f\":1.5,\"d\":2.25}", line);
        }
        finally
        {
            CultureInfo.CurrentCulture = before;
        }
    }

    [Test]
    public void FormatLine_EscapesStrings()
    {
        string line = CMLog.FormatLine(0, "x", new object[] { "s", "He said \"hi\"\\ \n", "c", "a\u0001b" });

        Assert.AreEqual("{\"t\":0.0,\"e\":\"x\",\"s\":\"He said \\\"hi\\\"\\\\ \\n\",\"c\":\"a\\u0001b\"}", line);
    }

    [Test]
    public void FormatLine_NullNaNEnum()
    {
        string line = CMLog.FormatLine(1, "x",
            new object[] { "a", null, "b", float.NaN, "v", RoundManager.CameraView.Cheese2 });

        Assert.AreEqual("{\"t\":1.0,\"e\":\"x\",\"a\":null,\"b\":null,\"v\":\"Cheese2\"}", line);
    }

    [Test]
    public void UseWriter_WritesHeaderFirst()
    {
        var writer = new StringWriter();
        CMLog.UseWriter(writer);

        string first = writer.ToString().Split('\n')[0];
        StringAssert.StartsWith("{\"t\":0.0,\"e\":\"header\"", first);
        foreach (string key in new[] { "build", "session", "date", "os", "screen", "unity", "platform", "autoplay" })
            StringAssert.Contains("\"" + key + "\":", first);
        Assert.IsTrue(CMLog.Writing);
    }

    private class ThrowingWriter : TextWriter
    {
        public override System.Text.Encoding Encoding => System.Text.Encoding.UTF8;
        public override void Write(char value) { throw new IOException("disk gone"); }
        public override void WriteLine(string value) { throw new IOException("disk gone"); }
    }

    [Test]
    public void FailingWriter_DisablesLoggingWithoutThrowing()
    {
        int warnings = 0;
        Application.LogCallback count = (msg, stack, type) =>
        {
            if (type == LogType.Warning && msg.StartsWith("CMLog")) warnings++;
        };

        Application.logMessageReceived += count;
        try
        {
            Assert.DoesNotThrow(() =>
            {
                CMLog.UseWriter(new ThrowingWriter());
                CMLog.Event("x");
                CMLog.Event("x");
            });
        }
        finally
        {
            Application.logMessageReceived -= count;
        }

        Assert.IsFalse(CMLog.Writing);
        Assert.AreEqual(1, warnings);
    }

    [Test]
    public void Logged_FiresWhenNotWriting()
    {
        CMLog.Close();
        string gotName = null;
        object gotA = null;
        Action<string, object[]> handler = (name, kv) => { gotName = name; gotA = CMLog.Field(kv, "a"); };

        CMLog.Logged += handler;
        try
        {
            CMLog.Event("ping", "a", 1);
        }
        finally
        {
            CMLog.Logged -= handler;
        }

        Assert.AreEqual("ping", gotName);
        Assert.AreEqual(1, gotA);
    }

    [Test]
    public void Init_Twice_StartsNewSession()
    {
        var first = new StringWriter();
        CMLog.UseWriter(first);
        string firstId = CMLog.SessionId;
        int firstLength = first.ToString().Length;

        var second = new StringWriter();
        CMLog.UseWriter(second);
        CMLog.Event("after");

        Assert.AreNotEqual(firstId, CMLog.SessionId);
        Assert.AreEqual(firstLength, first.ToString().Length);
        StringAssert.Contains("\"e\":\"after\"", second.ToString());
    }

    [Test]
    public void UnderTestRunner_LogsOutsideTesterFolder()
    {
        string testers = Path.Combine(Application.persistentDataPath, "playtests");
        Assert.AreNotEqual(Path.GetFullPath(testers), Path.GetFullPath(CMLog.Folder));
    }

    [Test]
    public void NewId_UsesAlphabet()
    {
        var rng = new System.Random(1);
        var seen = new HashSet<string>();
        for (int i = 0; i < 200; i++)
        {
            string id = CMLog.NewId(rng);
            Assert.AreEqual(6, id.Length);
            Assert.IsTrue(id.IndexOfAny(new[] { '0', 'O', '1', 'I', 'L' }) < 0, id);
            seen.Add(id);
        }
        Assert.Greater(seen.Count, 190);
    }
}
