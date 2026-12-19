"""Notepad save failures, tab changes and draft transport."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "widgets/notes/contents/scripts/notes_io.py"


class NotesTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)

    def command(self, action, *args):
        proc = subprocess.run(
            [sys.executable, HELPER, action, "scratch", self.folder, *args],
            capture_output=True, text=True, timeout=5,
        )
        result = json.loads(proc.stdout)
        self.assertEqual(proc.returncode == 0, result["ok"])
        return result

    def stage(self, text, sheet="scratch"):
        draft = {"sheet": sheet, "text": text, "stamp": 1234}
        path = self.folder / "private draft.ini"
        path.write_text("[General]\npayload=" + quote(json.dumps(draft, ensure_ascii=False)), encoding="utf-8")
        return path.as_uri()

    def test_markdown_round_trip_and_invalid_draft(self):
        text = "### Résumé\n- [ ] ☕ 50% & 'quotes'\n" + "long note\n" * 20000
        self.assertEqual(self.command("read")["text"], "")
        self.assertEqual(self.command("write", self.stage(text))["stamp"], 1234)
        self.assertFalse(self.command("write", self.stage("wrong", sheet="todo"))["ok"])
        self.assertFalse(self.command("write", "file:///missing-draft")["ok"])
        self.assertEqual(self.command("read")["text"], text)
        self.assertTrue(self.command("write", self.stage(""))["ok"])
        self.assertEqual(self.command("read")["text"], "")

    def test_io_failures_are_not_empty_notes(self):
        (self.folder / "scratch.md").mkdir()
        self.assertFalse(self.command("read")["ok"])
        self.assertFalse(self.command("write", self.stage("lost"))["ok"])

    def test_widget_save_state(self):
        tool = shutil.which("pyside6-qml") or shutil.which("qml6")
        if not tool:
            if os.environ.get("CI"):
                self.fail("Missing QML test runner")
            self.skipTest("Install Qt 6 QML tools to test the note store")
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   QT_FORCE_STDERR_LOGGING="1", XDG_RUNTIME_DIR=str(self.folder))
        subprocess.run([tool, ROOT / "tests/qml/NoteStoreTest.qml"], env=env, timeout=10, check=True)
