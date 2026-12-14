using NUnit.Framework;
using UnityEditor;

// Marks a test run (survives the play-mode domain reload), so games played by tests log to a temp folder,
// never among real testers' logs.
[SetUpFixture]
public class CMLogTestRun
{
    [OneTimeSetUp]
    public void Begin()
    {
        SessionState.SetBool(CMLog.TestRunKey, true);
    }

    [OneTimeTearDown]
    public void End()
    {
        SessionState.EraseBool(CMLog.TestRunKey);
    }
}
