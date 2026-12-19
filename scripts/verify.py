#!/usr/bin/env python3
"""Static & Plasma 6 runtime-hygiene verifier for Plasma2000 PowerToys."""

from __future__ import annotations

import json
import py_compile
import sys
import tempfile
from pathlib import Path

if __package__:
    from .qml_checks import check_commands, lint_qml
else:
    from qml_checks import check_commands, lint_qml

ROOT = Path(__file__).resolve().parent.parent
WIDGETS_DIR = ROOT / "widgets"
SHARED_DIR = ROOT / "shared"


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
    if not errors:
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
    if not errors:
        print(f"  [ok] Compiled {len(scripts)} Python helper scripts")
    return errors


def check_qml_runtime_hygiene() -> list[str]:
    errors: list[str] = []
    qml_files = sorted([*WIDGETS_DIR.rglob("*.qml"), *SHARED_DIR.rglob("*.qml")])
    for path in qml_files:
        errors.extend(check_commands(path.read_text(encoding="utf-8"), path.relative_to(ROOT)))
    errors.extend(lint_qml(qml_files))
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
