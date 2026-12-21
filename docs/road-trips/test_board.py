import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import board


class BoardTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in ("board.py", "catalog.json", "leads.json"):
            shutil.copy(board.ROOT / name, self.root)
        self.task = "stop.amboy-crater.research"

    def act(self, *args):
        board.main(args, root=self.root)

    def test_catalog(self):
        tasks = board.tasks(self.root)
        self.assertEqual(len([k for k in tasks if k.startswith("stop.") and k.endswith(".research")]), 40)
        self.assertEqual(len([k for k in tasks if k.startswith("area.") and k.endswith(".terrain")]), 7)
        self.assertIn("lead.shiprock.research", tasks)
        data = json.loads((self.root/"catalog.json").read_text())
        data["trips"][1]["stops"][0]["id"] = "amboy-crater"
        (self.root/"catalog.json").write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.act("validate")

    def test_review(self):
        self.act("claim", self.task, "owl", "--branch", "research/amboy")
        with self.assertRaises(ValueError):
            self.act("release", self.task, "fox")
        with self.assertRaises(ValueError):
            self.act("submit", self.task, "owl")
        self.act("block", self.task, "owl", "--note", "Missing usage terms")
        self.act("resume", self.task, "owl")
        self.act("submit", self.task, "owl", "--note", "research/amboy-crater/brief.md")
        with self.assertRaises(ValueError):
            self.act("done", self.task, "owl", "--note", "ok")
        self.act("done", self.task, "fox", "--note", "Checked against source IDs")
        row = board.records(self.root, board.tasks(self.root))[self.task]
        self.assertEqual(row["status"], "done")
        self.assertEqual(row["reviewer"], "fox")
        self.assertIn("brief.md", row["evidence"])

    def test_conflict(self):
        procs = [subprocess.Popen([sys.executable, str(self.root/"board.py"), "claim", self.task,
                                   name, "--branch", "research/"+name],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE) for name in ("owl", "fox")]
        for proc in procs:
            proc.communicate(timeout=15)
        self.assertEqual(sorted(p.returncode for p in procs), [0, 1])
        owner = board.records(self.root, board.tasks(self.root))[self.task]["owner"]
        self.act("release", self.task, owner)
        self.assertFalse(board.records(self.root, board.tasks(self.root)))


if __name__ == "__main__":
    unittest.main()
