#!/usr/bin/env python3
"""Plain-text file I/O helper for Plasma2000 Notepad (uses base64 for safe shell transport)."""

from __future__ import annotations

import base64
import json
import os
import sys
from pathlib import Path

DEFAULT_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "plasma2000-notes"
ALLOWED_SHEETS = {"scratch": "scratch.md", "todo": "todo.md", "snippets": "snippets.md"}


def _sheet_path(base_dir: str, sheet: str) -> Path:
    root = Path(os.path.expanduser(base_dir)).resolve() if base_dir.strip() else DEFAULT_DIR
    fname = ALLOWED_SHEETS.get(sheet.lower(), "scratch.md")
    return root / fname


def main() -> int:
    if len(sys.argv) < 3:
        return 1
    action = sys.argv[1].lower()
    sheet = sys.argv[2].lower()
    base_dir = sys.argv[3] if len(sys.argv) >= 4 else ""
    path = _sheet_path(base_dir, sheet)

    if action == "read":
        content = ""
        if path.exists():
            try:
                content = path.read_text(encoding="utf-8")
            except Exception:
                content = ""
        print(json.dumps({"ok": True, "sheet": sheet, "path": str(path), "text": content}, separators=(",", ":")))
        return 0

    if action == "write" and len(sys.argv) >= 5:
        b64 = sys.argv[4]
        try:
            text = base64.b64decode(b64.encode("ascii")).decode("utf-8")
            path.parent.mkdir(parents=True, exist_ok=True)
            tmp = path.with_suffix(".tmp")
            tmp.write_text(text, encoding="utf-8")
            tmp.replace(path)
            print(json.dumps({"ok": True, "sheet": sheet, "path": str(path)}, separators=(",", ":")))
            return 0
        except Exception as exc:
            print(json.dumps({"ok": False, "error": str(exc)}, separators=(",", ":")))
            return 1

    return 1


if __name__ == "__main__":
    sys.exit(main())
