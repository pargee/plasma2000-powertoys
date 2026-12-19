#!/usr/bin/env python3
"""Read Markdown sheets and atomically save drafts staged by NoteStore.qml."""

from __future__ import annotations

import configparser
import json
import os
import sys
import tempfile
from pathlib import Path
from urllib.parse import unquote, urlsplit

DEFAULT_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "plasma2000-notes"
ALLOWED_SHEETS = {"scratch": "scratch.md", "todo": "todo.md", "snippets": "snippets.md"}


def read_draft(location: str, sheet: str) -> tuple[str, int]:
    url = urlsplit(location)
    if url.scheme != "file" or url.netloc:
        raise ValueError("Expected a local draft file")
    settings = configparser.ConfigParser(interpolation=None)
    with Path(unquote(url.path)).open(encoding="utf-8") as stream:
        settings.read_file(stream)
    draft = json.loads(unquote(settings["General"]["payload"], errors="strict"))
    if (not isinstance(draft, dict) or draft.get("sheet") != sheet
            or not isinstance(draft.get("text"), str) or not isinstance(draft.get("stamp"), int)):
        raise ValueError("Unexpected draft contents")
    return draft["text"], draft["stamp"]


def save(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    # Each writer gets its own private file on the same filesystem.
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, encoding="utf-8", delete=False) as stream:
        tmp = Path(stream.name)
        try:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


def main() -> int:
    try:
        action, sheet, base_dir, *args = sys.argv[1:]
        root = Path(base_dir).expanduser().resolve() if base_dir.strip() else DEFAULT_DIR
        path = root / ALLOWED_SHEETS[sheet]
        response = {"ok": True, "sheet": sheet, "path": str(path)}
        if action == "read" and not args:
            try:
                response["text"] = path.read_text(encoding="utf-8")
            except FileNotFoundError:
                response["text"] = ""
        elif action == "write" and len(args) == 1:
            text, stamp = read_draft(args[0], sheet)
            save(path, text)
            response["stamp"] = stamp
        else:
            raise ValueError("Expected read or write with a draft location")
    except (OSError, ValueError, KeyError, configparser.Error) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}))
        return 1
    print(json.dumps(response, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
