"""Checks the log tools against a small hand-written bot log.  Run: python Tools/test_tools.py"""
import os
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SAMPLE = os.path.join(HERE, "testdata", "sample_autoplay.jsonl")
sys.path.insert(0, HERE)

import cmlogs  # noqa: E402


class LogTools(unittest.TestCase):
    def test_truncated_last_line(self):
        events = cmlogs.read(SAMPLE)
        self.assertEqual(events[0]["e"], "header")
        self.assertEqual(events[-1]["e"], "autoplay_result")   # the half-written quit line is skipped

    def test_customers(self):
        rows = cmlogs.customers(cmlogs.read(SAMPLE))
        self.assertEqual(len(rows), 2)
        jerry, ronny = rows
        self.assertEqual(jerry["rat"], "Jerry")
        self.assertEqual(jerry["round"], 1)
        self.assertEqual(jerry["binned"], 9)
        self.assertEqual(jerry["grams"], 50)
        self.assertEqual(jerry["rating"], "Good")
        self.assertEqual(jerry["stars"], 3.25)
        self.assertEqual(ronny["outcome"], "timeout")
        self.assertEqual(ronny["stars"], 2.25)

    def test_summary(self):
        s = cmlogs.summary(cmlogs.read(SAMPLE))
        self.assertEqual(s["profile"], "average")
        self.assertEqual(s["result"], "lost")
        self.assertEqual(s["rounds"], 1)
        self.assertEqual(s["served"], 1)
        self.assertEqual(s["perfect"], 0)
        self.assertEqual(s["timed_out"], 1)
        self.assertEqual(s["wasted"], 9)
        self.assertEqual(s["stars_after"], [2.25])
        self.assertAlmostEqual(s["mean_abs_error_pct"], 16.7)
        self.assertEqual(s["fails"], 0)

    def test_human_log_profile(self):
        events = [{"t": 0, "e": "header", "autoplay": False}, {"t": 1, "e": "game_end", "won": True}]
        self.assertEqual(cmlogs.summary(events)["profile"], "human")
        self.assertEqual(cmlogs.summary(events)["result"], "won")

    def run_script(self, name):
        out = subprocess.run([sys.executable, os.path.join(HERE, name), SAMPLE],
                             capture_output=True, text=True, encoding="utf-8")
        self.assertEqual(out.returncode, 0, out.stderr)
        return out.stdout

    def test_report_runs(self):
        out = self.run_script("bot_report.py")
        self.assertIn("average", out)
        self.assertIn("lost", out)

    def test_timeline_runs(self):
        out = self.run_script("run_timeline.py")
        self.assertIn("Jerry", out)
        self.assertIn("gave up", out)


if __name__ == "__main__":
    unittest.main()
