#!/usr/bin/env python3
"""Listening TCP port & local dev service inspector for Plasma2000 Dev Ports."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

DEV_COMMON_PORTS = {80, 443, 3000, 3001, 4000, 4200, 4321, 5000, 5173, 5174, 5432, 6379, 8000, 8080, 8081, 8443, 8888, 9000, 9090}
PROC_RE = re.compile(r'\(\("([^"]+)",pid=(\d+),')


def _is_user_owned(pid: int) -> bool:
    try:
        return Path(f"/proc/{pid}").stat().st_uid == os.getuid()
    except Exception:
        return False


def _parse_addr_port(raw: str) -> tuple[str, int]:
    # Handles 127.0.0.1:5173, [::1]:3000, *:8080, 0.0.0.0:8000
    idx = raw.rfind(":")
    if idx < 0:
        return raw, 0
    addr = raw[:idx].strip("[]")
    try:
        port = int(raw[idx + 1 :])
    except ValueError:
        port = 0
    if addr in ("127.0.0.1", "::1", "127.0.0.53%lo"):
        addr = "localhost"
    elif addr in ("0.0.0.0", "::", "*"):
        addr = "*"
    return addr, port


def list_ports(show_all: bool = False) -> dict[str, Any]:
    ss_bin = shutil.which("ss")
    if not ss_bin:
        return {"ok": False, "error": "ss not found", "ports": []}

    proc = subprocess.run([ss_bin, "-tlnpH"], capture_output=True, text=True, timeout=4, check=False)
    seen: dict[tuple[int, int], dict[str, Any]] = {}

    for line in proc.stdout.splitlines():
        cols = line.split(None, 5)
        if len(cols) < 5:
            continue
        local_addr = cols[3]
        proc_col = cols[5] if len(cols) >= 6 else ""
        bind, port = _parse_addr_port(local_addr)
        if port <= 0:
            continue

        m = PROC_RE.search(proc_col)
        pname = m.group(1) if m else "system"
        pid = int(m.group(2)) if m else 0
        owned = _is_user_owned(pid) if pid > 0 else False
        is_dev = (port in DEV_COMMON_PORTS) or (owned and port >= 1024)

        if not show_all and not is_dev:
            continue

        key = (port, pid)
        if key in seen:
            continue
        scheme = "https" if port in (443, 8443) else "http"
        seen[key] = {
            "port": port,
            "bind": bind,
            "process": pname,
            "pid": pid,
            "userOwned": owned,
            "isDev": is_dev,
            "url": f"{scheme}://localhost:{port}",
        }

    items = sorted(seen.values(), key=lambda x: (0 if x["userOwned"] else 1, x["port"]))
    return {"ok": True, "count": len(items), "ports": items}


def stop_pid(pid_str: str) -> dict[str, Any]:
    try:
        pid = int(pid_str)
    except ValueError:
        return {"ok": False, "error": "Invalid PID"}
    if pid <= 1 or not _is_user_owned(pid):
        return {"ok": False, "error": "Refusing to stop non-user process"}
    try:
        os.kill(pid, 15)  # SIGTERM
        return {"ok": True, "pid": pid}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


def main() -> int:
    if len(sys.argv) >= 3 and sys.argv[1] == "stop":
        print(json.dumps(stop_pid(sys.argv[2]), separators=(",", ":")))
        return 0
    show_all = "--all" in sys.argv[1:]
    print(json.dumps(list_ports(show_all), separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
