#!/usr/bin/env python3
"""Static & Plasma 6 runtime-hygiene verifier for Plasma2000 PowerToys."""

from __future__ import annotations

import json
import py_compile
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WIDGETS_DIR = ROOT / "widgets"
SHARED_DIR = ROOT / "shared"


def _strip_qml_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    text = re.sub(r"(?<!:)//[^\n]*", "", text)
    return text


def check_metadata() -> list[str]:
    errors: list[str] = []
    manifests = sorted(WIDGETS_DIR.glob("*/metadata.json"))
    if not manifests:
        return ["No widget metadata.json files found under widgets/"]
    for path in manifests:
        rel = path.relative_to(ROOT)
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"{rel}: invalid JSON: {exc}")
            continue
        if data.get("KPackageStructure") != "Plasma/Applet":
            errors.append(f"{rel}: KPackageStructure must be 'Plasma/Applet'")
        plugin = data.get("KPlugin") or {}
        for key in ("Id", "Name", "Icon"):
            if not str(plugin.get(key) or "").strip():
                errors.append(f"{rel}: missing KPlugin.{key}")
    print(f"  [ok] Validated {len(manifests)} widget metadata.json manifests")
    return errors


def check_python_scripts() -> list[str]:
    errors: list[str] = []
    scripts = sorted(WIDGETS_DIR.glob("*/contents/scripts/*.py"))
    with tempfile.TemporaryDirectory(prefix="powertoys-pycheck-") as tmp:
        for idx, script in enumerate(scripts):
            try:
                py_compile.compile(str(script), cfile=str(Path(tmp) / f"m{idx}.pyc"), doraise=True)
            except py_compile.PyCompileError as exc:
                errors.append(f"{script.relative_to(ROOT)}: {exc}")
    print(f"  [ok] Compiled {len(scripts)} Python helper scripts")
    return errors


def check_qml_runtime_hygiene() -> list[str]:
    errors: list[str] = []
    qml_files = sorted(list(WIDGETS_DIR.rglob("*.qml")) + list(SHARED_DIR.rglob("*.qml")))
    seq_prop_re = re.compile(r"\bproperty\s+int\s+_?(?:cmd)?seq\b", re.IGNORECASE)
    seq_tag_re = re.compile(r"#[a-zA-Z0-9_]+=")
    connect_re = re.compile(r"\bconnectSource\s*\(")
    py_cmd_re = re.compile(r'["\'][^"\']*\bpython3\s+[^"\']*["\']')

    for path in qml_files:
        rel = path.relative_to(ROOT)
        cleaned = _strip_qml_comments(path.read_text(encoding="utf-8"))
        lines = cleaned.splitlines()

        if seq_prop_re.search(cleaned):
            errors.append(
                f"{rel}: monotonic _seq/_cmdSeq counter found "
                "(reuse stable DataSource command strings instead of appending unique suffixes)"
            )

        for idx, line in enumerate(lines, start=1):
            if connect_re.search(line):
                window = "\n".join(lines[max(0, idx - 4) : idx])
                if seq_tag_re.search(window):
                    errors.append(
                        f"{rel}:{idx}: connectSource() uses a '#tag=' sequence suffix "
                        "(Plasma retains every unique sourceName permanently in QQmlPropertyMap)"
                    )
                if "connectedSources.length" not in window and "connectedSources.indexOf(" not in window:
                    errors.append(
                        f"{rel}:{idx}: connectSource() missing in-flight guard "
                        "(check connectedSources.length > 0 or connectedSources.indexOf(cmd) === -1)"
                    )

            if py_cmd_re.search(line) and "nohup " not in line and "timeout " not in line:
                errors.append(
                    f"{rel}:{idx}: python3 command should be wrapped with 'timeout -k 2 <sec>' "
                    "so a stalled probe cannot wedge the in-flight guard"
                )

    qmllint = shutil.which("qmllint") or ("/usr/lib/qt6/bin/qmllint" if Path("/usr/lib/qt6/bin/qmllint").is_file() else None)
    if qmllint and qml_files:
        proc = subprocess.run(
            [qmllint, *[str(p) for p in qml_files]],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        for line in (proc.stdout + "\n" + proc.stderr).splitlines():
            if re.search(r"\bError:|Syntax error", line, re.IGNORECASE):
                errors.append(f"qmllint: {line.strip()}")
        print(f"  [ok] Checked {len(qml_files)} QML files (hygiene + qmllint)")
    else:
        print(f"  [ok] Checked {len(qml_files)} QML files for runtime hygiene (qmllint not installed)")

    return errors


def main() -> int:
    print(f"Verifying Plasma2000 PowerToys in {ROOT} ...")
    errors: list[str] = []
    errors.extend(check_metadata())
    errors.extend(check_python_scripts())
    errors.extend(check_qml_runtime_hygiene())

    if errors:
        print("\nVerification FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("All Plasma2000 PowerToys verification checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
